class_name Projectile
extends Node3D

var owner_unit: CombatUnit = null
var target_unit: CombatUnit = null
var direction: Vector3 = Vector3.FORWARD
var speed: float = 18.0
var max_dist: float = 12.0
var traveled: float = 0.0
var damage: float = 100.0
var is_magic: bool = false
var is_true: bool = false
var slow_factor: float = 0.0
var slow_duration: float = 0.0
var pierce: bool = false
var hit_radius: float = 1.3
var _hit_ids: Dictionary = {}
var _arena_ref = null


static func spawn_homing(arena, attacker: CombatUnit, target: CombatUnit, dmg: float, proj_speed: float, col: Color, magic: bool = false) -> Projectile:
	var p := Projectile.new()
	p._arena_ref = arena
	p.owner_unit = attacker
	p.target_unit = target
	p.damage = dmg
	p.speed = proj_speed
	p.is_magic = magic
	p.position = attacker.global_position + Vector3(0, 1.15, 0)
	p._build_visual(col, 0.22)
	arena.add_child(p)
	return p


static func spawn_skillshot(arena, attacker: CombatUnit, dir: Vector3, dmg: float, proj_speed: float, range_len: float, radius: float, col: Color, magic: bool = false, do_pierce: bool = true, slow_f: float = 0.0, slow_d: float = 0.0) -> Projectile:
	var p := Projectile.new()
	p._arena_ref = arena
	p.owner_unit = attacker
	p.direction = Vector3(dir.x, 0.0, dir.z).normalized()
	if p.direction.length_squared() < 0.01:
		p.direction = Vector3(0, 0, -1)
	p.damage = dmg
	p.speed = proj_speed
	p.max_dist = range_len
	p.hit_radius = radius
	p.is_magic = magic
	p.pierce = do_pierce
	p.slow_factor = slow_f
	p.slow_duration = slow_d
	p.position = attacker.global_position + Vector3(0, 1.1, 0) + p.direction * 0.8
	p._build_visual(col, 0.34)
	arena.add_child(p)
	return p


func _build_visual(col: Color, radius: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = mat
	add_child(mi)


func _process(delta: float) -> void:
	if _arena_ref == null:
		queue_free()
		return

	if target_unit != null:
		if not is_instance_valid(target_unit) or not target_unit.is_alive:
			queue_free()
			return
		var to_t := (target_unit.global_position + Vector3(0, 1.0, 0)) - global_position
		var dist := to_t.length()
		var step := speed * delta
		if dist <= step + 0.5:
			target_unit.take_damage(damage, is_magic, is_true, owner_unit)
			queue_free()
			return
		global_position += to_t.normalized() * step
		return

	var move_step := speed * delta
	global_position += direction * move_step
	traveled += move_step

	var enemies: Array = _arena_ref.get_enemy_units(owner_unit.team if owner_unit != null else 0)
	for item in enemies:
		var u: CombatUnit = item
		if not is_instance_valid(u) or not u.is_alive:
			continue
		var uid: int = u.get_instance_id()
		if _hit_ids.has(uid):
			continue
		var flat_dist := Vector2(u.global_position.x - global_position.x, u.global_position.z - global_position.z).length()
		if flat_dist <= hit_radius + u.unit_radius * 0.7:
			_hit_ids[uid] = true
			u.take_damage(damage, is_magic, is_true, owner_unit)
			if slow_duration > 0.0:
				u.apply_slow(slow_factor, slow_duration)
			if not pierce:
				queue_free()
				return

	if traveled >= max_dist:
		queue_free()
