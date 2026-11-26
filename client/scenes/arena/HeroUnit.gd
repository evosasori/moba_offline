class_name HeroUnit
extends CombatUnit

var hero_id: String = "kael"
var skin_id: String = "kael_classic"
var assigned_lane: String = "MID"
var attack_type: String = "melee"
var role: String = "Fighter"

var hero_def: Dictionary = {}
var skin_def: Dictionary = {}
var emblem_def: Dictionary = {}
var spell_def: Dictionary = {}
var build_plan: Array = []        # Up to 6 item IDs from Preparation
var owned_items: Array = []       # Purchased item IDs (max 6)

var gold: int = 500
var exp: int = 0
var spawn_pos: Vector3 = Vector3.ZERO
var move_input: Vector3 = Vector3.ZERO
var facing_dir: Vector3 = Vector3(0, 0, -1)

var skill_cooldowns := {1: 0.0, 2: 0.0, 3: 0.0}
var spell_cooldown: float = 0.0
var regen_cooldown: float = 0.0
var regen_active_timer: float = 0.0
var recall_channel: float = 0.0
var is_in_brush: bool = false

var _rig: HeroMeshFactory
var _team_ring: MeshInstance3D


func setup_hero(arena, p_team: int, p_hero_id: String, p_skin_id: String, p_lane: String, p_is_player: bool, prep: Dictionary) -> void:
	arena_ref = arena
	team = p_team
	hero_id = p_hero_id
	skin_id = p_skin_id
	assigned_lane = p_lane
	is_player = p_is_player
	unit_kind = "hero"

	hero_def = GameData.get_hero(hero_id)
	skin_def = GameData.get_skin(skin_id)
	unit_name = str(hero_def.get("name", hero_id))
	if is_player:
		unit_name = str(GameData.profile.get("nickname", "TYR"))
	role = str(hero_def.get("role", "Fighter"))
	attack_type = str(hero_def.get("attack_type", "melee"))
	unit_radius = 0.85

	var emb_id := str(prep.get("emblem_id", hero_def.get("default_emblem", "common")))
	emblem_def = GameData.get_emblem(emb_id)
	var sp_id := str(prep.get("spell_id", hero_def.get("default_spell", "execute")))
	spell_def = GameData.get_spell(sp_id)

	var builds: Array = prep.get("builds", [])
	var b_idx := int(prep.get("active_build_idx", 0))
	if b_idx >= 0 and b_idx < builds.size():
		build_plan = builds[b_idx].get("items", []).duplicate()
	else:
		build_plan = hero_def.get("default_build", []).duplicate()

	owned_items.clear()
	recalculate_stats(true)

	var base_spawn := ArenaMapBuilder.BLUE_FOUNTAIN_POS if team == TEAM_BLUE else ArenaMapBuilder.RED_FOUNTAIN_POS
	var offset_angle := randf_range(-0.9, 0.9)
	spawn_pos = base_spawn + Vector3(cos(offset_angle) * 2.4, 0.0, sin(offset_angle) * 2.4)
	global_position = spawn_pos
	facing_dir = Vector3(1, 0, -1).normalized() if team == TEAM_BLUE else Vector3(-1, 0, 1).normalized()
	rotation.y = atan2(facing_dir.x, facing_dir.z)

	_build_visual()


func _build_visual() -> void:
	_rig = HeroMeshFactory.build(hero_id, skin_def)
	add_child(_rig)

	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.02
	var col := Color("#3CD485") if is_player else (Color("#38D9F5") if team == TEAM_BLUE else Color("#F25F5C"))
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 1.4
	_team_ring = MeshInstance3D.new()
	_team_ring.mesh = ring
	_team_ring.position = Vector3(0, 0.06, 0)
	_team_ring.material_override = rmat
	add_child(_team_ring)


func recalculate_stats(restore_full: bool = false) -> void:
	var bs: Dictionary = hero_def.get("base_stats", {})
	var gr: Dictionary = hero_def.get("growth", {})
	var emb_s: Dictionary = emblem_def.get("base_stats", {})
	var lvl_minus := float(level - 1)

	var prev_hp_pct := hp / maxf(1.0, max_hp)
	var prev_mana_pct := mana / maxf(1.0, max_mana)

	max_hp = float(bs.get("max_hp", 2200)) + float(gr.get("max_hp", 180)) * lvl_minus + float(emb_s.get("max_hp", 0))
	max_mana = float(bs.get("max_mana", 400)) + float(gr.get("max_mana", 30)) * lvl_minus
	phys_atk = float(bs.get("phys_atk", 110)) + float(gr.get("phys_atk", 10)) * lvl_minus + float(emb_s.get("phys_atk", 0))
	magic_pwr = float(bs.get("magic_pwr", 0)) + float(gr.get("magic_pwr", 0)) * lvl_minus + float(emb_s.get("magic_pwr", 0))
	armor = float(bs.get("armor", 18)) + float(gr.get("armor", 3)) * lvl_minus + float(emb_s.get("armor", 0))
	magic_res = float(bs.get("magic_res", 15)) + float(gr.get("magic_res", 2)) * lvl_minus
	move_spd = float(bs.get("move_spd", 6.6)) + float(emb_s.get("move_spd", 0))
	atk_spd = float(bs.get("atk_spd", 1.0)) + float(gr.get("atk_spd", 0.02)) * lvl_minus + float(emb_s.get("atk_spd", 0))
	atk_range = float(bs.get("atk_range", 2.5))
	cdr = float(emb_s.get("cdr", 0.0))
	lifesteal = 0.0

	for iid in owned_items:
		var it := GameData.get_item(str(iid))
		var st: Dictionary = it.get("stats", {})
		max_hp += float(st.get("max_hp", 0))
		phys_atk += float(st.get("phys_atk", 0))
		magic_pwr += float(st.get("magic_pwr", 0))
		armor += float(st.get("armor", 0))
		move_spd += float(st.get("move_spd", 0))
		atk_spd += float(st.get("atk_spd", 0))
		cdr += float(st.get("cdr", 0))
		lifesteal += float(st.get("lifesteal", 0))

	cdr = clampf(cdr, 0.0, 0.45)
	if restore_full:
		hp = max_hp
		mana = max_mana
	else:
		hp = clampf(max_hp * prev_hp_pct, 1.0, max_hp)
		mana = clampf(max_mana * prev_mana_pct, 0.0, max_mana)


func gain_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount


func gain_exp(amount: int) -> void:
	if amount <= 0 or level >= 15:
		return
	exp += amount
	while level < 15:
		var need := 180 + (level - 1) * 90
		if exp >= need:
			exp -= need
			level += 1
			recalculate_stats(false)
			heal(180.0)
		else:
			break


func get_next_recommended_item() -> Dictionary:
	for iid in build_plan:
		var sid := str(iid)
		if not owned_items.has(sid) and owned_items.size() < 6:
			return GameData.get_item(sid)
	return {}


func try_buy_item(item_id: String) -> bool:
	if owned_items.size() >= 6:
		return false
	var it := GameData.get_item(item_id)
	if it.is_empty():
		return false
	var cost := int(it.get("cost", 0))
	if gold < cost:
		return false
	gold -= cost
	owned_items.append(item_id)
	recalculate_stats(false)
	return true


func sell_item_at(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= owned_items.size():
		return false
	var it := GameData.get_item(str(owned_items[slot_idx]))
	gold += int(round(float(it.get("cost", 0)) * 0.7))
	owned_items.remove_at(slot_idx)
	recalculate_stats(false)
	return true


func get_skill_def(slot: int) -> Dictionary:
	for sk in hero_def.get("skills", []):
		if int(sk.get("slot", -1)) == slot:
			return sk
	return {}


func try_basic_attack(explicit_target: CombatUnit = null) -> bool:
	if not is_alive or stun_timer > 0.0 or _attack_cd > 0.0:
		return false
	var target := explicit_target
	if target == null:
		target = _find_nearest_enemy(atk_range + 2.5)
	if target == null:
		return false

	var to_t := target.global_position - global_position
	to_t.y = 0.0
	if to_t.length() > atk_range + target.unit_radius + 0.6:
		return false

	recall_channel = 0.0
	if to_t.length() > 0.05:
		facing_dir = to_t.normalized()
		rotation.y = atan2(facing_dir.x, facing_dir.z)

	_attack_cd = 1.0 / get_effective_atk_spd()
	_attack_anim_timer = 0.35

	var dmg := phys_atk
	if attack_type == "ranged":
		var col := Color("#38D9F5") if hero_id == "lyra" else Color("#F6D87A")
		Projectile.spawn_homing(arena_ref, self, target, dmg, 21.0, col, hero_id == "lyra")
	else:
		target.take_damage(dmg, false, false, self)
		if arena_ref != null:
			arena_ref.spawn_ring_vfx(target.global_position + Vector3(0, 0.8, 0), 1.3, Color("#FFB703"), 0.22)
	return true


func try_cast_skill(slot: int, aim_dir: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive or stun_timer > 0.0:
		return false
	if float(skill_cooldowns.get(slot, 0.0)) > 0.0:
		return false
	var sk := get_skill_def(slot)
	if sk.is_empty():
		return false
	var m_cost := float(sk.get("mana_cost", 0))
	if mana < m_cost:
		return false

	mana -= m_cost
	recall_channel = 0.0
	var base_cd := float(sk.get("cooldown", 6.0))
	skill_cooldowns[slot] = base_cd * (1.0 - cdr)
	_cast_anim_timer = 0.42

	var dir := aim_dir
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		var auto_t := _find_nearest_enemy(float(sk.get("range", 8.0)) + 2.0)
		if auto_t != null:
			dir = auto_t.global_position - global_position
			dir.y = 0.0
	if dir.length_squared() > 0.01:
		facing_dir = dir.normalized()
		rotation.y = atan2(facing_dir.x, facing_dir.z)

	var stat_name := str(sk.get("scaling_stat", "phys_atk"))
	var stat_val := phys_atk
	if stat_name == "magic_pwr":
		stat_val = magic_pwr
	elif stat_name == "max_hp":
		stat_val = max_hp
	var total_dmg := float(sk.get("base_dmg", 150)) + stat_val * float(sk.get("scaling_ratio", 1.0))
	var is_magic := (stat_name == "magic_pwr" or hero_id == "lyra")
	var eff := str(sk.get("effect_type", "aoe"))
	var s_range := float(sk.get("range", 5.0))
	var s_radius := float(sk.get("radius", 3.5))
	var vfx_col := Color(str(skin_def.get("colors", {}).get("emissive", "#38D9F5")))

	match eff:
		"projectile":
			if str(sk.get("id", "")) == "volley_barrage":
				for ang in [-0.24, -0.12, 0.0, 0.12, 0.24]:
					var fan_dir := facing_dir.rotated(Vector3.UP, ang)
					Projectile.spawn_skillshot(arena_ref, self, fan_dir, total_dmg * 0.42, 24.0, s_range, 1.3, vfx_col, is_magic, false)
			else:
				var slow_f := 0.30 if str(sk.get("id", "")) == "phantom_kunai" else 0.0
				var slow_d := 2.0 if slow_f > 0.0 else 0.0
				Projectile.spawn_skillshot(arena_ref, self, facing_dir, total_dmg, 24.0, s_range, s_radius, vfx_col, is_magic, true, slow_f, slow_d)
		"cleave":
			var center := global_position + facing_dir * (s_range * 0.5)
			arena_ref.spawn_ring_vfx(center + Vector3(0, 0.4, 0), s_radius, vfx_col, 0.35)
			var hits := _damage_enemies_in_radius(center, s_radius, total_dmg, is_magic)
			if str(sk.get("id", "")) == "shield_bash":
				for u in hits:
					u.apply_stun(1.0)
			elif str(sk.get("id", "")) == "crescent_slash" and hits.size() > 0:
				heal(total_dmg * 0.25)
		"buff":
			arena_ref.spawn_ring_vfx(global_position + Vector3(0, 0.4, 0), s_radius, vfx_col, 0.4)
			grant_shield(450.0 + max_hp * 0.08, 3.5)
			var hits_b := _damage_enemies_in_radius(global_position, s_radius, total_dmg, is_magic)
			for u in hits_b:
				u.apply_slow(0.35, 2.5)
		"dash":
			var target_pos := global_position + facing_dir * minf(s_range, 6.5)
			global_position = arena_ref.map_builder.clamp_and_slide(target_pos, unit_radius)
			arena_ref.spawn_ring_vfx(global_position + Vector3(0, 0.4, 0), s_radius, vfx_col, 0.32)
			_damage_enemies_in_radius(global_position, s_radius, total_dmg, is_magic)
			if str(sk.get("id", "")) == "nimble_roll":
				apply_haste(0.35, 3.0)
				apply_atk_spd_buff(0.30, 3.0)
		"aoe":
			var aoe_pos := global_position
			if s_range > 3.5:
				var near := _find_nearest_enemy(s_range)
				if near != null:
					aoe_pos = near.global_position
				else:
					aoe_pos = global_position + facing_dir * (s_range * 0.6)
				if str(sk.get("id", "")) == "seismic_slam":
					global_position = arena_ref.map_builder.clamp_and_slide(aoe_pos, unit_radius)
					aoe_pos = global_position
			arena_ref.spawn_ring_vfx(aoe_pos + Vector3(0, 0.5, 0), s_radius, vfx_col, 0.48)
			var hits_a := _damage_enemies_in_radius(aoe_pos, s_radius, total_dmg, is_magic)
			if str(sk.get("id", "")) == "seismic_slam":
				for u in hits_a:
					u.apply_stun(1.4)
			elif str(sk.get("id", "")) == "frost_nova":
				for u in hits_a:
					u.apply_slow(0.40, 2.2)

	return true


func try_cast_spell(aim_dir: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive or stun_timer > 0.0 or spell_cooldown > 0.0:
		return false
	var eff := str(spell_def.get("effect_type", "execute"))
	spell_cooldown = float(spell_def.get("cooldown", 35.0))
	recall_channel = 0.0

	var dir := aim_dir if aim_dir.length_squared() > 0.01 else facing_dir
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		dir = dir.normalized()

	match eff:
		"execute":
			var t := _find_nearest_enemy(6.5, true)
			if t != null:
				var missing := maxf(0.0, t.max_hp - t.hp)
				t.take_damage(240.0 + missing * 0.14, false, true, self)
				arena_ref.spawn_ring_vfx(t.global_position + Vector3(0, 0.5, 0), 2.0, Color("#E04F5F"), 0.35)
		"retribution":
			var c := _find_nearest_enemy(7.5, false)
			if c != null:
				var dmg := 680.0 if c.unit_kind == "creep" else 220.0
				c.take_damage(dmg, false, true, self)
				c.apply_slow(0.35, 2.0)
				arena_ref.spawn_ring_vfx(c.global_position + Vector3(0, 0.5, 0), 1.8, Color("#9B5DE5"), 0.35)
		"inspire":
			apply_atk_spd_buff(0.45, 5.0)
			lifesteal += 0.10
			arena_ref.spawn_ring_vfx(global_position + Vector3(0, 0.4, 0), 2.2, Color("#F2A638"), 0.4)
		"sprint":
			slow_timer = 0.0
			apply_haste(0.45, 5.0)
			arena_ref.spawn_ring_vfx(global_position + Vector3(0, 0.4, 0), 2.0, Color("#4CC9F0"), 0.4)
		"flicker":
			global_position = arena_ref.map_builder.clamp_and_slide(global_position + dir * 7.5, unit_radius)
			arena_ref.spawn_ring_vfx(global_position + Vector3(0, 0.4, 0), 1.8, Color("#F9C74F"), 0.35)
		"shield":
			grant_shield(650.0, 4.0)
			arena_ref.spawn_ring_vfx(global_position + Vector3(0, 0.4, 0), 2.4, Color("#43AA8B"), 0.4)
	return true


func try_regen() -> bool:
	if not is_alive or regen_cooldown > 0.0:
		return false
	regen_cooldown = 25.0
	regen_active_timer = 3.0
	return true


func try_recall() -> bool:
	if not is_alive or stun_timer > 0.0 or recall_channel > 0.0:
		return false
	recall_channel = 3.5
	return true


func _damage_enemies_in_radius(center: Vector3, radius: float, dmg: float, is_magic: bool) -> Array:
	var hit_list: Array = []
	for u in arena_ref.get_enemy_units(team):
		if not is_instance_valid(u) or not u.is_alive:
			continue
		if Vector2(u.global_position.x - center.x, u.global_position.z - center.z).length() <= radius + u.unit_radius:
			u.take_damage(dmg, is_magic, false, self)
			hit_list.append(u)
	return hit_list


func _find_nearest_enemy(max_r: float, heroes_only: bool = false) -> CombatUnit:
	var best: CombatUnit = null
	var best_d := max_r
	for u in arena_ref.get_enemy_units(team):
		if not is_instance_valid(u) or not u.is_alive:
			continue
		if heroes_only and u.unit_kind != "hero":
			continue
		var d := global_position.distance_to(u.global_position)
		var score := d - (1.4 if u.unit_kind == "hero" else 0.0)
		if d <= max_r and score < best_d:
			best_d = score
			best = u
	return best


func take_damage(raw_dmg: float, is_magic: bool, is_true: bool, attacker: CombatUnit) -> float:
	recall_channel = 0.0
	return super.take_damage(raw_dmg, is_magic, is_true, attacker)


func _die(killer: CombatUnit) -> void:
	super._die(killer)
	recall_channel = 0.0
	regen_active_timer = 0.0
	respawn_timer = minf(22.0, 5.0 + float(level) * 1.1)
	visible = false


func _process(delta: float) -> void:
	super._process(delta)
	for slot in [1, 2, 3]:
		if float(skill_cooldowns[slot]) > 0.0:
			skill_cooldowns[slot] = maxf(0.0, float(skill_cooldowns[slot]) - delta)
	if spell_cooldown > 0.0:
		spell_cooldown = maxf(0.0, spell_cooldown - delta)
	if regen_cooldown > 0.0:
		regen_cooldown = maxf(0.0, regen_cooldown - delta)

	if not is_alive:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			is_alive = true
			hp = max_hp
			mana = max_mana
			shield = 0.0
			stun_timer = 0.0
			slow_timer = 0.0
			global_position = spawn_pos
			visible = true
		return

	# Passive Mana regen & Regen spell heal
	mana = minf(max_mana, mana + (6.0 + max_mana * 0.01) * delta)
	if regen_active_timer > 0.0:
		regen_active_timer -= delta
		hp = minf(max_hp, hp + (max_hp * 0.07) * delta)
		mana = minf(max_mana, mana + (max_mana * 0.06) * delta)

	# Fountain rapid heal
	var fountain := ArenaMapBuilder.BLUE_FOUNTAIN_POS if team == TEAM_BLUE else ArenaMapBuilder.RED_FOUNTAIN_POS
	if global_position.distance_to(fountain) <= 5.5:
		hp = minf(max_hp, hp + max_hp * 0.25 * delta)
		mana = minf(max_mana, mana + max_mana * 0.25 * delta)

	# Movement
	var actual_speed := 0.0
	if stun_timer <= 0.0 and move_input.length_squared() > 0.02:
		recall_channel = 0.0
		var dir := Vector3(move_input.x, 0.0, move_input.z).normalized()
		facing_dir = dir
		rotation.y = atan2(dir.x, dir.z)
		actual_speed = get_effective_move_spd()
		var next_pos := global_position + dir * actual_speed * delta
		if arena_ref != null and arena_ref.map_builder != null:
			global_position = arena_ref.map_builder.clamp_and_slide(next_pos, unit_radius)
		else:
			global_position = next_pos

	if recall_channel > 0.0:
		recall_channel -= delta
		if recall_channel <= 0.0:
			global_position = spawn_pos
			hp = max_hp
			mana = max_mana

	if arena_ref != null and arena_ref.map_builder != null:
		is_in_brush = arena_ref.map_builder.is_in_brush(global_position)

	if _rig != null:
		_rig.animate(delta, actual_speed, _attack_anim_timer, _cast_anim_timer)
