extends Node

enum StoryStep { SHOP, GATHER, PARTY, FINISHED }

const SAVE_PATH := "user://meown_save.json"
# Use the shorter physical edge so rotating the device does not change the policy.
const TABLET_SHORT_EDGE_INCHES := 3.75 # 600 units at the standard 160 dpi.
const LANDSCAPE_VIEWPORT_HEIGHT := 800
const MIN_LANDSCAPE_VIEWPORT_WIDTH := 1088
const MAX_LANDSCAPE_VIEWPORT_WIDTH := 1280
const MINIGAMES := {
	"shop": "res://scenes/minigames/match3/Match3.tscn",
	"catio": "res://scenes/minigames/catio/CatIO.tscn"
}

# The search scene is made by the other team member. Set its path here
# when that scene is added to the project.
var search_scene_path := "res://scenes/minigames/hidden_object/HiddenObject.tscn"

const FOOD_TEXTURES := [
	preload("res://assets/minigames/match3/fish.png"), preload("res://assets/minigames/match3/milk.png"),
	preload("res://assets/minigames/match3/cupcake.png"), preload("res://assets/minigames/match3/donut.png"),
	preload("res://assets/minigames/match3/cheese.png"), preload("res://assets/minigames/match3/chicken.png")
]
var map_location := "search"
var picnic_arrival := ""
var groceries: Array[int] = []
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

var story_step: int = StoryStep.SHOP
const INITIAL_HIGH_SCORES := {"match3": 0, "catio": 0}
var high_scores: Dictionary = INITIAL_HIGH_SCORES.duplicate()

func _ready() -> void:
	load_game()
	if OS.has_feature("android") or OS.has_feature("auroraos"):
		get_window().size_changed.connect(_update_mobile_layout)
		_apply_mobile_orientation()
		_update_mobile_layout()

func _update_mobile_layout() -> void:
	var window := get_window()
	if window.size.y <= 0:
		return
	var design := Vector2i(480, 800)
	if window.size.x >= window.size.y:
		var aspect := float(window.size.x) / window.size.y
		var width := roundi(aspect * LANDSCAPE_VIEWPORT_HEIGHT)
		width = clampi(width, MIN_LANDSCAPE_VIEWPORT_WIDTH, MAX_LANDSCAPE_VIEWPORT_WIDTH)
		design = Vector2i(width, LANDSCAPE_VIEWPORT_HEIGHT)
	if window.content_scale_size != design:
		window.content_scale_size = design

func interface_safe_rect(viewport: Viewport) -> Rect2:
	var bounds := viewport.get_visible_rect()
	var safe := bounds
	var is_aurora := OS.has_feature("auroraos")
	# Aurora's display safe area can keep portrait dimensions after the window rotates.
	var is_aurora_landscape := is_aurora and bounds.size.x > bounds.size.y
	if viewport is Window and not is_aurora_landscape and (OS.has_feature("mobile") or is_aurora):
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

func uses_compact_landscape(available: Vector2) -> bool:
	return available.x >= 700.0 and available.x > available.y and available.x < available.y * 1.5

func _apply_mobile_orientation() -> void:
	var screen_size := DisplayServer.screen_get_size()
	var dpi := DisplayServer.screen_get_dpi()
	var is_tablet := dpi > 0 and float(mini(screen_size.x, screen_size.y)) / dpi >= TABLET_SHORT_EDGE_INCHES
	var orientation := DisplayServer.SCREEN_LANDSCAPE if is_tablet else DisplayServer.SCREEN_PORTRAIT
	DisplayServer.screen_set_orientation(orientation)

func is_unlocked(game_key: String) -> bool:
	match game_key:
		"shop":
			return true
		"search":
			return OS.has_feature("aurora_sdk") or story_step >= StoryStep.GATHER
		"catio":
			return OS.has_feature("aurora_sdk") or story_step >= StoryStep.PARTY
	return false

func start_minigame(game_key: String) -> bool:
	if not is_unlocked(game_key):
		return false
	var scene_path := str(MINIGAMES.get(game_key, ""))
	if game_key == "search":
		scene_path = search_scene_path
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return false
	if get_tree().change_scene_to_file(scene_path) != OK:
		return false
	map_location = game_key
	return true

func complete_shop(purchases: Array[int]) -> void:
	groceries.assign(purchases)
	picnic_arrival = "food"
	if story_step < StoryStep.GATHER:
		story_step = StoryStep.GATHER
	save_game()

func complete_search() -> void:
	if story_step == StoryStep.GATHER:
		story_step = StoryStep.PARTY
		picnic_arrival = "decor"
		save_game()

func complete_party() -> void:
	if story_step == StoryStep.PARTY:
		story_step = StoryStep.FINISHED
		picnic_arrival = "guests"
		save_game()

func return_to_map() -> void:
	get_tree().change_scene_to_file("res://scenes/map/WorldMap.tscn")

func reset_progress() -> Error:
	if FileAccess.file_exists(SAVE_PATH):
		var error := DirAccess.remove_absolute(SAVE_PATH)
		if error != OK:
			return error
	story_step = StoryStep.SHOP
	map_location = "search"
	picnic_arrival = ""
	groceries.clear()
	seen_dialogues.clear()
	high_scores = INITIAL_HIGH_SCORES.duplicate()
	return OK

func save_game() -> void:
	if OS.is_debug_build():
		return
	var data := {
		"story_step": story_step,
		"groceries": groceries,
		"seen_dialogues": seen_dialogues,
		"high_scores": high_scores
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_line(JSON.stringify(data))

func load_game() -> void:
	if OS.is_debug_build() or not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	story_step = clampi(int(parsed.get("story_step", StoryStep.SHOP)), StoryStep.SHOP, StoryStep.FINISHED)
	map_location = ["search", "shop", "search", "catio"][story_step]
	seen_dialogues = parsed.get("seen_dialogues", ["intro"] if story_step > StoryStep.SHOP else [])
	groceries.clear()
	for kind in parsed.get("groceries", []):
		if (kind is float or kind is int) and int(kind) >= 0 and int(kind) < FOOD_TEXTURES.size():
			groceries.append(int(kind))
	var saved_scores: Variant = parsed.get("high_scores", {})
	if saved_scores is Dictionary:
		high_scores = saved_scores
