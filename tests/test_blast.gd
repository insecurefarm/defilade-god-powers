extends SceneTree

## v0.5.0 regression contract. Delayed arrivals and click-by-default settings are tested here.

## Small, dependency-free contract test for the God Power mod.
## It uses the same public DefiladeSE methods that the mod receives in-game.

class MockArena extends RefCounted:
	var half := 1119.0
	var buildings := []


class BorderHouse extends RefCounted:
	var rect := Rect2(-4, -1117, 8, 8)
	var centre := Vector3(0, 0, -1113)
	var wings := [rect]
	var wing_h := PackedFloat32Array([8.0])
	var fallen := false


class MockCommand extends RefCounted:
	var calls := 0

	func strike_point_ok(_point: Vector3) -> bool:
		calls += 1
		return false  # The normal strike validator rejects unseen ground.


class MockSupply extends RefCounted:
	var inventory := [0, 2]

	func nukes_ready(team: int) -> int:
		return inventory[team]

	func stock_nuke(team: int, amount: int) -> void:
		inventory[team] += amount

	func take_nuke(team: int) -> bool:
		if inventory[team] == 0:
			return false
		inventory[team] -= 1
		return true


class MockMenu extends Node:
	var _is_open: bool = true
	var _dock_open: bool = false


class MockGame extends Node:
	var match_over: bool = false
	var arena := MockArena.new()
	var command := MockCommand.new()
	var explosions: Array = []
	var blasts: Array = []
	var supply := MockSupply.new()
	var strikes := []
	var accept := true

	func call_nuke(team: int, at: Vector3, heading: Vector3, approach: Vector3) -> bool:
		strikes.append([team, at, heading, approach])
		return accept and (supply == null or supply.take_nuke(team))

	func on_explosion(at: Vector3, team: int, normal: Vector3, size: float,
			kind: int, sound_db: float, ground_shock: bool,
			air: bool = false, frag_seed: int = -1, drone: bool = false,
			light_tint: Color = Color.WHITE, struck: bool = false) -> void:
		explosions.append({
			"at": at, "team": team, "normal": normal, "size": size,
			"kind": kind, "sound_db": sound_db, "ground_shock": ground_shock,
			"air": air, "frag_seed": frag_seed, "drone": drone,
			"light_tint": light_tint, "struck": struck,
		})

	func apply_blast(at: Vector3, team: int, source, lethal: float,
			radius: float, max_damage: float, armour: float, skip,
			fling: float, steel: bool, sure_r: float = 0.0) -> void:
		blasts.append({
			"at": at, "team": team, "source": source, "lethal": lethal,
			"radius": radius, "max_damage": max_damage, "armour": armour,
			"skip": skip, "fling": fling, "steel": steel, "sure_r": sure_r,
		})


class FakeAPI extends RefCounted:
	var game: MockGame
	var camera: Camera3D = Camera3D.new()
	var se: Node
	var player_team: int = 0
	var online: bool = false
	var in_match: bool = true
	var quick: Dictionary = {}
	var events: Dictionary = {}
	var battle_actions: Dictionary = {}
	var messages: Array = []
	var log_lines: Array = []

	func _init(p_game: MockGame, p_se: Node) -> void:
		game = p_game
		se = p_se
		camera.position = Vector3(37.0, 10.0, -19.0)
		camera.rotation.x = -PI / 2.0

	func log_info(message: String) -> void:
		log_lines.append("INFO " + message)

	func log_warn(message: String) -> void:
		log_lines.append("WARN " + message)

	func notify(message: String, _kind: String = "info", _duration: float = 3.0) -> void:
		messages.append(message)

	func on(event_name: String, callback: Callable) -> void:
		events[event_name] = callback

	func emit_event(event_name: String, payload = null) -> void:
		var callback = events.get(event_name, Callable())
		if callback is Callable and callback.is_valid():
			callback.call(payload)

	func load_script(name: String) -> GDScript:
		return load("res://mods/defilade_god_power/" + name)

	func resolve_path(name: String) -> String:
		return "res://mods/defilade_god_power/" + name

	func register_quick_button(id: String, _title: String, _key: String, callback: Callable, _order: int) -> void:
		quick[id] = callback

	func unregister_quick_button(id: String) -> void:
		quick.erase(id)

	func register_battle_action(action: String, callback: Callable) -> void:
		battle_actions[action] = callback

	func in_battle(action: String, values: Dictionary = {}) -> bool:
		var callback = battle_actions.get(action, Callable())
		if callback is Callable and callback.is_valid():
			callback.call(values)
			return true
		return false

	func get_game() -> Node:
		return game

	func get_camera() -> Camera3D:
		return camera

	func get_player_team() -> int:
		return player_team

	func is_in_match() -> bool:
		return in_match

	func is_online_mp() -> bool:
		return online

	func where() -> String:
		return "both"

	func get_se() -> Node:
		return se

var _failures: Array = []
var game := MockGame.new()
var api: FakeAPI
var panel: Control
const POINT := Vector2(785, 447)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _initialize() -> void:
	call_deferred("_run")


func _click(point := POINT, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.pressed = pressed
		event.button_index = button
		root.push_input(event, true)


func _select(key: String) -> void:
	var button := panel.find_child(key, true, false) as Button
	_click(button.get_global_rect().get_center())
	_check(button.button_pressed, key + " did not select")


func _run() -> void:
	var settings := ConfigFile.new()
	_check(settings.load("res://mods/defilade_god_power/settings.cfg") == OK, "Missing settings.cfg")
	_check(str(settings.get_value("controls", "activation", "")) == "click", "Click should be the default activation")
	_check(float(settings.get_value("nuke", "flight_seconds", 0.0)) >= 5.0, "Nuke flight setting should be configurable")
	create_timer(15.0).timeout.connect(func(): quit(1))
	root.size = Vector2i(1280, 720)
	root.add_child(game)
	api = FakeAPI.new(game, root)
	root.add_child(api.camera)
	var mod = load("res://mods/defilade_god_power/main.gd").new()
	root.add_child(mod)
	api.in_match = false
	mod._mod_init(api)
	_check(api.quick.is_empty(), "Created a firing control in the main menu")
	api.in_match = true
	api.emit_event("match_started", game)
	api.quick["menu"].call()
	await process_frame
	await process_frame
	panel = mod.find_child("PowerPanel", true, false)
	_click()
	_check(game.blasts.is_empty(), "Panel opened already armed")
	_select("Huge")
	_click(panel.get_global_rect().position + Vector2(12, 14))
	var menu := MockMenu.new()
	menu.name = "DefiladeSE_ModMenu"
	root.add_child(menu)
	_click()
	menu._is_open = false
	menu._dock_open = true
	_click()
	menu._dock_open = false
	paused = true
	_click()
	paused = false
	api.camera.rotation.x = PI / 2
	_click()
	api.camera.rotation.x = -PI / 2
	# Frontline can hide even the map centre. Only physical edges matter.
	for point in [Vector3.ZERO, Vector3(-1118,0,1118), Vector3(1100,0,-1050)]:
		_check(mod._valid_target(game, point), "Rejected in-bounds hidden point " + str(point))
	for point in [Vector3(-1120,0,0), Vector3(1120,0,0), Vector3(0,0,-1120), Vector3(0,0,1120), Vector3.INF, Vector3(NAN,0,0)]:
		_check(not mod._valid_target(game, point), "Allowed off-map or invalid point " + str(point))
	for size in [0.0, -1.0, INF, NAN, 20.0]:
		game.arena.half = size
		_click()
	game.arena = null
	_click()
	game.arena = MockArena.new()
	_check(game.explosions.is_empty() and game.blasts.is_empty(), "Blocked click made an impact")

	_click()
	_click()
	await create_timer(0.55).timeout
	_check(game.explosions.size() == 2 and game.blasts.size() == 2, "Rapid clicks did not produce two delayed Huge impacts")
	if game.blasts.is_empty() or game.explosions.is_empty():
		for failure in _failures:
			print("FAIL " + str(failure))
		quit(1)
		return
	var expected_target := api.camera.project_position(POINT, api.camera.position.y)
	_check(game.blasts[0].at.is_equal_approx(expected_target), "Target missed the clicked point")
	_check(game.explosions[0].size == 6.0 and game.blasts[0].radius == 75.0 and
			game.blasts[0].lethal == 27.0 and game.blasts[0].max_damage == 800, "Huge Blast scale mismatch")
	api.camera.position.x += 10
	_click()
	await create_timer(0.55).timeout
	_check(game.blasts.size() == 3 and game.blasts[2].at.is_equal_approx(expected_target + Vector3(10, 0, 0)),
			"Second click did not follow camera")
	_click(POINT, MOUSE_BUTTON_RIGHT)
	await create_timer(0.55).timeout
	_click()
	_check(panel.visible and game.blasts.size() == 3, "Right click should cancel aim and keep panel open")

	for test in [["Precision", 18, 0.4], ["Concussive", 32, 0.55], ["Shrapnel", 20, 0.55], ["Mega", 135, 1.55]]:
		var before := game.blasts.size()
		_select(test[0])
		_click()
		await create_timer(test[2]).timeout
		_check(game.blasts.size() == before + 1 and game.explosions.size() == before + 1,
				"Expected one impact per click for " + str(test[0]))
		var hit: Dictionary = game.blasts.back()
		var fx: Dictionary = game.explosions.back()
		_check(hit.radius == test[1], "Wrong radius for " + str(test[0]))
		if test[0] in ["Concussive", "Shrapnel"]:
			_check(hit.lethal == 0 and hit.armour == 0 and hit.max_damage > 0 and hit.max_damage < 100,
					"Damage not tuned for injury")
			if test[0] == "Shrapnel":
				_check(hit.steel and fx.frag_seed >= 0 and not fx.ground_shock, "Missing fragment flags")
			else:
				_check(not hit.steel and fx.ground_shock, "Missing concussion flags")

	_select("Barrage")
	var start := game.blasts.size()
	_click()
	var first_deadline := Time.get_ticks_msec() + 1000
	while game.blasts.size() == start and Time.get_ticks_msec() < first_deadline:
		await process_frame
	_check(game.blasts.size() == start + 1, "Barrage is not staggered")
	await create_timer(1.15).timeout
	_check(game.blasts.size() == start + 5 and game.explosions.size() == start + 5, "Barrage did not hit five times")
	var points := {}
	for hit in game.blasts.slice(start):
		points[hit.at] = true
	_check(points.size() == 5, "Barrage did not spread around target")

	_click()
	api.online = true
	_click()
	await create_timer(0.85).timeout
	_check(game.blasts.size() == start + 5, "A queued barrage entered multiplayer")
	_check(not panel.visible and api.quick.is_empty(), "Online controls still active")
	api.battle_actions["blast"].call({"at": Vector3.ZERO, "team": 0, "power": "Huge"})
	_check(game.blasts.size() == start + 5, "Online battle callback was not blocked")
	api.battle_actions["blast"].call({"at": Vector3.ZERO, "team": 0, "power": "Nuke"})
	_check(game.strikes.is_empty() and game.supply.inventory == [0, 2], "Online nuke request leaked")

	api.online = false
	api.emit_event("match_started", game)
	api.quick["menu"].call()
	await process_frame
	_select("Barrage")
	_click()
	api.in_match = false
	api.emit_event("match_ended", game)
	api.in_match = true
	api.emit_event("match_started", game)
	await create_timer(0.85).timeout
	_check(game.blasts.size() == start + 5, "A queued barrage crossed a battle boundary")
	_check(not panel.visible, "Panel was still open in a new match")
	api.quick["menu"].call()
	await process_frame
	_select("Nuke")
	game.arena.half = 20.0
	_click()
	game.arena.half = 1119.0
	paused = true
	_click()
	paused = false
	_check(game.strikes.is_empty(), "Invalid target or pause still launched a nuke")
	api.camera.position.x -= 1160.0
	var target := expected_target + Vector3(-1150, 0, 0)
	var before_strikes := game.blasts.size()
	_click()
	_click()
	_check(game.strikes.size() == 2, "Expected two native calls without a cooldown")
	if game.strikes.size() >= 1:
		var call_args: Array = game.strikes[0]
		_check(call_args[0] == 0 and call_args[1].is_equal_approx(target), "Nuke missed its team or target")
		_check(call_args[2] == Vector3.LEFT and mod._valid_target(game, call_args[3]),
			"Nuke approach was outside the map")
	_check(game.supply.inventory == [0, 2], "Free call left a nuke in inventory")
	api.camera.position.x += 1160.0
	var request := {"power": "Nuke", "at": Vector3.ZERO, "team": 1}
	api.battle_actions["blast"].call(request)
	_check(game.strikes.size() == 3 and game.supply.inventory == [0, 2], "Spent team stock")
	game.accept = false
	request.team = 0
	api.battle_actions["blast"].call(request)
	_check(game.strikes.size() == 4 and game.supply.inventory == [0, 2], "Declined strike left free stock")
	game.accept = true
	game.supply = null
	api.battle_actions["blast"].call(request)
	_check(game.strikes.size() == 5, "No-supply mode never requested a native nuke")
	_check(game.blasts.size() == before_strikes and game.explosions.size() == before_strikes,
		"Nuke request also produced a regular blast")
	# A slanted click over the border should hit the hidden roof, not the ground beyond it.
	api.emit_event("match_ended", game)
	api.emit_event("match_started", game)
	api.quick["menu"].call()
	await process_frame
	_select("Precision")
	api.camera.position = Vector3(0, 20, -1101)
	api.camera.rotation.x = -PI / 4.0
	game.arena.buildings.append(BorderHouse.new())
	var center := Vector2(640, 360)
	_check(mod._cursor_ray(center).at.z < -game.arena.half, "Test ray did not cross the edge")
	var action = api.battle_actions["blast"]
	api.battle_actions.erase("blast")
	_click(center)
	_check(api.messages.back().contains("Strike unavailable"),
		"Failed dispatch should have its own message")
	api.battle_actions["blast"] = action
	_click(center)
	await create_timer(0.4).timeout
	_check(game.blasts.size() == before_strikes + 1 and game.blasts.back().at.y > 6.0 and
			absf(game.blasts.back().at.z + 1113.0) < 0.7, "Missed the roof at the border")
	_check(game.command.calls == 0, "Power targeting asked about line of sight")
	api.quick["menu"].call()
	game.match_over = true
	api.quick["menu"].call()
	_check(not panel.visible, "Opened after match ended")

	for child in root.get_children():
		child.queue_free()
	for failure in _failures:
		print("FAIL " + str(failure))
	if _failures.is_empty():
		print("PASS settings, delayed impacts, rapid clicks, fogged battlefield, bounds, native nuke targeting, inventory, cancel, guards and interrupted barrages")
	quit(0 if _failures.is_empty() else 1)
