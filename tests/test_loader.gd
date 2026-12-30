extends SceneTree

# Integration contract for the real DefiladeSE loader and God Powers menu.
# This uses mock game methods and never starts Defilade.

class Network extends Node:
	var _in_net_match := false
	var _solo_started := false


class Supply extends RefCounted:
	var stock_count := 0
	var spent := 0

	func nukes_ready(_team: int) -> int:
		return stock_count - spent

	func stock_nuke(_team: int, count: int) -> void:
		stock_count += count

	func take_nuke(_team: int) -> bool:
		if nukes_ready(0) <= 0:
			return false
		spent += 1
		return true


class Command extends RefCounted:
	var valid_target := true

	func strike_point_ok(_point: Vector3) -> bool:
		return valid_target


class MockArena extends RefCounted:
	var half := 1119.0
	var buildings: Array = []


class MockJet extends Node3D:
	var team := -1
	var aim := Vector3.INF
	var heading := Vector3.ZERO

	static func run_for(_game, _side, at):
		return [at - Vector3.RIGHT * 950, Vector3.RIGHT]

	func launch(_game, side, at, to, _seed):
		team = side
		aim = at
		heading = (to - at).normalized()


class Battle extends Node:
	var _menu_in_match := true
	var _menu_backdrop := false
	var match_over := false
	var player_team := 1
	var camera := Camera3D.new()
	var command := Command.new()
	var supply := Supply.new()
	var net_game := Network.new()
	var arena := MockArena.new()
	var bombers := []
	var fx := 0
	var blasts := 0
	var last_hit := Vector3.INF
	var nukes := 0
	var last_nuke := {}
	var passed_f7 := 0
	var passed_clicks := 0

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_F7:
			passed_f7 += 1
		if event is InputEventMouseButton and event.pressed:
			passed_clicks += 1

	func on_explosion(_at, _team, _normal, _size, _kind, _db, _shock, _air = false, _seed = -1):
		fx += 1

	func apply_blast(at, _team, _source, _lethal, _radius, _damage, _armour, _skip, _fling, _steel):
		blasts += 1
		last_hit = at

	func retire_bomber(jet):
		bombers.erase(jet)
		jet.queue_free()

	func call_nuke(team: int, at: Vector3, heading: Vector3, from: Vector3) -> bool:
		if not supply.take_nuke(team):
			return false
		nukes += 1
		last_nuke = {"team": team, "at": at, "heading": heading, "from": from}
		return true


class TestSession extends Node:
	var clients := {}
	var stage := 0
	var _peer = null


var _failure := ""
var _host: Node
var _game: Battle


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	if _failure.is_empty():
		_failure = message


func _find_named(parent: Node, wanted: String) -> Node:
	if parent.name == wanted:
		return parent
	for child in parent.get_children():
		var found := _find_named(child, wanted)
		if found != null:
			return found
	return null


func _push_mouse(control: Control, button: int = MOUSE_BUTTON_LEFT) -> void:
	var point := control.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.position = point
	down.button_index = button
	down.pressed = true
	root.push_input(down)
	await process_frame
	var up := InputEventMouseButton.new()
	up.position = point
	up.button_index = button
	up.pressed = false
	root.push_input(up)
	await process_frame


func _push_world_click(point := Vector2(900.0, 500.0)) -> void:
	var down := InputEventMouseButton.new()
	down.position = point
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down)
	await process_frame
	var up := InputEventMouseButton.new()
	up.position = point
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	root.push_input(up)
	await process_frame


func _press_f7() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F7
	event.pressed = true
	event.echo = false
	root.push_input(event)
	await process_frame


func _drag_header(panel: Control) -> void:
	var bar := panel.find_child("TitleBar", true, false) as Control
	var start := bar.get_global_rect().get_center()
	var delta := Vector2(110, 75)
	var previous := panel.position
	var down := InputEventMouseButton.new()
	down.position = start
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down)
	var drag := InputEventMouseMotion.new()
	drag.position = start + delta
	drag.relative = delta
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag)
	var up := InputEventMouseButton.new()
	up.position = drag.position
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	root.push_input(up)
	await process_frame
	if not panel.position.is_equal_approx(previous + delta):
		_fail("Panel did not follow title bar drag")


func _run() -> void:
	create_timer(12.0).timeout.connect(func(): quit(1))
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("Expected the path to DefiladeSE/core")
		_finish()
		return

	var runtime := GDScript.new()
	runtime.source_code = FileAccess.get_file_as_string(args[0].path_join("DefiladeSE.gd"))
	if runtime.reload() != OK:
		_fail("DefiladeSE.gd did not compile")
		_finish()
		return

	_game = Battle.new()
	_game.name = "Main"
	root.add_child(_game)
	var session := TestSession.new()
	session.name = "NetSession"
	_game.add_child(_game.net_game)
	_game.net_game.add_child(session)
	_game.add_child(_game.camera)
	_game.camera.position = Vector3(20.0, 40.0, -10.0)
	_game.camera.rotation.x = -PI / 2.0
	# Fog-of-war is intentionally hiding every point. The mod must use the
	# playable arena bounds, so valid clicks remain castable while off-map
	# clicks are rejected while rapid clicks remain available.
	_game.command.valid_target = false
	_game.net_game._in_net_match = true
	_game.net_game._solo_started = true

	_host = Node.new()
	_host.name = "DefiladeSE"
	root.add_child(_host)
	_host.set_script(runtime)
	_host._api_script = _host.compile_script_file(args[0].path_join("DefiladeAPI.gd"))
	_host.mod_search_dirs = [ProjectSettings.globalize_path("res://mods")]
	_host.discover_and_load_mods()
	await process_frame

	const ID := "defilade_god_power"
	if _host.mods.get(ID, {}).get("status") != "loaded":
		_fail("God Power was not loaded by DefiladeSE")
		_finish()
		return
	if not _host.registered_hotkeys.is_empty() or _host.registered_quick_buttons.size() != 1:
		_fail("God Powers registered the wrong controls")

	var panel := _find_named(root, "PowerPanel")
	if panel == null or not panel is Control:
		_fail("PowerPanel was not created")
		_finish()
		return
	if panel.visible:
		_fail("PowerPanel must start closed")

	var expected := ["Precision", "Huge", "Barrage", "Mega", "Concussive", "Shrapnel", "Arty", "Warthog", "Nuke"]
	for key in expected:
		if not _find_named(panel, key) is Button:
			_fail("PowerPanel is missing " + key)
	for key in ["Gravity", "Hand", "Lightning", "Healing", "Divine", "PowersTab"]:
		if _find_named(panel, key) != null:
			_fail("Removed power still appears: " + key)

	var huge := _find_named(panel, "Huge") as Button
	var nuke := _find_named(panel, "Nuke") as Button
	var close := _find_named(panel, "Close") as Button
	if huge == null or nuke == null or close == null:
		_fail("Missing a required blast or close button")
		_finish()
		return

	await _press_f7()
	if not panel.visible or _game.passed_f7 != 0:
		_fail("F7 did not open the solo panel")

	await _push_mouse(huge)
	await _drag_header(panel)
	var mod_instance = _host.mods[ID].instance
	var inside := Vector2(640, 360)
	var expected_target := Vector3(20, 0, -10)
	var home := _game.camera.position
	for edge in [-1125.0, 1125.0]:
		_game.camera.position.x = edge
		await _push_world_click(inside)
		if _game.fx or _game.blasts:
			_fail("Off-map click triggered a blast")
	_game.camera.position = home
	await _push_world_click(inside)
	await _push_world_click(inside)
	# Impact follows the quick projectile flight. Two immediate clicks must both
	# be accepted without a cooldown gate.
	await create_timer(0.65).timeout
	if _game.fx != 2 or _game.blasts != 2 or _game.nukes != 0 or not _game.last_hit.is_equal_approx(expected_target):
		_fail("Rapid Huge Blasts missed hidden ground or were cooldown-gated")

	# Stock Godot has no Defilade aircraft. Verify the unavailable path first,
	# then supply an aircraft and exercise the same F7 button and world click.
	await _push_mouse(_find_named(panel, "Warthog"))
	await _push_world_click(inside)
	if not _game.bombers.is_empty():
		_fail("Unexpected aircraft without the native jet script")
	mod_instance._warthog_script = MockJet
	await _push_world_click(inside)
	var aim := {"power": "Warthog", "at": expected_target, "team": _game.player_team}
	mod_instance._deliver(aim, true)
	mod_instance._detonate({"power": "Warthog", "at": Vector3(1120, 0, 0)})
	if _game.bombers.size() != 1:
		_fail("Expected exactly one gun run, ignoring visual-only and off-map calls")
	else:
		var jet = _game.bombers[0]
		if jet.get_parent() != _game or jet.team != _game.player_team or not jet.aim.is_equal_approx(expected_target):
			_fail("Gun run used the wrong owner, team or target")
		if not jet.heading.is_equal_approx(Vector3.RIGHT):
			_fail("Gun run did not follow the team's approach")
		_game.retire_bomber(jet)

	await _push_mouse(nuke)
	await _push_world_click(inside)
	if _game.nukes != 1 or _game.fx != 2 or _game.blasts != 2:
		_fail("Tactical Nuke did not call native call_nuke")
	var call: Dictionary = _game.last_nuke
	if int(call.get("team", -1)) != _game.player_team or not call.get("at", Vector3.INF).is_equal_approx(expected_target):
		_fail("Tactical Nuke passed invalid team or target")
	if not call.get("heading", Vector3.ZERO).is_equal_approx(Vector3(1, 0, 0)):
		_fail("Tactical Nuke heading mismatch")
	if not call.get("from", Vector3.INF).is_equal_approx(expected_target - Vector3(40,0,0)):
		_fail("Tactical Nuke did not provide bomber origin")
	if _game.supply.stock_count != 1 or _game.supply.spent != 1:
		_fail("Tactical Nuke did not stock and spend one charge")

	var right := InputEventMouseButton.new()
	right.position = Vector2(640, 360)
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	root.push_input(right)
	await process_frame
	right.pressed = false
	root.push_input(right)
	await process_frame
	if not panel.visible or nuke.button_pressed:
		_fail("Right-click did not disarm the nuke")

	await _push_mouse(close)
	if panel.visible:
		_fail("Close button did not close the panel")
	var old_nukes := _game.nukes
	await _push_world_click()
	if _game.nukes != old_nukes:
		_fail("Closed panel still called the nuke")

	var quick = _host.registered_quick_buttons[0].get("callable")
	if quick is Callable and quick.is_valid():
		quick.call()
		await process_frame
	if not panel.visible:
		_fail("The quick button did not open the menu")
	await _push_mouse(nuke)
	session.clients[10] = true
	await create_timer(0.35).timeout
	mod_instance._detonate(aim)
	if not _game.bombers.is_empty():
		_fail("Online battle accepted a Warthog call")
	if panel.visible or not _host.registered_quick_buttons.is_empty():
		_fail("God Powers remained active in multiplayer")
	var old_clicks := _game.passed_clicks
	await _press_f7()
	await _push_world_click()
	if _game.nukes != old_nukes or _game.passed_f7 != 1 or _game.passed_clicks != old_clicks + 1:
		_fail("Multiplayer intercepted input or called nuke")
	session.clients.clear()
	await create_timer(0.35).timeout
	if _host.registered_quick_buttons.size() != 1:
		_fail("Solo controls did not return")
	await _press_f7()
	if not panel.visible:
		_fail("F7 did not reopen the solo panel")

	_host.reload_all_mods()
	await process_frame
	if not _host.registered_hotkeys.is_empty() or _host.registered_quick_buttons.size() != 1:
		_fail("Reload left stale callbacks")
	_game.net_game._solo_started = false
	await _press_f7()
	if not _host.registered_quick_buttons.is_empty() or _game.passed_f7 != 2:
		_fail("Network lobby retained God Powers")
	_host.unload_mod(ID)
	if not _host.registered_hotkeys.is_empty() or not _host.registered_quick_buttons.is_empty():
		_fail("Unloading left stale callbacks")
	_finish()


func _finish() -> void:
	for child in root.get_children():
		child.queue_free()
	if _failure.is_empty():
		print("PASS DefiladeSE menu, fog targeting, off-map clicks, Warthog calls, native nuke, multiplayer handoff, reload and unload")
		quit(0)
	else:
		print("FAIL " + _failure)
		quit(1)
