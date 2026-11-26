class_name TurretUnit
extends CombatUnit

var lane: String = "MID"
var tier: String = "Outer"
var is_nexus: bool = false
var _aggro_hero: CombatUnit = null
var _aggro_timer: float = 0.0
var _crystal_mesh: MeshInstance3D
var _range_ring: MeshInstance3D


func setup_turret(arena, p_team: int, p_lane: String, p_tier: String, pos: Vector3, p_hp: float, nexus: bool = false) -> void:
	arena_ref = arena
	team = p_team
	lane = p_lane
	tier = p_tier
	is_nexus = nexus
	unit_kind = "nexus" if nexus else "turret"
	unit_name = ("Blue Nexus" if p_team == TEAM_BLUE else "Red Nexus") if nexus else ("%s %s Turret" % [p_lane, p_tier])
	max_hp = p_hp
	hp = p_hp
	phys_atk = 210.0 if nexus else 175.0
	armor = 35.0 if nexus else 28.0
	atk_spd = 1.05 if nexus else 0.92
	atk_range = 11.5 if nexus else 9.8
	unit_radius = 2.2 if nexus else 1.4
	global_position = pos
	_build_visual()


func _build_visual() -> void:
	var team_col := Color("#38D9F5") if team == TEAM_BLUE else Color("#F25F5C")
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("#1F3154") if team == TEAM_BLUE else Color("#4F2030")
	base_mat.roughness = 0.55

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = team_col
	glow_mat.emission_enabled = true
	glow_mat.emission = team_col
	glow_mat.emission_energy_multiplier = 2.0

	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.5 if is_nexus else 0.85
	cyl.bottom_radius = 2.1 if is_nexus else 1.25
	cyl.height = 4.2 if is_nexus else 3.8
	var tower := MeshInstance3D.new()
	tower.mesh = cyl
	tower.position = Vector3(0, cyl.height * 0.5, 0)
	tower.material_override = base_mat
	add_child(tower)

	var orb := SphereMesh.new()
	orb.radius = 0.95 if is_nexus else 0.58
	orb.height = orb.radius * 2.0
	_crystal_mesh = MeshInstance3D.new()
	_crystal_mesh.mesh = orb
	_crystal_mesh.position = Vector3(0, (5.2 if is_nexus else 4.5), 0)
	_crystal_mesh.material_override = glow_mat
	add_child(_crystal_mesh)

	# Range indicator ring on ground
	var ring := TorusMesh.new()
	ring.inner_radius = atk_range - 0.1
	ring.outer_radius = atk_range
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(team_col.r, team_col.g, team_col.b, 0.25)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_range_ring = MeshInstance3D.new()
	_range_ring.mesh = ring
	_range_ring.position = Vector3(0, 0.08, 0)
	_range_ring.material_override = rmat
	add_child(_range_ring)


func alert_hero_aggro(attacker: CombatUnit) -> void:
	if not is_alive or attacker == null or attacker.team == team:
		return
	if global_position.distance_to(attacker.global_position) <= atk_range + 1.5:
		_aggro_hero = attacker
		_aggro_timer = 3.5


func _process(delta: float) -> void:
	super._process(delta)
	if not is_alive or arena_ref == null:
		return
	if _crystal_mesh != null:
		_crystal_mesh.rotation.y += delta * 1.4
	if _aggro_timer > 0.0:
		_aggro_timer -= delta
		if _aggro_timer <= 0.0:
			_aggro_hero = null

	if _attack_cd > 0.0:
		return

	var target := _select_target()
	if target != null:
		_attack_cd = 1.0 / get_effective_atk_spd()
		var col := Color("#38D9F5") if team == TEAM_BLUE else Color("#FF5C58")
		var proj := Projectile.spawn_homing(arena_ref, self, target, phys_atk, 22.0, col, false)
		proj.global_position = global_position + Vector3(0, 4.4, 0)


func _select_target() -> CombatUnit:
	if _aggro_hero != null and is_instance_valid(_aggro_hero) and _aggro_hero.is_alive:
		if global_position.distance_to(_aggro_hero.global_position) <= atk_range:
			return _aggro_hero
		_aggro_hero = null

	var best_minion: CombatUnit = null
	var best_m_dist := atk_range
	var best_hero: CombatUnit = null
	var best_h_dist := atk_range

	for u in arena_ref.get_enemy_units(team):
		if not is_instance_valid(u) or not u.is_alive:
			continue
		var d := global_position.distance_to(u.global_position)
		if d > atk_range:
			continue
		if u.unit_kind == "minion" and d < best_m_dist:
			best_m_dist = d
			best_minion = u
		elif u.unit_kind == "hero" and d < best_h_dist:
			best_h_dist = d
			best_hero = u

	return best_minion if best_minion != null else best_hero
