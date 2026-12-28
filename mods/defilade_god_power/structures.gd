extends RefCounted

# Defilade stores its town buildings as footprints on X/Z. Test each wing
# individually so an L-shaped house does not intercept shots into its yard.
func pick(arena, origin: Vector3, ground: Vector3) -> Dictionary:
	if not is_instance_valid(arena) or not origin.is_finite() or not ground.is_finite():
		return {}
	var buildings = arena.get("buildings")
	if not buildings is Array:
		return {}
	var best := {}
	var nearest := origin.distance_squared_to(ground)
	for i in buildings.size():
		var b = buildings[i]
		if not is_instance_valid(b) or b.get("fallen"):
			continue
		var rect: Rect2 = b.rect
		var base: float = b.centre.y
		var block = b.get("block")
		if is_instance_valid(block):
			var cells = block.get("cell")
			if cells is PackedByteArray and not cells.is_empty() and cells.count(0) == cells.size():
				continue
		var wings: Array = b.wings
		var heights: PackedFloat32Array = b.wing_h
		var split := not wings.is_empty() and not is_instance_valid(block)
		for w in range(wings.size() if split else 1):
			var area: Rect2 = wings[w] if split and wings[w] is Rect2 else rect
			if not area.has_area():
				continue
			var height := float(heights[w]) if w < heights.size() else 0.0
			# Use the live wing height. Defilade's panel storeys are 2.8 m
			# in the tested build, which only matters if height data is absent.
			if height <= 0.0 and is_instance_valid(block):
				height = float(block.storeys) * 2.8
			if height <= 0.0:
				height = float(b.upper_y) + 3.0 if b.get("has_upper") else 3.0
			var box := AABB(Vector3(area.position.x, base, area.position.y),
				Vector3(area.size.x, height, area.size.y))
			var hit = box.intersects_segment(origin, ground)
			if not hit is Vector3:
				continue
			var distance := origin.distance_squared_to(hit)
			if distance >= nearest:
				continue
			nearest = distance
			best = {"at": hit, "index": i, "roof": base + height, "base": base,
				"centre": area.get_center()}
	return best


# The visual burst stays on the exposed surface. Put the physical hit just
# behind it, inside the struck wing, rather than down at the pavement.
func interior(hit: Dictionary) -> Vector3:
	var at: Vector3 = hit.at
	var center: Vector2 = hit.centre
	var xz := Vector2(at.x, at.z).move_toward(center, 0.65)
	return Vector3(xz.x, maxf(hit.base + 0.35, at.y - 0.85), xz.y)


func damage(game, hit: Dictionary, power: String, spec: Dictionary) -> void:
	if not spec.has("breach"):
		return
	var arena = game.get("arena")
	if not is_instance_valid(arena):
		return
	var i: int = hit.index
	var houses: Array = arena.buildings
	if i < 0 or i >= houses.size():
		return
	var b = houses[i]
	if not is_instance_valid(b) or b.get("fallen"):
		return
	var inside := interior(hit)
	var radius: float = spec.breach
	var strength: float = spec.damage
	var block = b.get("block")
	if is_instance_valid(block) and block.has_method("take_blast"):
		# Panel blocks have their own slabs and supports, separate from houses.
		var changed = block.call("take_blast", inside, radius, strength)
		if changed is Rect2 and changed.has_area() and game.has_method("rebuild_terrain_near"):
			game.call("rebuild_terrain_near", changed)
		return
	if game.has_method("crush_terrain"):
		game.call("crush_terrain", inside, radius, strength)
	if power != "Huge" and power != "Mega":
		return
	# Use the game's timed structural failure, keeping rubble and pathing
	# under the simulation's control. Only the directly struck house is forced.
	if not is_instance_valid(b) or b.get("fallen") or not game.has_method("nuke_house"):
		return
	var frames = arena.get("frames")
	if frames is Array and i < frames.size() and is_instance_valid(frames[i]):
		if frames[i].get("building") == b and frames[i].get("state") == 0:
			game.call("nuke_house", i, 0.12 if power == "Mega" else 0.35)
