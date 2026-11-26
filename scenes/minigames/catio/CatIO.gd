extends Node2D

const RESULT_PANEL := preload("res://scenes/minigames/ResultPanel.tscn")

@export var food_scene: PackedScene
@export var cat_scene: PackedScene
@onready var ysort: Node2D = $YSort
@onready var player: Area2D = $YSort/Cat
@onready var camera: Camera2D = $YSort/Camera2D
@onready var food_timer: Timer = $FoodTimer
@onready var time_label: Label = $UI/UIRoot/TimeLabel
@onready var mass_label: Label = $UI/UIRoot/MassLabel

const TARGET_MASS := 200
const CAFE_BG := Color("#FAD2B8")
const CAFE_PANEL := Color("#FFF0D8")
const CAFE_BROWN := Color("#65372F")
const CAFE_PINK := Color("#F2A5B5")
const CAFE_MUTED := Color("#A7654F")
const BOT_COLORS := [
	Color("#F2A5B5"), Color("#A9C8E3"), Color("#B8C98A"),
	Color("#C4A4D8"), Color("#FFD6A8"), Color("#E58E82")
]
const BOT_NAMES := ["Пончик", "Луна", "Милки", "Персик", "Плюша", "Кекс"]
const SMALL_BOT_COUNT := 3

const ROOMS := preload("res://scenes/minigames/hidden_object/SearchLevels.gd")
const BONUS_TYPES := ["shield", "mass", "speed"]
var notice_left := 0.0
var started := false
var notice: Label
var progress: ProgressBar
var max_food := 180
var elapsed_time := 0.0
var shown_seconds := -1
var shown_mass := -1
var leaderboard_label: Label
var leaderboard_scores: Label
var game_over := false
var leaderboard_refresh_timer := 0.0
var map_button: Button

var sound_slot := GameAudio.SoundButtonSlot.new()

func _ready() -> void:
	sound_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI/UIRoot.add_child(sound_slot)
	GameAudio.place_button_at(sound_slot)
	food_timer.wait_time = 0.30
	food_timer.timeout.connect(_on_food_timer_timeout)
	if not food_scene:
		food_scene = load("res://scenes/minigames/catio/Food.tscn")
	if not cat_scene:
		cat_scene = load("res://scenes/minigames/catio/Cat.tscn")
	camera.zoom = Vector2.ONE * 1.3
	# Keep the camera view inside the pink arena so the outer clear-color area is never exposed.
	camera.limit_left = -1000
	camera.limit_top = -1000
	camera.limit_right = 1000
	camera.limit_bottom = 1000
	_setup_arena()
	_setup_hud()
	get_viewport().size_changed.connect(_update_hud_layout)
	_update_hud_layout()
	_spawn_bots()
	_update_leaderboard()
	for i in range(90):
		spawn_food()

	if GameState.is_unlocked("catio"):
		for room_index in ROOMS.LEVELS.size():
			for item in ROOMS.LEVELS[room_index].items:
				var bonus = food_scene.instantiate()
				bonus.texture = item.texture
				bonus.bonus = BONUS_TYPES[room_index]
				bonus.add_to_group("party_bonus")
				bonus.position = Vector2(randf_range(-800,800), randf_range(-800,800))
				$FoodLayer.add_child(bonus)
	get_tree().call_group("cats", "set_physics_process", false)
	food_timer.stop()
	player.connect("steered", _start_round, CONNECT_ONE_SHOT)
	player.connect("bonus_used", _show_bonus)
	var dialogue := "catio"
	if OS.has_feature("aurora_sdk") and GameState.story_step < GameState.StoryStep.PARTY:
		dialogue = "catio_practice"
	GameState.introduce(self, dialogue)

func _start_round() -> void:
	started = true
	notice.hide()
	get_tree().call_group("cats", "set_physics_process", true)
	food_timer.start()

func _show_bonus(message: String) -> void:
	notice_left = 2.5
	notice.text = message
	notice.show()

func _process(delta: float) -> void:
	if not started or game_over or not is_instance_valid(player):
		return
	var player_mass := float(player.get("mass"))
	if player.get("is_eaten"):
		_finish_round(false, int(player_mass))
		return
	if player_mass >= TARGET_MASS:
		_finish_round(true, int(player_mass))
		return
	elapsed_time += delta
	if notice_left > 0:
		notice_left -= delta
		if notice_left <= 0:
			notice.hide()
	if is_instance_valid(camera):
		camera.global_position = camera.global_position.lerp(player.global_position, min(delta * 7.0, 1.0))
	# Keep the cat prominent at the start; zoom out noticeably as its mass grows.
	# Не позволяем камере показать область за пределами квадратной арены.
	# На широком планшете минимальный zoom зависит от ширины экрана.
	var minimum_zoom := _minimum_arena_zoom()
	var target_zoom: float = maxf(minimum_zoom, clampf(1.30 - (player_mass / 1500.0), 0.50, 1.30))
	camera.zoom = camera.zoom.lerp(Vector2.ONE * target_zoom, min(delta * 2.5, 1.0))
	if int(elapsed_time) != shown_seconds:
		shown_seconds = int(elapsed_time)
		time_label.text = "ВРЕМЯ  %02d:%02d" % [shown_seconds / 60, shown_seconds % 60]
	if int(player_mass) != shown_mass:
		shown_mass = int(player_mass)
		progress.value = shown_mass
		mass_label.text = "МАССА  %d / %d" % [shown_mass, TARGET_MASS]
	leaderboard_refresh_timer -= delta
	if leaderboard_refresh_timer <= 0.0:
		leaderboard_refresh_timer = 0.5
		_update_leaderboard()

func _setup_arena() -> void:
	var background := $Background as Polygon2D
	background.color = CAFE_BG
	var border := Line2D.new()
	border.points = background.polygon
	border.closed = true
	border.width = 12
	border.default_color = CAFE_BROWN
	background.add_child(border)
	var tiles := Line2D.new()
	tiles.points = border.points
	tiles.closed = true
	tiles.width = 32
	tiles.default_color = Color("#dfa78f")
	background.add_child(tiles)
	background.move_child(tiles, 0)

func _setup_hud() -> void:
	for label in [time_label, mass_label]:
		label.add_theme_color_override("font_color", CAFE_BROWN)
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_constant_override("outline_size", 2)
		label.add_theme_color_override("font_outline_color", CAFE_PANEL)
		label.add_theme_color_override("font_shadow_color", CAFE_MUTED)
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
	time_label.text = "ВРЕМЯ  00:00"
	mass_label.text = "МАССА  %d / %d" % [int(player.get("mass")), TARGET_MASS]
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = TARGET_MASS
	progress.value = player.get("mass")
	mass_label.add_child(progress)
	progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	progress.offset_top = -4
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice = Label.new()
	$UI/UIRoot.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	notice.offset_top = -120
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.text = "Коснись поля, чтобы побежать"
	notice.add_theme_color_override("font_color", CAFE_BROWN)
	notice.add_theme_color_override("font_outline_color", CAFE_PANEL)
	notice.add_theme_constant_override("outline_size", 4)
	var panel := PanelContainer.new()
	panel.name = "Leaderboard"
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = CAFE_PANEL
	style.border_color = CAFE_PINK
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	$UI/UIRoot.add_child(panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "Топ котиков"
	heading.add_theme_font_size_override("font_size", 16)
	column.add_child(heading)
	var rows := HBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 8)
	column.add_child(rows)
	leaderboard_label = Label.new()
	leaderboard_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(leaderboard_label)
	leaderboard_scores = Label.new()
	leaderboard_scores.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rows.add_child(leaderboard_scores)

	map_button = Button.new()
	map_button.theme = panel.theme
	map_button.text = "НА КАРТУ"
	map_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	map_button.offset_left = 16
	map_button.offset_top = -58
	map_button.offset_right = 134
	map_button.offset_bottom = -16
	map_button.add_theme_font_size_override("font_size", 13)
	map_button.add_theme_color_override("font_color", CAFE_BROWN)
	var map_style := StyleBoxFlat.new()
	map_style.bg_color = CAFE_PANEL
	map_style.border_color = CAFE_PINK
	map_style.set_border_width_all(2)
	map_style.set_corner_radius_all(8)
	map_button.add_theme_stylebox_override("normal", map_style)
	map_button.pressed.connect(_return_to_map)
	$UI/UIRoot.add_child(map_button)


func _update_hud_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var safe := GameState.interface_safe_rect(get_viewport())
	var hud_root: Control = $UI/UIRoot
	hud_root.offset_left = safe.position.x
	hud_root.offset_top = safe.position.y
	hud_root.offset_right = safe.end.x - viewport_size.x
	hud_root.offset_bottom = safe.end.y - viewport_size.y
	var compact_hud := safe.size.x < 420.0
	var tablet_hud := viewport_size.x >= 700.0 or viewport_size.y >= 1000.0
	var hud_font := 13 if compact_hud else (20 if tablet_hud else 16)
	var hud_width := minf(240.0 if tablet_hud else 174.0, safe.size.x * 0.44)
	for label in [time_label, mass_label]:
		label.add_theme_font_size_override("font_size", hud_font)

	time_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	time_label.offset_left = 20 if tablet_hud else 16
	time_label.offset_top = 18 if tablet_hud else 16
	time_label.offset_right = time_label.offset_left + hud_width
	time_label.offset_bottom = 58 if tablet_hud else 48
	sound_slot.position = Vector2(time_label.offset_left, time_label.offset_bottom + 6.0)

	mass_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mass_label.offset_left = -hud_width
	mass_label.offset_top = time_label.offset_top
	mass_label.offset_right = -20 if tablet_hud else -16
	mass_label.offset_bottom = mass_label.offset_top + (40 if tablet_hud else 32)

	var leaderboard := $UI/UIRoot.get_node_or_null("Leaderboard") as PanelContainer
	if leaderboard != null:
		var panel_width := 210.0 if tablet_hud else 150.0
		leaderboard.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		leaderboard.offset_left = -panel_width - (20.0 if tablet_hud else 16.0)
		leaderboard.offset_top = mass_label.offset_bottom + (14 if tablet_hud else 10)
		leaderboard.offset_right = -20 if tablet_hud else -16
		leaderboard.offset_bottom = leaderboard.offset_top
		leaderboard.custom_minimum_size = Vector2(panel_width, 0)
		for label in [leaderboard_label, leaderboard_scores]:
			label.add_theme_font_size_override("font_size", 15 if tablet_hud else 14)

	if is_instance_valid(map_button):
		map_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		map_button.offset_left = 20 if tablet_hud else 16
		map_button.offset_top = -70 if tablet_hud else -64
		map_button.offset_right = 170 if tablet_hud else 134
		map_button.offset_bottom = -18 if tablet_hud else -16
		map_button.add_theme_font_size_override("font_size", 17 if tablet_hud else 13)

func _minimum_arena_zoom() -> float:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return 0.5
	return maxf(0.5, maxf(viewport_size.x, viewport_size.y) / 2000.0)


func _finish_round(won: bool, final_mass: int) -> void:
	game_over = true
	progress.value = final_mass
	notice.hide()
	food_timer.stop()
	mass_label.text = "МАССА  %d / %d" % [final_mass, TARGET_MASS]
	if final_mass > int(GameState.high_scores.get("catio", 0)):
		GameState.high_scores["catio"] = final_mass
		GameState.save_game()
	if won:
		GameState.complete_party()
	ysort.process_mode = Node.PROCESS_MODE_DISABLED
	var panel = RESULT_PANEL.instantiate()
	$UI.add_child(panel)
	var summary := "Твоя масса: %d · Рекорд: %d" % [final_mass, GameState.high_scores.get("catio", 0)]
	if won:
		panel.present_victory("Вечеринка удалась!", summary)
	else:
		var title := "Ты коснулась края арены!" if player.get("hit_boundary") else "Тебя съели!"
		panel.present(title, summary, func(): get_tree().reload_current_scene())

func _spawn_bots() -> void:
	var testing := OS.has_feature("editor") and FileAccess.file_exists("res://project.godot")
	var small_bot_count := BOT_NAMES.size() if testing else SMALL_BOT_COUNT
	var spawn_angle := randf() * TAU
	for i in range(BOT_NAMES.size()):
		var bot: Area2D = cat_scene.instantiate() as Area2D
		bot.set("is_player", false)
		bot.set("kitten_name", BOT_NAMES[i])
		bot.set("markings", i + 1)
		bot.set("body_color", BOT_COLORS[i])
		if i < small_bot_count:
			bot.set("mass", randf_range(9.0, 14.0))
			var direction := Vector2.from_angle(spawn_angle + TAU * i / small_bot_count)
			bot.position = player.position + direction * randf_range(150.0, 260.0)
		else:
			bot.set("mass", randf_range(24.0, 55.0))
			bot.position = Vector2(randf_range(-780, 780), randf_range(-780, 780))
		ysort.add_child(bot)

func _update_leaderboard() -> void:
	if not is_instance_valid(leaderboard_label):
		return
	var cats: Array[Node] = []
	for cat_node in get_tree().get_nodes_in_group("cats"):
		if is_instance_valid(cat_node) and not cat_node.is_queued_for_deletion():
			cats.append(cat_node)
	cats.sort_custom(func(a: Node, b: Node) -> bool:
		return float(a.get("mass")) > float(b.get("mass"))
	)
	var lines := PackedStringArray()
	var scores := PackedStringArray()
	for i in range(mini(5, cats.size())):
		var cat: Area2D = cats[i] as Area2D
		var cat_display_name: String = str(cat.get("kitten_name"))
		lines.append("%d. %s" % [i + 1, cat_display_name])
		scores.append(str(int(cat.get("mass"))))
	leaderboard_label.text = "\n".join(lines)
	leaderboard_scores.text = "\n".join(scores)

func spawn_food() -> void:
	if get_tree().get_node_count_in_group("food") >= max_food:
		return
	var food: Area2D = food_scene.instantiate() as Area2D
	var kind := randi_range(0, GameState.FOOD_TEXTURES.size()-1) if GameState.groceries.is_empty() else int(GameState.groceries.pick_random())
	food.set("texture", GameState.FOOD_TEXTURES[kind])
	food.add_to_group("food")
	food.position = Vector2(randf_range(-900, 900), randf_range(-900, 900))
	$FoodLayer.add_child(food)

func _on_food_timer_timeout() -> void:
	spawn_food()


func _return_to_map() -> void:
	GameState.return_to_map()
