extends Node3D

# Visual only. Apollocreed123 introduced the falling missile and rapid fire.
# Model scale, sideways travel per metre of descent, motor plume length.
const FLIGHTS := {
	"Precision": Vector3(0.85, 0.65, 2.0),
	"Huge": Vector3(1.08, 0.34, 0.0),
	"Barrage": Vector3(0.78, 0.56, 1.55),
	"Mega": Vector3(1.16, 0.48, 2.7),
	"Concussive": Vector3(0.95, 0.28, 0.0),
	"Shrapnel": Vector3(0.84, 0.38, 0.0)
}

# Muted green and grey used by Defilade's guided bombs.
const STEEL := Color(0.42, 0.43, 0.42)
const OLIVE := Color(0.28, 0.29, 0.22)
const PALE := Color("92978a")
const GRAPHITE := Color("323732")
const YELLOW := Color("bda364")
const SIDES := 16

# One vertex-painted mesh per type. Rapid barrages share the geometry,
# material and soft wake texture, even when several salvos overlap.
static var _models := {}
static var _paint: StandardMaterial3D
static var _exhaust: ArrayMesh
static var _vapor: StandardMaterial3D

var _body: MeshInstance3D
var _flame: MeshInstance3D
var _wake := ImmediateMesh.new()
var _rise: Vector3
var _across: Vector3
var _eye: Vector3
var _size: float
var _motor: float
var _tip: float
var _length: float


func drop(target: Vector3, power: String, seconds: float, camera: Camera3D) -> void:
	global_position = target
	var flight: Vector3 = FLIGHTS[power]
	var span := camera.size if camera.projection == Camera3D.PROJECTION_ORTHOGONAL \
		else 2.0 * camera.global_position.distance_to(target) * tan(deg_to_rad(camera.fov * 0.5))
	_size = flight.x * clampf(span / 90.0, 0.75, 1.30)
	_motor = flight.z
	# Use the camera's horizontal axis so the dive reads even from overhead.
	var right := camera.global_basis.x.slide(Vector3.UP).normalized()
	var height := clampf(span * 0.74, 12.0, 105.0)
	_rise = Vector3.UP * height
	_across = -right * height * flight.y
	_eye = camera.global_position - target
	_body = build_model(power)
	add_child(_body)
	var bounds := _body.get_aabb()
	_tip = bounds.end.y * _size
	_length = bounds.size.y * _size

	if _motor > 0.0:
		_flame = MeshInstance3D.new()
		_flame.mesh = _plume_mesh()
		_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame.position.y = bounds.position.y + 0.08
		_body.add_child(_flame)
	var trail := MeshInstance3D.new()
	trail.mesh = _wake
	trail.material_override = _wake_material()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	_fly(0.0)
	var flight_tween := create_tween()
	flight_tween.tween_method(_fly, 0.0, 1.0, seconds)
	await flight_tween.finished
	_body.hide()
	# Let the caller detonate now. Only the dissipating trail stays behind.
	var fade := create_tween()
	fade.tween_method(_draw_wake.bind(1.0), 1.0, 0.0, 0.16)
	fade.tween_callback(queue_free)


# The vertical speed increases throughout the dive. The nose follows the
# path tangent, with the tip (not the centre of the mesh) arriving at t = 1.
func _path(t: float) -> Vector3:
	return (_across + _rise * (1.0 + 0.46 * t)) * (1.0 - t)


func _direction(t: float) -> Vector3:
	return (-_across - _rise * (0.54 + 0.92 * t)).normalized()


func _fly(t: float) -> void:
	var forward := _direction(t)
	var tilt := Quaternion(Vector3.UP, forward)
	var roll := Quaternion(Vector3.UP, 0.35 + t * 0.62)
	_body.basis = Basis(tilt * roll).scaled(Vector3.ONE * _size)
	_body.position = _path(t) - forward * _tip
	if _flame:
		_flame.scale = Vector3(1, _motor * (1.0 + 0.1 * sin(t * 42.0)), 1)
	_draw_wake(1.0, t)


# Sample the actual curved flight path. A soft strip stays continuous even
# when a fast rocket travels several metres between rendered frames.
func _draw_wake(opacity: float, t: float) -> void:
	_wake.clear_surfaces()
	if t <= 0.0:
		return
	var powered := _motor > 0.0
	var age := minf(t, 0.55 if powered else 0.32)
	_wake.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 13:
		var u := float(i) / 12.0
		var sample_t := t - u * age
		var axis := _direction(sample_t)
		var center := _path(sample_t) - axis * _length
		var side := axis.cross(_eye - center).normalized()
		var width := (0.36 + 1.35 * u + 0.5 * (1.0 - opacity)) * _size
		var alpha := (0.68 if powered else 0.35) * opacity * (1.0 - u)
		for edge in [-1.0, 1.0]:
			_wake.surface_set_color(Color(0.86, 0.85, 0.80, alpha))
			_wake.surface_set_uv(Vector2(0.5 + 0.5 * edge, 0.5))
			_wake.surface_add_vertex(center + side * width * edge)
	_wake.surface_end()


func _wake_material() -> StandardMaterial3D:
	if not _vapor:
		var soft := GradientTexture1D.new()
		soft.gradient = Gradient.new()
		soft.gradient.set_color(0, Color(1, 1, 1, 0))
		soft.gradient.set_color(1, Color(1, 1, 1, 0))
		soft.gradient.add_point(0.5, Color.WHITE)
		_vapor = StandardMaterial3D.new()
		_vapor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vapor.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vapor.vertex_color_use_as_albedo = true
		_vapor.albedo_texture = soft
	return _vapor


func _plume_mesh() -> ArrayMesh:
	if not _exhaust:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_turn(tool, [[0, -1], [0.13, -0.42], [0.19, -0.22]], Color("ff8835"))
		_turn(tool, [[0.19, -0.22], [0.16, 0]], Color("fff2bf"))
		var flame := StandardMaterial3D.new()
		flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flame.vertex_color_use_as_albedo = true
		tool.set_material(flame)
		_exhaust = tool.commit()
	return _exhaust


func build_model(power: String) -> MeshInstance3D:
	if not _models.has(power):
		if not _paint:
			_paint = StandardMaterial3D.new()
			_paint.vertex_color_use_as_albedo = true
			_paint.vertex_color_is_srgb = true
			_paint.roughness = 0.68
			_paint.metallic = 0.12
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(_paint)
		_shape(tool, power)
		tool.index()
		_models[power] = tool.commit()
	var model := MeshInstance3D.new()
	model.mesh = _models[power]
	return model


# A normal missile takes its casing from a silo. God Powers launches from
# open terrain instead. Attach just the missing shell to the game's motor.
func fit_booster(missile: Node3D, holder: Node3D) -> void:
	_body = build_model("Booster")
	add_child(_body)
	# The first native update orients the motor. Its origin is the nozzle,
	# and at() reports the nose, independent of the holder's local axes.
	await get_tree().process_frame
	if not is_instance_valid(holder) or not is_instance_valid(missile):
		return
	var tip := holder.to_local(missile.call("at", missile.call("_s")))
	if tip.length() < 1.0 or tip.length() > 30.0:
		tip = Vector3.UP * 16.0
	_body.quaternion = Quaternion(Vector3.UP, tip.normalized())
	_body.scale.y = tip.length() / 16.0


func _shape(tool: SurfaceTool, power: String) -> void:
	match power:
		"Booster":
			_turn(tool, [[0,0], [0.75,0], [0.97,0.95], [1.08,1.45], [1.08,11.6]], OLIVE)
			_turn(tool, [[1.08,11.6], [1.03,12.5], [0.76,14.0], [0.29,15.6], [0,16.0]], PALE)
			_ring(tool, 1.08, 11.4, 0.36, GRAPHITE)
			_ring(tool, 1.08, 10.85, 0.28, YELLOW)
			_ring(tool, 1.08, 4.9, 0.25, STEEL)
			_fins(tool, 0.91, 4.2, 3.6, 2.15, 2.48, GRAPHITE)
		"Precision":
			# Long seeker, short steering vanes and swept tail.
			_motor_bell(tool, 0.32)
			_turn(tool, [[0.28,-2], [0.34,-1.7], [0.34,1.52], [0.28,1.92]], OLIVE)
			_ring(tool, 0.34, 1.32, 0.11, YELLOW)
			_ring(tool, 0.34, -0.82, 0.08, GRAPHITE)
			_ring(tool, 0.34, -0.69, 0.04, STEEL)
			_stencil(tool, 0.34, 0.30, PALE)
			_turn(tool, [[0.28,1.92], [0.22,2.24], [0.12,2.5], [0,2.58]], GRAPHITE)
			_fins(tool, 0.31, -0.85, 1.12, 0.92, 0.68, STEEL)
			_fins(tool, 0.32, 1.00, 0.51, 0.61, 0.36, GRAPHITE)
		"Huge":
			# Round, heavy free-fall bomb with a shrouded tail.
			_turn(tool, [[0,-2.3], [0.32,-2.3], [0.32,-1.74], [0.68,-0.78],
				[0.73,-0.42], [0.73,1.03], [0.65,1.37], [0.46,1.73], [0.19,1.94], [0,1.94]], OLIVE)
			_ring(tool, 0.73, 0.96, 0.14, YELLOW)
			_ring(tool, 0.73, -0.32, 0.07, GRAPHITE)
			_stencil(tool, 0.73, 0.50, PALE)
			_turn(tool, [[0.16,1.9], [0.16,2.12], [0,2.12]], STEEL)
			_fins(tool, 0.3, -0.91, 1.35, 1.02, 0.45, GRAPHITE)
			_turn(tool, [[0.98,-1.94], [1.04,-1.94], [1.04,-1.77], [0.98,-1.77], [0.98,-1.94]], STEEL)
		"Barrage":
			_motor_bell(tool, 0.24)
			_turn(tool, [[0.21,-2], [0.26,-1.72], [0.26,0.38]], STEEL)
			_turn(tool, [[0.26,0.38], [0.37,0.56], [0.37,1.46], [0.29,1.78], [0,2.26]], OLIVE)
			_ring(tool, 0.37, 1.34, 0.16, YELLOW)
			_ring(tool, 0.26, -0.6, 0.08, PALE)
			_ring(tool, 0.26, 0.32, 0.13, GRAPHITE)
			_fins(tool, 0.23, -1.12, 1.0, 0.72, 0.76, GRAPHITE)
		"Mega":
			# Broad gliding fins and a stepped, armoured nose.
			_motor_bell(tool, 0.52)
			_turn(tool, [[0.46,-2], [0.71,-1.52], [0.79,-0.94], [0.79,1.41]], GRAPHITE)
			_turn(tool, [[0.79,1.41], [0.74,1.87], [0.54,2.39], [0.30,2.73], [0,2.85]], STEEL)
			_ring(tool, 0.79, 1.22, 0.19, Color("c26340"))
			_ring(tool, 0.79, 0.96, 0.055, YELLOW)
			_ring(tool, 0.79, -0.86, 0.12, STEEL)
			_stencil(tool, 0.79, 0.52, PALE)
			_fins(tool, 0.6, 0.54, 2.58, 1.55, 1.77, OLIVE)
			_fins(tool, 0.74, 1.72, 0.55, 1.05, 0.42, GRAPHITE)
		"Concussive":
			# Blunt canister with reinforced collars.
			_turn(tool, [[0,-1.82], [0.36,-1.82], [0.36,-1.12], [0.61,-0.72],
				[0.61,1.37], [0.47,1.65], [0,1.65]], STEEL)
			for y in [-0.59, 0.86, 1.24]:
				_ring(tool, 0.61, y, 0.15, GRAPHITE)
			_ring(tool, 0.61, 1.05, 0.16, Color("70a598"))
			_stencil(tool, 0.61, 0.41, GRAPHITE)
			_turn(tool, [[0.33,1.64], [0.30,1.79], [0,1.79]], GRAPHITE)
			_fins(tool, 0.34, -0.78, 1.03, 0.87, 0.38, OLIVE)
		"Shrapnel":
			# Ribbed fragmentation sleeve and exposed fuse.
			_turn(tool, [[0,-1.96], [0.24,-1.96], [0.30,-1.22], [0.50,-0.49],
				[0.50,0.94], [0.39,1.42], [0.16,1.76], [0,1.76]], GRAPHITE)
			for i in 7:
				_ring(tool, 0.51, -0.37 + i * 0.20, 0.16, OLIVE)
			_ring(tool, 0.50, 0.94, 0.08, YELLOW)
			_turn(tool, [[0.16,1.73], [0.16,1.94], [0.10,2.03], [0,2.03]], STEEL)
			_fins(tool, 0.25, -0.84, 1.06, 0.84, 0.45, STEEL)


func _motor_bell(tool: SurfaceTool, radius: float) -> void:
	_turn(tool, [[0,-2.13], [radius*0.65,-2.13], [radius*0.8,-2.25],
		[radius,-2.25], [radius*0.86,-2], [0,-2]], GRAPHITE)


func _ring(tool: SurfaceTool, r: float, y: float, h: float, color: Color) -> void:
	_turn(tool, [[r-0.02,y-h*0.5], [r+0.02,y-h*0.4], [r+0.02,y+h*0.4], [r-0.02,y+h*0.5]], color)


# Broken paint bars on opposite faces of the casing.
func _stencil(tool: SurfaceTool, radius: float, y: float, ink: Color) -> void:
	tool.set_color(ink)
	for face in [0.0, PI]:
		var rot := Basis(Vector3.UP, face - TAU * 1.5 / SIDES)
		tool.set_normal(rot.z)
		for bar in [Vector2(0, 0.46), Vector2(0.075, 0.27), Vector2(0.15, 0.37)]:
			for p in [Vector2.ZERO, Vector2.RIGHT, Vector2(1,-1), Vector2.ZERO, Vector2(1,-1), Vector2.UP]:
				tool.add_vertex(rot * Vector3(bar.x - 0.085 + p.x * 0.035, y + p.y * bar.y,
					radius * cos(PI / SIDES) + 0.004))


# Spin a radial profile (radius, height) about local +Y. Keep bevels crisp.
func _turn(tool: SurfaceTool, profile: Array, color: Color) -> void:
	tool.set_color(color)
	for i in profile.size() - 1:
		var lo: Array = profile[i]
		var hi: Array = profile[i + 1]
		var normal := Vector2(hi[1] - lo[1], lo[0] - hi[0]).normalized()
		for j in SIDES:
			var a := TAU * j / SIDES
			var b := TAU * (j + 1) / SIDES
			var radial := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
			for k in [0, 3, 2, 0, 1, 3]:
				var dir: Vector3 = radial[k % 2]
				var p: Array = lo if k < 2 else hi
				tool.set_normal(dir * normal.x + Vector3.UP * normal.y)
				tool.add_vertex(dir * p[0] + Vector3.UP * p[1])


func _fins(tool: SurfaceTool, root: float, y: float, chord: float, span: float,
		sweep: float, color: Color) -> void:
	tool.set_color(color)
	for i in 4:
		var rot := Basis(Vector3.UP, i * PI / 2.0)
		var verts := []
		for z in [0.035, -0.035]:
			verts.append(rot * Vector3(root, y, z))
			verts.append(rot * Vector3(span, y - sweep, z))
			verts.append(rot * Vector3(span, y - chord, z))
			verts.append(rot * Vector3(root, y - chord * 0.83, z))
		for face in [[0,1,2,3], [7,6,5,4], [1,0,4,5], [2,1,5,6], [3,2,6,7], [0,3,7,4]]:
			var a: Vector3 = verts[face[0]]
			var b: Vector3 = verts[face[1]]
			var c: Vector3 = verts[face[2]]
			tool.set_normal((c - a).cross(b - a).normalized())
			for k in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(verts[face[k]])
