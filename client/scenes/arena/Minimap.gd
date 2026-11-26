class_name Minimap
extends Control

var arena_ref = null


func _ready() -> void:
	custom_minimum_size = Vector2(176, 176)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var s := size
	# Background
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.11, 0.20, 0.92), true)
	draw_rect(Rect2(Vector2.ZERO, s), UIThemeFactory.GOLD, false, 2.0)

	# River diagonal (NW to SE)
	draw_line(Vector2(10, 10), Vector2(s.x - 10, s.y - 10), Color("#1E88B8"), 8.0)

	# 3 Lanes (Blue SW -> Red NE)
	var sw := _world_to_mini(Vector3(-48, 0, 48))
	var nw := _world_to_mini(Vector3(-48, 0, -48))
	var ne := _world_to_mini(Vector3(48, 0, -48))
	var se := _world_to_mini(Vector3(48, 0, 48))
	var lane_col := Color(0.32, 0.39, 0.50, 0.85)
	draw_line(sw, nw, lane_col, 4.0)
	draw_line(nw, ne, lane_col, 4.0)
	draw_line(sw, se, lane_col, 4.0)
	draw_line(se, ne, lane_col, 4.0)
	draw_line(sw, ne, lane_col, 4.0)

	if arena_ref == null:
		return

	# Turrets & Nexuses
	for t in arena_ref.turrets:
		if not is_instance_valid(t) or not t.is_alive:
			continue
		var p := _world_to_mini(t.global_position)
		var col := Color("#38D9F5") if t.team == CombatUnit.TEAM_BLUE else Color("#F25F5C")
		var rad := 5.5 if t.is_nexus else 3.2
		draw_rect(Rect2(p - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), col, true)

	# Minions (tiny dots)
	for m in arena_ref.minions:
		if not is_instance_valid(m) or not m.is_alive:
			continue
		var p := _world_to_mini(m.global_position)
		var col := Color("#74C7FF") if m.team == CombatUnit.TEAM_BLUE else Color("#FF8888")
		draw_circle(p, 1.8, col)

	# Creeps
	for c in arena_ref.creeps:
		if not is_instance_valid(c) or not c.is_alive:
			continue
		var p := _world_to_mini(c.global_position)
		draw_circle(p, 3.6 if c.is_boss else 2.5, Color("#D685FF") if c.is_boss else Color("#F2B84B"))

	# Heroes
	for h in arena_ref.heroes:
		if not is_instance_valid(h) or not h.is_alive:
			continue
		# Hide enemy hero inside brush unless player is close
		if h.team != CombatUnit.TEAM_BLUE and h.is_in_brush and arena_ref.player_hero != null:
			if h.global_position.distance_to(arena_ref.player_hero.global_position) > 9.0:
				continue
		var p := _world_to_mini(h.global_position)
		if h.is_player:
			draw_circle(p, 6.2, Color("#3CD485"))
			draw_arc(p, 7.2, 0.0, TAU, 16, Color.WHITE, 1.5)
		else:
			var col := Color("#38D9F5") if h.team == CombatUnit.TEAM_BLUE else Color("#F25F5C")
			draw_circle(p, 4.6, col)


func _world_to_mini(pos: Vector3) -> Vector2:
	var half := ArenaMapBuilder.ARENA_HALF
	var nx := (pos.x + half) / (half * 2.0)
	var nz := (pos.z + half) / (half * 2.0)
	return Vector2(clampf(nx, 0.03, 0.97) * size.x, clampf(nz, 0.03, 0.97) * size.y)
