extends Node

# God Powers / DefiladeSE API v4. The simulation receives a power ID, never
# arbitrary damage from the UI. Radii are ground distances in world units.
const POWERS := {
	"Precision": {
		"title": "Precision Blast", "color": "8acfff", "radius": 18.0, "lethal": 6.5, "breach": 3.0,
		"damage": 290.0, "armour": 175.0, "fling": 1.0, "fx": 2.1, "flight": 0.24,
		"tip": "A focused strike that can breach a wall."
	},
	"Huge": {
		"title": "Huge Blast", "color": "ffbb60", "radius": 75.0, "lethal": 27.0, "breach": 13.0,
		"damage": 800.0, "armour": 450.0, "fling": 2.0, "fx": 6.0, "flight": 0.39,
		"tip": "Bring down a house or tear through an apartment block."
	},
	"Barrage": {
		"title": "Barrage", "color": "f3d68a", "radius": 30.0, "lethal": 10.0, "breach": 5.5,
		"damage": 320.0, "armour": 160.0, "fling": 1.2, "fx": 2.8, "flight": 0.23,
		"label": "5 hits", "tip": "Five hits, starting at the cursor and spreading around it."
	},
	"Mega": {
		"title": "Mega Blast", "color": "ff8669", "radius": 135.0, "lethal": 50.0, "breach": 24.0,
		"damage": 1300.0, "armour": 800.0, "fling": 2.7, "fx": 9.5, "flight": 0.52,
		"tip": "Maximum structural damage. Keep friendlies well clear."
	},
	"Concussive": {
		"title": "Concussive Blast", "color": "76dece", "radius": 32.0, "lethal": 0.0,
		"damage": 25.0, "armour": 0.0, "fling": 1.8, "fx": 2.2, "flight": 0.30,
		"tip": "Wide shock wave with light injury damage. Can kill wounded units."
	},
	"Shrapnel": {
		"title": "Shrapnel Blast", "color": "ceadff", "radius": 20.0, "lethal": 0.0,
		"damage": 55.0, "armour": 0.0, "fling": 0.6, "fx": 1.55, "flight": 0.26,
		"tip": "Shorter range, stronger injuries. Can kill wounded units."
	},
	"Arty": {
		"title": "Arty Barrage", "color": "d2e68f", "label": "12 shells", "native": true,
		"tip": "Call three volleys of heavy artillery around the target. One click per barrage."
	},
	"Warthog": {
		"title": "Warthog Gun Run", "color": "8ae1ef", "label": "A-10", "native": true,
		"tip": "Click once for an A-10 cannon pass. Zoom out to see the approach."
	},
	"Nuke": {
		"title": "Tactical Nuke", "color": "ffce4c", "label": "Single", "native": true,
		"tip": "Click once for a nuclear strike. Flight time is set in settings.cfg."
	}
}
const BARRAGE_SPACING := 0.10
const SHELL_SCRIPT := "res://scripts/weapons/heavy_artillery_shell.gd"
const JET_SCRIPT := "res://scripts/vehicles/strike_jet.gd"
const NUKE_SCRIPT := "res://scripts/weapons/nuke_strike.gd"
const FOLLOW_UPS := [
	Vector3(-16, 0, -9), Vector3(13, 0, 15), Vector3(-12, 0, 18), Vector3(19, 0, -12)
]
const ARTY_VOLLEYS := [
	[Vector2.ZERO, Vector2(-24, 12), Vector2(22, 19), Vector2(10, -29)],
	[Vector2(-18, -22), Vector2(36, 1), Vector2(-5, 32), Vector2(-38, -7)],
	[Vector2(9, 5), Vector2(-8, -6), Vector2(29, -18), Vector2(-25, 30)]
]

var _api
var _ui
var _structures
var _missile
var _effects: Node3D
var _battle_id := 0
var _captured := 0
var _hold_to_fire := false
var _repeat_ms := 150
var _nuke_seconds := 7.0
var _launch_distance := 220.0
var _shell_script
var _warthog_script
var _nuke_script
var _incoming
var _next_shot_ms := 0
var _solo_controls := false
var _check_after := 0


func _mod_init(api) -> void:
	_api = api
	set_process_input(false)
	set_process(false)
	var targeting = _api.load_script("structures.gd")
	if targeting == null:
		_api.log_warn("Missing building targeting. Reinstall the entire defilade_god_power folder.")
		return
	_structures = targeting.new()
	_load_settings()
	if ResourceLoader.exists(SHELL_SCRIPT):
		_shell_script = load(SHELL_SCRIPT)
	if ResourceLoader.exists(JET_SCRIPT):
		_warthog_script = _api.load_script("warthog.gd")
	if _nuke_seconds > 0.0 and ResourceLoader.exists(NUKE_SCRIPT):
		var native = load(NUKE_SCRIPT)
		if native != null and native.get_script_constant_map().get("Delivery", {}).has("MISSILE"):
			_nuke_script = native
	_api.register_battle_action("blast", _detonate)
	_api.on("match_ended", _end_match)
	if _api.where() == "battle":
		return
	_missile = _api.load_script("missile.gd")
	if _missile == null:
		_api.log_warn("Missing missile.gd. Blasts will land without a projectile.")
	var script = _api.load_script("panel.gd")
	if script == null:
		_api.log_warn("Missing power panel. Reinstall the entire defilade_god_power folder.")
		return
	_ui = script.new()
	_ui.name = "GodPowerUI"
	add_child(_ui)
	_ui.setup(POWERS, _hold_to_fire)
	_api.on("match_started", _show_hint)
	_sync_controls()
	set_process(true)
	_api.log_info("God Powers ready. Open with F7 or the Mods dock.")


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_api.resolve_path("settings.cfg")) != OK:
		_api.log_warn("Cannot read settings.cfg. Using click to fire.")
		return
	var mode := str(config.get_value("controls", "activation", "click")).strip_edges().to_lower()
	_hold_to_fire = mode == "hold"
	if mode != "click" and not _hold_to_fire:
		_api.log_warn("Unknown activation in settings.cfg. Using click to fire.")
	var interval = config.get_value("controls", "repeat_ms", 150)
	if interval is int:
		_repeat_ms = clampi(interval, 50, 2000)
	var flight = config.get_value("nuke", "flight_seconds", 7.0)
	if (flight is float or flight is int) and is_finite(flight):
		_nuke_seconds = 0.0 if flight == 0 else clampf(flight, 5.0, 10.0)
	var distance = config.get_value("nuke", "launch_distance", 220.0)
	if (distance is float or distance is int) and is_finite(distance) and distance > 0:
		_launch_distance = distance


func _show_hint(_game) -> void:
	_sync_controls()
	if _solo_controls:
		var action := "hold to repeat" if _hold_to_fire else "click to fire"
		_api.notify("F7 opens God Powers. Pick a power, then %s." % action, "info", 4.0)


func _process(_delta: float) -> void:
	# A lobby or host can change network state without replacing Main.
	if Time.get_ticks_msec() >= _check_after:
		_sync_controls()
	if _hold_to_fire:
		_repeat_fire()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_captured = 0


func _repeat_fire() -> void:
	if not _hold_to_fire or _captured != MOUSE_BUTTON_LEFT:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or get_tree().paused:
		_captured = 0
		return
	if Time.get_ticks_msec() < _next_shot_ms or not _solo_controls:
		return
	if not _ui.panel.visible or _ui.selected.is_empty() or POWERS[_ui.selected].get("native", false):
		return
	var pixel := get_viewport().get_mouse_position()
	if _over_ui(pixel) or not _solo_match(_api.get_game()):
		return
	_next_shot_ms = Time.get_ticks_msec() + _repeat_ms
	_fire(_ui.selected, pixel, true)


func _sync_controls() -> void:
	_check_after = Time.get_ticks_msec() + 200
	var active := _solo_match(_api.get_game())
	if active == _solo_controls:
		return
	if active:
		_solo_controls = true
		_api.register_quick_button("menu", "God Powers", "F7", _toggle_menu, 60)
		set_process_input(true)
	else:
		_end_match()


func _end_match(_game = null) -> void:
	_battle_id += 1
	_captured = 0
	_incoming = null
	if is_instance_valid(_effects):
		_effects.queue_free()
		_effects = null
	set_process_input(false)
	if _solo_controls:
		_solo_controls = false
		_api.unregister_quick_button("menu")
	if is_instance_valid(_ui):
		_ui.close_panel()


func _mod_unload() -> void:
	set_process(false)
	_end_match()


func _solo_match(game) -> bool:
	if not is_instance_valid(game) or not _api.is_in_match() or game.get("match_over"):
		return false
	if _api.is_online_mp():
		return false
	# Also lock a network host waiting for peers. Local SoloSplit is still solo.
	var network = game.get("net_game")
	if is_instance_valid(network) and network.get("_in_net_match") and not network.get("_solo_started"):
		return _api.is_solo_split_active()
	return true


func _can_fire(game) -> bool:
	return not get_tree().paused and _solo_match(game)


func _toggle_menu() -> void:
	if not _solo_match(_api.get_game()):
		_end_match()
	elif _ui.panel.visible:
		_captured = 0
		_ui.close_panel()
	elif not get_tree().paused:
		_ui.open_panel()
	else:
		_api.notify("Start or resume a solo battle to use God Powers.", "info", 2.5)


func _over_ui(pixel: Vector2) -> bool:
	if _ui.panel.get_global_rect().has_point(pixel):
		return true
	var menu := (_api.get_se() as Node).get_node_or_null("DefiladeSE_ModMenu")
	if menu and (menu.get("_is_open") or menu.get("_dock_open")):
		return true
	var hovered := get_viewport().gui_get_hovered_control()
	if not hovered or hovered is SubViewportContainer:
		return false
	# Some builds place the entire battlefield inside a full-screen Control.
	return hovered is BaseButton or hovered is Range or hovered is LineEdit \
		or hovered is TextEdit or hovered is Panel or hovered is PanelContainer \
		or not hovered.get_global_rect().encloses(get_viewport().get_visible_rect())


func _input(event: InputEvent) -> void:
	if not _solo_controls:
		return
	# A DefiladeSE registered hotkey always consumes the key, including online.
	# Listen locally only while solo so multiplayer keeps its normal bindings.
	if event is InputEventKey:
		if event.keycode != KEY_F7 or not event.pressed or event.echo:
			return
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		_toggle_menu()
		if _solo_controls:
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton:
		return
	if not _solo_match(_api.get_game()):
		_end_match()
		return
	# Keep the release paired with its press, even if the pointer has moved.
	if not event.pressed:
		if event.button_index == _captured:
			_captured = 0
			get_viewport().set_input_as_handled()
		return
	if _ui.selected.is_empty() or not _ui.panel.visible:
		return
	if event.button_index != MOUSE_BUTTON_LEFT and event.button_index != MOUSE_BUTTON_RIGHT:
		return
	if _over_ui(event.position) or get_tree().paused:
		return
	_captured = event.button_index
	get_viewport().set_input_as_handled()
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_ui.select_power("")
	else:
		_next_shot_ms = Time.get_ticks_msec() + _repeat_ms
		_fire(_ui.selected, event.position)


func _fire(power: String, pixel: Vector2, repeat := false) -> void:
	var ray := _cursor_ray(pixel)
	if ray.is_empty():
		if repeat:
			return
		_api.notify("Aim the camera at the battlefield.", "warn", 1.5)
		_api.log_warn("No ground under cursor %s (%s)." % [pixel, _api.where()])
		return
	var game = _api.get_game()
	if not _valid_target(game, ray.at):
		# A roof near the border can be inside even if the ground behind it isn't.
		var hit: Dictionary = _structures.pick(game.get("arena"), ray.origin, ray.at)
		if hit.is_empty() or not _valid_target(game, hit.at):
			if not repeat:
				_target_warning(game, ray.at)
			return
	ray["team"] = _api.get_player_team()
	ray["power"] = power
	if _api.in_battle("blast", ray):
		# Normally the registered action handles both the model and damage.
		# SoloSplit renders here while the battle process runs its own timer.
		if _api.where() == "window" and not POWERS[power].get("native", false):
			_deliver(ray, true)
	elif not repeat:
		_api.log_warn("DefiladeSE rejected %s at %s (%s)." % [power, ray.at, _api.where()])
		_api.notify("Strike unavailable. Check F9 and restart the solo battle.", "warn", 3.0)


# Frontline's strike_point_ok checks ordinary strike permissions under fog.
# God Powers needs only the active arena's X/Z limits, even on unseen ground.
func _map_half(game) -> float:
	var arena = game.get("arena")
	if is_instance_valid(arena):
		var size = arena.get("half")
		if (size is float or size is int) and is_finite(size) and size > 0.0:
			return size
	return 0.0


func _valid_target(game, at: Vector3) -> bool:
	var half := _map_half(game)
	return half > 0.0 and at.is_finite() and absf(at.x) <= half and absf(at.z) <= half


func _target_warning(game, at: Vector3) -> void:
	var half := _map_half(game)
	_api.log_warn("Rejected target %s, arena half %s (%s)." % [at, half, _api.where()])
	if _api.where() != "battle":
		var message := "Click inside the battlefield." if half > 0.0 else "Waiting for the battlefield to load."
		_api.notify(message, "warn", 1.5)


func _cursor_ray(pixel: Vector2) -> Dictionary:
	var camera: Camera3D = _api.get_camera()
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return {}
	var screen := get_viewport().get_visible_rect()
	if not screen.has_point(pixel):
		return {}
	# The game can render its 3D view at a different resolution from the HUD.
	var view := camera.get_viewport().get_visible_rect()
	var point := view.position + (pixel - screen.position) * view.size / screen.size
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	return {"origin": origin, "at": hit} if hit is Vector3 else {}


func _detonate(values: Dictionary) -> void:
	_deliver(values, false)


func _deliver(values: Dictionary, visual_only: bool) -> void:
	var game = _api.get_game()
	var power: String = values.get("power", "")
	var ground: Vector3 = values.get("at", Vector3.INF)
	var origin: Vector3 = values.get("origin", Vector3.INF)
	if not _can_fire(game) or not POWERS.has(power) or not ground.is_finite():
		return
	var hit: Dictionary = _structures.pick(game.get("arena"), origin, ground)
	var at: Vector3 = hit.get("at", ground)
	var foot := Vector3(at.x, 0.0, at.z)
	if not _valid_target(game, foot):
		_target_warning(game, foot)
		return
	var team := int(values.get("team", _api.get_player_team()))
	if POWERS[power].get("native", false):
		if not visual_only:
			_call_support(game, power, foot, team)
		return
	if not visual_only and (not game.has_method("on_explosion") or not game.has_method("apply_blast")):
		_api.log_warn("This version of Defilade does not expose both explosion methods.")
		return
	_land(game, power, at, team, visual_only)
	if power != "Barrage":
		return
	var battle := _battle_id
	for offset in FOLLOW_UPS:
		await get_tree().create_timer(BARRAGE_SPACING, false).timeout
		if battle != _battle_id or not _can_fire(game) or game != _api.get_game():
			return
		var next: Vector3 = foot + offset
		if _valid_target(game, next):
			var surface: Dictionary = _structures.pick(game.get("arena"), next + Vector3.UP * 200.0, next)
			_land(game, power, surface.get("at", next), team, visual_only)


func _land(game, power: String, at: Vector3, team: int, visual_only: bool) -> void:
	var battle := _battle_id
	var seconds: float = POWERS[power].flight
	var camera: Camera3D = _api.get_camera() if _missile != null else null
	if is_instance_valid(camera) and camera.is_inside_tree():
		if not is_instance_valid(_effects):
			_effects = Node3D.new()
			_effects.name = "GodPowerProjectiles"
			_effects.process_mode = Node.PROCESS_MODE_PAUSABLE
			camera.get_viewport().add_child(_effects)
		var bomb = _missile.new()
		_effects.add_child(bomb)
		# One clock controls the visible nose reaching the target and the blast.
		await bomb.drop(at, power, seconds, camera)
	else:
		await get_tree().create_timer(seconds, false).timeout
	if visual_only or battle != _battle_id or not _can_fire(game) or game != _api.get_game():
		return
	# A roof may have collapsed during flight. Keep the chosen X/Z fixed
	# instead of following the old camera ray to a different street.
	var ground := Vector3(at.x, 0.0, at.z)
	var hit := {}
	if at.y > ground.y:
		hit = _structures.pick(game.get("arena"), at + Vector3.UP * 0.05, ground)
		if hit.is_empty():
			at = ground
		else:
			at.y = minf(at.y, hit.at.y)
			hit.at = at
	if not _valid_target(game, at):
		return
	_impact(game, power, at, team, hit)


func _call_support(game, power: String, at: Vector3, team: int) -> void:
	var accepted := false
	var message: String = POWERS[power].title + " unavailable on this build."
	match power:
		"Arty":
			if _shell_script != null and game.arena is Node3D:
				_artillery(game, at, team)
				accepted = true
				message = "Artillery inbound."
		"Warthog":
			accepted = _gun_run(game, at, team)
			if accepted:
				message = "A-10 inbound for a gun run."
		"Nuke":
			accepted = _call_nuke(game, at, team)
			message = "Tactical nuke inbound." if accepted else "Defilade declined the nuclear strike. Check for an active strike."
	if _api.where() != "battle":
		_api.notify(message, "info" if accepted else "warn", 2.5)
	_api.log_info("%s Target %s" % [message, at])


func _gun_run(game, target: Vector3, team: int) -> bool:
	if _warthog_script == null or not game.get("bombers") is Array or not game.has_method("retire_bomber"):
		return false
	# A StrikeJet aims at the first point. Use the game's approach for this
	# team to orient the pass, keeping the click fixed even near the map edge.
	var lane: Array = _warthog_script.run_for(game, team, target)
	var heading: Vector3 = lane[1]
	var jet = _warthog_script.new()
	jet.name = "GodPowersA10"
	game.add_child(jet)
	# Register with the game for air defence and normal retirement.
	game.bombers.append(jet)
	jet.launch(game, team, target, target + heading * 30.0, randi_range(1, 2147483646))
	return true


func _artillery(game, target: Vector3, team: int) -> void:
	var battle := _battle_id
	var arena = game.arena
	# Rotate the pattern for each call, keeping the first hit on the cursor.
	var angle := randf_range(0.0, TAU)
	var approach := Vector3(40, 120, 0).rotated(Vector3.UP, angle)
	for wave in ARTY_VOLLEYS.size():
		if wave > 0:
			await get_tree().create_timer(0.85, false).timeout
		for index in ARTY_VOLLEYS[wave].size():
			if index > 0:
				await get_tree().create_timer(0.18, false).timeout
			if battle != _battle_id or not _can_fire(game) or game != _api.get_game() \
					or not is_instance_valid(arena) or game.arena != arena:
				return
			var offset: Vector2 = ARTY_VOLLEYS[wave][index]
			var point := target + Vector3(offset.x, 0, offset.y).rotated(Vector3.UP, angle)
			if not _valid_target(game, point):
				continue
			# Launch just the descending leg. Defilade applies its own pacing,
			# collision, sound and damage. Aim one second ahead under gravity.
			var shell = _shell_script.new()
			arena.add_child(shell)
			shell.launch(game, null, team, point + approach, -approach + Vector3.UP * 4.9)


# Always use Defilade's nuclear effect. Only the newly created missile and
# strike share the shorter timer. Leave ordinary silo and bomber orders alone.
func _call_nuke(game, target: Vector3, team: int) -> bool:
	var fast: bool = _nuke_script != null and _nuke_seconds > 0.0 and game.has_method("spawn_nuke")
	# Pick an approach inside the play area, including near an edge. Keep
	# the clicked target fixed even if the approach has to change.
	var heading := Vector3.ZERO
	var start := Vector3.INF
	var approach := minf(_launch_distance if fast else 40.0, _map_half(game))
	if approach <= 0.0:
		return false
	# The nuclear camera leaves more room behind the target than in front.
	# Prefer the far right of the view so the launch clears the powers panel.
	var directions := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	if fast and _api.where() != "battle":
		var camera: Camera3D = _api.get_camera()
		if is_instance_valid(camera) and camera.is_inside_tree():
			var right := camera.global_basis.x.slide(Vector3.UP).normalized()
			var near_side := right.cross(Vector3.UP)
			directions.push_front((near_side * 0.65 + right).normalized())
			directions.push_front((near_side * 0.65 - right).normalized())
	for direction in directions:
		var candidate: Vector3 = target - direction * approach
		if _valid_target(game, candidate):
			heading = direction
			start = candidate
			break
	if not start.is_finite():
		return false
	if fast:
		# current() can still point to an older mushroom cloud.
		for current in [_incoming, _nuke_script.current()]:
			if is_instance_valid(current) and not current.burst and not current.done and not current.aborted:
				return false
		var delivery: int = _nuke_script.Delivery.MISSILE
		# A released missile has no silo countdown or bomber release wait.
		# Use the game's factory so it owns cleanup, camera, sound and damage.
		var plan := [0.0, start, Vector3.ZERO, 0.0]
		var strike = game.call("spawn_nuke", team, target, randi_range(1, 2147483646),
			0.0, true, heading, plan, delivery, start)
		if not is_instance_valid(strike):
			return false
		_incoming = strike
		_time_missile(strike)
		_hide_impact_timer(game, strike)
		return true

	# Older game builds and players opting out use the stock call.
	if not game.has_method("call_nuke"):
		_api.log_warn("Defilade does not expose call_nuke in this version.")
		return false

	# Some modes require a ready nuke. Lend one for this call only, then
	# restore the original count whether the game accepts or rejects it.
	var supply = game.get("supply")
	var before := -1
	if is_instance_valid(supply) and supply.has_method("nukes_ready") \
			and supply.has_method("stock_nuke") and supply.has_method("take_nuke"):
		before = int(supply.call("nukes_ready", team))
		if before == 0:
			supply.call("stock_nuke", team, 1)
	var accepted := bool(game.call("call_nuke", team, target, heading, start))
	if before >= 0 and is_instance_valid(supply):
		var after := int(supply.call("nukes_ready", team))
		if after < before:
			supply.call("stock_nuke", team, before - after)
		elif before == 0 and after == 1:
			supply.call("take_nuke", team)
	return accepted


func _time_missile(strike) -> void:
	strike.t_release = 0.0
	strike.released_at = 0.0
	strike.t_burst = _nuke_seconds
	var missile = strike.get("_missile")
	if is_instance_valid(missile):
		missile.t_fly = _nuke_seconds
		if _missile != null and missile is Node3D and not is_instance_valid(missile.get("_mesh")):
			var holder = missile.get("_holder")
			if is_instance_valid(holder):
				var casing = _missile.new()
				holder.add_child(casing)
				casing.fit_booster(missile, holder)
	elif strike is Node and not strike.is_node_ready():
		# A deferred arena creates its visual missile during _ready().
		strike.ready.connect(_time_missile.bind(strike), CONNECT_ONE_SHOT)


# Defilade adds the HUD plate on its next UI tick. Never hide the clock
# itself, which also displays other teams' attacks and ordinary silo orders.
func _hide_impact_timer(game, strike) -> void:
	var command = game.get("command")
	if not is_instance_valid(command):
		return
	var clock = command.get("_nuke_clock")
	if not is_instance_valid(clock):
		return
	var key := "strike" + str(strike.seed_v)
	while is_instance_valid(clock) and is_instance_valid(strike) and strike == _incoming and not strike.burst:
		var plates = clock.get("_plates")
		if not plates is Dictionary:
			return
		var plate = plates.get(key)
		if is_instance_valid(plate) and plate is Control:
			plate.self_modulate.a = 0.0
			return
		await get_tree().process_frame


func _impact(game, power: String, at: Vector3, team: int, hit: Dictionary) -> void:
	var p: Dictionary = POWERS[power]
	# Separate ground shock from fragments. The two injury powers have no
	# lethal core, no armour damage and less than a full soldier's health in damage.
	var shock := power != "Shrapnel"
	var steel := power != "Concussive"
	var frag_seed := randi_range(1, 2147483646) if power == "Shrapnel" else -1
	var elevated := not hit.is_empty()
	var fx_at := at
	var damage_at := at
	if elevated:
		fx_at.y += 0.85
		damage_at = _structures.interior(hit)
	game.call("on_explosion", fx_at, team, Vector3.UP, p.fx, 0, 0.0, shock, elevated, frag_seed)
	game.call("apply_blast", damage_at, team, null, p.lethal, p.radius,
		p.damage, p.armour, null, p.fling, steel)
	if elevated and _can_fire(game):
		_structures.damage(game, hit, power, p)
