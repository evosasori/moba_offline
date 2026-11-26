class_name HeroesPanel
extends PanelContainer

signal close_requested
signal preview_skin_requested(hero_id: String, skin_id: String)

var _selected_role: String = "All"
var _selected_hero_id: String = "kael"
var _selected_skin_id: String = "kael_classic"

var _role_buttons: Dictionary = {}
var _hero_list_box: VBoxContainer
var _detail_box: VBoxContainer


func _ready() -> void:
	UIThemeFactory.style_panel(self, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 2, 16)
	_selected_hero_id = str(GameData.profile.get("showcase_hero_id", "kael"))
	_selected_skin_id = str(GameData.profile.get("showcase_skin_id", _selected_hero_id + "_classic"))
	_build_ui()
	GameData.state_updated.connect(refresh)
	refresh()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# Header + Role Filter
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	var title := Label.new()
	title.text = "HEROES & SKINS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	header.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	for role in ["All", "Tank", "Fighter", "Mage", "Marksman", "Assassin"]:
		var rb := Button.new()
		rb.text = role
		rb.custom_minimum_size = Vector2(92, 42)
		rb.pressed.connect(func() -> void:
			_selected_role = role
			refresh()
		)
		header.add_child(rb)
		_role_buttons[role] = rb

	var close_btn := Button.new()
	close_btn.text = "✕ Close"
	close_btn.custom_minimum_size = Vector2(105, 42)
	UIThemeFactory.style_button(close_btn, Color("#3A1D2B"), UIThemeFactory.DANGER)
	close_btn.pressed.connect(func() -> void: emit_signal("close_requested"))
	header.add_child(close_btn)

	# Body Split: Hero roster left, Detail & Skins right
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(280, 0)
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left_scroll)

	_hero_list_box = VBoxContainer.new()
	_hero_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_list_box.add_theme_constant_override("separation", 8)
	left_scroll.add_child(_hero_list_box)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right_scroll)

	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 10)
	right_scroll.add_child(_detail_box)


func refresh() -> void:
	if _hero_list_box == null:
		return
	for r in _role_buttons.keys():
		UIThemeFactory.style_tab_button(_role_buttons[r], r == _selected_role)

	for c in _hero_list_box.get_children():
		c.queue_free()

	for h in GameData.heroes:
		var role := str(h.get("role", ""))
		if _selected_role != "All" and role != _selected_role:
			continue
		var hid := str(h.get("id", ""))
		var owned := GameData.is_hero_owned(hid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 62)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "  %s · %s  [%s]" % [str(h.get("name", "")), role, "OWNED" if owned else "LOCKED"]
		UIThemeFactory.style_tab_button(btn, hid == _selected_hero_id)
		btn.pressed.connect(func() -> void:
			_selected_hero_id = hid
			_selected_skin_id = hid + "_classic"
			emit_signal("preview_skin_requested", _selected_hero_id, _selected_skin_id)
			refresh()
		)
		_hero_list_box.add_child(btn)

	_render_detail()


func _render_detail() -> void:
	for c in _detail_box.get_children():
		c.queue_free()

	var h := GameData.get_hero(_selected_hero_id)
	if h.is_empty():
		return
	var owned_hero := GameData.is_hero_owned(_selected_hero_id)

	var title := Label.new()
	title.text = "%s — %s (%s · %s)" % [
		str(h.get("name", "")),
		str(h.get("title", "")),
		str(h.get("role", "")),
		str(h.get("lane", ""))
	]
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	_detail_box.add_child(title)

	# Stats grid
	var stats: Dictionary = h.get("base_stats", {})
	var stat_line := Label.new()
	stat_line.text = "HP: %d   Mana: %d   Phys ATK: %d   Magic: %d   Armor: %d   Move Speed: %.1f   Range: %.1f" % [
		int(stats.get("max_hp", 0)),
		int(stats.get("max_mana", 0)),
		int(stats.get("phys_atk", 0)),
		int(stats.get("magic_pwr", 0)),
		int(stats.get("armor", 0)),
		float(stats.get("move_spd", 0)),
		float(stats.get("atk_range", 0))
	]
	stat_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_line.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	_detail_box.add_child(stat_line)

	# Action row
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	_detail_box.add_child(act_row)

	if owned_hero:
		var set_lobby := Button.new()
		set_lobby.text = "★ Set as Lobby Display"
		set_lobby.custom_minimum_size = Vector2(210, 48)
		UIThemeFactory.style_gold_cta(set_lobby)
		set_lobby.add_theme_font_size_override("font_size", 16)
		set_lobby.pressed.connect(func() -> void:
			var chosen_skin := _selected_skin_id if GameData.is_skin_owned(_selected_skin_id) else _selected_hero_id + "_classic"
			GameData.update_profile({"showcase_hero_id": _selected_hero_id, "showcase_skin_id": chosen_skin})
			emit_signal("preview_skin_requested", _selected_hero_id, chosen_skin)
		)
		act_row.add_child(set_lobby)
	else:
		var buy_bp := Button.new()
		buy_bp.text = "Unlock %d BP" % int(h.get("price_bp", 0))
		buy_bp.custom_minimum_size = Vector2(160, 48)
		UIThemeFactory.style_button(buy_bp, Color("#574317"), UIThemeFactory.GOLD, UIThemeFactory.GOLD_BRIGHT)
		buy_bp.pressed.connect(func() -> void: GameData.buy_item("hero", _selected_hero_id, "bp"))
		act_row.add_child(buy_bp)

		var buy_dia := Button.new()
		buy_dia.text = "Unlock %d 💎" % int(h.get("price_diamonds", 0))
		buy_dia.custom_minimum_size = Vector2(160, 48)
		UIThemeFactory.style_button(buy_dia, Color("#163B59"), UIThemeFactory.CYAN, UIThemeFactory.CYAN)
		buy_dia.pressed.connect(func() -> void: GameData.buy_item("hero", _selected_hero_id, "diamonds"))
		act_row.add_child(buy_dia)

	# Skills
	var sk_header := Label.new()
	sk_header.text = "SKILLS"
	sk_header.add_theme_font_size_override("font_size", 16)
	sk_header.add_theme_color_override("font_color", UIThemeFactory.GOLD)
	_detail_box.add_child(sk_header)

	for sk in h.get("skills", []):
		var pc := PanelContainer.new()
		UIThemeFactory.style_panel(pc, UIThemeFactory.NAVY_CARD, Color("#2D4375"), 1, 8)
		var vb := VBoxContainer.new()
		pc.add_child(vb)
		var slot := int(sk.get("slot", 0))
		var tag := "Passive" if slot == 0 else ("Ultimate" if slot == 3 else "Skill %d" % slot)
		var head := Label.new()
		head.text = "[%s] %s   (CD: %.1fs | Mana: %d)" % [tag, str(sk.get("name", "")), float(sk.get("cooldown", 0)), int(sk.get("mana_cost", 0))]
		head.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
		vb.add_child(head)
		var desc := Label.new()
		desc.text = str(sk.get("desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
		vb.add_child(desc)
		_detail_box.add_child(pc)

	# Skins horizontal strip
	var skin_hdr := Label.new()
	skin_hdr.text = "SKINS (Tap to Preview 3D)"
	skin_hdr.add_theme_font_size_override("font_size", 16)
	skin_hdr.add_theme_color_override("font_color", UIThemeFactory.GOLD)
	_detail_box.add_child(skin_hdr)

	var skin_row := HBoxContainer.new()
	skin_row.add_theme_constant_override("separation", 10)
	_detail_box.add_child(skin_row)

	for s in GameData.get_skins_for_hero(_selected_hero_id):
		var sid := str(s.get("id", ""))
		var owned_sk := GameData.is_skin_owned(sid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIThemeFactory.style_panel(card, UIThemeFactory.NAVY_CARD, UIThemeFactory.GOLD_BRIGHT if sid == _selected_skin_id else Color("#2D4375"), 2, 10)
		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 6)
		card.add_child(svb)

		var sname := Label.new()
		sname.text = "%s (%s)" % [str(s.get("name", "")), str(s.get("tier", ""))]
		sname.add_theme_color_override("font_color", UIThemeFactory.TEXT_LIGHT)
		svb.add_child(sname)

		var pbtn := Button.new()
		pbtn.text = "Preview 3D"
		pbtn.custom_minimum_size = Vector2(0, 40)
		UIThemeFactory.style_button(pbtn)
		pbtn.pressed.connect(func() -> void:
			_selected_skin_id = sid
			emit_signal("preview_skin_requested", _selected_hero_id, sid)
			refresh()
		)
		svb.add_child(pbtn)

		if owned_sk:
			var eq := Button.new()
			eq.text = "Equip" if GameData.profile.get("showcase_skin_id", "") != sid else "Equipped ★"
			eq.custom_minimum_size = Vector2(0, 40)
			UIThemeFactory.style_button(eq, Color("#1A3B32"), UIThemeFactory.SUCCESS, UIThemeFactory.SUCCESS)
			eq.pressed.connect(func() -> void:
				_selected_skin_id = sid
				GameData.update_profile({"showcase_hero_id": _selected_hero_id, "showcase_skin_id": sid})
				emit_signal("preview_skin_requested", _selected_hero_id, sid)
			)
			svb.add_child(eq)
		else:
			var buy := Button.new()
			buy.text = "%d BP / %d 💎" % [int(s.get("price_bp", 0)), int(s.get("price_diamonds", 0))]
			buy.custom_minimum_size = Vector2(0, 40)
			UIThemeFactory.style_button(buy, Color("#574317"), UIThemeFactory.GOLD, UIThemeFactory.GOLD_BRIGHT)
			buy.pressed.connect(func() -> void: GameData.buy_item("skin", sid, "bp"))
			svb.add_child(buy)

		skin_row.add_child(card)
