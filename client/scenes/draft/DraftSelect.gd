extends Control

var _player_hero_id: String = "kael"
var _player_skin_id: String = "kael_classic"
var _difficulty: String = "Normal"

var _preview_pivot: Node3D
var _preview_rig: HeroMeshFactory

var _blue_team_box: VBoxContainer
var _red_team_box: VBoxContainer
var _hero_grid: GridContainer
var _skin_strip: HBoxContainer
var _lbl_selected: Label
var _btn_preset: Button
var _btn_emblem: Button
var _btn_spell: Button


func _ready() -> void:
	_difficulty = str(SceneRouter.pending_match_config.get("difficulty", "Normal"))
	_player_hero_id = str(GameData.profile.get("showcase_hero_id", "kael"))
	if not GameData.is_hero_owned(_player_hero_id) and not GameData.owned_heroes.is_empty():
		_player_hero_id = str(GameData.owned_heroes[0])
	_player_skin_id = str(GameData.profile.get("showcase_skin_id", _player_hero_id + "_classic"))
	if not GameData.is_skin_owned(_player_skin_id):
		_player_skin_id = _player_hero_id + "_classic"

	_build_ui()
	_refresh_all()


func _process(delta: float) -> void:
	if _preview_rig != null:
		_preview_rig.animate(delta, 0.0, 0.0, 0.0)
	if _preview_pivot != null:
		_preview_pivot.rotation.y += delta * 0.35


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeFactory.NAVY_DEEP
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 18
	root.offset_top = 14
	root.offset_right = -18
	root.offset_bottom = -14
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# Header
	var header := HBoxContainer.new()
	root.add_child(header)

	var back_btn := Button.new()
	back_btn.text = "← Lobby"
	back_btn.custom_minimum_size = Vector2(120, 44)
	UIThemeFactory.style_button(back_btn)
	back_btn.pressed.connect(func() -> void: SceneRouter.goto_lobby())
	header.add_child(back_btn)

	var title := Label.new()
	title.text = "5V5 OFFLINE DRAFT · VS A.I. (%s)" % _difficulty.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	header.add_child(title)

	var filler := Control.new()
	filler.custom_minimum_size = Vector2(120, 44)
	header.add_child(filler)

	# Main 3-column layout
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root.add_child(cols)

	# Blue Team
	var blue_panel := PanelContainer.new()
	blue_panel.custom_minimum_size = Vector2(250, 0)
	UIThemeFactory.style_panel(blue_panel, UIThemeFactory.NAVY_CARD, UIThemeFactory.CYAN, 2, 12)
	cols.add_child(blue_panel)
	_blue_team_box = VBoxContainer.new()
	_blue_team_box.add_theme_constant_override("separation", 8)
	blue_panel.add_child(_blue_team_box)

	# Center stage (3D preview + hero grid + skins)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 8)
	cols.add_child(center)

	var preview_panel := PanelContainer.new()
	preview_panel.custom_minimum_size = Vector2(0, 230)
	UIThemeFactory.style_panel(preview_panel, Color("#0A1328"), UIThemeFactory.GOLD, 1, 12)
	center.add_child(preview_panel)

	var svc := SubViewportContainer.new()
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	preview_panel.add_child(svc)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0A1328")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5472B8")
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.85, 4.1)
	cam.look_at_from_position(cam.position, Vector3(0, 1.05, 0), Vector3.UP)
	vp.add_child(cam)

	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-35, -30, 0)
	dl.light_energy = 1.6
	vp.add_child(dl)

	_preview_pivot = Node3D.new()
	vp.add_child(_preview_pivot)

	_lbl_selected = Label.new()
	_lbl_selected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_selected.add_theme_font_size_override("font_size", 17)
	_lbl_selected.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	center.add_child(_lbl_selected)

	_hero_grid = GridContainer.new()
	_hero_grid.columns = 5
	_hero_grid.add_theme_constant_override("h_separation", 8)
	_hero_grid.add_theme_constant_override("v_separation", 8)
	center.add_child(_hero_grid)

	_skin_strip = HBoxContainer.new()
	_skin_strip.add_theme_constant_override("separation", 8)
	center.add_child(_skin_strip)

	# Red Team
	var red_panel := PanelContainer.new()
	red_panel.custom_minimum_size = Vector2(250, 0)
	UIThemeFactory.style_panel(red_panel, UIThemeFactory.NAVY_CARD, UIThemeFactory.DANGER, 2, 12)
	cols.add_child(red_panel)
	_red_team_box = VBoxContainer.new()
	_red_team_box.add_theme_constant_override("separation", 8)
	red_panel.add_child(_red_team_box)

	# Bottom Quick-Prep & Lock In Bar
	var bottom := PanelContainer.new()
	UIThemeFactory.style_panel(bottom, UIThemeFactory.NAVY_CARD, UIThemeFactory.GOLD, 1, 12)
	root.add_child(bottom)

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 10)
	bottom.add_child(bot_hb)

	_btn_preset = Button.new()
	_btn_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_preset.custom_minimum_size = Vector2(0, 52)
	UIThemeFactory.style_button(_btn_preset)
	_btn_preset.pressed.connect(_cycle_build_preset)
	bot_hb.add_child(_btn_preset)

	_btn_emblem = Button.new()
	_btn_emblem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_emblem.custom_minimum_size = Vector2(0, 52)
	UIThemeFactory.style_button(_btn_emblem)
	_btn_emblem.pressed.connect(_cycle_emblem)
	bot_hb.add_child(_btn_emblem)

	_btn_spell = Button.new()
	_btn_spell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_spell.custom_minimum_size = Vector2(0, 52)
	UIThemeFactory.style_button(_btn_spell)
	_btn_spell.pressed.connect(_cycle_spell)
	bot_hb.add_child(_btn_spell)

	var start_btn := Button.new()
	start_btn.text = "LOCK IN & START MATCH"
	start_btn.custom_minimum_size = Vector2(270, 56)
	UIThemeFactory.style_gold_cta(start_btn)
	start_btn.add_theme_font_size_override("font_size", 18)
	start_btn.pressed.connect(_start_match)
	bot_hb.add_child(start_btn)


func _build_team_assignments() -> Dictionary:
	var all_ids := ["aegis", "kael", "lyra", "vex", "nyx"]
	var lane_for_hero := {
		"aegis": "ROAM",
		"kael": "TOP",
		"lyra": "MID",
		"vex": "BOT",
		"nyx": "JUNGLE"
	}

	var ally_bots: Array = []
	for hid in all_ids:
		if hid == _player_hero_id:
			continue
		ally_bots.append({
			"hero_id": hid,
			"skin_id": hid + "_classic",
			"lane": lane_for_hero.get(hid, "MID")
		})

	var enemy_bots: Array = []
	for hid in all_ids:
		enemy_bots.append({
			"hero_id": hid,
			"skin_id": hid + "_classic",
			"lane": lane_for_hero.get(hid, "MID")
		})

	return {
		"player_lane": lane_for_hero.get(_player_hero_id, "MID"),
		"ally_bots": ally_bots,
		"enemy_bots": enemy_bots
	}


func _refresh_all() -> void:
	for c in _preview_pivot.get_children():
		c.queue_free()
	var skin := GameData.get_skin(_player_skin_id)
	var hero := GameData.get_hero(_player_hero_id)
	_preview_rig = HeroMeshFactory.build(_player_hero_id, skin)
	_preview_pivot.add_child(_preview_rig)
	_lbl_selected.text = "%s (%s · %s) — Skin: %s" % [
		str(hero.get("name", _player_hero_id)),
		str(hero.get("role", "")),
		str(hero.get("lane", "")),
		str(skin.get("name", "Classic"))
	]

	# Hero Grid
	for c in _hero_grid.get_children():
		c.queue_free()
	for h in GameData.heroes:
		var hid := str(h.get("id", ""))
		var owned := GameData.is_hero_owned(hid)
		var hb := Button.new()
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.custom_minimum_size = Vector2(0, 54)
		hb.disabled = not owned
		hb.text = "%s\n(%s)" % [str(h.get("name", "")), str(h.get("role", "")) if owned else "Locked"]
		UIThemeFactory.style_tab_button(hb, hid == _player_hero_id)
		hb.pressed.connect(func() -> void:
			_player_hero_id = hid
			_player_skin_id = hid + "_classic"
			_refresh_all()
		)
		_hero_grid.add_child(hb)

	# Skin Strip
	for c in _skin_strip.get_children():
		c.queue_free()
	for s in GameData.get_skins_for_hero(_player_hero_id):
		var sid := str(s.get("id", ""))
		var owned_sk := GameData.is_skin_owned(sid)
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 42)
		sb.disabled = not owned_sk
		sb.text = "%s (%s)" % [str(s.get("name", "")), str(s.get("tier", ""))] if owned_sk else "%s (Locked)" % str(s.get("name", ""))
		UIThemeFactory.style_tab_button(sb, sid == _player_skin_id)
		sb.pressed.connect(func() -> void:
			_player_skin_id = sid
			_refresh_all()
		)
		_skin_strip.add_child(sb)

	# Team Rosters
	var teams := _build_team_assignments()
	for c in _blue_team_box.get_children():
		c.queue_free()
	var b_hdr := Label.new()
	b_hdr.text = "BLUE TEAM (ALLY)"
	b_hdr.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	b_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blue_team_box.add_child(b_hdr)

	_add_roster_slot(_blue_team_box, str(GameData.profile.get("nickname", "TYR")) + " (YOU)", _player_hero_id, str(teams["player_lane"]), true)
	for ab in teams["ally_bots"]:
		_add_roster_slot(_blue_team_box, "Ally AI", str(ab["hero_id"]), str(ab["lane"]), false)

	for c in _red_team_box.get_children():
		c.queue_free()
	var r_hdr := Label.new()
	r_hdr.text = "RED TEAM (BOT %s)" % _difficulty.to_upper()
	r_hdr.add_theme_color_override("font_color", UIThemeFactory.DANGER)
	r_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_red_team_box.add_child(r_hdr)
	for eb in teams["enemy_bots"]:
		_add_roster_slot(_red_team_box, "Enemy AI", str(eb["hero_id"]), str(eb["lane"]), false)

	# Prep Buttons
	var prep := GameData.get_preparation(_player_hero_id)
	var builds: Array = prep.get("builds", [])
	var b_idx := int(prep.get("active_build_idx", 0))
	var b_name := str(builds[b_idx].get("name", "Default")) if b_idx < builds.size() else "Default"
	var emb := GameData.get_emblem(str(prep.get("emblem_id", "common")))
	var sp := GameData.get_spell(str(prep.get("spell_id", "execute")))
	_btn_preset.text = "Build: %s (Tap)" % b_name
	_btn_emblem.text = "Emblem: %s" % str(emb.get("name", "Common"))
	_btn_spell.text = "Spell: %s" % str(sp.get("name", "Execute"))


func _add_roster_slot(parent: VBoxContainer, tag: String, hero_id: String, lane: String, highlight: bool) -> void:
	var h := GameData.get_hero(hero_id)
	var pc := PanelContainer.new()
	UIThemeFactory.style_panel(pc, UIThemeFactory.NAVY_PANEL if highlight else UIThemeFactory.NAVY_DEEP, UIThemeFactory.GOLD_BRIGHT if highlight else Color("#2C3E6B"), 2 if highlight else 1, 8)
	var lbl := Label.new()
	lbl.text = "%s\n%s · %s (%s)" % [tag, str(h.get("name", hero_id)), str(h.get("role", "")), lane]
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT if highlight else UIThemeFactory.TEXT_LIGHT)
	pc.add_child(lbl)
	parent.add_child(pc)


func _cycle_build_preset() -> void:
	var prep := GameData.get_preparation(_player_hero_id)
	var builds: Array = prep.get("builds", [])
	if builds.is_empty():
		return
	prep["active_build_idx"] = (int(prep.get("active_build_idx", 0)) + 1) % builds.size()
	GameData.save_preparation(_player_hero_id, prep)
	_refresh_all()


func _cycle_emblem() -> void:
	var prep := GameData.get_preparation(_player_hero_id)
	var cur := str(prep.get("emblem_id", "common"))
	var idx := 0
	for i in range(GameData.emblems.size()):
		if str(GameData.emblems[i].get("id", "")) == cur:
			idx = i
			break
	var nxt: Dictionary = GameData.emblems[(idx + 1) % GameData.emblems.size()]
	prep["emblem_id"] = str(nxt.get("id", "common"))
	var tal: Dictionary = nxt.get("talents", {})
	prep["talent1_id"] = str(tal.get("tier1", [{}])[0].get("id", ""))
	prep["talent2_id"] = str(tal.get("tier2", [{}])[0].get("id", ""))
	prep["talent3_id"] = str(tal.get("tier3", [{}])[0].get("id", ""))
	GameData.save_preparation(_player_hero_id, prep)
	_refresh_all()


func _cycle_spell() -> void:
	var prep := GameData.get_preparation(_player_hero_id)
	var cur := str(prep.get("spell_id", "execute"))
	var idx := 0
	for i in range(GameData.spells.size()):
		if str(GameData.spells[i].get("id", "")) == cur:
			idx = i
			break
	var nxt: Dictionary = GameData.spells[(idx + 1) % GameData.spells.size()]
	prep["spell_id"] = str(nxt.get("id", "execute"))
	GameData.save_preparation(_player_hero_id, prep)
	_refresh_all()


func _start_match() -> void:
	var teams := _build_team_assignments()
	var config := {
		"player_hero_id": _player_hero_id,
		"player_skin_id": _player_skin_id,
		"player_lane": teams["player_lane"],
		"difficulty": _difficulty,
		"ally_bots": teams["ally_bots"],
		"enemy_bots": teams["enemy_bots"]
	}
	SceneRouter.goto_arena(config)
