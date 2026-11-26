extends Node3D

var map_builder: ArenaMapBuilder
var camera: Camera3D
var hud: ArenaHUD

var heroes: Array = []
var minions: Array = []
var turrets: Array = []
var creeps: Array = []
var bot_controllers: Array = []
var _vfx_list: Array = []

var player_hero: HeroUnit = null
var blue_nexus: TurretUnit = null
var red_nexus: TurretUnit = null

var match_time: float = 0.0
var blue_kills: int = 0
var red_kills: int = 0
var _wave_timer: float = 25.0   # First minion wave spawns after 3 seconds
var _gold_tick_timer: float = 0.0
var _match_ended: bool = false
var _difficulty: String = "Normal"


func _ready() -> void:
	_setup_environment_and_camera()
	_setup_map_and_objectives()
	_spawn_teams()
	_setup_hud()


func _setup_environment_and_camera() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#08101E")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#607EB8")
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-52, -32, 0)
	dl.light_energy = 1.45
	dl.light_color = Color("#FFF7E6")
	add_child(dl)

	camera = Camera3D.new()
	camera.fov = 48.0
	camera.position = ArenaMapBuilder.BLUE_FOUNTAIN_POS + Vector3(0.0, 18.5, 12.5)
	camera.look_at_from_position(camera.position, ArenaMapBuilder.BLUE_FOUNTAIN_POS, Vector3.UP)
	add_child(camera)


func _setup_map_and_objectives() -> void:
	map_builder = ArenaMapBuilder.new()
	add_child(map_builder)
	map_builder.build_map()

	for spec in map_builder.turret_specs:
		var t := TurretUnit.new()
		add_child(t)
		t.setup_turret(self, int(spec["team"]), str(spec["lane"]), str(spec["tier"]), spec["pos"], float(spec["hp"]), false)
		t.unit_killed.connect(_on_unit_killed)
		turrets.append(t)

	blue_nexus = TurretUnit.new()
	add_child(blue_nexus)
	blue_nexus.setup_turret(self, CombatUnit.TEAM_BLUE, "BASE", "Nexus", ArenaMapBuilder.BLUE_BASE_POS, 6500.0, true)
	blue_nexus.unit_killed.connect(_on_unit_killed)
	turrets.append(blue_nexus)

	red_nexus = TurretUnit.new()
	add_child(red_nexus)
	red_nexus.setup_turret(self, CombatUnit.TEAM_RED, "BASE", "Nexus", ArenaMapBuilder.RED_BASE_POS, 6500.0, true)
	red_nexus.unit_killed.connect(_on_unit_killed)
	turrets.append(red_nexus)

	for c_spec in map_builder.jungle_specs:
		var c := JungleCreep.new()
		add_child(c)
		c.setup_creep(self, c_spec)
		c.unit_killed.connect(_on_unit_killed)
		creeps.append(c)


func _spawn_teams() -> void:
	var cfg: Dictionary = SceneRouter.pending_match_config
	_difficulty = str(cfg.get("difficulty", "Normal"))
	var p_hero_id := str(cfg.get("player_hero_id", "kael"))
	var p_skin_id := str(cfg.get("player_skin_id", p_hero_id + "_classic"))
	var p_lane := str(cfg.get("player_lane", "MID"))
	var p_prep := GameData.get_preparation(p_hero_id)

	player_hero = HeroUnit.new()
	add_child(player_hero)
	player_hero.setup_hero(self, CombatUnit.TEAM_BLUE, p_hero_id, p_skin_id, p_lane, true, p_prep)
	player_hero.unit_killed.connect(_on_unit_killed)
	heroes.append(player_hero)

	var ally_bots: Array = cfg.get("ally_bots", [])
	if ally_bots.is_empty():
		ally_bots = _default_ally_bots(p_hero_id)
	for ab in ally_bots:
		var hid := str(ab["hero_id"])
		var h := HeroUnit.new()
		add_child(h)
		h.setup_hero(self, CombatUnit.TEAM_BLUE, hid, str(ab.get("skin_id", hid + "_classic")), str(ab.get("lane", "MID")), false, GameData.get_preparation(hid))
		h.unit_killed.connect(_on_unit_killed)
		heroes.append(h)
		bot_controllers.append(BotAI.new(h, self, _difficulty))

	var enemy_bots: Array = cfg.get("enemy_bots", [])
	if enemy_bots.is_empty():
		enemy_bots = _default_enemy_bots()
	for eb in enemy_bots:
		var hid := str(eb["hero_id"])
		var h := HeroUnit.new()
		add_child(h)
		h.setup_hero(self, CombatUnit.TEAM_RED, hid, str(eb.get("skin_id", hid + "_classic")), str(eb.get("lane", "MID")), false, GameData.get_preparation(hid))
		h.unit_killed.connect(_on_unit_killed)
		heroes.append(h)
		bot_controllers.append(BotAI.new(h, self, _difficulty))


func _default_ally_bots(exclude_id: String) -> Array:
	var lanes := {"aegis": "ROAM", "kael": "TOP", "lyra": "MID", "vex": "BOT", "nyx": "JUNGLE"}
	var out: Array = []
	for hid in lanes.keys():
		if hid != exclude_id:
			out.append({"hero_id": hid, "skin_id": hid + "_classic", "lane": lanes[hid]})
	return out


func _default_enemy_bots() -> Array:
	return [
		{"hero_id": "aegis", "skin_id": "aegis_classic", "lane": "ROAM"},
		{"hero_id": "kael", "skin_id": "kael_classic", "lane": "TOP"},
		{"hero_id": "lyra", "skin_id": "lyra_classic", "lane": "MID"},
		{"hero_id": "vex", "skin_id": "vex_classic", "lane": "BOT"},
		{"hero_id": "nyx", "skin_id": "nyx_classic", "lane": "JUNGLE"}
	]


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = ArenaHUD.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)
	hud.setup_hud(self)


func _process(delta: float) -> void:
	if _match_ended:
		return

	match_time += delta

	# Camera tracks player hero smoothly
	if player_hero != null and camera != null:
		var target_cam_pos := player_hero.global_position + Vector3(0.0, 18.5, 12.5)
		camera.position = camera.position.lerp(target_cam_pos, minf(1.0, delta * 8.0))
		camera.look_at(camera.position - Vector3(0.0, 18.5, 12.5), Vector3.UP)

	# Passive Gold trickle (+4 Gold / sec)
	_gold_tick_timer += delta
	if _gold_tick_timer >= 1.0:
		_gold_tick_timer -= 1.0
		for h in heroes:
			if is_instance_valid(h):
				h.gain_gold(4)

	# Periodic Minion Waves every 28s
	_wave_timer += delta
	if _wave_timer >= 28.0:
		_wave_timer = 0.0
		_spawn_minion_waves()

	# Update AI controllers
	for ai in bot_controllers:
		ai.update(delta)

	# Update transient VFX rings
	var keep_vfx: Array = []
	for v in _vfx_list:
		v["timer"] = float(v["timer"]) + delta
		var dur := float(v["duration"])
		var node: MeshInstance3D = v["node"]
		if float(v["timer"]) >= dur or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
		else:
			var t := float(v["timer"]) / dur
			node.scale = Vector3.ONE * lerpf(0.35, 1.15, t)
			keep_vfx.append(v)
	_vfx_list = keep_vfx


func _spawn_minion_waves() -> void:
	for lane in ["TOP", "MID", "BOT"]:
		for t_idx in [CombatUnit.TEAM_BLUE, CombatUnit.TEAM_RED]:
			var wps := map_builder.get_lane_waypoints(lane, t_idx)
			for i in range(3):
				var is_ranged := (i == 2)
				var m := MinionUnit.new()
				add_child(m)
				m.setup_minion(self, t_idx, wps, is_ranged)
				m.global_position += Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
				m.unit_killed.connect(_on_unit_killed)
				minions.append(m)


func _on_unit_killed(victim: CombatUnit, killer: CombatUnit) -> void:
	if _match_ended:
		return

	if victim.unit_kind == "nexus":
		var winner := CombatUnit.TEAM_RED if victim.team == CombatUnit.TEAM_BLUE else CombatUnit.TEAM_BLUE
		finish_match(winner)
		return

	if victim.unit_kind == "turret":
		victim.visible = false
		_award_team_gold(CombatUnit.TEAM_BLUE if victim.team == CombatUnit.TEAM_RED else CombatUnit.TEAM_RED, 160)
		return

	if victim.unit_kind == "hero":
		if victim.team == CombatUnit.TEAM_BLUE:
			red_kills += 1
		else:
			blue_kills += 1
		if killer != null and killer is HeroUnit:
			killer.gain_gold(260)
			killer.gain_exp(210)
		return

	if victim.unit_kind == "minion":
		minions.erase(victim)
		if killer != null and killer is HeroUnit:
			killer.gain_gold(victim.reward_gold)
		# Grant EXP to nearby opposing heroes
		var opp_team := CombatUnit.TEAM_RED if victim.team == CombatUnit.TEAM_BLUE else CombatUnit.TEAM_BLUE
		for h in heroes:
			if is_instance_valid(h) and h.is_alive and h.team == opp_team:
				if h.global_position.distance_to(victim.global_position) <= 13.0:
					h.gain_exp(victim.reward_xp)
					if killer == null or not (killer is HeroUnit):
						h.gain_gold(16)
		victim.queue_free()
		return

	if victim.unit_kind == "creep":
		if killer != null and killer is HeroUnit:
			killer.gain_gold(victim.reward_gold)
			killer.gain_exp(victim.reward_xp)
			killer.heal(killer.max_hp * 0.14)


func _award_team_gold(team_id: int, amount: int) -> void:
	for h in heroes:
		if is_instance_valid(h) and h.team == team_id:
			h.gain_gold(amount)


func notify_hero_damaged_hero(attacker: CombatUnit, victim: CombatUnit) -> void:
	for t in turrets:
		if is_instance_valid(t) and t.is_alive and t.team == victim.team:
			t.alert_hero_aggro(attacker)


func spawn_damage_popup(world_pos: Vector3, amount: int, col: Color, prefix: String = "") -> void:
	if hud != null:
		hud.add_damage_popup(world_pos, amount, col, prefix)


func spawn_ring_vfx(pos: Vector3, radius: float, col: Color, duration: float = 0.35) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(0.1, radius * 0.72)
	tm.outer_radius = radius
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
	_vfx_list.append({"node": mi, "timer": 0.0, "duration": duration})


func get_all_units() -> Array:
	var out: Array = []
	out.append_array(heroes)
	out.append_array(minions)
	out.append_array(turrets)
	out.append_array(creeps)
	return out


func get_enemy_units(my_team: int) -> Array:
	var out: Array = []
	for h in heroes:
		if is_instance_valid(h) and h.is_alive and h.team != my_team:
			out.append(h)
	for m in minions:
		if is_instance_valid(m) and m.is_alive and m.team != my_team:
			out.append(m)
	for t in turrets:
		if is_instance_valid(t) and t.is_alive and t.team != my_team:
			out.append(t)
	for c in creeps:
		if is_instance_valid(c) and c.is_alive and c.team != my_team:
			out.append(c)
	return out


func finish_match(winning_team: int) -> void:
	if _match_ended:
		return
	_match_ended = true

	var scoreboard: Array = []
	var best_blue_score := -9999.0
	var mvp_player := false
	var mvp_name := ""

	for h in heroes:
		if not is_instance_valid(h):
			continue
		var perf := float(h.kills * 3 + h.assists * 2 - h.deaths * 2) + float(h.damage_dealt) / 10000.0
		if h.team == winning_team and perf > best_blue_score:
			best_blue_score = perf
			mvp_name = h.unit_name
			mvp_player = h.is_player
		scoreboard.append({
			"name": h.unit_name,
			"hero_id": h.hero_id,
			"role": h.role,
			"team": h.team,
			"is_player": h.is_player,
			"kills": h.kills,
			"deaths": h.deaths,
			"assists": h.assists,
			"gold": h.gold,
			"damage_dealt": h.damage_dealt
		})

	var player_win := (winning_team == CombatUnit.TEAM_BLUE)
	var report := {
		"mode": "VS_AI_5V5",
		"difficulty": _difficulty,
		"hero_id": player_hero.hero_id if player_hero != null else "kael",
		"skin_id": player_hero.skin_id if player_hero != null else "kael_classic",
		"result": "WIN" if player_win else "LOSS",
		"kills": player_hero.kills if player_hero != null else 0,
		"deaths": player_hero.deaths if player_hero != null else 0,
		"assists": player_hero.assists if player_hero != null else 0,
		"gold": player_hero.gold if player_hero != null else 0,
		"damage_dealt": player_hero.damage_dealt if player_hero != null else 0,
		"duration_sec": maxi(1, int(round(match_time))),
		"mvp": mvp_player,
		"mvp_name": mvp_name,
		"blue_kills": blue_kills,
		"red_kills": red_kills,
		"scoreboard": scoreboard
	}
	SceneRouter.goto_post_match(report)
