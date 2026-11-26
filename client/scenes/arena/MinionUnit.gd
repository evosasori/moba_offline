class_name MinionUnit
extends CombatUnit

var waypoints: Array = []
var wp_index: int = 0
var is_ranged: bool = false
var reward_gold: int = 38
var reward_xp: int = 55
var _mesh_root: Node3D


func setup_minion(arena, p_team: int, p_waypoints: Array, ranged: bool) -> void:
	arena_ref = arena
	team = p_team
	unit_kind = "minion"
	is_ranged = ranged
	unit_name = ("Mage Minion" if ranged else "Melee Minion")
	waypoints = p_waypoints.duplicate()
	wp_index = 0
	max_hp = 460.0 if ranged else 680.0
	hp = max_hp
	phys_atk = 36.0 if ranged else 26.0
	armor = 8.0 if ranged else 14.0
	move_spd = 4.9
	atk_spd = 1.0
	atk_range = 5.4 if ranged else 2.1
	unit_radius = 0.55
	reward_gold = 45 if ranged else 36
	reward_xp = 65 if ranged else 50

	if waypoints.size() > 0:
		global_position = waypoints[0]

	_build_visual()


func _build_visual() -> void:
	_mesh_root = Node3D.new()
	add_child(_mesh_root)
	var col := Color("#38A8F5") if team == TEAM_BLUE else Color("#E05355")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.45

	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34 if is_ranged else 0.42
	cm.bottom_radius = 0.42 if is_ranged else 0.48
	cm.height = 1.05
	body.mesh = cm
	body.position = Vector3(0, 0.55, 0)
	body.material_override = mat
	_mesh_root.add_child(body)

	var helm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.45
	helm.mesh = sm
	helm.position = Vector3(0, 1.25, 0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#E6B84C") if is_ranged else Color("#C4D1E6")
	helm.material_override = hmat
	_mesh_root.add_child(helm)


func _process(delta: float) -> void:
	super._process(delta)
	if not is_alive or arena_ref == null:
		return
	if stun_timer > 0.0:
		return

	var target: CombatUnit = _find_target()
	if target != null:
		var to_t := target.global_position - global_position
		to_t.y = 0.0
		var dist := to_t.length()
		if dist > 0.05:
			rotation.y = atan2(to_t.x, to_t.z)
		if dist <= atk_range + target.unit_radius:
			if _attack_cd <= 0.0:
				_attack_cd = 1.0 / get_effective_atk_spd()
				if is_ranged:
					var col := Color("#4CC9F0") if team == TEAM_BLUE else Color("#FF6B6B")
					Projectile.spawn_homing(arena_ref, self, target, phys_atk, 16.0, col, false)
				else:
					target.take_damage(phys_atk, false, false, self)
		else:
			var step := get_effective_move_spd() * delta
			global_position += to_t.normalized() * step
		return

	# March lane waypoints
	if wp_index < waypoints.size():
		var wp: Vector3 = waypoints[wp_index]
		var to_wp := wp - global_position
		to_wp.y = 0.0
		if to_wp.length() < 1.6:
			wp_index += 1
		else:
			var dir := to_wp.normalized()
			rotation.y = atan2(dir.x, dir.z)
			global_position += dir * get_effective_move_spd() * delta


func _find_target() -> CombatUnit:
	var best: CombatUnit = null
	var best_score := 99999.0
	for u in arena_ref.get_enemy_units(team):
		if not is_instance_valid(u) or not u.is_alive:
			continue
		var d := global_position.distance_to(u.global_position)
		if d > 8.2:
			continue
		var prio_offset := 0.0
		if u.unit_kind == "minion":
			prio_offset = 0.0
		elif u.unit_kind == "turret" or u.unit_kind == "nexus":
			prio_offset = 2.0
		else:
			prio_offset = 4.0
		if d + prio_offset < best_score:
			best_score = d + prio_offset
			best = u
	return best
