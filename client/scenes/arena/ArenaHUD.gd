class_name ArenaHUD
extends Control

var arena_ref = null
var minimap: Minimap
var shop_modal: InGameShop

var _lbl_score: Label
var _lbl_kda: Label
var _lbl_gold: Label
var _lbl_recall: Label
var _lbl_respawn: Label
var _quick_buy_btn: Button

var _btn_atk: Button
var _btn_sk1: Button
var _btn_sk2: Button
var _btn_sk3: Button
var _btn_spell: Button
var _btn_regen: Button
var _btn_recall: Button

var _joy_zone: Control
var _joy_base: Panel
var _joy_knob: Panel
var _joy_vec: Vector2 = Vector2.ZERO
var _joy_touch_idx: int = -1
var _joy_mouse_drag: bool = false
var _joy_radius: float = 64.0

var _bars_layer: Control
var _pause_modal: Control
var _popups: Array = []   # Array of {world_pos, text, color, timer}


func setup_hud(arena) -> void:
	arena_ref = arena
	_build_ui()


func _build_ui() -> void:
	# Projected HP bars & damage popups layer (behind buttons)
	_bars_layer = Control.new()
	_bars_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars_layer.draw.connect(_draw_world_bars_and_popups)
	add_child(_bars_layer)

	# --- TOP-LEFT MINIMAP ---
	minimap = Minimap.new()
	minimap.arena_ref = arena_ref
	minimap.position = Vector2(14, 14)
	add_child(minimap)

	# --- TOP-CENTER SCOREBOARD ---
	var score_pc := PanelContainer.new()
	score_pc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	score_pc.offset_left = -220
	score_pc.offset_top = 12
	score_pc.offset_right = 220
	score_pc.offset_bottom = 68
	UIThemeFactory.style_panel(score_pc, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 1, 14)
	add_child(score_pc)

	var score_vb := VBoxContainer.new()
	score_pc.add_child(score_vb)
	_lbl_score = Label.new()
	_lbl_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_score.add_theme_font_size_override("font_size", 18)
	_lbl_score.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	score_vb.add_child(_lbl_score)

	_lbl_kda = Label.new()
	_lbl_kda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_kda.add_theme_font_size_override("font_size", 13)
	_lbl_kda.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	score_vb.add_child(_lbl_kda)

	# --- TOP-RIGHT GOLD, SHOP, QUICK-BUY, PAUSE ---
	var tr := HBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -430
	tr.offset_top = 14
	tr.offset_right = -14
	tr.offset_bottom = 66
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 8)
	add_child(tr)

	var gold_pc := PanelContainer.new()
	gold_pc.custom_minimum_size = Vector2(120, 44)
	UIThemeFactory.style_panel(gold_pc, UIThemeFactory.NAVY_CARD, UIThemeFactory.GOLD, 1, 12)
	_lbl_gold = Label.new()
	_lbl_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_gold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_gold.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	gold_pc.add_child(_lbl_gold)
	tr.add_child(gold_pc)

	var shop_btn := Button.new()
	shop_btn.text = "🛒 Shop"
	shop_btn.custom_minimum_size = Vector2(105, 44)
	UIThemeFactory.style_button(shop_btn, Color("#243A70"), UIThemeFactory.GOLD)
	shop_btn.pressed.connect(func() -> void:
		if arena_ref != null and arena_ref.player_hero != null:
			shop_modal.open_for(arena_ref.player_hero)
	)
	tr.add_child(shop_btn)

	var pause_btn := Button.new()
	pause_btn.text = "⏸ Menu"
	pause_btn.custom_minimum_size = Vector2(98, 44)
	UIThemeFactory.style_button(pause_btn)
	pause_btn.pressed.connect(_toggle_pause_modal)
	tr.add_child(pause_btn)

	# 1-Tap Quick Buy popup right under Shop button
	_quick_buy_btn = Button.new()
	_quick_buy_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quick_buy_btn.offset_left = -265
	_quick_buy_btn.offset_top = 74
	_quick_buy_btn.offset_right = -14
	_quick_buy_btn.offset_bottom = 122
	_quick_buy_btn.visible = false
	UIThemeFactory.style_gold_cta(_quick_buy_btn)
	_quick_buy_btn.add_theme_font_size_override("font_size", 14)
	_quick_buy_btn.pressed.connect(_on_quick_buy)
	add_child(_quick_buy_btn)

	# --- BOTTOM-LEFT VIRTUAL JOYSTICK ---
	_joy_zone = Control.new()
	_joy_zone.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_zone.offset_left = 20
	_joy_zone.offset_top = -235
	_joy_zone.offset_right = 245
	_joy_zone.offset_bottom = -15
	_joy_zone.gui_input.connect(_on_joy_input)
	add_child(_joy_zone)

	_joy_base = Panel.new()
	_joy_base.position = Vector2(44, 44)
	_joy_base.size = Vector2(132, 132)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_theme_stylebox_override("panel", UIThemeFactory.make_style(Color(0.08, 0.14, 0.28, 0.55), Color("#38D9F5"), 2, 66, 0, 0))
	_joy_zone.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(56, 56)
	_joy_knob.position = Vector2(82, 82)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", UIThemeFactory.make_style(Color(0.90, 0.72, 0.30, 0.85), Color.WHITE, 2, 28, 0, 0))
	_joy_zone.add_child(_joy_knob)

	# --- BOTTOM-RIGHT MOBA SKILL & ACTION CLUSTER ---
	var act_root := Control.new()
	act_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	act_root.offset_left = -390
	act_root.offset_top = -270
	act_root.offset_right = -10
	act_root.offset_bottom = -10
	act_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(act_root)

	_btn_atk = _make_circle_btn("ATK", Vector2(258, 134), Vector2(106, 106), Color("#B83B3B"), UIThemeFactory.GOLD_BRIGHT, 22)
	_btn_atk.pressed.connect(func() -> void: _player_attack())
	act_root.add_child(_btn_atk)

	_btn_sk1 = _make_circle_btn("S1", Vector2(156, 162), Vector2(84, 84), Color("#1A3568"), UIThemeFactory.CYAN, 15)
	_btn_sk1.pressed.connect(func() -> void: _player_skill(1))
	act_root.add_child(_btn_sk1)

	_btn_sk2 = _make_circle_btn("S2", Vector2(182, 66), Vector2(84, 84), Color("#1A3568"), UIThemeFactory.CYAN, 15)
	_btn_sk2.pressed.connect(func() -> void: _player_skill(2))
	act_root.add_child(_btn_sk2)

	_btn_sk3 = _make_circle_btn("ULT", Vector2(274, 24), Vector2(90, 90), Color("#63247A"), UIThemeFactory.GOLD_BRIGHT, 16)
	_btn_sk3.pressed.connect(func() -> void: _player_skill(3))
	act_root.add_child(_btn_sk3)

	_btn_spell = _make_circle_btn("SPL", Vector2(82, 180), Vector2(64, 64), Color("#233B4D"), UIThemeFactory.GOLD, 12)
	_btn_spell.pressed.connect(func() -> void: _player_spell())
	act_root.add_child(_btn_spell)

	_btn_regen = _make_circle_btn("REG", Vector2(14, 180), Vector2(60, 60), Color("#1B4736"), UIThemeFactory.SUCCESS, 12)
	_btn_regen.pressed.connect(func() -> void: _player_regen())
	act_root.add_child(_btn_regen)

	_btn_recall = _make_circle_btn("RCL", Vector2(14, 110), Vector2(60, 60), Color("#25365E"), UIThemeFactory.CYAN, 12)
	_btn_recall.pressed.connect(func() -> void: _player_recall())
	act_root.add_child(_btn_recall)

	# Recall / Respawn Center Banners
	_lbl_recall = Label.new()
	_lbl_recall.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl_recall.offset_left = -160
	_lbl_recall.offset_top = -135
	_lbl_recall.offset_right = 160
	_lbl_recall.offset_bottom = -95
	_lbl_recall.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_recall.add_theme_font_size_override("font_size", 18)
	_lbl_recall.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	_lbl_recall.visible = false
	add_child(_lbl_recall)

	_lbl_respawn = Label.new()
	_lbl_respawn.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_respawn.offset_left = -220
	_lbl_respawn.offset_top = -36
	_lbl_respawn.offset_right = 220
	_lbl_respawn.offset_bottom = 36
	_lbl_respawn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_respawn.add_theme_font_size_override("font_size", 28)
	_lbl_respawn.add_theme_color_override("font_color", UIThemeFactory.DANGER)
	_lbl_respawn.visible = false
	add_child(_lbl_respawn)

	# In-Game Shop Modal
	shop_modal = InGameShop.new()
	shop_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_modal.offset_left = 70
	shop_modal.offset_top = 60
	shop_modal.offset_right = -70
	shop_modal.offset_bottom = -60
	shop_modal.visible = false
	add_child(shop_modal)

	# Pause / Surrender Modal
	_pause_modal = PanelContainer.new()
	_pause_modal.set_anchors_preset(Control.PRESET_CENTER)
	_pause_modal.offset_left = -190
	_pause_modal.offset_top = -140
	_pause_modal.offset_right = 190
	_pause_modal.offset_bottom = 140
	_pause_modal.visible = false
	UIThemeFactory.style_panel(_pause_modal, UIThemeFactory.NAVY_PANEL, UIThemeFactory.GOLD_BRIGHT, 2, 16)
	add_child(_pause_modal)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 12)
	_pause_modal.add_child(pvb)
	var ptitle := Label.new()
	ptitle.text = "MATCH PAUSED"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 22)
	ptitle.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	pvb.add_child(ptitle)

	var res_btn := Button.new()
	res_btn.text = "Resume Match"
	res_btn.custom_minimum_size = Vector2(0, 50)
	UIThemeFactory.style_gold_cta(res_btn)
	res_btn.add_theme_font_size_override("font_size", 16)
	res_btn.pressed.connect(_toggle_pause_modal)
	pvb.add_child(res_btn)

	var surr_btn := Button.new()
	surr_btn.text = "Surrender & Record Loss"
	surr_btn.custom_minimum_size = Vector2(0, 48)
	UIThemeFactory.style_button(surr_btn, Color("#4D1E2A"), UIThemeFactory.DANGER)
	surr_btn.pressed.connect(func() -> void:
		get_tree().paused = false
		if arena_ref != null:
			arena_ref.finish_match(CombatUnit.TEAM_RED)
	)
	pvb.add_child(surr_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit to Lobby"
	exit_btn.custom_minimum_size = Vector2(0, 46)
	UIThemeFactory.style_button(exit_btn)
	exit_btn.pressed.connect(func() -> void:
		get_tree().paused = false
		SceneRouter.goto_lobby()
	)
	pvb.add_child(exit_btn)
	_pause_modal.process_mode = Node.PROCESS_MODE_ALWAYS


func _make_circle_btn(label_txt: String, pos: Vector2, sz: Vector2, bg: Color, border: Color, font_sz: int) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.position = pos
	b.size = sz
	var rad := int(sz.x * 0.5)
	UIThemeFactory.style_button(b, bg, border, UIThemeFactory.TEXT_LIGHT, rad, 2)
	b.add_theme_font_size_override("font_size", font_sz)
	return b


func add_damage_popup(world_pos: Vector3, amount: int, col: Color, prefix: String = "") -> void:
	_popups.append({
		"world_pos": world_pos,
		"text": prefix + str(amount),
		"color": col,
		"timer": 0.75
	})


func _process(delta: float) -> void:
	if arena_ref == null:
		return
	var ph: HeroUnit = arena_ref.player_hero
	if ph == null:
		return

	# Update popups
	var alive_popups: Array = []
	for p in _popups:
		p["timer"] = float(p["timer"]) - delta
		p["world_pos"] = p["world_pos"] + Vector3(0, delta * 1.4, 0)
		if float(p["timer"]) > 0.0:
			alive_popups.append(p)
	_popups = alive_popups
	_bars_layer.queue_redraw()

	# Combine virtual joystick with keyboard WASD / Arrows
	var k_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		k_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		k_vec.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		k_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		k_vec.y += 1.0

	var move2d := _joy_vec if _joy_vec.length_squared() > 0.01 else k_vec
	if move2d.length() > 1.0:
		move2d = move2d.normalized()
	ph.move_input = Vector3(move2d.x, 0.0, move2d.y)

	# Keyboard action hotkeys for desktop convenience
	if Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE):
		_player_attack()
	if Input.is_key_pressed(KEY_1) or Input.is_key_pressed(KEY_Q):
		_player_skill(1)
	if Input.is_key_pressed(KEY_2) or Input.is_key_pressed(KEY_E):
		_player_skill(2)
	if Input.is_key_pressed(KEY_3) or Input.is_key_pressed(KEY_R):
		_player_skill(3)
	if Input.is_key_pressed(KEY_F):
		_player_spell()
	if Input.is_key_pressed(KEY_G):
		_player_regen()
	if Input.is_key_pressed(KEY_B):
		_player_recall()

	# Refresh Scoreboard & Labels
	var secs := int(arena_ref.match_time)
	_lbl_score.text = "BLUE %d   |   %02d:%02d   |   %d RED" % [arena_ref.blue_kills, int(secs / 60), secs % 60, arena_ref.red_kills]
	_lbl_kda.text = "Lv.%d %s   ·   K/D/A: %d/%d/%d   ·   Items: %d/6" % [
		ph.level, ph.unit_name, ph.kills, ph.deaths, ph.assists, ph.owned_items.size()
	]
	_lbl_gold.text = "🪙 %d G" % ph.gold

	# Quick Buy button
	var next_item := ph.get_next_recommended_item()
	if not next_item.is_empty() and ph.gold >= int(next_item.get("cost", 0)):
		_quick_buy_btn.visible = true
		_quick_buy_btn.text = "+ Buy %s (%dG)" % [str(next_item.get("name", "")), int(next_item.get("cost", 0))]
	else:
		_quick_buy_btn.visible = false

	# Cooldown texts on skill buttons
	_update_skill_btn(_btn_sk1, ph.get_skill_def(1), float(ph.skill_cooldowns[1]), ph.mana, "S1")
	_update_skill_btn(_btn_sk2, ph.get_skill_def(2), float(ph.skill_cooldowns[2]), ph.mana, "S2")
	_update_skill_btn(_btn_sk3, ph.get_skill_def(3), float(ph.skill_cooldowns[3]), ph.mana, "ULT")

	if ph.spell_cooldown > 0.0:
		_btn_spell.text = "%.0fs" % ph.spell_cooldown
	else:
		_btn_spell.text = str(ph.spell_def.get("name", "SPL")).substr(0, 5).to_upper()

	_btn_regen.text = "%.0fs" % ph.regen_cooldown if ph.regen_cooldown > 0.0 else "REGEN"
	_btn_recall.text = "RECALL"

	if ph.recall_channel > 0.0:
		_lbl_recall.visible = true
		_lbl_recall.text = "Recalling to Base... %.1fs" % ph.recall_channel
	else:
		_lbl_recall.visible = false

	if not ph.is_alive:
		_lbl_respawn.visible = true
		_lbl_respawn.text = "RESPAWNING IN %.1fs" % maxf(0.0, ph.respawn_timer)
	else:
		_lbl_respawn.visible = false


func _update_skill_btn(btn: Button, sk: Dictionary, cd: float, cur_mana: float, fallback: String) -> void:
	var m_cost := float(sk.get("mana_cost", 0))
	if cd > 0.0:
		btn.text = "%.1fs" % cd
		btn.modulate = Color(0.55, 0.55, 0.65)
	elif cur_mana < m_cost:
		btn.text = "%s\n(%d)" % [fallback, int(m_cost)]
		btn.modulate = Color(0.5, 0.65, 0.95)
	else:
		btn.text = str(sk.get("name", fallback)).substr(0, 6)
		btn.modulate = Color.WHITE


func _draw_world_bars_and_popups() -> void:
	if arena_ref == null or arena_ref.camera == null:
		return
	var cam: Camera3D = arena_ref.camera
	var font := ThemeDB.fallback_font

	for item in arena_ref.get_all_units():
		var u: CombatUnit = item
		if not is_instance_valid(u) or not u.is_alive:
			continue
		# Hide enemy units in brush if far from player
		if u.unit_kind == "hero" and u.team != CombatUnit.TEAM_BLUE and u.is_in_brush and arena_ref.player_hero != null:
			if u.global_position.distance_to(arena_ref.player_hero.global_position) > 9.0:
				continue

		var anchor: Vector3 = u.global_position + Vector3(0, (5.8 if u.unit_kind == "nexus" else (5.0 if u.unit_kind == "turret" else 2.6)), 0)
		if cam.is_position_behind(anchor):
			continue
		var screen_pos := cam.unproject_position(anchor)
		var bar_w := 76.0 if u.unit_kind == "hero" else (90.0 if (u.unit_kind == "turret" or u.unit_kind == "nexus") else 46.0)
		var bar_h := 8.0 if u.unit_kind == "hero" else (10.0 if (u.unit_kind == "turret" or u.unit_kind == "nexus") else 5.0)
		var rect := Rect2(screen_pos.x - bar_w * 0.5, screen_pos.y, bar_w, bar_h)

		_bars_layer.draw_rect(rect.grow(1.5), Color(0.04, 0.06, 0.12, 0.9), true)
		var hp_pct := clampf(u.hp / maxf(1.0, u.max_hp), 0.0, 1.0)
		var fill_col := Color("#3CD485") if u.is_player else (Color("#38D9F5") if u.team == CombatUnit.TEAM_BLUE else (Color("#E69F35") if u.team == CombatUnit.TEAM_NEUTRAL else Color("#F25F5C")))
		_bars_layer.draw_rect(Rect2(rect.position, Vector2(bar_w * hp_pct, bar_h)), fill_col, true)

		if u.unit_kind == "hero":
			# Mana strip + Hero Name/Level
			var mana_pct := clampf(u.mana / maxf(1.0, u.max_mana), 0.0, 1.0)
			_bars_layer.draw_rect(Rect2(rect.position + Vector2(0, bar_h + 1), Vector2(bar_w * mana_pct, 3.0)), Color("#4EA8DE"), true)
			_bars_layer.draw_string(font, rect.position + Vector2(0, -4), "Lv%d %s" % [u.level, u.unit_name], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

	for p in _popups:
		var wp: Vector3 = p["world_pos"]
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		_bars_layer.draw_string(font, sp, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 15, p["color"])


func _on_joy_input(event: InputEvent) -> void:
	var center := Vector2(110, 110)
	if event is InputEventScreenTouch:
		if event.pressed and _joy_touch_idx == -1:
			_joy_touch_idx = event.index
			_update_joy_knob(event.position, center)
		elif not event.pressed and event.index == _joy_touch_idx:
			_joy_touch_idx = -1
			_reset_joy_knob(center)
	elif event is InputEventScreenDrag and event.index == _joy_touch_idx:
		_update_joy_knob(event.position, center)
	elif event is InputEventMouseButton and _joy_touch_idx == -1:
		_joy_mouse_drag = event.pressed
		if _joy_mouse_drag:
			_update_joy_knob(event.position, center)
		else:
			_reset_joy_knob(center)
	elif event is InputEventMouseMotion and _joy_mouse_drag and _joy_touch_idx == -1:
		_update_joy_knob(event.position, center)


func _update_joy_knob(local_pos: Vector2, center: Vector2) -> void:
	var diff := local_pos - center
	if diff.length() > _joy_radius:
		diff = diff.normalized() * _joy_radius
	_joy_vec = diff / _joy_radius
	_joy_knob.position = center + diff - _joy_knob.size * 0.5


func _reset_joy_knob(center: Vector2) -> void:
	_joy_vec = Vector2.ZERO
	_joy_knob.position = center - _joy_knob.size * 0.5


func _player_attack() -> void:
	if arena_ref != null and arena_ref.player_hero != null:
		arena_ref.player_hero.try_basic_attack()


func _player_skill(slot: int) -> void:
	if arena_ref != null and arena_ref.player_hero != null:
		arena_ref.player_hero.try_cast_skill(slot)


func _player_spell() -> void:
	if arena_ref != null and arena_ref.player_hero != null:
		arena_ref.player_hero.try_cast_spell()


func _player_regen() -> void:
	if arena_ref != null and arena_ref.player_hero != null:
		arena_ref.player_hero.try_regen()


func _player_recall() -> void:
	if arena_ref != null and arena_ref.player_hero != null:
		arena_ref.player_hero.try_recall()


func _on_quick_buy() -> void:
	if arena_ref == null or arena_ref.player_hero == null:
		return
	var ph: HeroUnit = arena_ref.player_hero
	var next_it: Dictionary = ph.get_next_recommended_item()
	if not next_it.is_empty():
		arena_ref.player_hero.try_buy_item(str(next_it.get("id", "")))


func _toggle_pause_modal() -> void:
	_pause_modal.visible = not _pause_modal.visible
	get_tree().paused = _pause_modal.visible
