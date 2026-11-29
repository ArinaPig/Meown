extends Node

enum StoryStep { SHOP, GATHER, PARTY, FINISHED }

const SAVE_PATH := "user://meown_save.json"
# Temporary development switch: lets testers open every minigame from the map.
const TEST_MODE := true
const MINIGAMES := {
	"shop": "res://scenes/minigames/match3/Match3.tscn",
	"catio": "res://scenes/minigames/catio/CatIO.tscn"
}

# The search scene is made by the other team member. Set its path here
# when that scene is added to the project.
var search_scene_path := "res://scenes/minigames/hidden_object/HiddenObject.tscn"

var story_step: int = StoryStep.SHOP
var high_scores: Dictionary = {"match3": 0, "catio": 0}
var seen_dialogues: Array = []

func introduce(scene: Node, key: String) -> void:
	if key in seen_dialogues:
		return
	var dialogue := preload("res://scenes/StoryDialogue.gd").new()
	scene.add_child(dialogue)
	dialogue.acknowledged.connect(func():
		seen_dialogues.append(key)
		save_game()
	)
	dialogue.play(key)

func _ready() -> void:
	load_game()

func interface_safe_rect(viewport: Viewport) -> Rect2:
	var bounds := viewport.get_visible_rect()
	var safe := bounds
	if viewport is Window and (OS.has_feature("mobile") or OS.has_feature("auroraos")):
		var screen_area := Rect2(DisplayServer.get_display_safe_area())
		var local_area := viewport.get_screen_transform().affine_inverse() * screen_area
		var visible_area := bounds.intersection(local_area)
		if visible_area.has_area():
			safe = visible_area

	# Некоторые телефоны рисуют системную капсулу поверх полноэкранной игры.
	if bounds.size.y >= bounds.size.x * 1.85:
		var reserved := minf(54.0, ceilf(bounds.size.x * 0.105))
		var extra := maxf(0.0, bounds.position.y + reserved - safe.position.y)
		safe = safe.grow_side(SIDE_TOP, -extra)
	return safe

func is_unlocked(game_key: String) -> bool:
	if TEST_MODE:
		return true
	match game_key:
		"shop":
			return true
		"search":
			return story_step >= StoryStep.GATHER
		"catio":
			return story_step >= StoryStep.PARTY
	return false

func start_minigame(game_key: String) -> bool:
	if not is_unlocked(game_key):
		return false
	var scene_path := str(MINIGAMES.get(game_key, ""))
	if game_key == "search":
		scene_path = search_scene_path
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return false
	get_tree().change_scene_to_file(scene_path)
	return true

func complete_shop() -> void:
	if story_step < StoryStep.GATHER:
		story_step = StoryStep.GATHER
		save_game()

func complete_search() -> void:
	if story_step < StoryStep.PARTY:
		story_step = StoryStep.PARTY
		save_game()

func complete_party() -> void:
	if story_step < StoryStep.FINISHED:
		story_step = StoryStep.FINISHED
		save_game()

func return_to_map() -> void:
	get_tree().change_scene_to_file("res://scenes/map/WorldMap.tscn")

func save_game() -> void:
	var data := {
		"story_step": story_step,
		"seen_dialogues": seen_dialogues,
		"high_scores": high_scores
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_line(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	story_step = clampi(int(parsed.get("story_step", StoryStep.SHOP)), StoryStep.SHOP, StoryStep.FINISHED)
	var saved_dialogues: Variant = parsed.get("seen_dialogues", [])
	if saved_dialogues is Array:
		seen_dialogues = saved_dialogues
	var saved_scores: Variant = parsed.get("high_scores", {})
	if saved_scores is Dictionary:
		high_scores = saved_scores
