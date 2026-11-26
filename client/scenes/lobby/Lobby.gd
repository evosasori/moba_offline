extends Control

var _showcase_pivot: Node3D
var _showcase_rig: HeroMeshFactory
var _rune_ring: MeshInstance3D
var _preview_hero_id: String = "kael"
var _preview_skin_id: String = "kael_classic"
var _dragging_stage: bool = false
var _difficulty: String = "Normal"

var _lbl_nickname: Label
var _lbl_level: Label
var _lbl_bp: Label
var _lbl_tickets: Label
var _lbl_diamonds: Label
var _lbl_server: Label
var _lbl_hero_banner: Label
var _lbl_skin_banner: Label
var _avatar_swatch: ColorRect

var _diff_buttons: Dictionary = {}
var _active_drawer: Control = null
var _drawer_host: Control
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0
var _modal_layer: Control


func _ready() -> void:
	_build_3d_stage()
	_build_hud()
	GameData.state_updated.connect(_refresh_hud)
	GameData.server_status_changed.connect(_on_server_status_changed)
	GameData.toast_requested.connect(_show_toast)
	_refresh_hud()


func _process(delta: float) -> void:
	if _showcase_rig != null:
		_showcase_rig.animate(delta, 0.0, 0.0, 0.0)
	if _rune_ring != null:
		_rune_ring.rotation.y += delta * 0.45
	if not _dragging_stage and _showcase_pivot != null:
		_showcase_pivot.rotation.y += delta * 0.18
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false


func _build_3d_stage() -> void:
	var svc := SubViewportContainer.new()
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(svc)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#081022")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#4664A8")
	env.ambient_light_energy = 0.85

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	vp.add_child(world_env)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.15, 5.2)
	cam.look_at_from_position(cam.position, Vector3(0.0, 1.15, 0.0), Vector3.UP)
	cam.fov = 44.0
	vp.add_child(cam)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38, -28, 0)
	key_light.light_energy = 1.65
	key_light.light_color = Color("#FFF4DB")
	vp.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-15, 145, 0)
	rim_light.light_energy = 1.2
	rim_light.light_color = Color("#38D9F5")
	vp.add_child(rim_light)

	# Pedestal
	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 1.75
	ped_mesh.bottom_radius = 2.05
	ped_mesh.height = 0.34
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color("#162344")
	ped_mat.metallic = 0.72
	ped_mat.roughness = 0.32
	var ped := MeshInstance3D.new()
	ped.mesh = ped_mesh
	ped.position = Vector3(0, -0.17, 0)
	ped.material_override = ped_mat
	vp.add_child(ped)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.68
	ring_mesh.outer_radius = 1.78
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("#38D9F5")
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("#38D9F5")
	ring_mat.emission_energy_multiplier = 1.5
	_rune_ring = MeshInstance3D.new()
	_rune_ring.mesh = ring_mesh
	_rune_ring.position = Vector3(0, 0.03, 0)
	_rune_ring.material_override = ring_mat
	vp.add_child(_rune_ring)

	_showcase_pivot = Node3D.new()
	vp.add_child(_showcase_pivot)


func _build_hud() -> void:
	# Stage touch/drag detector behind HUD buttons
	var drag_zone := Control.new()
	drag_zone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drag_zone.gui_input.connect(_on_stage_gui_input)
	add_child(drag_zone)

	# --- TOP-LEFT PROFILE PILL ---
	var prof_btn := Button.new()
	prof_btn.position = Vector2(20, 16)
	prof_btn.custom_minimum_size = Vector2(310, 74)
	UIThemeFactory.style_button(prof_btn, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, UIThemeFactory.TEXT_LIGHT, 14, 2)
	prof_btn.pressed.connect(_open_profile_modal)
	add_child(prof_btn)

	var prof_hb := HBoxContainer.new()
	prof_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prof_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prof_hb.add_theme_constant_override("separation", 12)
	prof_btn.add_child(prof_hb)

	var av_frame := PanelContainer.new()
	av_frame.custom_minimum_size = Vector2(54, 54)
	av_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIThemeFactory.style_panel(av_frame, Color("#182850"), UIThemeFactory.GOLD_BRIGHT, 2, 10)
	prof_hb.add_child(av_frame)

	_avatar_swatch = ColorRect.new()
	_avatar_swatch.color = Color("#E05A47")
	_avatar_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av_frame.add_child(_avatar_swatch)

	var prof_vb := VBoxContainer.new()
	prof_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prof_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	prof_hb.add_child(prof_vb)

	_lbl_nickname = Label.new()
	_lbl_nickname.add_theme_font_size_override("font_size", 18)
	_lbl_nickname.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	prof_vb.add_child(_lbl_nickname)

	_lbl_level = Label.new()
	_lbl_level.add_theme_font_size_override("font_size", 13)
	_lbl_level.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	prof_vb.add_child(_lbl_level)

	# --- TOP-RIGHT RESOURCE BAR ---
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -730
	top_right.offset_top = 16
	top_right.offset_right = -20
	top_right.offset_bottom = 66
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	add_child(top_right)

	var bp_pill := _make_currency_pill("BP", Color("#E6B84C"))
	_lbl_bp = bp_pill.get_node("Label")
	top_right.add_child(bp_pill)

	var tkt_pill := _make_currency_pill("TKT", Color("#38D9F5"))
	_lbl_tickets = tkt_pill.get_node("Label")
	top_right.add_child(tkt_pill)

	var dia_btn := Button.new()
	dia_btn.custom_minimum_size = Vector2(142, 46)
	UIThemeFactory.style_button(dia_btn, UIThemeFactory.NAVY_CARD, UIThemeFactory.CYAN, UIThemeFactory.CYAN, 14, 1)
	dia_btn.pressed.connect(func() -> void:
		GameData.grant_sandbox_currency(5000, 100, 500)
		_show_toast("Sandbox Top-Up: +5,000 BP, +100 Tickets, +500 Diamonds!", false)
	)
	_lbl_diamonds = Label.new()
	_lbl_diamonds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lbl_diamonds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_diamonds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_diamonds.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	dia_btn.add_child(_lbl_diamonds)
	top_right.add_child(dia_btn)

	var srv_btn := Button.new()
	srv_btn.custom_minimum_size = Vector2(168, 46)
	UIThemeFactory.style_button(srv_btn, UIThemeFactory.NAVY_CARD, UIThemeFactory.SUCCESS, UIThemeFactory.SUCCESS, 14, 1)
	srv_btn.pressed.connect(func() -> void: GameData.sync_with_server())
	_lbl_server = Label.new()
	_lbl_server.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lbl_server.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_server.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_server.add_theme_font_size_override("font_size", 12)
	srv_btn.add_child(_lbl_server)
	top_right.add_child(srv_btn)

	# --- LEFT VERTICAL STRIP (Events / Quick Swap / History) ---
	var left_strip := VBoxContainer.new()
	left_strip.position = Vector2(20, 114)
	left_strip.add_theme_constant_override("separation", 10)
	add_child(left_strip)

	var daily_btn := Button.new()
	daily_btn.text = "🎁 Daily Quest"
	daily_btn.custom_minimum_size = Vector2(160, 50)
	UIThemeFactory.style_button(daily_btn, Color("#243A6B"), UIThemeFactory.GOLD)
	daily_btn.pressed.connect(func() -> void: GameData.claim_daily_quest())
	left_strip.add_child(daily_btn)

	var swap_btn := Button.new()
	swap_btn.text = "↻ Swap Hero"
	swap_btn.custom_minimum_size = Vector2(160, 50)
	UIThemeFactory.style_button(swap_btn)
	swap_btn.pressed.connect(_cycle_showcase_hero)
	left_strip.add_child(swap_btn)

	var prep_quick := Button.new()
	prep_quick.text = "⚙ Quick Prep"
	prep_quick.custom_minimum_size = Vector2(160, 50)
	UIThemeFactory.style_button(prep_quick)
	prep_quick.pressed.connect(func() -> void: _open_drawer("prep"))
	left_strip.add_child(prep_quick)

	# --- HERO SHOWCASE BANNER (Center-Bottom Left) ---
	var banner := PanelContainer.new()
	banner.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	banner.offset_left = 22
	banner.offset_top = -170
	banner.offset_right = 370
	banner.offset_bottom = -96
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIThemeFactory.style_panel(banner, Color(0.05, 0.08, 0.18, 0.72), Color("#3A5288"), 1, 10)
	add_child(banner)

	var banner_vb := VBoxContainer.new()
	banner.add_child(banner_vb)
	_lbl_hero_banner = Label.new()
	_lbl_hero_banner.add_theme_font_size_override("font_size", 20)
	_lbl_hero_banner.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	banner_vb.add_child(_lbl_hero_banner)
	_lbl_skin_banner = Label.new()
	_lbl_skin_banner.add_theme_font_size_override("font_size", 13)
	_lbl_skin_banner.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	banner_vb.add_child(_lbl_skin_banner)

	# --- RIGHT / BOTTOM-RIGHT PLAY CLUSTER ---
	var play_card := PanelContainer.new()
	play_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	play_card.offset_left = -350
	play_card.offset_top = -255
	play_card.offset_right = -20
	play_card.offset_bottom = -94
	UIThemeFactory.style_panel(play_card, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 2, 16)
	add_child(play_card)

	var play_vb := VBoxContainer.new()
	play_vb.add_theme_constant_override("separation", 8)
	play_card.add_child(play_vb)

	var mode_lbl := Label.new()
	mode_lbl.text = "VS A.I. · 5v5 OFFLINE"
	mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_lbl.add_theme_font_size_override("font_size", 18)
	mode_lbl.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	play_vb.add_child(mode_lbl)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	play_vb.add_child(diff_row)
	for d in ["Easy", "Normal", "Hard"]:
		var db := Button.new()
		db.text = d
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 38)
		db.pressed.connect(func() -> void:
			_difficulty = d
			_refresh_diff_buttons()
		)
		diff_row.add_child(db)
		_diff_buttons[d] = db
	_refresh_diff_buttons()

	var play_btn := Button.new()
	play_btn.text = "PLAY 5v5"
	play_btn.custom_minimum_size = Vector2(220, 62)
	UIThemeFactory.style_gold_cta(play_btn)
	play_btn.pressed.connect(func() -> void: SceneRouter.goto_draft(_difficulty))
	play_vb.add_child(play_btn)

	# --- BOTTOM NAVIGATION BAR (5 MLBB Tabs) ---
	var nav_bar := HBoxContainer.new()
	nav_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav_bar.offset_left = 20
	nav_bar.offset_top = -76
	nav_bar.offset_right = -20
	nav_bar.offset_bottom = -14
	nav_bar.add_theme_constant_override("separation", 10)
	add_child(nav_bar)

	var tabs := [
		["shop", "🛒  Shop"],
		["heroes", "⚔  Heroes"],
		["prep", "🛡  Prep"],
		["bag", "🎒  Bag"],
		["history", "📜  History"]
	]
	for t in tabs:
		var tb := Button.new()
		tb.text = t[1]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 58)
		UIThemeFactory.style_button(tb, Color(0.08, 0.14, 0.28, 0.94), UIThemeFactory.GOLD, UIThemeFactory.TEXT_LIGHT, 12, 2)
		tb.add_theme_font_size_override("font_size", 17)
		var tab_id: String = t[0]
		tb.pressed.connect(func() -> void: _open_drawer(tab_id))
		nav_bar.add_child(tb)

	# Drawer container for Shop/Heroes/Prep/Bag/History
	_drawer_host = Control.new()
	_drawer_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drawer_host.visible = false
	add_child(_drawer_host)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.04, 0.09, 0.65)
	_drawer_host.add_child(dimmer)

	# Modal host (Profile / Sandbox)
	_modal_layer = Control.new()
	_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.visible = false
	add_child(_modal_layer)

	# Toast Notification
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -260
	_toast_panel.offset_top = 84
	_toast_panel.offset_right = 260
	_toast_panel.offset_bottom = 128
	_toast_panel.visible = false
	UIThemeFactory.style_panel(_toast_panel, Color(0.07, 0.14, 0.28, 0.96), UIThemeFactory.GOLD_BRIGHT, 2, 12)
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	_toast_panel.add_child(_toast_label)


func _make_currency_pill(prefix: String, col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(124, 46)
	UIThemeFactory.style_panel(pc, UIThemeFactory.NAVY_CARD, col, 1, 14)
	var lbl := Label.new()
	lbl.name = "Label"
	lbl.text = prefix
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", col)
	pc.add_child(lbl)
	return pc


func _refresh_diff_buttons() -> void:
	for d in _diff_buttons.keys():
		UIThemeFactory.style_tab_button(_diff_buttons[d], d == _difficulty)


func _refresh_hud() -> void:
	var p: Dictionary = GameData.profile
	_lbl_nickname.text = str(p.get("nickname", "TYR"))
	var lvl := int(p.get("level", 1))
	var xp := int(p.get("xp", 0))
	var need := GameData.xp_needed_for_level(lvl)
	_lbl_level.text = "Lv.%d (%d/%d XP) · %s" % [lvl, xp, need, str(p.get("rank_tier", "Offline Legend"))]
	_lbl_bp.text = "BP: %d" % int(p.get("bp", 0))
	_lbl_tickets.text = "TKT: %d" % int(p.get("tickets", 0))
	_lbl_diamonds.text = "💎 %d  (+)" % int(p.get("diamonds", 0))
	_on_server_status_changed(GameData.server_online, GameData.server_status_label)

	var av := str(p.get("avatar_id", "avatar_crimson"))
	_avatar_swatch.color = Color("#38D9F5") if av == "avatar_cyan" else (Color("#E6B84C") if av == "avatar_gold" else Color("#E05A47"))

	_preview_hero_id = str(p.get("showcase_hero_id", "kael"))
	_preview_skin_id = str(p.get("showcase_skin_id", _preview_hero_id + "_classic"))
	_set_showcase_model(_preview_hero_id, _preview_skin_id)


func _on_server_status_changed(is_online: bool, status_text: String) -> void:
	if _lbl_server == null:
		return
	_lbl_server.text = "● " + status_text
	_lbl_server.add_theme_color_override("font_color", UIThemeFactory.SUCCESS if is_online else UIThemeFactory.CYAN)


func _set_showcase_model(hero_id: String, skin_id: String) -> void:
	for c in _showcase_pivot.get_children():
		c.queue_free()
	var skin := GameData.get_skin(skin_id)
	var hero := GameData.get_hero(hero_id)
	_showcase_rig = HeroMeshFactory.build(hero_id, skin)
	_showcase_pivot.add_child(_showcase_rig)
	_lbl_hero_banner.text = "%s — %s" % [str(hero.get("name", hero_id)), str(hero.get("role", ""))]
	_lbl_skin_banner.text = "%s (%s Skin) · Drag stage to rotate 3D" % [str(skin.get("name", "Classic")), str(skin.get("tier", "Classic"))]


func _cycle_showcase_hero() -> void:
	if GameData.owned_heroes.is_empty():
		return
	var cur := str(GameData.profile.get("showcase_hero_id", "kael"))
	var idx := GameData.owned_heroes.find(cur)
	var next_id := str(GameData.owned_heroes[(idx + 1) % GameData.owned_heroes.size()])
	GameData.update_profile({"showcase_hero_id": next_id, "showcase_skin_id": next_id + "_classic"})


func _on_stage_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_dragging_stage = event.pressed
	elif event is InputEventMouseMotion and _dragging_stage and _showcase_pivot != null:
		_showcase_pivot.rotation.y += event.relative.x * 0.01
	elif event is InputEventScreenDrag and _showcase_pivot != null:
		_showcase_pivot.rotation.y += event.relative.x * 0.01


func _open_drawer(tab_id: String) -> void:
	_close_drawer()
	_drawer_host.visible = true

	var panel: Control = null
	match tab_id:
		"shop":
			var sp := ShopPanel.new()
			sp.close_requested.connect(_close_drawer)
			sp.preview_skin_requested.connect(func(hid: String, sid: String) -> void:
				_set_showcase_model(hid, sid)
			)
			panel = sp
		"heroes":
			var hp := HeroesPanel.new()
			hp.close_requested.connect(_close_drawer)
			hp.preview_skin_requested.connect(func(hid: String, sid: String) -> void:
				_set_showcase_model(hid, sid)
			)
			panel = hp
		"prep":
			var pp := PrepPanel.new()
			pp.close_requested.connect(_close_drawer)
			panel = pp
		"bag":
			panel = _build_bag_panel()
		"history":
			panel = _build_history_panel()

	if panel != null:
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.offset_left = 44
		panel.offset_top = 84
		panel.offset_right = -44
		panel.offset_bottom = -86
		_drawer_host.add_child(panel)
		_active_drawer = panel


func _close_drawer() -> void:
	if _active_drawer != null:
		_active_drawer.queue_free()
		_active_drawer = null
	_drawer_host.visible = false


func _build_bag_panel() -> Control:
	var panel := PanelContainer.new()
	UIThemeFactory.style_panel(panel, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 2, 16)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := Label.new()
	t.text = "INVENTORY · OWNED HEROES, SKINS & CURRENCIES"
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cb := Button.new()
	cb.text = "✕ Close"
	cb.custom_minimum_size = Vector2(110, 44)
	UIThemeFactory.style_button(cb, Color("#3A1D2B"), UIThemeFactory.DANGER)
	cb.pressed.connect(_close_drawer)
	head.add_child(cb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)

	var cur := Label.new()
	cur.text = "Battle Points: %d   |   Tickets: %d   |   Diamonds: %d" % [
		int(GameData.profile.get("bp", 0)),
		int(GameData.profile.get("tickets", 0)),
		int(GameData.profile.get("diamonds", 0))
	]
	cur.add_theme_color_override("font_color", UIThemeFactory.CYAN)
	inner.add_child(cur)

	var h_lbl := Label.new()
	h_lbl.text = "Owned Heroes (%d / %d): %s" % [GameData.owned_heroes.size(), GameData.heroes.size(), ", ".join(GameData.owned_heroes)]
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(h_lbl)

	var s_lbl := Label.new()
	s_lbl.text = "Owned Skins (%d / %d): %s" % [GameData.owned_skins.size(), GameData.skins.size(), ", ".join(GameData.owned_skins)]
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(s_lbl)

	return panel


func _build_history_panel() -> Control:
	var panel := PanelContainer.new()
	UIThemeFactory.style_panel(panel, UIThemeFactory.NAVY_GLASS, UIThemeFactory.GOLD, 2, 16)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := Label.new()
	t.text = "MATCH HISTORY · 5V5 OFFLINE"
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cb := Button.new()
	cb.text = "✕ Close"
	cb.custom_minimum_size = Vector2(110, 44)
	UIThemeFactory.style_button(cb, Color("#3A1D2B"), UIThemeFactory.DANGER)
	cb.pressed.connect(_close_drawer)
	head.add_child(cb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	if GameData.match_history.is_empty():
		var empty := Label.new()
		empty.text = "No offline 5v5 matches recorded yet. Tap PLAY 5v5 to start your first match!"
		empty.add_theme_color_override("font_color", UIThemeFactory.TEXT_MUTED)
		list.add_child(empty)
	else:
		for m in GameData.match_history:
			var row := PanelContainer.new()
			var win := str(m.get("result", "WIN")) == "WIN"
			UIThemeFactory.style_panel(row, UIThemeFactory.NAVY_CARD, UIThemeFactory.SUCCESS if win else UIThemeFactory.DANGER, 1, 10)
			var lbl := Label.new()
			var hero := GameData.get_hero(str(m.get("hero_id", "")))
			lbl.text = "%s  |  %s (%s AI)  |  K/D/A: %d/%d/%d  |  Gold: %d  |  %ds %s" % [
				str(m.get("result", "")),
				str(hero.get("name", m.get("hero_id", ""))),
				str(m.get("difficulty", "Normal")),
				int(m.get("kills", 0)),
				int(m.get("deaths", 0)),
				int(m.get("assists", 0)),
				int(m.get("gold", 0)),
				int(m.get("duration_sec", 0)),
				" ★ MVP" if bool(m.get("mvp", false)) else ""
			]
			lbl.add_theme_color_override("font_color", UIThemeFactory.SUCCESS if win else UIThemeFactory.DANGER)
			row.add_child(lbl)
			list.add_child(row)

	return panel


func _open_profile_modal() -> void:
	for c in _modal_layer.get_children():
		c.queue_free()
	_modal_layer.visible = true

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.06, 0.72)
	_modal_layer.add_child(bg)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -280
	pc.offset_top = -220
	pc.offset_right = 280
	pc.offset_bottom = 220
	UIThemeFactory.style_panel(pc, UIThemeFactory.NAVY_PANEL, UIThemeFactory.GOLD_BRIGHT, 2, 16)
	_modal_layer.add_child(pc)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := Label.new()
	title.text = "PROFILE & LOCAL SERVER SETTINGS"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UIThemeFactory.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close := Button.new()
	close.text = "✕"
	close.custom_minimum_size = Vector2(44, 40)
	UIThemeFactory.style_button(close, Color("#3A1D2B"), UIThemeFactory.DANGER)
	close.pressed.connect(func() -> void: _modal_layer.visible = false)
	hdr.add_child(close)

	var nick_edit := LineEdit.new()
	nick_edit.text = str(GameData.profile.get("nickname", "TYR"))
	nick_edit.placeholder_text = "Player Nickname"
	vb.add_child(nick_edit)

	var av_row := HBoxContainer.new()
	av_row.add_theme_constant_override("separation", 8)
	vb.add_child(av_row)
	for av_pair in [["avatar_crimson", "Crimson"], ["avatar_cyan", "Cyan"], ["avatar_gold", "Gold"]]:
		var ab := Button.new()
		ab.text = av_pair[1]
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.custom_minimum_size = Vector2(0, 42)
		UIThemeFactory.style_button(ab)
		var aid: String = av_pair[0]
		ab.pressed.connect(func() -> void: GameData.update_profile({"avatar_id": aid}))
		av_row.add_child(ab)

	var srv_edit := LineEdit.new()
	srv_edit.text = GameData.server_url
	srv_edit.placeholder_text = "http://127.0.0.1:8080"
	vb.add_child(srv_edit)

	var grant_btn := Button.new()
	grant_btn.text = "+ Grant Sandbox Funds (10,000 BP + 1,000 💎)"
	grant_btn.custom_minimum_size = Vector2(0, 46)
	UIThemeFactory.style_button(grant_btn, Color("#163B59"), UIThemeFactory.CYAN, UIThemeFactory.CYAN)
	grant_btn.pressed.connect(func() -> void:
		GameData.grant_sandbox_currency(10000, 200, 1000)
		_show_toast("Granted +10,000 BP, +200 Tickets, +1,000 Diamonds!", false)
	)
	vb.add_child(grant_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Profile & Reconnect Go Server"
	save_btn.custom_minimum_size = Vector2(0, 48)
	UIThemeFactory.style_gold_cta(save_btn)
	save_btn.add_theme_font_size_override("font_size", 16)
	save_btn.pressed.connect(func() -> void:
		GameData.update_profile({"nickname": nick_edit.text})
		GameData.set_server_url(srv_edit.text)
		_modal_layer.visible = false
	)
	vb.add_child(save_btn)


func _show_toast(message: String, is_error: bool) -> void:
	if _toast_panel == null:
		return
	_toast_label.text = message
	_toast_label.add_theme_color_override("font_color", UIThemeFactory.DANGER if is_error else UIThemeFactory.GOLD_BRIGHT)
	_toast_panel.visible = true
	_toast_timer = 2.8
