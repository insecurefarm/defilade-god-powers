extends SceneTree

## Contract test for the structure picker used by God Powers.
## The test is deliberately independent of Defilade and uses only simple
## building records that mirror the live arena.buildings data.

class MockBlock extends RefCounted:
	var storeys: int = 1
	var cell := PackedByteArray()
	var has_upper: bool = false
	var upper_y: float = 0.0
	var blasts := []

	func take_blast(at: Vector3, radius: float, power: float) -> Rect2:
		blasts.append([at, radius, power])
		return Rect2(1, 2, 3, 4)


class MockBuilding extends RefCounted:
	var rect: Rect2
	var centre: Vector3
	var wings: Array = []
	var wing_h := PackedFloat32Array()
	var fallen: bool = false
	var block: MockBlock = null
	var hall = null

	func _init(p_rect: Rect2, p_height: float, p_wings: Array = []) -> void:
		rect = p_rect
		centre = Vector3(rect.position.x + rect.size.x * 0.5, 0.0,
			rect.position.y + rect.size.y * 0.5)
		wings = p_wings if not p_wings.is_empty() else [rect]
		wing_h = PackedFloat32Array([p_height])


class MockArena extends RefCounted:
	var buildings: Array = []
	var blocks: Array = []
	var frames: Array = []


class Frame extends RefCounted:
	var building: MockBuilding
	var state := 0


class Game extends RefCounted:
	var arena: MockArena
	var terrain := []
	var down := []
	var rebuild := []

	func crush_terrain(at, radius, power):
		terrain.append([at, radius, power])

	func nuke_house(index, warning):
		down.append([index, warning])

	func rebuild_terrain_near(region):
		rebuild.append(region)


var _failures: Array = []


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _same_vec(a: Variant, b: Vector3) -> bool:
	return a is Vector3 and (a as Vector3).is_equal_approx(b)


func _pick(picker: Object, arena: MockArena, origin: Vector3, ground: Vector3) -> Dictionary:
	var result = picker.pick(arena, origin, ground)
	return result if result is Dictionary else {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(4.0).timeout.connect(func(): quit(1))
	var script: Script = load("res://mods/defilade_god_power/structures.gd")
	if script == null:
		push_error("structures.gd is missing")
		quit(1)
		return
	var picker = script.new()
	if picker == null or not picker.has_method("pick"):
		push_error("structures.gd must expose pick(arena, origin, ground)")
		quit(1)
		return

	var arena := MockArena.new()
	var apartment := MockBuilding.new(Rect2(-3.0, -9.0, 6.0, 6.0), 6.0)
	arena.buildings.append(apartment)

	# A slanted top-down ray must land on the roof at the building's height,
	# rather than falling through to the y=0 ground point.
	var roof_hit := _pick(picker, arena, Vector3(0.0, 20.0, -20.0), Vector3(0.0, 0.0, 0.0))
	_check(int(roof_hit.get("index", -1)) == 0, "top-down ray missed the building")
	_check(_same_vec(roof_hit.get("at"), Vector3(0.0, 6.0, -6.0)),
		"building target was not raised to its roof")
	_check(is_equal_approx(float(roof_hit.get("roof", -1.0)), 6.0),
		"single-storey roof height was not reported")
	var game := Game.new()
	game.arena = arena
	var frame := Frame.new()
	frame.building = apartment
	arena.frames = [frame]
	var powers: Dictionary = load("res://mods/defilade_god_power/main.gd").POWERS
	for power in ["Concussive", "Shrapnel"]:
		picker.damage(game, roof_hit, power, powers[power])
	_check(game.down.is_empty() and game.terrain.is_empty(), "injury blasts forced demolition")
	picker.damage(game, roof_hit, "Precision", powers.Precision)
	_check(game.terrain.size() == 1 and game.down.is_empty(), "precision skipped local damage or forced a collapse")
	_check(game.terrain[0][0].y > 4.0 and game.terrain[0][0].y < 6.0, "damage misplaced outside the roof")
	picker.damage(game, roof_hit, "Huge", powers.Huge)
	_check(game.down.size() == 1 and game.down[0][0] == 0, "direct Huge hit did not target this house")
	frame.state = 1
	picker.damage(game, roof_hit, "Mega", powers.Mega)
	_check(game.down.size() == 1, "repeated demolition on a failing frame")
	_check(game.terrain[2][1] > game.terrain[1][1] and game.terrain[1][1] > game.terrain[0][1],
		"destructive radius did not scale with power")

	# The first building met from the ray origin wins when footprints overlap.
	var near := MockBuilding.new(Rect2(-3.0, -4.0, 6.0, 3.0), 4.0)
	arena.buildings = [near, apartment]
	var overlap := _pick(picker, arena, Vector3(0.0, 20.0, -20.0), Vector3(0.0, 0.0, 0.0))
	_check(int(overlap.get("index", -1)) == 1,
		"overlapping buildings were not resolved to the first hit")

	# A multi-storey block exposes its upper roof height to the picker.
	var tower := MockBuilding.new(Rect2(8.0, -8.0, 8.0, 8.0), 8.0)
	tower.block = MockBlock.new()
	tower.block.storeys = 4
	tower.block.has_upper = true
	tower.block.upper_y = 16.0
	# The picker receives the exposed roof height for the selected wing. The
	# block's storey count remains a fallback for live records that omit it.
	tower.wing_h = PackedFloat32Array([16.0])
	arena.buildings = [tower]
	var tower_hit := _pick(picker, arena, Vector3(10.0, 30.0, -20.0), Vector3(10.0, 0.0, 0.0))
	_check(int(tower_hit.get("index", -1)) == 0, "multi-storey building was missed")
	_check(is_equal_approx(float(tower_hit.get("roof", -1.0)), 16.0),
		"multi-storey roof height was not selected")
	_check(float(tower_hit.get("at", Vector3.ZERO).y) > 8.0,
		"multi-storey impact was still placed at a lower roof")
	picker.damage(game, tower_hit, "Mega", powers.Mega)
	_check(tower.block.blasts.size() == 1 and game.down.size() == 1 and game.rebuild.size() == 1,
		"block did not use its own damage and pathing callbacks")
	# Live 0.1.277 panel block, before and after a complete collapse.
	tower.block.storeys = 3
	tower.block.cell = PackedByteArray([1, 1, 1, 1])
	tower.wing_h = PackedFloat32Array([8.4])
	var above := Vector3(12, 25, -4)
	var foot := Vector3(12, 0, -4)
	var live := _pick(picker, arena, above, foot)
	_check(_same_vec(live.get("at"), Vector3(12, 8.4, -4)), "block ignored its measured height")
	tower.block.cell.fill(0)
	_check(_pick(picker, arena, above, foot).is_empty(), "destroyed panel block intercepted a shot")

	# A courtyard between two wings is empty, while either wing remains targetable.
	var courtyard := MockBuilding.new(Rect2(-8.0, -10.0, 16.0, 5.0), 7.0,
		[Rect2(-8.0, -10.0, 5.0, 5.0), Rect2(3.0, -10.0, 5.0, 5.0)])
	courtyard.wing_h = PackedFloat32Array([5.0, 7.0])
	arena.buildings = [courtyard]
	var gap := _pick(picker, arena, Vector3(0.0, 20.0, -20.0), Vector3(0.0, 0.0, 0.0))
	_check(gap.is_empty(), "courtyard gap was incorrectly treated as a building")
	var wing := _pick(picker, arena, Vector3(-5.0, 20.0, -20.0), Vector3(-5.0, 0.0, 0.0))
	_check(int(wing.get("index", -1)) == 0, "building wing was not targetable")

	courtyard.fallen = true
	_check(_pick(picker, arena, Vector3(-5.0, 20.0, -20.0), Vector3(-5.0, 0.0, 0.0)).is_empty(),
		"fallen building remained targetable")
	arena.buildings.clear()
	_check(_pick(picker, arena, Vector3(0.0, 20.0, -20.0), Vector3(0.0, 0.0, 0.0)).is_empty(),
		"empty arena returned a building hit")

	if _failures.is_empty():
		print("PASS roofs, overlapping buildings, courtyard, multi-storey, scaled damage and collapse")
	else:
		for failure in _failures:
			print("FAIL " + str(failure))
		print("FAIL building structure contract (%d failure(s))" % _failures.size())
	quit(0 if _failures.is_empty() else 1)
