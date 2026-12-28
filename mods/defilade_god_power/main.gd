extends Node

# God Powers / DefiladeSE API v4. The simulation receives a power ID, never
# arbitrary damage from the UI. Radii are ground distances in world units.
const POWERS := {
	"Precision": {
		"title": "Precision Blast", "color": "8acfff", "radius": 18.0, "lethal": 6.5, "breach": 3.0,
		"damage": 290.0, "armour": 175.0, "fling": 1.0, "fx": 2.1, "delay": 350,
		"tip": "A focused strike that can breach a wall."
	},
	"Huge": {
		"title": "Huge Blast", "color": "ffbb60", "radius": 75.0, "lethal": 27.0, "breach": 13.0,
		"damage": 800.0, "armour": 450.0, "fling": 2.0, "fx": 6.0, "delay": 500,
		"tip": "Bring down a house or tear through an apartment block."
	},
	"Barrage": {
		"title": "Barrage", "color": "f3d68a", "radius": 30.0, "lethal": 10.0, "breach": 5.5,
		"damage": 320.0, "armour": 160.0, "fling": 1.2, "fx": 2.8, "delay": 1100,
		"tip": "Five hits, starting at the cursor and spreading around it."
	},
	"Mega": {
		"title": "Mega Blast", "color": "ff8669", "radius": 135.0, "lethal": 50.0, "breach": 24.0,
		"damage": 1300.0, "armour": 800.0, "fling": 2.7, "fx": 9.5, "delay": 1500,
		"tip": "Maximum structural damage. Keep friendlies well clear."
	},
	"Concussive": {
		"title": "Concussive Blast", "color": "76dece", "radius": 32.0, "lethal": 0.0,
		"damage": 25.0, "armour": 0.0, "fling": 1.8, "fx": 2.2, "delay": 500,
		"tip": "Wide shock wave with light injury damage. Can kill wounded units."
	},
	"Shrapnel": {
		"title": "Shrapnel Blast", "color": "ceadff", "radius": 20.0, "lethal": 0.0,
		"damage": 55.0, "armour": 0.0, "fling": 0.6, "fx": 1.55, "delay": 500,
		"tip": "Shorter range, stronger injuries. Can kill wounded units."
	},
	"Nuke": {
		"title": "Tactical Nuke", "color": "ffce4c", "delay": 2000,
		"tip": "Call the sandbox nuclear strike at the cursor. The game controls delivery and detonation."
	}
}
const FOLLOW_UPS := [
	Vector3(-16, 0, -9), Vector3(13, 0, 15), Vector3(-12, 0, 18), Vector3(19, 0, -12)
]

var _api
var _ui
var _structures
var _ready_at_ms := 0
var _battle_id := 0
var _captured := 0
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
	_api.register_battle_action("blast", _detonate)
	_api.on("match_ended", _end_match)
	if _api.where() == "battle":
		return
	var script = _api.load_script("panel.gd")
	if script == null:
		_api.log_warn("Missing power panel. Reinstall the entire defilade_god_power folder.")
		return
	_ui = script.new()
	_ui.name = "GodPowerUI"
	add_child(_ui)
	_ui.setup(POWERS)
	_api.on("match_started", _show_hint)
	_sync_controls()
	set_process(true)
	_api.log_info("God Powers ready. Open with F7 or the Mods dock.")


func _show_hint(_game) -> void:
	_sync_controls()
	if _solo_controls:
		_api.notify("F7 opens God Powers. Pick a power, then click the map.", "info", 4.0)


func _process(_delta: float) -> void:
	# A lobby or host can change network state without replacing Main.
	if Time.get_ticks_msec() >= _check_after:
		_sync_controls()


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
	_ready_at_ms = 0
	_captured = 0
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
		_fire(_ui.selected, event.position)


func _fire(power: String, pixel: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if now < _ready_at_ms:
		return
	var ray := _cursor_ray(pixel)
	if ray.is_empty():
		_api.notify("Aim the camera at the battlefield.", "warn", 1.5)
		_api.log_warn("No ground under cursor %s (%s)." % [pixel, _api.where()])
		return
	var game = _api.get_game()
	if not _valid_target(game, ray.at):
		# A roof near the border can be inside even if the ground behind it isn't.
		var hit: Dictionary = _structures.pick(game.get("arena"), ray.origin, ray.at)
		if hit.is_empty() or not _valid_target(game, hit.at):
			_target_warning(game, ray.at)
			return
	ray["team"] = _api.get_player_team()
	ray["power"] = power
	if _api.in_battle("blast", ray):
		var delay: int = POWERS[power].delay
		_ready_at_ms = now + delay
		_ui.start_cooldown(_ready_at_ms, delay)
	else:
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
	if power == "Nuke":
		var accepted := _call_nuke(game, foot, int(values.get("team", _api.get_player_team())))
		var message := "Tactical nuke inbound." if accepted else "Defilade declined the nuclear strike. Check for an active strike."
		if _api.where() != "battle":
			_api.notify(message, "info" if accepted else "warn", 2.5)
		_api.log_info("%s Target %s" % [message, foot])
		return
	if not game.has_method("on_explosion") or not game.has_method("apply_blast"):
		_api.log_warn("This version of Defilade does not expose both explosion methods.")
		return
	var team: int = values["team"]
	var battle := _battle_id
	_impact(game, power, at, team, hit)
	_api.log_info("%s at %s, building %d" % [POWERS[power].title, str(at), hit.get("index", -1)])
	if power != "Barrage":
		return
	for offset in FOLLOW_UPS:
		await get_tree().create_timer(0.17, false).timeout
		if battle != _battle_id or not _can_fire(game) or game != _api.get_game():
			return
		var next: Vector3 = foot + offset
		if _valid_target(game, next):
			var next_hit: Dictionary = _structures.pick(game.get("arena"), next + Vector3.UP * 200.0, next)
			_impact(game, power, next_hit.get("at", next), team, next_hit)


# Ask Defilade for the sandbox strike. Its delivery, timer and damage all
# belong to the native strike. A failed request must never set off a blast.
func _call_nuke(game, target: Vector3, team: int) -> bool:
	if not game.has_method("call_nuke"):
		_api.log_warn("Defilade does not expose call_nuke in this version.")
		return false
	# Pick an approach inside the play area, including near an edge. Keep
	# the clicked target fixed even if the approach has to change.
	var heading := Vector3.ZERO
	var start := Vector3.INF
	var approach := minf(40.0, _map_half(game))
	if approach <= 0.0:
		return false
	for direction in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var candidate: Vector3 = target - direction * approach
		if _valid_target(game, candidate):
			heading = direction
			start = candidate
			break
	if not start.is_finite():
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
