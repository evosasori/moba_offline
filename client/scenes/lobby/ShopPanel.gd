class_name ShopPanel
extends PanelContainer

signal close_requested
signal preview_skin_requested(hero_id: String, skin_id: String)

var _filter_kind: String = "all"
var _grid: GridContainer
var _btn_all: Button
var _btn_heroes: Button
var _btn_skins: Button


func _ready() -> void:
	UIThemeFactory.style_panel(self, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 2, 16)
	_build_ui()
	GameData.state_updated.connect(refresh)
	refresh()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var title := Label.new()
	title.text = "SHOP · HEROES & SKINS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_btn_all = Button.new()
	_btn_all.text = "All"
	_btn_all.custom_minimum_size = Vector2(90, 44)
	_btn_all.pressed.connect(func() -> void: _set_filter("all"))
	header.add_child(_btn_all)

	_btn_heroes = Button.new()
	_btn_heroes.text = "Heroes"
	_btn_heroes.custom_minimum_size = Vector2(100, 44)
	_btn_heroes.pressed.connect(func() -> void: _set_filter("hero"))
	header.add_child(_btn_heroes)

	_btn_skins = Button.new()
	_btn_skins.text = "Skins"
	_btn_skins.custom_minimum_size = Vector2(100, 44)
	_btn_skins.pressed.connect(func() -> void: _set_filter("skin"))
	header.add_child(_btn_skins)

	var close_btn := Button.new()
	close_btn.text = "✕ Close"
	close_btn.custom_minimum_size = Vector2(110, 44)
	UIThemeFactory.style_button(close_btn, Color("#3A1D2B"), UIThemeFactory.DANGER)
	close_btn.pressed.connect(func() -> void: emit_signal("close_requested"))
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)


func _set_filter(kind: String) -> void:
	_filter_kind = kind
	refresh()


func refresh() -> void:
	if _grid == null:
		return
	UIThemeFactory.style_tab_button(_btn_all, _filter_kind == "all")
	UIThemeFactory.style_tab_button(_btn_heroes, _filter_kind == "hero")
	UIThemeFactory.style_tab_button(_btn_skins, _filter_kind == "skin")

	for c in _grid.get_children():
		c.queue_free()

	if _filter_kind == "all" or _filter_kind == "hero":
		for h in GameData.heroes:
			_add_hero_card(h)

	if _filter_kind == "all" or _filter_kind == "skin":
		for sk in GameData.skins:
			if str(sk.get("tier", "Classic")) == "Classic":
				continue
			_add_skin_card(sk)


func _add_hero_card(h: Dictionary) -> void:
	var hid := str(h.get("id", ""))
	var owned := GameData.is_hero_owned(hid)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeFactory.style_panel(card, UIThemeFactory.NAVY_CARD, UIThemeFactory.SUCCESS if owned else UIThemeFactory.GOLD, 2, 12)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var badge := ColorRect.new()
	badge.custom_minimum_size = Vector2(44, 44)
	var sk := GameData.get_skin(hid + "_classic")
	badge.color = Color(str(sk.get("colors", {}).get("primary", "#3A5288")))
	top.add_child(badge)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var name_lbl := Label.new()
	name_lbl.text = "%s (%s)" % [str(h.get("name", "")), str(h.get("role", ""))]
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	info.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "%s · %s" % [str(h.get("title", "")), str(h.get("lane", ""))]
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
	info.add_child(sub_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)

	var prev_btn := Button.new()
	prev_btn.text = "Preview"
	prev_btn.custom_minimum_size = Vector2(90, 44)
	UIThemeFactory.style_button(prev_btn)
	prev_btn.pressed.connect(func() -> void: emit_signal("preview_skin_requested", hid, hid + "_classic"))
	btns.add_child(prev_btn)

	if owned:
		var owned_btn := Button.new()
		owned_btn.text = "OWNED"
		owned_btn.disabled = true
		owned_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		owned_btn.custom_minimum_size = Vector2(120, 44)
		UIThemeFactory.style_button(owned_btn, Color("#1A3B32"), UIThemeFactory.SUCCESS, UIThemeFactory.SUCCESS)
		btns.add_child(owned_btn)
	else:
		var bp_btn := Button.new()
		bp_btn.text = "%d BP" % int(h.get("price_bp", 0))
		bp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp_btn.custom_minimum_size = Vector2(95, 44)
		UIThemeFactory.style_button(bp_btn, Color("#574317"), UIThemeFactory.GOLD, UIThemeFactory.GOLD_BRIGHT)
		bp_btn.pressed.connect(func() -> void: GameData.buy_item("hero", hid, "bp"))
		btns.add_child(bp_btn)

		var dia_btn := Button.new()
		dia_btn.text = "%d 💎" % int(h.get("price_diamonds", 0))
		dia_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dia_btn.custom_minimum_size = Vector2(95, 44)
		UIThemeFactory.style_button(dia_btn, Color("#163B59"), UIThemeFactory.CYAN, UIThemeFactory.CYAN)
		dia_btn.pressed.connect(func() -> void: GameData.buy_item("hero", hid, "diamonds"))
		btns.add_child(dia_btn)

	_grid.add_child(card)


func _add_skin_card(sk: Dictionary) -> void:
	var sid := str(sk.get("id", ""))
	var hid := str(sk.get("hero_id", ""))
	var hero := GameData.get_hero(hid)
	var owned := GameData.is_skin_owned(sid)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tier := str(sk.get("tier", "Elite"))
	var border_col := UIThemeFactory.CYAN if tier == "Elite" else Color("#C864FF")
	if owned:
		border_col = UIThemeFactory.SUCCESS
	UIThemeFactory.style_panel(card, UIThemeFactory.NAVY_CARD, border_col, 2, 12)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(44, 44)
	swatch.color = Color(str(sk.get("colors", {}).get("emissive", "#38D9F5")))
	top.add_child(swatch)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var name_lbl := Label.new()
	name_lbl.text = str(sk.get("name", ""))
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", UIThemeFactory.TEXT_LIGHT)
	info.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "%s · %s Skin" % [str(hero.get("name", hid)), tier]
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", UIThemeFactory.CYAN if tier == "Elite" else Color("#E09EFF"))
	info.add_child(sub_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)

	var prev_btn := Button.new()
	prev_btn.text = "Preview"
	prev_btn.custom_minimum_size = Vector2(90, 44)
	UIThemeFactory.style_button(prev_btn)
	prev_btn.pressed.connect(func() -> void: emit_signal("preview_skin_requested", hid, sid))
	btns.add_child(prev_btn)

	if owned:
		var equip_btn := Button.new()
		equip_btn.text = "Equip Lobby"
		equip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		equip_btn.custom_minimum_size = Vector2(120, 44)
		UIThemeFactory.style_button(equip_btn, Color("#1A3B32"), UIThemeFactory.SUCCESS, UIThemeFactory.SUCCESS)
		equip_btn.pressed.connect(func() -> void:
			GameData.update_profile({"showcase_hero_id": hid, "showcase_skin_id": sid})
		)
		btns.add_child(equip_btn)
	else:
		var bp_btn := Button.new()
		bp_btn.text = "%d BP" % int(sk.get("price_bp", 0))
		bp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp_btn.custom_minimum_size = Vector2(95, 44)
		UIThemeFactory.style_button(bp_btn, Color("#574317"), UIThemeFactory.GOLD, UIThemeFactory.GOLD_BRIGHT)
		bp_btn.pressed.connect(func() -> void: GameData.buy_item("skin", sid, "bp"))
		btns.add_child(bp_btn)

		var dia_btn := Button.new()
		dia_btn.text = "%d 💎" % int(sk.get("price_diamonds", 0))
		dia_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dia_btn.custom_minimum_size = Vector2(95, 44)
		UIThemeFactory.style_button(dia_btn, Color("#163B59"), UIThemeFactory.CYAN, UIThemeFactory.CYAN)
		dia_btn.pressed.connect(func() -> void: GameData.buy_item("skin", sid, "diamonds"))
		btns.add_child(dia_btn)

	_grid.add_child(card)
