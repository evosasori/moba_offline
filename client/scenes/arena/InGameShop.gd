class_name InGameShop
extends PanelContainer

signal close_requested

var player_hero: HeroUnit = null
var _cat_filter: String = "All"
var _cat_btns: Dictionary = {}
var _lbl_gold: Label
var _slots_box: HBoxContainer
var _items_grid: GridContainer


func _ready() -> void:
	UIThemeFactory.style_panel(self, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD_BRIGHT, 2, 16)
	_build_ui()


func open_for(hero: HeroUnit) -> void:
	player_hero = hero
	visible = true
	refresh()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	var title := Label.new()
	title.text = "BATTLE SHOP"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_lbl_gold = Label.new()
	_lbl_gold.add_theme_font_size_override("font_size", 18)
	_lbl_gold.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	hdr.add_child(_lbl_gold)

	var close := Button.new()
	close.text = "✕ Close"
	close.custom_minimum_size = Vector2(105, 42)
	UIThemeFactory.style_button(close, Color("#3A1D2B"), UIThemeFactory.DANGER)
	close.pressed.connect(func() -> void:
		visible = false
		emit_signal("close_requested")
	)
	hdr.add_child(close)

	_slots_box = HBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 8)
	root.add_child(_slots_box)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	root.add_child(cat_row)
	for cat in ["All", "Attack", "Magic", "Defense", "Movement", "Jungle", "Roam"]:
		var cb := Button.new()
		cb.text = cat
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 38)
		cb.pressed.connect(func() -> void:
			_cat_filter = cat
			refresh()
		)
		cat_row.add_child(cb)
		_cat_btns[cat] = cb

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_items_grid = GridContainer.new()
	_items_grid.columns = 3
	_items_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_grid.add_theme_constant_override("h_separation", 10)
	_items_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_items_grid)


func refresh() -> void:
	if player_hero == null or _items_grid == null:
		return
	_lbl_gold.text = "Gold: %d   " % player_hero.gold
	for c in _cat_btns.keys():
		UIThemeFactory.style_tab_button(_cat_btns[c], c == _cat_filter)

	for c in _slots_box.get_children():
		c.queue_free()
	for i in range(6):
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 56)
		if i < player_hero.owned_items.size():
			var it := GameData.get_item(str(player_hero.owned_items[i]))
			sb.text = "%s\n(Tap to Sell)" % str(it.get("name", ""))
			UIThemeFactory.style_button(sb, Color("#1D3358"), UIThemeFactory.GOLD)
			var idx := i
			sb.pressed.connect(func() -> void:
				player_hero.sell_item_at(idx)
				refresh()
			)
		else:
			sb.text = "Slot %d\nEmpty" % (i + 1)
			sb.disabled = true
			UIThemeFactory.style_button(sb)
		_slots_box.add_child(sb)

	for c in _items_grid.get_children():
		c.queue_free()

	for it in GameData.items:
		if _cat_filter != "All" and str(it.get("category", "")) != _cat_filter:
			continue
		var iid := str(it.get("id", ""))
		var cost := int(it.get("cost", 0))
		var can_buy := player_hero.gold >= cost and player_hero.owned_items.size() < 6

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIThemeFactory.style_panel(card, UIThemeFactory.NAVY_CARD, Color(str(it.get("icon_color", "#3A5288"))), 1, 10)
		var vb := VBoxContainer.new()
		card.add_child(vb)

		var nm := Label.new()
		nm.text = "%s — %dG" % [str(it.get("name", "")), cost]
		nm.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
		vb.add_child(nm)

		var desc := Label.new()
		desc.text = str(it.get("passive_desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
		vb.add_child(desc)

		var b := Button.new()
		b.text = "Buy (%dG)" % cost
		b.disabled = not can_buy
		b.custom_minimum_size = Vector2(0, 38)
		UIThemeFactory.style_button(b, Color("#574317") if can_buy else UIThemeFactory.NAVY_DEEP, UIThemeFactory.GOLD)
		b.pressed.connect(func() -> void:
			if player_hero.try_buy_item(iid):
				refresh()
		)
		vb.add_child(b)
		_items_grid.add_child(card)
