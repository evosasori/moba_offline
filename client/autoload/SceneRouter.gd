extends Node

var pending_match_config: Dictionary = {
	"player_hero_id": "kael",
	"player_skin_id": "kael_classic",
	"difficulty": "Normal",
	"ally_bots": [],
	"enemy_bots": []
}

var last_match_report: Dictionary = {}


func goto_lobby() -> void:
	get_tree().change_scene_to_file("res://scenes/lobby/Lobby.tscn")


func goto_draft(difficulty: String = "Normal") -> void:
	pending_match_config["difficulty"] = difficulty
	get_tree().change_scene_to_file("res://scenes/draft/DraftSelect.tscn")


func goto_arena(config: Dictionary) -> void:
	pending_match_config = config.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/arena/Arena3D.tscn")


func goto_post_match(report: Dictionary) -> void:
	last_match_report = report.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/postmatch/PostMatch.tscn")
