extends SceneTree

# Execute the same loose scripts that DefiladeSE compiles at runtime.
# This fixture is the solo game, arena and API. The real panel, raycasts,
# projectiles, timers and impact logic run against a camera in a viewport.
var camera := Camera3D.new()
var arena = self
var half := 150.0
var buildings := []
var match_over := false
var net_game = null
var supply = null
var online := false
var where_mode := "both"
var blast: Callable
var explosions := []
var damage := []
var nukes := 0
var failures := 0
var requests := []
var settings := "res://mods/defilade_god_power/settings.cfg"
var launched := []
var command := MockCommand.new()

class MockCommand:
	var _nuke_clock := MockClock.new()

class MockClock:
	var _plates := {}

class MockStrike:
	enum Delivery { BOMBER, MISSILE }
	static var active
	var seed_v := 345
	var t_release := 11.0
	var released_at := -1.0
	var t_burst := 24.0
	var burst := false
	var done := false
	var aborted := false
	var _missile := MockFlight.new()

	static func current(): return active

class MockFlight:
	var t_fly := 24.0

class MockShell extends Node3D:
	static var launches: Array = []

	func launch(_game, shooter, team: int, start: Vector3, velocity: Vector3) -> void:
		# The final second of the trajectory, before the game's time scaling.
		var landing := start + velocity + Vector3.DOWN * 4.9
		launches.append({"team": team, "shooter": shooter, "landing": landing})

class MockArtyArena extends Node3D:
	var half := 150.0
	var buildings: Array = []

class DeferredStrike extends Node:
	var t_release := 11.0
	var released_at := -1.0
	var t_burst := 24.0
	var _missile

	func _ready():
		_missile = MockFlight.new()

class House:
	var rect := Rect2(-4, -4, 8, 8)
	var centre := Vector3.ZERO
	var fallen := false
	var block = null
	var wings := []
	var wing_h := PackedFloat32Array([6.0])


func resolve_path(path): return settings if path == "settings.cfg" else "res://mods/defilade_god_power/" + path
func get_game(): return self
func get_se(): return root
func get_camera(): return camera
func where(): return where_mode
func get_player_team(): return 1
func is_in_match(): return true
func is_online_mp(): return online
func register_battle_action(_name, callback): blast = callback
func register_quick_button(_name, _label, _key, _callback, _order): pass
func unregister_quick_button(_name): pass
func on(_name, _callback): pass
func log_info(_message): pass
func log_warn(message): print("Warning: ", message)
func notify(_message, _type, _seconds): pass
func on_explosion(at, _team, _normal, _fx, _a, _b, _shock, _high, _seed): explosions.append(at)
func apply_blast(at, _team, _a, _b, _c, _d, _e, _f, _g, _h): damage.append(at)
func call_nuke(_team, _target, _heading, _start):
	nukes += 1
	return true


func spawn_nuke(team, target, _seed, elapsed, auth, heading, plan, delivery, start):
	launched.append([team, target, elapsed, auth, heading, plan, delivery, start])
	MockStrike.active = MockStrike.new()
	return MockStrike.active


func load_script(path):
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(resolve_path(path))
	check(script.reload() == OK, "compile " + path)
	return script


func in_battle(_action, payload):
	requests.append(payload.power)
	if where_mode == "both":
		blast.call(payload)
	return true


func check(condition, detail):
	if not condition:
		failures += 1
		push_error(detail)
	else:
		print("PASS ", detail)


func _initialize():
	call_deferred("run")


func mouse(mod, button: MouseButton, down: bool):
	var event := InputEventMouseButton.new()
	event.position = Vector2(5, 5) # Outside the panel even at 64x64 headless.
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if down else 0
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	mod._input(event)


func test_controls(mod):
	# The headless window doesn't dispatch mouse events. Feed the mod the
	# same input events that populate the engine's current button state.
	# Only count the requests here. Delivery runs separately below.
	where_mode = "record"
	mod.set_process_input(false)
	check(not mod._hold_to_fire and mod._ui._hint.text.begins_with("Click"), "click is the default")
	check(mod._nuke_seconds == 7.0, "default nuclear flight is seven seconds")
	mouse(mod, MOUSE_BUTTON_LEFT, true)
	mod._next_shot_ms = 0
	mod._repeat_fire()
	mouse(mod, MOUSE_BUTTON_LEFT, false)
	check(requests == ["Mega"], "one shot for a long press in click mode")
	settings = "res://tests/hold.cfg"
	mod._load_settings()
	check(mod._hold_to_fire and mod._repeat_ms == 75, "loads hold mode and interval")
	check(mod._nuke_seconds == 8.5 and mod._launch_distance == 120.0, "loads nuclear timing and distance")
	mouse(mod, MOUSE_BUTTON_LEFT, true)
	mod._repeat_fire()
	check(requests.size() == 2, "hold fires immediately and observes the interval")
	mod._next_shot_ms = 0
	mod._repeat_fire()
	check(requests.size() == 3, "button still held repeats the shot")
	mouse(mod, MOUSE_BUTTON_LEFT, false)
	mod._next_shot_ms = 0
	mod._repeat_fire()
	check(requests.size() == 3 and mod._captured == 0, "release stops repeat fire")
	for power in ["Nuke", "Arty", "Warthog"]:
		check(mod._ui.panel.find_child(power, true, false) is Button, power + " button available")
		if not mod.POWERS.has(power):
			continue
		mod._ui.select_power(power)
		mouse(mod, MOUSE_BUTTON_LEFT, true)
		mod._next_shot_ms = 0
		mod._repeat_fire()
		mouse(mod, MOUSE_BUTTON_LEFT, false)
		check(requests.count(power) == 1 and mod._ui._hint.text.begins_with("Click"),
			power + " takes one click even in hold mode")
	mouse(mod, MOUSE_BUTTON_RIGHT, true)
	mouse(mod, MOUSE_BUTTON_RIGHT, false)
	check(mod._ui.selected.is_empty(), "right click cancels targeting")
	where_mode = "both"
	mod.set_process_input(true)


func test_artillery(mod):
	var old_arena = arena
	var test_arena := MockArtyArena.new()
	root.add_child(test_arena)
	arena = test_arena
	mod._shell_script = MockShell
	MockShell.launches.clear()
	var target := Vector3(-12, 0, 15)
	var request := {"power": "Arty", "at": target, "origin": Vector3.UP * 100.0, "team": 1}
	mod._deliver(request, true)
	check(MockShell.launches.is_empty(), "window-only artillery does not duplicate the salvo")
	mod._detonate(request)
	check(MockShell.launches.size() == 1 and MockShell.launches[0].landing.distance_to(target) < 0.001,
		"first artillery shell aimed at cursor")
	paused = true
	await create_timer(0.3).timeout
	check(MockShell.launches.size() == 1, "pause holds the remaining artillery")
	paused = false
	await create_timer(4.1).timeout
	check(MockShell.launches.size() == 12, "artillery barrage launches twelve shells")
	var footprint := []
	for shot in MockShell.launches:
		var landing: Vector3 = shot.landing
		if absf(landing.y) < 0.001 and landing.distance_to(target) <= 40.0 and landing not in footprint:
			footprint.append(landing)
	check(footprint.size() == 12, "twelve distinct artillery targets within 40 m")
	check(MockShell.launches.all(func(shot): return shot.team == 1 and shot.shooter == null),
		"artillery keeps the player team without using a unit")

	MockShell.launches.clear()
	mod._deliver({"power": "Arty", "at": Vector3(140, 0, 140), "origin": Vector3.UP * 100.0, "team": 1}, false)
	await create_timer(4.1).timeout
	check(MockShell.launches.size() > 0 and MockShell.launches.size() < 12,
		"off-map artillery offsets are skipped")
	check(MockShell.launches.all(func(shot): return mod._valid_target(self, shot.landing)),
		"every remaining shell is aimed inside the arena")

	MockShell.launches.clear()
	mod._detonate(request)
	online = true
	await create_timer(0.35).timeout
	mod._detonate(request)
	check(MockShell.launches.size() == 1, "no queued or new artillery after going online")
	online = false
	mod._sync_controls()
	match_over = true
	mod._detonate(request)
	check(MockShell.launches.size() == 1, "artillery is blocked after match teardown")
	match_over = false
	arena = old_arena
	test_arena.queue_free()


func run():
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 80
	camera.position = Vector3(0, 70, 50)
	camera.look_at(Vector3.ZERO)
	var mod = load_script("main.gd").new()
	root.add_child(mod)
	mod._mod_init(self)
	mod._toggle_menu()
	mod._ui.select_power("Mega")
	await process_frame
	test_controls(mod)
	await test_artillery(mod)
	var center := root.get_visible_rect().size * 0.5
	for power in ["Precision", "Huge", "Barrage", "Mega", "Concussive", "Shrapnel"]:
		mod._fire(power, center)
	check(mod._effects.get_child_count() == 6 and explosions.is_empty(), "six models before the first blast")
	paused = true
	await create_timer(0.30).timeout
	check(explosions.is_empty(), "pausing freezes flight and damage")
	paused = false
	await create_timer(1.1).timeout
	check(explosions.size() == 10 and damage.size() == 10, "six strikes including one five-round barrage")
	check(mod._effects.get_child_count() == 0, "projectiles and trails freed")
	mod._fire("Nuke", center)
	check(nukes == 1 and mod._effects.get_child_count() == 0, "native nuke only")
	mod._nuke_script = MockStrike
	mod._fire("Nuke", center)
	var strike = MockStrike.current()
	var clock = command._nuke_clock
	clock._plates = {"strike345": Control.new(), "strike777": Control.new()}
	await process_frame
	check(clock._plates.strike345.self_modulate.a == 0 and clock._plates.strike777.self_modulate.a == 1,
		"only the God Powers countdown is hidden")
	for plate in clock._plates.values():
		plate.free()
	clock._plates.clear()
	check(launched.size() == 1 and launched[0][6] == MockStrike.Delivery.MISSILE and
		is_equal_approx(launched[0][7].distance_to(launched[0][1]), 120.0), "native missile from configured range")
	check(camera.global_basis.z.dot(launched[0][7] - launched[0][1]) < 0,
		"launch is on the far side of the target")
	check(strike.t_release == 0 and strike.released_at == 0 and strike.t_burst == 8.5 and
		strike._missile.t_fly == strike.t_burst, "no countdown and matching flight and burst clocks")
	mod._fire("Nuke", center)
	check(launched.size() == 1 and nukes == 1, "no duplicate during approach or fallback on rejection")
	strike.burst = true
	mod._fire("Nuke", center)
	check(launched.size() == 2, "no mod cooldown after airburst")
	MockStrike.active = null

	# The native factory can return a strike before the arena adds it.
	var deferred := DeferredStrike.new()
	mod._time_missile(deferred)
	check(deferred.t_burst == 8.5 and deferred._missile == null, "burst set before arena entry")
	root.add_child(deferred)
	check(deferred._missile.t_fly == deferred.t_burst, "missile created on ready uses the same clock")
	deferred.free()

	var house := House.new()
	buildings.append(house)
	var ray := {"at": Vector3.ZERO, "origin": Vector3.UP * 25, "team": 1, "power": "Precision"}
	blast.call(ray)
	await create_timer(0.38).timeout
	check(damage.back().y > 0 and explosions.back().y > 6, "roof hit and interior damage")
	ray.origin = Vector3(0, 10, 10)
	blast.call(ray)
	await create_timer(0.38).timeout
	check(is_equal_approx(explosions.back().z, 4.0) and damage.back().y > 0, "wall targeting")
	blast.call(ray)
	house.fallen = true
	await create_timer(0.38).timeout
	check(damage.back().is_equal_approx(Vector3(0, 0, 4)), "collapsed wall retains chosen footprint")

	var total := damage.size()
	where_mode = "window"
	mod._fire("Precision", center)
	await create_timer(0.38).timeout
	check(damage.size() == total, "window-only renderer never applies damage")
	where_mode = "both"
	mod._fire("Barrage", center)
	online = true
	mod._sync_controls()
	await create_timer(0.8).timeout
	check(damage.size() == total and not mod._solo_controls, "online transition cancels pending salvo")
	online = false
	mod._sync_controls()
	mod._fire("Mega", center)
	mod._mod_unload()
	await create_timer(0.7).timeout
	check(damage.size() == total and not is_instance_valid(mod._effects), "unload cancels active strike")
	mod.queue_free()
	await process_frame
	quit(1 if failures else 0)
