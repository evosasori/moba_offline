class_name PrepPanel
extends PanelContainer

signal close_requested

var _selected_hero_id: String = "kael"
var _sub_tab: String = "builds"  # builds | emblem | spell
var _editing_slot_idx: int = -1
var _item_cat_filter: String = "All"

var _hero_btn_box: HBoxContainer
var _tab_builds_btn: Button
var _tab_emblem_btn: Button
var _tab_spell_btn: Button
var _content_box: VBoxContainer
var _working_prep: Dictionary = {}


func _ready() -> void:
	UIThemeFactory.style_panel(self, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 2, 16)
	_selected_hero_id = str(GameData.profile.get("showcase_hero_id", "kael"))
	_load_hero_prep(_selected_hero_id)
	_build_ui()
	refresh()


func _load_hero_prep(hero_id: String) -> void:
	_selected_hero_id = hero_id
	_working_prep = GameData.get_preparation(hero_id)
	_editing_slot_idx = -1


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	var title := Label.new()
	title.text = "PREPARATION · BUILDS, EMBLEM & SPELLS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var save_btn := Button.new()
	save_btn.text = "Save Prep"
	save_btn.custom_minimum_size = Vector2(130, 44)
	UIThemeFactory.style_gold_cta(save_btn)
	save_btn.add_theme_font_size_override("font_size", 16)
	save_btn.pressed.connect(func() -> void:
		GameData.save_preparation(_selected_hero_id, _working_prep)
	)
	header.add_child(save_btn)

	var close_btn := Button.new()
	close_btn.text = "✕ Close"
	close_btn.custom_minimum_size = Vector2(110, 44)
	UIThemeFactory.style_button(close_btn, Color("#3A1D2B"), UIThemeFactory.DANGER)
	close_btn.pressed.connect(func() -> void: emit_signal("close_requested"))
	header.add_child(close_btn)

	# Hero selector strip + sub-tabs
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)

	_hero_btn_box = HBoxContainer.new()
	_hero_btn_box.add_theme_constant_override("separation", 6)
	_hero_btn_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_hero_btn_box)

	_tab_builds_btn = Button.new()
	_tab_builds_btn.text = "Equipment"
	_tab_builds_btn.custom_minimum_size = Vector2(120, 44)
	_tab_builds_btn.pressed.connect(func() -> void: _sub_tab = "builds"; refresh())
	bar.add_child(_tab_builds_btn)

	_tab_emblem_btn = Button.new()
	_tab_emblem_btn.text = "Emblem"
	_tab_emblem_btn.custom_minimum_size = Vector2(110, 44)
	_tab_emblem_btn.pressed.connect(func() -> void: _sub_tab = "emblem"; refresh())
	bar.add_child(_tab_emblem_btn)

	_tab_spell_btn = Button.new()
	_tab_spell_btn.text = "Battle Spell"
	_tab_spell_btn.custom_minimum_size = Vector2(130, 44)
	_tab_spell_btn.pressed.connect(func() -> void: _sub_tab = "spell"; refresh())
	bar.add_child(_tab_spell_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_content_box)


func refresh() -> void:
	if _hero_btn_box == null:
		return
	for c in _hero_btn_box.get_children():
		c.queue_free()

	for h in GameData.heroes:
		var hid := str(h.get("id", ""))
		var b := Button.new()
		b.text = str(h.get("name", ""))
		b.custom_minimum_size = Vector2(90, 42)
		UIThemeFactory.style_tab_button(b, hid == _selected_hero_id)
		b.pressed.connect(func() -> void:
			_load_hero_prep(hid)
			refresh()
		)
		_hero_btn_box.add_child(b)

	UIThemeFactory.style_tab_button(_tab_builds_btn, _sub_tab == "builds")
	UIThemeFactory.style_tab_button(_tab_emblem_btn, _sub_tab == "emblem")
	UIThemeFactory.style_tab_button(_tab_spell_btn, _sub_tab == "spell")

	for c in _content_box.get_children():
		c.queue_free()

	if _sub_tab == "builds":
		_render_builds()
	elif _sub_tab == "emblem":
		_render_emblems()
	else:
		_render_spells()


func _render_builds() -> void:
	var builds: Array = _working_prep.get("builds", [])
	var active_idx := int(_working_prep.get("active_build_idx", 0))

	# Preset selector
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 10)
	_content_box.add_child(preset_row)

	for i in range(builds.size()):
		var b: Dictionary = builds[i]
		var pbtn := Button.new()
		pbtn.text = "Preset %d: %s" % [i + 1, str(b.get("name", "Build"))]
		pbtn.custom_minimum_size = Vector2(180, 46)
		UIThemeFactory.style_tab_button(pbtn, i == active_idx)
		pbtn.pressed.connect(func() -> void:
			_working_prep["active_build_idx"] = i
			_editing_slot_idx = -1
			refresh()
		)
		preset_row.add_child(pbtn)

	if active_idx < 0 or active_idx >= builds.size():
		return
	var cur_build: Dictionary = builds[active_idx]
	var slot_items: Array = cur_build.get("items", [])

	var hint := Label.new()
	hint.text = "Tap any of the 6 item slots below to swap equipment, then tap Save Prep:"
	hint.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
	_content_box.add_child(hint)

	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 10)
	_content_box.add_child(slots_row)

	for s_idx in range(slot_items.size()):
		var item_id := str(slot_items[s_idx])
		var it := GameData.get_item(item_id)
		var slot_btn := Button.new()
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(120, 82)
		slot_btn.text = "Slot %d\n%s\n(%dG)" % [s_idx + 1, str(it.get("name", item_id)), int(it.get("cost", 0))]
		UIThemeFactory.style_tab_button(slot_btn, _editing_slot_idx == s_idx)
		slot_btn.pressed.connect(func() -> void:
			_editing_slot_idx = s_idx
			refresh()
		)
		slots_row.add_child(slot_btn)

	# Item picker when a slot is selected (or always visible below for fast tapping)
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(cat_row)

	var picker_lbl := Label.new()
	picker_lbl.text = "Select Item for Slot %d:" % (_editing_slot_idx + 1 if _editing_slot_idx >= 0 else 1)
	picker_lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	picker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_row.add_child(picker_lbl)

	for cat in ["All", "Attack", "Magic", "Defense", "Movement", "Jungle", "Roam"]:
		var cb := Button.new()
		cb.text = cat
		cb.custom_minimum_size = Vector2(84, 38)
		UIThemeFactory.style_tab_button(cb, _item_cat_filter == cat)
		cb.pressed.connect(func() -> void:
			_item_cat_filter = cat
			refresh()
		)
		cat_row.add_child(cb)

	var item_grid := GridContainer.new()
	item_grid.columns = 3
	item_grid.add_theme_constant_override("h_separation", 10)
	item_grid.add_theme_constant_override("v_separation", 10)
	_content_box.add_child(item_grid)

	for it in GameData.items:
		if _item_cat_filter != "All" and str(it.get("category", "")) != _item_cat_filter:
			continue
		var iid := str(it.get("id", ""))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIThemeFactory.style_panel(card, UIThemeFactory.NAVY_CARD, Color(str(it.get("icon_color", "#3A5288"))), 1, 10)
		var vb := VBoxContainer.new()
		card.add_child(vb)

		var nm := Label.new()
		nm.text = "%s [%s] — %dG" % [str(it.get("name", "")), str(it.get("category", "")), int(it.get("cost", 0))]
		nm.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
		vb.add_child(nm)

		var desc := Label.new()
		desc.text = str(it.get("passive_desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
		vb.add_child(desc)

		var pick := Button.new()
		var target_slot := _editing_slot_idx if _editing_slot_idx >= 0 else 0
		pick.text = "Equip -> Slot %d" % (target_slot + 1)
		pick.custom_minimum_size = Vector2(0, 38)
		UIThemeFactory.style_button(pick)
		pick.pressed.connect(func() -> void:
			slot_items[target_slot] = iid
			cur_build["items"] = slot_items
			builds[active_idx] = cur_build
			_working_prep["builds"] = builds
			GameData.save_preparation(_selected_hero_id, _working_prep)
			refresh()
		)
		vb.add_child(pick)
		item_grid.add_child(card)


func _render_emblems() -> void:
	var cur_emb_id := str(_working_prep.get("emblem_id", "common"))

	var emb_row := HBoxContainer.new()
	emb_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(emb_row)

	for emb in GameData.emblems:
		var eid := str(emb.get("id", ""))
		var eb := Button.new()
		eb.text = str(emb.get("name", ""))
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eb.custom_minimum_size = Vector2(0, 48)
		UIThemeFactory.style_tab_button(eb, eid == cur_emb_id)
		eb.pressed.connect(func() -> void:
			_working_prep["emblem_id"] = eid
			var t_dict: Dictionary = emb.get("talents", {})
			_working_prep["talent1_id"] = str(t_dict.get("tier1", [{}])[0].get("id", ""))
			_working_prep["talent2_id"] = str(t_dict.get("tier2", [{}])[0].get("id", ""))
			_working_prep["talent3_id"] = str(t_dict.get("tier3", [{}])[0].get("id", ""))
			GameData.save_preparation(_selected_hero_id, _working_prep)
			refresh()
		)
		emb_row.add_child(eb)

	var emb_data := GameData.get_emblem(cur_emb_id)
	if emb_data.is_empty():
		return

	var info := Label.new()
	info.text = "%s — %s" % [str(emb_data.get("name", "")), str(emb_data.get("desc", ""))]
	info.add_theme_font_size_override("font_size", 16)
	info.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	_content_box.add_child(info)

	var talents: Dictionary = emb_data.get("talents", {})
	var tier_map := [
		["tier1", "talent1_id", "Tier 1 Attribute Talent"],
		["tier2", "talent2_id", "Tier 2 Utility Talent"],
		["tier3", "talent3_id", "Tier 3 Core Emblem Talent"]
	]
	for tm in tier_map:
		var t_key: String = tm[0]
		var prep_key: String = tm[1]
		var label_txt: String = tm[2]

		var t_lbl := Label.new()
		t_lbl.text = label_txt
		t_lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
		_content_box.add_child(t_lbl)

		var t_row := HBoxContainer.new()
		t_row.add_theme_constant_override("separation", 10)
		_content_box.add_child(t_row)

		for tal in talents.get(t_key, []):
			var tid := str(tal.get("id", ""))
			var selected := str(_working_prep.get(prep_key, "")) == tid
			var tbtn := Button.new()
			tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tbtn.custom_minimum_size = Vector2(0, 62)
			tbtn.text = "%s\n%s" % [str(tal.get("name", "")), str(tal.get("desc", ""))]
			UIThemeFactory.style_tab_button(tbtn, selected)
			tbtn.pressed.connect(func() -> void:
				_working_prep[prep_key] = tid
				GameData.save_preparation(_selected_hero_id, _working_prep)
				refresh()
			)
			t_row.add_child(tbtn)


func _render_spells() -> void:
	var cur_spell := str(_working_prep.get("spell_id", "execute"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content_box.add_child(grid)

	for sp in GameData.spells:
		var sid := str(sp.get("id", ""))
		var selected := sid == cur_spell
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIThemeFactory.style_panel(card, UIThemeFactory.NAVY_CARD, UIThemeFactory.GOLD_BRIGHT if selected else Color(str(sp.get("icon_color", "#38D9F5"))), 2 if selected else 1, 12)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var head := Label.new()
		head.text = "%s (CD: %.0fs)" % [str(sp.get("name", "")), float(sp.get("cooldown", 30))]
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT if selected else UIThemeFactory.TEXT_LIGHT)
		vb.add_child(head)

		var desc := Label.new()
		desc.text = str(sp.get("desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
		vb.add_child(desc)

		var btn := Button.new()
		btn.text = "EQUIPPED ★" if selected else "Equip Battle Spell"
		btn.custom_minimum_size = Vector2(0, 44)
		UIThemeFactory.style_tab_button(btn, selected)
		btn.pressed.connect(func() -> void:
			_working_prep["spell_id"] = sid
			GameData.save_preparation(_selected_hero_id, _working_prep)
			refresh()
		)
		vb.add_child(btn)
		grid.add_child(card)
