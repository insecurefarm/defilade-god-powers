extends "res://scripts/vehicles/strike_jet.gd"

# Only this pass uses the A-10 regardless of the player's faction. Keep
# Defilade's pilot, model, sound, cannon rounds and damage handling.
func _set_frame() -> void:
	super._set_frame()
	if frame == JET_AIRFRAME.Kind.A10:
		return
	frame = JET_AIRFRAME.Kind.A10
	v_in = JET_AIRFRAME.A10_V_IN
	v_peak = JET_AIRFRAME.A10_V_PEAK
	v_attack = JET_AIRFRAME.A10_V_ATTACK
	v_out = JET_AIRFRAME.A10_V_OUT
	a_power = JET_AIRFRAME.A10_A_POWER
	v_least = JET_AIRFRAME.A10_V_LEAST
	supersonic = false
	reheat = false
	lex = false
	sheet = JET_AIRFRAME.A10_SHEET
	jet_span = JET_AIRFRAME.A10_SPAN
	jet_length = JET_AIRFRAME.A10_LENGTH
	parts = JET_AIRFRAME.A10_PARTS
	ir_at = JET_AIRFRAME.A10_IR


func _decide() -> void:
	# Ordinary strike jets may choose missiles when armour is present.
	mode = Mode.GUN
	_lay_walk()
