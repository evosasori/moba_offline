class_name CombatUnit
extends Node3D

signal unit_killed(victim: CombatUnit, killer: CombatUnit)
signal damage_taken_event(victim: CombatUnit, attacker: CombatUnit, amount: int)

const TEAM_BLUE := 0
const TEAM_RED := 1
const TEAM_NEUTRAL := 2

var unit_name: String = "Unit"
var unit_kind: String = "unit"   # hero | minion | turret | nexus | creep
var team: int = TEAM_BLUE
var is_player: bool = false
var is_alive: bool = true

var level: int = 1
var hp: float = 1000.0
var max_hp: float = 1000.0
var mana: float = 400.0
var max_mana: float = 400.0
var shield: float = 0.0
var shield_timer: float = 0.0

var phys_atk: float = 100.0
var magic_pwr: float = 0.0
var armor: float = 20.0
var magic_res: float = 15.0
var move_spd: float = 6.5
var atk_spd: float = 1.0
var atk_range: float = 2.5
var cdr: float = 0.0
var lifesteal: float = 0.0
var unit_radius: float = 0.9

var kills: int = 0
var deaths: int = 0
var assists: int = 0
var damage_dealt: int = 0

var stun_timer: float = 0.0
var slow_timer: float = 0.0
var slow_factor: float = 0.0
var haste_timer: float = 0.0
var haste_factor: float = 0.0
var atk_spd_buff_timer: float = 0.0
var atk_spd_buff_val: float = 0.0
var respawn_timer: float = 0.0

var last_attacker: CombatUnit = null
var last_hit_time: float = -999.0
var recent_assisters: Dictionary = {}

var arena_ref = null
var _attack_cd: float = 0.0
var _attack_anim_timer: float = 0.0
var _cast_anim_timer: float = 0.0


func _process(delta: float) -> void:
	if shield_timer > 0.0:
		shield_timer -= delta
		if shield_timer <= 0.0:
			shield = 0.0
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
	if haste_timer > 0.0:
		haste_timer = maxf(0.0, haste_timer - delta)
	if atk_spd_buff_timer > 0.0:
		atk_spd_buff_timer = maxf(0.0, atk_spd_buff_timer - delta)
	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	if _cast_anim_timer > 0.0:
		_cast_anim_timer = maxf(0.0, _cast_anim_timer - delta)


func get_effective_move_spd() -> float:
	var mul := 1.0
	if slow_timer > 0.0:
		mul -= slow_factor
	if haste_timer > 0.0:
		mul += haste_factor
	return maxf(1.5, move_spd * mul)


func get_effective_atk_spd() -> float:
	var bonus := atk_spd_buff_val if atk_spd_buff_timer > 0.0 else 0.0
	return maxf(0.35, atk_spd * (1.0 + bonus))


func take_damage(raw_dmg: float, is_magic: bool, is_true: bool, attacker: CombatUnit) -> float:
	if not is_alive:
		return 0.0
	var dmg := raw_dmg
	if not is_true:
		var def := magic_res if is_magic else armor
		dmg = raw_dmg * (100.0 / (100.0 + maxf(0.0, def)))
	dmg = maxf(1.0, dmg)

	if attacker != null and is_instance_valid(attacker):
		attacker.damage_dealt += int(round(dmg))
		last_attacker = attacker
		last_hit_time = arena_ref.match_time if arena_ref != null else 0.0
		if attacker.unit_kind == "hero":
			recent_assisters[attacker.get_instance_id()] = {"unit": attacker, "time": last_hit_time}
		if attacker.lifesteal > 0.0 and not is_true:
			attacker.heal(dmg * attacker.lifesteal)

		# Classic MOBA Turret Aggro Rule: attacking allied hero under allied turret pulls turret aggro!
		if unit_kind == "hero" and attacker.unit_kind == "hero" and arena_ref != null:
			arena_ref.notify_hero_damaged_hero(attacker, self)

	var remaining := dmg
	if shield > 0.0:
		var absorbed := minf(shield, remaining)
		shield -= absorbed
		remaining -= absorbed

	hp -= remaining
	emit_signal("damage_taken_event", self, attacker, int(round(dmg)))
	if arena_ref != null:
		var col := Color("#4CC9F0") if is_magic else (Color("#FFFFFF") if is_true else Color("#FF7B54"))
		arena_ref.spawn_damage_popup(global_position + Vector3(0, 2.2, 0), int(round(dmg)), col)

	if hp <= 0.0:
		hp = 0.0
		_die(attacker)
	return dmg


func heal(amount: float) -> void:
	if not is_alive or amount <= 0.0:
		return
	var prev := hp
	hp = minf(max_hp, hp + amount)
	var gained := int(round(hp - prev))
	if gained > 5 and arena_ref != null:
		arena_ref.spawn_damage_popup(global_position + Vector3(0, 2.2, 0), gained, Color("#3CD485"), "+")


func grant_shield(amount: float, duration: float) -> void:
	shield = maxf(shield, amount)
	shield_timer = maxf(shield_timer, duration)


func apply_stun(duration: float) -> void:
	stun_timer = maxf(stun_timer, duration)


func apply_slow(factor: float, duration: float) -> void:
	slow_factor = maxf(slow_factor, clampf(factor, 0.0, 0.75))
	slow_timer = maxf(slow_timer, duration)


func apply_haste(factor: float, duration: float) -> void:
	haste_factor = maxf(haste_factor, factor)
	haste_timer = maxf(haste_timer, duration)


func apply_atk_spd_buff(val: float, duration: float) -> void:
	atk_spd_buff_val = maxf(atk_spd_buff_val, val)
	atk_spd_buff_timer = maxf(atk_spd_buff_timer, duration)


func _die(killer: CombatUnit) -> void:
	if not is_alive:
		return
	is_alive = false
	deaths += 1
	if killer != null and is_instance_valid(killer) and unit_kind == "hero":
		killer.kills += 1
	var now: float = arena_ref.match_time if arena_ref != null else 0.0
	for k in recent_assisters.keys():
		var info: Dictionary = recent_assisters[k]
		var au: CombatUnit = info.get("unit")
		if au != null and is_instance_valid(au) and au != killer and (now - float(info.get("time", 0.0))) <= 10.0:
			if unit_kind == "hero":
				au.assists += 1
	emit_signal("unit_killed", self, killer)
