class_name ArenaMapBuilder
extends Node3D

const ARENA_HALF := 58.0
const BLUE_BASE_POS := Vector3(-48.0, 0.0, 48.0)
const BLUE_FOUNTAIN_POS := Vector3(-53.5, 0.0, 53.5)
const RED_BASE_POS := Vector3(48.0, 0.0, -48.0)
const RED_FOUNTAIN_POS := Vector3(53.5, 0.0, -53.5)

var obstacle_rects: Array = []   # Array of Rect2 in XZ plane
var brush_rects: Array = []      # Array of Rect2 in XZ plane

var lane_waypoints := {
	"TOP": [Vector3(-46, 0, 40), Vector3(-48, 0, 0), Vector3(-48, 0, -48), Vector3(0, 0, -48), Vector3(40, 0, -46)],
	"MID": [Vector3(-42, 0, 42), Vector3(-22, 0, 22), Vector3(0, 0, 0), Vector3(22, 0, -22), Vector3(42, 0, -42)],
	"BOT": [Vector3(-40, 0, 46), Vector3(0, 0, 48), Vector3(48, 0, 48), Vector3(48, 0, 0), Vector3(46, 0, -40)]
}

var turret_specs: Array = []
var jungle_specs: Array = []


func build_map() -> void:
	obstacle_rects.clear()
	brush_rects.clear()

	# Main grass ground
	_add_slab(Vector3(128, 1.0, 128), Vector3(0, -0.5, 0), Color("#1C3B2B"), 0.85)

	# Outer wall border visuals
	_add_slab(Vector3(128, 2.4, 2.0), Vector3(0, 1.0, -61), Color("#152038"), 0.7)
	_add_slab(Vector3(128, 2.4, 2.0), Vector3(0, 1.0, 61), Color("#152038"), 0.7)
	_add_slab(Vector3(2.0, 2.4, 128), Vector3(-61, 1.0, 0), Color("#152038"), 0.7)
	_add_slab(Vector3(2.0, 2.4, 128), Vector3(61, 1.0, 0), Color("#152038"), 0.7)

	# Paved 3 lanes
	var road_col := Color("#3E4759")
	# TOP lane (west vertical + north horizontal)
	_add_slab(Vector3(11.0, 0.08, 102.0), Vector3(-48, 0.04, 0), road_col, 0.8)
	_add_slab(Vector3(102.0, 0.08, 11.0), Vector3(0, 0.04, -48), road_col, 0.8)
	# BOT lane (south horizontal + east vertical)
	_add_slab(Vector3(102.0, 0.08, 11.0), Vector3(0, 0.04, 48), road_col, 0.8)
	_add_slab(Vector3(11.0, 0.08, 102.0), Vector3(48, 0.04, 0), road_col, 0.8)
	# MID diagonal lane
	_add_rotated_slab(Vector3(11.0, 0.09, 138.0), Vector3(0, 0.045, 0), -45.0, road_col, 0.8)

	# Diagonal River (NW to SE)
	_add_rotated_slab(Vector3(10.0, 0.10, 146.0), Vector3(0, 0.03, 0), 45.0, Color("#1C7BA8"), 0.25, Color("#1CA3D9"), 0.35)

	# Blue & Red Base platforms + Fountains
	_add_slab(Vector3(24, 0.18, 24), BLUE_BASE_POS + Vector3(0, 0.09, 0), Color("#233E6B"), 0.6)
	_add_ring_pad(BLUE_FOUNTAIN_POS, 4.2, Color("#38D9F5"))
	_add_slab(Vector3(24, 0.18, 24), RED_BASE_POS + Vector3(0, 0.09, 0), Color("#592232"), 0.6)
	_add_ring_pad(RED_FOUNTAIN_POS, 4.2, Color("#F25F5C"))

	# Jungle stone blocks (clean navigation channels between lanes)
	var walls := [
		[Vector3(-28, 0, 10), Vector3(11, 3.0, 9)],
		[Vector3(-12, 0, 28), Vector3(9, 3.0, 11)],
		[Vector3(-30, 0, -24), Vector3(12, 3.0, 10)],
		[Vector3(28, 0, -10), Vector3(11, 3.0, 9)],
		[Vector3(12, 0, -28), Vector3(9, 3.0, 11)],
		[Vector3(30, 0, 24), Vector3(12, 3.0, 10)]
	]
	for w in walls:
		var pos: Vector3 = w[0]
		var sz: Vector3 = w[1]
		_add_slab(sz, pos + Vector3(0, sz.y * 0.5, 0), Color("#273549"), 0.75)
		obstacle_rects.append(Rect2(pos.x - sz.x * 0.5, pos.z - sz.z * 0.5, sz.x, sz.z))

	# Stealth Brush patches
	var bushes := [
		Vector3(-9, 0, -2), Vector3(9, 0, 2),
		Vector3(-43, 0, -4), Vector3(43, 0, 4),
		Vector3(4, 0, 43), Vector3(-4, 0, -43)
	]
	for bp in bushes:
		_add_slab(Vector3(5.6, 0.45, 5.6), bp + Vector3(0, 0.22, 0), Color("#2BA85B"), 0.7, Color("#207842"), 0.15)
		brush_rects.append(Rect2(bp.x - 2.8, bp.z - 2.8, 5.6, 5.6))

	# Turret Specs (Outer, Inner, Inhibitor per lane x 2 teams = 18 turrets)
	turret_specs = [
		# Blue TOP
		{"team": 0, "lane": "TOP", "tier": "Outer", "pos": Vector3(-48, 0, -16), "hp": 2600},
		{"team": 0, "lane": "TOP", "tier": "Inner", "pos": Vector3(-48, 0, 8), "hp": 3100},
		{"team": 0, "lane": "TOP", "tier": "Inhib", "pos": Vector3(-48, 0, 32), "hp": 3500},
		# Blue MID
		{"team": 0, "lane": "MID", "tier": "Outer", "pos": Vector3(-16, 0, 16), "hp": 2600},
		{"team": 0, "lane": "MID", "tier": "Inner", "pos": Vector3(-28, 0, 28), "hp": 3100},
		{"team": 0, "lane": "MID", "tier": "Inhib", "pos": Vector3(-38, 0, 38), "hp": 3500},
		# Blue BOT
		{"team": 0, "lane": "BOT", "tier": "Outer", "pos": Vector3(16, 0, 48), "hp": 2600},
		{"team": 0, "lane": "BOT", "tier": "Inner", "pos": Vector3(-8, 0, 48), "hp": 3100},
		{"team": 0, "lane": "BOT", "tier": "Inhib", "pos": Vector3(-32, 0, 48), "hp": 3500},
		# Red TOP
		{"team": 1, "lane": "TOP", "tier": "Outer", "pos": Vector3(-16, 0, -48), "hp": 2600},
		{"team": 1, "lane": "TOP", "tier": "Inner", "pos": Vector3(8, 0, -48), "hp": 3100},
		{"team": 1, "lane": "TOP", "tier": "Inhib", "pos": Vector3(32, 0, -48), "hp": 3500},
		# Red MID
		{"team": 1, "lane": "MID", "tier": "Outer", "pos": Vector3(16, 0, -16), "hp": 2600},
		{"team": 1, "lane": "MID", "tier": "Inner", "pos": Vector3(28, 0, -28), "hp": 3100},
		{"team": 1, "lane": "MID", "tier": "Inhib", "pos": Vector3(38, 0, -38), "hp": 3500},
		# Red BOT
		{"team": 1, "lane": "BOT", "tier": "Outer", "pos": Vector3(48, 0, 16), "hp": 2600},
		{"team": 1, "lane": "BOT", "tier": "Inner", "pos": Vector3(48, 0, -8), "hp": 3100},
		{"team": 1, "lane": "BOT", "tier": "Inhib", "pos": Vector3(48, 0, -32), "hp": 3500}
	]

	# Jungle Camps + Central River Lord Boss
	jungle_specs = [
		{"name": "Azure Sentinel", "pos": Vector3(-24, 0, -4), "hp": 1500, "atk": 65, "gold": 130, "xp": 160, "is_boss": false},
		{"name": "Crimson Golem", "pos": Vector3(4, 0, 24), "hp": 1500, "atk": 65, "gold": 130, "xp": 160, "is_boss": false},
		{"name": "Shadow Wolf", "pos": Vector3(24, 0, 4), "hp": 1500, "atk": 65, "gold": 130, "xp": 160, "is_boss": false},
		{"name": "Ember Drake", "pos": Vector3(-4, 0, -24), "hp": 1500, "atk": 65, "gold": 130, "xp": 160, "is_boss": false},
		{"name": "River Titan", "pos": Vector3(-15, 0, -15), "hp": 4200, "atk": 125, "gold": 380, "xp": 420, "is_boss": true}
	]


func get_lane_waypoints(lane: String, team: int) -> Array:
	var pts: Array = lane_waypoints.get(lane, lane_waypoints["MID"]).duplicate()
	if team == 1:
		pts.reverse()
	return pts


func is_in_brush(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for r in brush_rects:
		if r.has_point(p):
			return true
	return false


func clamp_and_slide(pos: Vector3, radius: float) -> Vector3:
	var x := clampf(pos.x, -ARENA_HALF + radius, ARENA_HALF - radius)
	var z := clampf(pos.z, -ARENA_HALF + radius, ARENA_HALF - radius)
	for rect in obstacle_rects:
		var r: Rect2 = rect
		var closest_x := clampf(x, r.position.x, r.position.x + r.size.x)
		var closest_z := clampf(z, r.position.y, r.position.y + r.size.y)
		var dx := x - closest_x
		var dz := z - closest_z
		var dist_sq := dx * dx + dz * dz
		if dist_sq < radius * radius:
			var dist := sqrt(dist_sq)
			if dist > 0.0001:
				var push := radius - dist
				x += (dx / dist) * push
				z += (dz / dist) * push
			else:
				x += radius
	return Vector3(x, 0.0, z)


func _add_slab(size: Vector3, pos: Vector3, col: Color, roughness: float, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
	return mi


func _add_rotated_slab(size: Vector3, pos: Vector3, rot_y_deg: float, col: Color, roughness: float, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> void:
	var mi := _add_slab(size, pos, col, roughness, emit, emit_energy)
	mi.rotation_degrees = Vector3(0, rot_y_deg, 0)


func _add_ring_pad(pos: Vector3, radius: float, col: Color) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius + 0.3
	cm.height = 0.22
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.2
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos + Vector3(0, 0.14, 0)
	mi.material_override = mat
	add_child(mi)
