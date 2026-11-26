class_name BotAI
extends RefCounted

var hero: HeroUnit
var arena
var difficulty: String = "Normal"
var _waypoints: Array = []
var _wp_idx: int = 0
var _think_timer: float = 0.0
var _shop_timer: float = 2.0
var _desired_move: Vector3 = Vector3.ZERO


func _init(p_hero: HeroUnit, p_arena, p_difficulty: String) -> void:
	hero = p_hero
	arena = p_arena
	difficulty = p_difficulty
	var lane := hero.assigned_lane
	if lane == "JUNGLE" or lane == "ROAM":
		lane = "MID"
	_waypoints = arena.map_builder.get_lane_waypoints(lane, hero.team)
	_wp_idx = 0
	_think_timer = randf_range(0.05, 0.25)


func update(delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if not hero.is_alive:
		hero.move_input = Vector3.ZERO
		return

	_shop_timer -= delta
	if _shop_timer <= 0.0:
		_shop_timer = 3.0
		var next_it := hero.get_next_recommended_item()
		if not next_it.is_empty():
			hero.try_buy_item(str(next_it.get("id", "")))

	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.38 if difficulty == "Easy" else (0.20 if difficulty == "Normal" else 0.12)
		_decide()

	hero.move_input = _desired_move


func _decide() -> void:
	if hero.stun_timer > 0.0:
		_desired_move = Vector3.ZERO
		return

	var hp_ratio := hero.hp / maxf(1.0, hero.max_hp)
	var fountain := ArenaMapBuilder.BLUE_FOUNTAIN_POS if hero.team == CombatUnit.TEAM_BLUE else ArenaMapBuilder.RED_FOUNTAIN_POS

	# Retreat when critically low HP
	if hp_ratio < 0.26:
		var to_f := fountain - hero.global_position
		to_f.y = 0.0
		if to_f.length() > 4.0:
			_desired_move = to_f.normalized()
			if hp_ratio < 0.20 and hero.spell_cooldown <= 0.0 and str(hero.spell_def.get("effect_type", "")) in ["sprint", "flicker", "shield"]:
				hero.try_cast_spell(_desired_move)
		else:
			_desired_move = Vector3.ZERO
		return

	# Check turret danger: back off if inside enemy turret range with no allied minions nearby
	var danger_turret := _find_threatening_enemy_turret()
	if danger_turret != null and not _has_ally_minion_near(danger_turret.global_position, danger_turret.atk_range + 1.0):
		var away := hero.global_position - danger_turret.global_position
		away.y = 0.0
		_desired_move = away.normalized() if away.length() > 0.1 else Vector3(0, 0, 1)
		return

	# Find combat target within awareness radius
	var target := _find_best_target()
	if target != null:
		var to_t := target.global_position - hero.global_position
		to_t.y = 0.0
		var dist := to_t.length()
		var dir := to_t.normalized() if dist > 0.05 else hero.facing_dir

		# Cast skills aggressively based on difficulty
		var cast_chance := 0.35 if difficulty == "Easy" else (0.72 if difficulty == "Normal" else 0.95)
		if target.unit_kind == "hero" and randf() < cast_chance:
			if dist <= 6.5 and float(hero.skill_cooldowns[3]) <= 0.0:
				hero.try_cast_skill(3, dir)
			elif dist <= 8.0 and float(hero.skill_cooldowns[1]) <= 0.0:
				hero.try_cast_skill(1, dir)
			elif dist <= 7.0 and float(hero.skill_cooldowns[2]) <= 0.0:
				hero.try_cast_skill(2, dir)
			if target.hp / maxf(1.0, target.max_hp) < 0.32 and dist <= 6.0:
				hero.try_cast_spell(dir)
		elif target.unit_kind == "minion" and randf() < cast_chance * 0.45 and dist <= 6.5:
			hero.try_cast_skill(1, dir)

		if dist <= hero.atk_range + target.unit_radius * 0.6:
			_desired_move = Vector3.ZERO
			hero.try_basic_attack(target)
		else:
			_desired_move = dir
		return

	# Jungle bot clears nearest alive jungle camp before returning to lane
	if hero.assigned_lane == "JUNGLE":
		var camp := _find_nearest_creep()
		if camp != null:
			var to_c := camp.global_position - hero.global_position
			to_c.y = 0.0
			if to_c.length() <= hero.atk_range + camp.unit_radius:
				_desired_move = Vector3.ZERO
				hero.try_basic_attack(camp)
			else:
				_desired_move = to_c.normalized()
			return

	# March lane waypoints
	if _wp_idx < _waypoints.size():
		var wp: Vector3 = _waypoints[_wp_idx]
		var to_wp := wp - hero.global_position
		to_wp.y = 0.0
		if to_wp.length() < 3.0 and _wp_idx < _waypoints.size() - 1:
			_wp_idx += 1
			wp = _waypoints[_wp_idx]
			to_wp = wp - hero.global_position
			to_wp.y = 0.0
		_desired_move = to_wp.normalized() if to_wp.length() > 0.2 else Vector3.ZERO
	else:
		_desired_move = Vector3.ZERO


func _find_best_target() -> CombatUnit:
	var best: CombatUnit = null
	var best_score := 99999.0
	for u in arena.get_enemy_units(hero.team):
		if not is_instance_valid(u) or not u.is_alive:
			continue
		var d := hero.global_position.distance_to(u.global_position)
		if d > 13.5:
			continue
		var prio := 0.0
		if u.unit_kind == "hero":
			prio = -2.0
		elif u.unit_kind == "minion":
			prio = 0.5
		elif u.unit_kind == "turret" or u.unit_kind == "nexus":
			if not _has_ally_minion_near(u.global_position, 9.5) and u.hp > 450.0:
				continue
			prio = 1.5
		if d + prio < best_score:
			best_score = d + prio
			best = u
	return best


func _find_nearest_creep() -> CombatUnit:
	var best: CombatUnit = null
	var best_d := 22.0
	for c in arena.creeps:
		if not is_instance_valid(c) or not c.is_alive:
			continue
		var d := hero.global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


func _find_threatening_enemy_turret() -> TurretUnit:
	for t in arena.turrets:
		if not is_instance_valid(t) or not t.is_alive or t.team == hero.team:
			continue
		if hero.global_position.distance_to(t.global_position) <= t.atk_range - 0.5:
			return t
	return null


func _has_ally_minion_near(pos: Vector3, rad: float) -> bool:
	for m in arena.minions:
		if is_instance_valid(m) and m.is_alive and m.team == hero.team:
			if m.global_position.distance_to(pos) <= rad:
				return true
	return false
