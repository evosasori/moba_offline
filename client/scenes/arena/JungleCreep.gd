class_name JungleCreep
extends CombatUnit

var home_pos: Vector3 = Vector3.ZERO
var is_boss: bool = false
var reward_gold: int = 130
var reward_xp: int = 160
var leash_radius: float = 9.5
var _visual: Node3D
var _aggro_target: CombatUnit = null
var _respawn_delay: float = 40.0


func setup_creep(arena, spec: Dictionary) -> void:
	arena_ref = arena
	team = TEAM_NEUTRAL
	unit_kind = "creep"
	unit_name = str(spec.get("name", "Jungle Creep"))
	home_pos = spec.get("pos", Vector3.ZERO)
	is_boss = bool(spec.get("is_boss", false))
	max_hp = float(spec.get("hp", 1500))
	hp = max_hp
	phys_atk = float(spec.get("atk", 65))
	armor = 18.0 if is_boss else 10.0
	move_spd = 4.6
	atk_spd = 0.85
	atk_range = 2.6 if is_boss else 2.1
	unit_radius = 1.35 if is_boss else 0.85
	reward_gold = int(spec.get("gold", 130))
	reward_xp = int(spec.get("xp", 160))
	_respawn_delay = 60.0 if is_boss else 40.0
	global_position = home_pos
	_build_visual()


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var col := Color("#B84DFF") if is_boss else Color("#E69F35")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.7 if is_boss else 0.25

	var bm := BoxMesh.new()
	var sc := 1.65 if is_boss else 1.0
	bm.size = Vector3(1.1 * sc, 1.3 * sc, 1.1 * sc)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = Vector3(0, 0.7 * sc, 0)
	mi.material_override = mat
	_visual.add_child(mi)


func take_damage(raw_dmg: float, is_magic: bool, is_true: bool, attacker: CombatUnit) -> float:
	if is_alive and attacker != null and attacker.unit_kind == "hero":
		_aggro_target = attacker
	return super.take_damage(raw_dmg, is_magic, is_true, attacker)


func _die(killer: CombatUnit) -> void:
	super._die(killer)
	_aggro_target = null
	respawn_timer = _respawn_delay
	visible = false


func _process(delta: float) -> void:
	super._process(delta)
	if not is_alive:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			is_alive = true
			hp = max_hp
			global_position = home_pos
			visible = true
		return

	if stun_timer > 0.0:
		return

	if _aggro_target != null:
		if not is_instance_valid(_aggro_target) or not _aggro_target.is_alive or global_position.distance_to(home_pos) > leash_radius:
			_aggro_target = null
		else:
			var to_t := _aggro_target.global_position - global_position
			to_t.y = 0.0
			var dist := to_t.length()
			if dist > 0.05:
				rotation.y = atan2(to_t.x, to_t.z)
			if dist <= atk_range + _aggro_target.unit_radius:
				if _attack_cd <= 0.0:
					_attack_cd = 1.0 / get_effective_atk_spd()
					_aggro_target.take_damage(phys_atk, false, false, self)
			else:
				global_position += to_t.normalized() * get_effective_move_spd() * delta
			return

	# Walk back to camp home and regen
	var to_home := home_pos - global_position
	to_home.y = 0.0
	if to_home.length() > 0.4:
		rotation.y = atan2(to_home.x, to_home.z)
		global_position += to_home.normalized() * get_effective_move_spd() * delta
	elif hp < max_hp:
		hp = minf(max_hp, hp + max_hp * 0.15 * delta)
