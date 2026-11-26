extends Control


func _ready() -> void:
	var report: Dictionary = SceneRouter.last_match_report
	if report.is_empty():
		report = {
			"mode": "VS_AI_5V5",
			"difficulty": "Normal",
			"hero_id": "kael",
			"skin_id": "kael_classic",
			"result": "WIN",
			"kills": 0,
			"deaths": 0,
			"assists": 0,
			"gold": 500,
			"damage_dealt": 0,
			"duration_sec": 60,
			"mvp": false,
			"blue_kills": 0,
			"red_kills": 0,
			"scoreboard": []
		}

	var reward := GameData.record_match({
		"mode": str(report.get("mode", "VS_AI_5V5")),
		"difficulty": str(report.get("difficulty", "Normal")),
		"hero_id": str(report.get("hero_id", "kael")),
		"skin_id": str(report.get("skin_id", "kael_classic")),
		"result": str(report.get("result", "WIN")),
		"kills": int(report.get("kills", 0)),
		"deaths": int(report.get("deaths", 0)),
		"assists": int(report.get("assists", 0)),
		"gold": int(report.get("gold", 0)),
		"damage_dealt": int(report.get("damage_dealt", 0)),
		"duration_sec": int(report.get("duration_sec", 60)),
		"mvp": bool(report.get("mvp", false))
	})

	_build_ui(report, reward)


func _build_ui(report: Dictionary, reward: Dictionary) -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeFactory.NAVY_DEEP
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 34
	root.offset_top = 20
	root.offset_right = -34
	root.offset_bottom = -20
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var is_win := str(report.get("result", "WIN")) == "WIN"
	var title := Label.new()
	title.text = "VICTORY!" if is_win else "DEFEAT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT if is_win else UIThemeFactory.DANGER)
	root.add_child(title)

	var sub := Label.new()
	sub.text = "Score: BLUE %d vs %d RED  ·  Duration: %ds  ·  MVP: %s" % [
		int(report.get("blue_kills", 0)),
		int(report.get("red_kills", 0)),
		int(report.get("duration_sec", 0)),
		str(report.get("mvp_name", "-"))
	]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	root.add_child(sub)

	# Reward Banner
	var rew_pc := PanelContainer.new()
	UIThemeFactory.style_panel(rew_pc, UIThemeFactory.NAVY_CARD, UIThemeFactory.GOLD, 2, 12)
	root.add_child(rew_pc)
	var rew_lbl := Label.new()
	rew_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rew_lbl.text = "REWARDS:  +%d BP   |   +%d XP   |   +%d Tickets   %s" % [
		int(reward.get("bp_gained", 0)),
		int(reward.get("xp_gained", 0)),
		int(reward.get("tickets_gained", 0)),
		"  ★ LEVEL UP!" if bool(reward.get("leveled_up", false)) else ""
	]
	rew_lbl.add_theme_font_size_override("font_size", 18)
	rew_lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	rew_pc.add_child(rew_lbl)

	# Scoreboard columns (Blue vs Red)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root.add_child(cols)

	var blue_pc := PanelContainer.new()
	blue_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeFactory.style_panel(blue_pc, UIThemeFactory.NAVY_CARD, UIThemeFactory.CYAN, 2, 12)
	cols.add_child(blue_pc)
	var blue_vb := VBoxContainer.new()
	blue_vb.add_theme_constant_override("separation", 6)
	blue_pc.add_child(blue_vb)
	var bh := Label.new()
	bh.text = "BLUE TEAM (ALLY)"
	bh.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	blue_vb.add_child(bh)

	var red_pc := PanelContainer.new()
	red_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeFactory.style_panel(red_pc, UIThemeFactory.NAVY_CARD, UIThemeFactory.DANGER, 2, 12)
	cols.add_child(red_pc)
	var red_vb := VBoxContainer.new()
	red_vb.add_theme_constant_override("separation", 6)
	red_pc.add_child(red_vb)
	var rh := Label.new()
	rh.text = "RED TEAM (BOT)"
	rh.add_theme_color_override("font_color", UIThemeFactory.DANGER)
	red_vb.add_child(rh)

	for row in report.get("scoreboard", []):
		var lbl := Label.new()
		var h_def := GameData.get_hero(str(row.get("hero_id", "")))
		var mark := " (YOU)" if bool(row.get("is_player", false)) else ""
		lbl.text = "%s%s [%s]   K/D/A: %d/%d/%d   Gold: %d   DMG: %d" % [
			str(row.get("name", "")),
			mark,
			str(h_def.get("name", row.get("hero_id", ""))),
			int(row.get("kills", 0)),
			int(row.get("deaths", 0)),
			int(row.get("assists", 0)),
			int(row.get("gold", 0)),
			int(row.get("damage_dealt", 0))
		]
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT if bool(row.get("is_player", false)) else UIThemeFactory.TEXT_LIGHT)
		if int(row.get("team", 0)) == CombatUnit.TEAM_BLUE:
			blue_vb.add_child(lbl)
		else:
			red_vb.add_child(lbl)

	# Bottom Actions
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 18)
	root.add_child(bot)

	var lobby_btn := Button.new()
	lobby_btn.text = "RETURN TO LOBBY"
	lobby_btn.custom_minimum_size = Vector2(240, 58)
	UIThemeFactory.style_gold_cta(lobby_btn)
	lobby_btn.add_theme_font_size_override("font_size", 18)
	lobby_btn.pressed.connect(func() -> void: SceneRouter.goto_lobby())
	bot.add_child(lobby_btn)

	var again_btn := Button.new()
	again_btn.text = "PLAY AGAIN"
	again_btn.custom_minimum_size = Vector2(200, 58)
	UIThemeFactory.style_button(again_btn, Color("#1D3358"), UIThemeFactory.CYAN, UIThemeFactory.CYAN)
	again_btn.add_theme_font_size_override("font_size", 18)
	again_btn.pressed.connect(func() -> void: SceneRouter.goto_draft(str(report.get("difficulty", "Normal"))))
	bot.add_child(again_btn)
