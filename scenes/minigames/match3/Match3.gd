extends Control

const RESULT_PANEL := preload("res://scenes/minigames/ResultPanel.tscn")
const UI_THEME := preload("res://scenes/minigames/MinigameTheme.tres")

# Match-3 для Meown — визуальная тема Kitten Cafe.
# Фишки: PNG-спрайты из res://assets/minigames/match3/.
# Управление: выберите две соседние фишки.

const BOARD_SIZE := 7
const TASK_AMOUNT := 12
const STARTING_MOVES := 20
const HINT_DELAY_SECONDS := 8.0
const TILE_NAMES: Array[String] = ["рыбок", "бутылочек молока", "пирожных", "пончиков", "кусочков сыра", "сосисок", "клубочков"]
const TILE_TEXTURES: Array[Texture2D] = [
	preload("res://assets/minigames/match3/fish.png"),
	preload("res://assets/minigames/match3/milk.png"),
	preload("res://assets/minigames/match3/cupcake.png"),
	preload("res://assets/minigames/match3/donut.png"),
	preload("res://assets/minigames/match3/cheese.png"),
	preload("res://assets/minigames/match3/chicken.png"),
	preload("res://assets/minigames/match3/yarn.png")
]
const PIECE_INSET := Vector2(4, 4)
const TILE_BACKGROUNDS: Array[Color] = [Color("#F9EADF"), Color("#EFDCD2")]
const CAFE_BG := Color("#FAD2B8")
const CAFE_PANEL := Color("#FFF0D8")
const CAFE_BROWN := Color("#65372F")
const CAFE_MUTED := Color("#854D3C")

var board: Array = []
var tile_buttons: Array = []
var selected_cell := Vector2i(-1, -1)
var score := 0
var moves_left := STARTING_MOVES
var purchases: Array[int] = []
var target_kind := 2
var target_collected := 0
var game_over := false
var busy := false
var hint_timer := Timer.new()
var hinted_cells: Array[Vector2i] = []
var pointer_start_cell := Vector2i(-1, -1)
var pointer_active := false

var score_label: Label
var task_label: Label
var moves_label: Label
var hint_label: Label
var navigation: HBoxContainer
var nav_center: VBoxContainer
var footer: VBoxContainer
var restart_button: Button
var grid: GridContainer
var ui_grid: BoxContainer
var info_column: VBoxContainer
var board_panel: PanelContainer
var main_row: BoxContainer
var margins: MarginContainer
var left_column: VBoxContainer
var right_column: VBoxContainer
var score_panel: PanelContainer
var task_panel: PanelContainer
var title_label: Label
var subtitle_label: Label

var pickup_sound := AudioStreamPlayer.new()

func _ready() -> void:
	pickup_sound.bus = &"Effects"
	pickup_sound.stream = preload("res://assets/minigames/sounds/basket.wav")
	add_child(pickup_sound)
	hint_timer.one_shot = true
	hint_timer.timeout.connect(_show_move_hint)
	add_child(hint_timer)
	_build_interface()
	get_viewport().size_changed.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")
	_new_game()
	GameState.introduce(self, "shop")

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = CAFE_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	margins = MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 12)
	margins.add_theme_constant_override("margin_right", 12)
	margins.add_theme_constant_override("margin_top", 24)
	margins.add_theme_constant_override("margin_bottom", 24)
	add_child(margins)

	ui_grid = BoxContainer.new()
	ui_grid.vertical = true
	ui_grid.add_theme_constant_override("separation", 12)
	ui_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margins.add_child(ui_grid)

	info_column = VBoxContainer.new()
	info_column.add_theme_constant_override("separation", 9)
	info_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_grid.add_child(info_column)

	title_label = Label.new()
	title_label.text = "Магазин для вечеринки"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.add_theme_color_override("font_color", CAFE_BROWN)
	navigation = HBoxContainer.new()
	info_column.add_child(navigation)
	info_column.add_child(title_label)
	footer = VBoxContainer.new()
	footer.add_theme_constant_override("separation", 2)

	subtitle_label = Label.new()
	subtitle_label.text = "Собираем угощения к празднику"
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.add_theme_font_size_override("font_size", 18)
	subtitle_label.add_theme_color_override("font_color", CAFE_MUTED)
	footer.add_child(subtitle_label)

	score_panel = PanelContainer.new()
	var score_style := StyleBoxFlat.new()
	score_style.bg_color = CAFE_PANEL
	score_style.border_color = CAFE_BROWN
	score_style.set_border_width_all(2)
	score_style.set_corner_radius_all(12)
	score_panel.add_theme_stylebox_override("panel", score_style)

	score_label = Label.new()
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", 20)
	score_label.add_theme_color_override("font_color", CAFE_BROWN)
	score_panel.add_child(score_label)

	task_panel = PanelContainer.new()
	var task_style := StyleBoxFlat.new()
	task_style.bg_color = Color("#FFF7E8")
	task_style.border_color = CAFE_BROWN
	task_style.set_border_width_all(2)
	task_style.set_corner_radius_all(12)
	task_panel.add_theme_stylebox_override("panel", task_style)
	info_column.add_child(task_panel)

	var task_layout := VBoxContainer.new()
	task_layout.add_theme_constant_override("separation", 3)
	task_panel.add_child(task_layout)

	task_label = Label.new()
	task_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task_label.add_theme_font_size_override("font_size", 17)
	task_label.add_theme_color_override("font_color", CAFE_BROWN)
	task_layout.add_child(task_label)

	moves_label = Label.new()
	moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	moves_label.add_theme_font_size_override("font_size", 15)
	moves_label.add_theme_color_override("font_color", CAFE_MUTED)
	task_layout.add_child(moves_label)

	hint_label = Label.new()
	hint_label.text = "Выбери две соседние фишки"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", CAFE_BROWN)
	footer.add_child(hint_label)

	board_panel = PanelContainer.new()
	board_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var board_style := StyleBoxFlat.new()
	board_style.bg_color = Color("#D5ADA1")
	board_style.border_color = Color("#9B6F61")
	board_style.set_border_width_all(2)
	board_style.set_corner_radius_all(16)
	board_style.shadow_color = Color("#65372F30")
	board_style.shadow_size = 5
	board_style.shadow_offset = Vector2(0, 3)
	board_style.content_margin_left = 6
	board_style.content_margin_right = 6
	board_style.content_margin_top = 6
	board_style.content_margin_bottom = 6
	board_panel.add_theme_stylebox_override("panel", board_style)

	grid = GridContainer.new()
	grid.columns = BOARD_SIZE
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	board_panel.add_child(grid)

	for y in range(BOARD_SIZE):
		var row_buttons: Array = []
		for x in range(BOARD_SIZE):
			var tile := Button.new()
			tile.custom_minimum_size = Vector2(52, 52)
			tile.add_theme_stylebox_override("focus", UI_THEME.get_stylebox("focus", "Button"))
			tile.gui_input.connect(_tile_key_input.bind(Vector2i(x, y)))
			grid.add_child(tile)
			var piece := TextureRect.new()
			piece.name = "Piece"
			piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
			piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tile.add_child(piece)
			piece.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(PIECE_INSET.x))
			piece.resized.connect(func(): piece.pivot_offset = piece.size * 0.5)
			row_buttons.append(tile)
		tile_buttons.append(row_buttons)

	restart_button = Button.new()
	restart_button.text = "Начать заново"
	restart_button.custom_minimum_size = Vector2(0, 52)
	restart_button.add_theme_font_size_override("font_size", 17)
	restart_button.add_theme_color_override("font_color", CAFE_BROWN)
	_apply_button_style(restart_button, Color("#F2A5B5"), Color("#F7B8C5"), Color("#E98FA3"))
	restart_button.pressed.connect(_new_game)

	var map_button := preload("res://scenes/MapButton.tscn").instantiate() as Button
	map_button.pressed.connect(_return_to_map)

	map_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	navigation.add_child(map_button)
	nav_center = VBoxContainer.new()
	nav_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_center.alignment = BoxContainer.ALIGNMENT_CENTER
	navigation.add_child(nav_center)
	var sound_slot := GameAudio.SoundButtonSlot.new()
	sound_slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sound_slot.custom_minimum_size = GameAudio.BUTTON_SIZE
	sound_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	navigation.add_child(sound_slot)
	GameAudio.place_button_at(sound_slot)

	left_column = VBoxContainer.new()
	left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_column.add_child(restart_button)
	right_column = VBoxContainer.new()
	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.add_child(score_panel)

	main_row = BoxContainer.new()
	main_row.add_theme_constant_override("separation", 20)
	main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui_grid.add_child(main_row)
	main_row.add_child(left_column)
	main_row.add_child(board_panel)
	main_row.add_child(right_column)
	ui_grid.add_child(footer)
	for column in [info_column, left_column, right_column, footer]:
		column.minimum_size_changed.connect(_fit_board, CONNECT_DEFERRED)


func _apply_button_style(button: Button, normal_color: Color, hover_color: Color, pressed_color: Color) -> void:
	button.theme = UI_THEME
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = normal_color
		if state == "hover":
			style.bg_color = hover_color
		elif state == "pressed":
			style.bg_color = pressed_color
		style.border_color = CAFE_BROWN
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		button.add_theme_stylebox_override(state, style)


func _update_responsive_layout() -> void:
	if not is_inside_tree() or not is_instance_valid(ui_grid) or not is_instance_valid(board_panel):
		return

	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var safe := GameState.interface_safe_rect(get_viewport())
	var landscape_tablet := viewport_size.x > viewport_size.y and viewport_size.x >= 700.0
	var compact_landscape := landscape_tablet and GameState.uses_compact_landscape(safe.size)
	var short_portrait := safe.size.y < 700 and safe.size.y >= safe.size.x
	var edge := 12 if short_portrait else 24
	margins.add_theme_constant_override("margin_left", 12 + ceili(safe.position.x))
	margins.add_theme_constant_override("margin_right", 12 + ceili(viewport_size.x - safe.end.x))
	var top := ceili(GameAudio.BUTTON_INSET)
	margins.add_theme_constant_override("margin_top", top + ceili(safe.position.y))
	margins.add_theme_constant_override("margin_bottom", edge + ceili(viewport_size.y - safe.end.y))
	var title_parent: Container = nav_center if landscape_tablet else info_column
	if title_label.get_parent() != title_parent:
		title_label.reparent(title_parent, false)
		if not landscape_tablet:
			info_column.move_child(title_label, 1)
	var large_portrait_tablet := viewport_size.y >= 1000.0 and viewport_size.x >= 650.0

	ui_grid.vertical = true
	ui_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui_grid.add_theme_constant_override("separation", 12 if landscape_tablet else 8)
	info_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_column.add_theme_constant_override("separation", 5)

	var task_parent := right_column if compact_landscape else info_column
	if task_panel.get_parent() != task_parent:
		task_panel.reparent(task_parent, false)
		if compact_landscape:
			right_column.move_child(task_panel, 0)
	var restart_parent := right_column if compact_landscape else left_column
	if restart_button.get_parent() != restart_parent:
		restart_button.reparent(restart_parent, false)
	subtitle_label.visible = not compact_landscape
	score_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact_landscape else TextServer.AUTOWRAP_OFF

	main_row.vertical = not landscape_tablet
	main_row.move_child(board_panel, 1 if landscape_tablet else 0)
	main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL if landscape_tablet else Control.SIZE_SHRINK_CENTER
	main_row.alignment = BoxContainer.ALIGNMENT_CENTER if compact_landscape else BoxContainer.ALIGNMENT_BEGIN
	main_row.add_theme_constant_override("separation", 22 if landscape_tablet else 8)
	left_column.visible = not compact_landscape
	right_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if compact_landscape else Control.SIZE_EXPAND_FILL
	right_column.add_theme_constant_override("separation", 12 if compact_landscape else 4)
	left_column.custom_minimum_size.x = 190.0 if landscape_tablet else 0.0
	right_column.custom_minimum_size.x = 250.0 if landscape_tablet else 0.0
	left_column.alignment = BoxContainer.ALIGNMENT_CENTER if landscape_tablet else BoxContainer.ALIGNMENT_BEGIN
	right_column.alignment = BoxContainer.ALIGNMENT_CENTER if landscape_tablet else BoxContainer.ALIGNMENT_BEGIN
	board_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var scale_factor := clampf(minf(viewport_size.x / 400.0, viewport_size.y / 740.0), 0.9, 1.55)
	var title_size := 20.0 if short_portrait else 23.0 * scale_factor
	var subtitle_size := 18.0 * scale_factor
	var score_size := 20.0 * scale_factor
	var task_size := 17.0 * scale_factor
	var small_size := 15.0 * scale_factor
	if landscape_tablet:
		title_size = 26.0
		subtitle_size = 20.0
		score_size = 22.0
		task_size = 19.0
		small_size = 17.0
	elif large_portrait_tablet:
		title_size = 30.0
		subtitle_size = 25.0
		score_size = 27.0
		task_size = 23.0
		small_size = 21.0

	title_label.add_theme_font_size_override("font_size", roundi(title_size))
	subtitle_label.add_theme_font_size_override("font_size", roundi(subtitle_size))
	score_label.add_theme_font_size_override("font_size", roundi(score_size))
	task_label.add_theme_font_size_override("font_size", roundi(task_size))
	moves_label.add_theme_font_size_override("font_size", roundi(small_size - 1.0))
	var hint_font_size := roundi(small_size)
	hint_label.add_theme_font_size_override("font_size", hint_font_size)
	# Reserve room for wrapped hints so changing the message does not move the buttons.
	var hint_lines := 1 if landscape_tablet else 2
	var line_height := hint_label.get_theme_font("font").get_height(hint_font_size)
	hint_label.custom_minimum_size.y = ceili(line_height) * hint_lines \
		+ hint_label.get_theme_constant("line_spacing") * (hint_lines - 1)
	restart_button.custom_minimum_size.y = 48
	var padding := 14 if landscape_tablet else 8

	var score_style := score_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	score_style.content_margin_left = 14
	score_style.content_margin_right = 14
	score_style.content_margin_top = padding
	score_style.content_margin_bottom = padding
	score_panel.add_theme_stylebox_override("panel", score_style)
	var task_style := task_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	task_style.content_margin_left = 14
	task_style.content_margin_right = 14
	task_style.content_margin_top = padding
	task_style.content_margin_bottom = padding
	task_panel.add_theme_stylebox_override("panel", task_style)

	_fit_board()

func _fit_board() -> void:
	var viewport_size := get_viewport_rect().size
	var available := viewport_size - Vector2(
		margins.get_theme_constant("margin_left") + margins.get_theme_constant("margin_right"),
		margins.get_theme_constant("margin_top") + margins.get_theme_constant("margin_bottom"))
	available.y -= info_column.get_combined_minimum_size().y + footer.get_combined_minimum_size().y + 2 * ui_grid.get_theme_constant("separation")
	var gap := main_row.get_theme_constant("separation") * 2
	if main_row.vertical:
		available.y -= left_column.get_combined_minimum_size().y + right_column.get_combined_minimum_size().y + gap
	elif not left_column.visible:
		available.x -= right_column.get_combined_minimum_size().x + gap * 0.5
	else:
		available.x -= left_column.get_combined_minimum_size().x + right_column.get_combined_minimum_size().x + gap
	var frame := board_panel.get_theme_stylebox("panel").get_minimum_size()
	var gaps := Vector2(grid.get_theme_constant("h_separation"), grid.get_theme_constant("v_separation")) * (BOARD_SIZE - 1)
	var inner := available - frame - gaps
	var tile_size := clampf(floorf(minf(inner.x, inner.y) / BOARD_SIZE), 1, 104)
	for row in tile_buttons:
		for tile in row:
			tile.custom_minimum_size = Vector2.ONE * tile_size

func _new_game() -> void:
	_clear_move_hint()
	score = 0
	moves_left = STARTING_MOVES
	target_kind = randi() % GameState.FOOD_TEXTURES.size()
	purchases.clear()
	target_collected = 0
	game_over = false
	selected_cell = Vector2i(-1, -1)
	board.clear()
	for y in range(BOARD_SIZE):
		var row: Array = []
		for x in range(BOARD_SIZE):
			row.append(randi() % TILE_TEXTURES.size())
		board.append(row)

	var initial_matches := _find_matches()
	var safety := 0
	while not initial_matches.is_empty() and safety < 100:
		for cell in initial_matches:
			board[cell.y][cell.x] = randi() % TILE_TEXTURES.size()
		initial_matches = _find_matches()
		safety += 1

	_refresh_board()
	if _find_possible_move().is_empty():
		_shuffle_board()
	_update_score()
	_update_task_display()
	hint_label.text = "Выбери две соседние фишки"
	_set_busy(false)

func _show_move_hint() -> void:
	hinted_cells = _find_possible_move()
	if hinted_cells.is_empty():
		return
	for cell in hinted_cells:
		_refresh_tile(cell)
	hint_label.text = "Поменяй местами две фишки в синей рамке"

func _clear_move_hint() -> void:
	var previous := hinted_cells
	hinted_cells = []
	for cell in previous:
		_refresh_tile(cell)
	if not previous.is_empty():
		hint_label.text = "Выбери две соседние фишки"

func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var pressed := false
	var released := false
	var pointer_position := Vector2.ZERO

	if event is InputEventScreenTouch:
		pressed = event.pressed
		released = not event.pressed
		pointer_position = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		released = not event.pressed
		pointer_position = event.position
	else:
		return

	if pressed:
		var cell := _cell_at_viewport_position(pointer_position)
		if cell.x >= 0 and not busy:
			hint_timer.stop()
			_clear_move_hint()
			pointer_start_cell = cell
			pointer_active = true
			get_viewport().set_input_as_handled()
	elif released and pointer_active:
		var start_cell := pointer_start_cell
		var end_cell := _cell_at_viewport_position(pointer_position)
		hint_timer.start(HINT_DELAY_SECONDS)
		pointer_active = false
		pointer_start_cell = Vector2i(-1, -1)
		get_viewport().set_input_as_handled()

		if end_cell.x < 0:
			selected_cell = Vector2i(-1, -1)
			_refresh_board()
		elif start_cell == end_cell:
			_handle_tile_tap(end_cell)
		elif abs(start_cell.x - end_cell.x) + abs(start_cell.y - end_cell.y) == 1:
			selected_cell = Vector2i(-1, -1)
			_try_swap(start_cell, end_cell)
		else:
			selected_cell = end_cell
			hint_label.text = "Менять можно только соседние фишки"
			_refresh_board()

func _cell_at_viewport_position(viewport_position: Vector2) -> Vector2i:
	if grid == null:
		return Vector2i(-1, -1)
	var local_position := grid.get_global_transform_with_canvas().affine_inverse() * viewport_position
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var tile: Button = tile_buttons[y][x]
			if Rect2(tile.position, tile.size).has_point(local_position):
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _tile_key_input(event: InputEvent, cell: Vector2i) -> void:
	if event is InputEventKey and event.is_action_pressed("ui_accept") and not game_over:
		_handle_tile_tap(cell)
		get_viewport().set_input_as_handled()

func _handle_tile_tap(cell: Vector2i) -> void:
	if busy:
		return
	_clear_move_hint()
	hint_timer.start(HINT_DELAY_SECONDS)
	if selected_cell.x < 0:
		selected_cell = cell
	elif selected_cell == cell:
		selected_cell = Vector2i(-1, -1)
	elif abs(selected_cell.x - cell.x) + abs(selected_cell.y - cell.y) == 1:
		var first := selected_cell
		selected_cell = Vector2i(-1, -1)
		_try_swap(first, cell)
		return
	else:
		selected_cell = cell
	_refresh_board()

func _try_swap(first: Vector2i, second: Vector2i) -> void:
	if busy or game_over:
		return
	_set_busy(true)
	hint_label.text = "Меняем фишки..."
	_refresh_tile(first)
	_refresh_tile(second)
	await _animate_swap(first, second)
	if _find_matches().is_empty():
		await _animate_swap(first, second)
		hint_label.text = "Совпадений нет — попробуй другой ход"
		_set_busy(false)
		return

	moves_left -= 1
	_update_task_display()
	await _resolve_board()

func _animate_swap(first: Vector2i, second: Vector2i) -> void:
	var first_tile: Button = tile_buttons[first.y][first.x]
	var second_tile: Button = tile_buttons[second.y][second.x]
	var first_piece: TextureRect = first_tile.get_node("Piece")
	var second_piece: TextureRect = second_tile.get_node("Piece")
	var distance := second_tile.position - first_tile.position
	first_piece.z_index = 2
	second_piece.z_index = 1
	var slide := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(first_piece, "position", PIECE_INSET + distance, 0.20)
	slide.tween_property(second_piece, "position", PIECE_INSET - distance, 0.20)
	await slide.finished
	_swap_cells(first, second)
	first_piece.position = PIECE_INSET
	second_piece.position = PIECE_INSET
	first_piece.z_index = 0
	second_piece.z_index = 0
	_refresh_tile(first)
	_refresh_tile(second)

func _swap_cells(a: Vector2i, b: Vector2i) -> void:
	var temp = board[a.y][a.x]
	board[a.y][a.x] = board[b.y][b.x]
	board[b.y][b.x] = temp

func _find_matches() -> Array:
	var found := {}
	for y in range(BOARD_SIZE):
		var run_start := 0
		while run_start < BOARD_SIZE:
			var kind = board[y][run_start]
			var run_end := run_start + 1
			while run_end < BOARD_SIZE and board[y][run_end] == kind:
				run_end += 1
			if run_end - run_start >= 3:
				for x in range(run_start, run_end):
					found[Vector2i(x, y)] = true
			run_start = run_end

	for x in range(BOARD_SIZE):
		var run_start := 0
		while run_start < BOARD_SIZE:
			var kind = board[run_start][x]
			var run_end := run_start + 1
			while run_end < BOARD_SIZE and board[run_end][x] == kind:
				run_end += 1
			if run_end - run_start >= 3:
				for y in range(run_start, run_end):
					found[Vector2i(x, y)] = true
			run_start = run_end
	return found.keys()

func _resolve_board() -> void:
	var matches := _find_matches()
	while not matches.is_empty():
		score += matches.size() * 10
		var flew := false
		for cell in matches:
			var kind := int(board[cell.y][cell.x])
			if kind < GameState.FOOD_TEXTURES.size():
				purchases.append(kind)
			if kind == target_kind:
				target_collected += 1
				if not flew:
					flew = true
					_fly_to_order(tile_buttons[cell.y][cell.x])
		_update_task_display()
		var changed_cells := {}
		var vanish_tween := create_tween().set_parallel(true)
		for cell in matches:
			changed_cells[cell] = true
			var piece: TextureRect = tile_buttons[cell.y][cell.x].get_node("Piece")
			vanish_tween.tween_property(piece, "scale", Vector2(0.15, 0.15), 0.16)
			vanish_tween.tween_property(piece, "modulate:a", 0.0, 0.16)
		await vanish_tween.finished

		var previous_board: Array = board.duplicate(true)
		for cell in matches:
			board[cell.y][cell.x] = -1
		_apply_gravity()
		_refill_board()

		# Меняем оформление только там, где содержимое клетки изменилось.
		for y in range(BOARD_SIZE):
			for x in range(BOARD_SIZE):
				if previous_board[y][x] != board[y][x]:
					changed_cells[Vector2i(x, y)] = true

		var appear_tween := create_tween().set_parallel(true)
		for cell in changed_cells:
			_refresh_tile(cell)
			var piece: TextureRect = tile_buttons[cell.y][cell.x].get_node("Piece")
			piece.scale = Vector2(0.72, 0.72)
			piece.modulate.a = 0.0
			appear_tween.tween_property(piece, "scale", Vector2.ONE, 0.18)
			appear_tween.tween_property(piece, "modulate:a", 1.0, 0.18)
		await appear_tween.finished
		matches = _find_matches()

	_update_score()
	_update_task_display()
	if target_collected >= TASK_AMOUNT:
		_finish_game(true)
		return
	if moves_left <= 0:
		_finish_game(false)
		return
	if _find_possible_move().is_empty():
		await _animate_shuffle()
	else:
		hint_label.text = "Отлично! Продолжай собирать угощения!"

	_set_busy(false)

func _set_busy(value: bool) -> void:
	busy = value
	restart_button.disabled = value
	if value:
		hint_timer.stop()
		_clear_move_hint()
	else:
		hint_timer.start(HINT_DELAY_SECONDS)

func _fly_to_order(tile: Button) -> void:
	var treat := Sprite2D.new()
	treat.texture = TILE_TEXTURES[target_kind]
	treat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	treat.scale = Vector2.ONE * 0.5
	treat.z_index = 15
	add_child(treat)
	treat.global_position = tile.get_global_rect().get_center()
	pickup_sound.play()
	var flight := create_tween()
	flight.tween_property(treat, "global_position", task_label.get_global_rect().get_center(), 0.32).set_trans(Tween.TRANS_SINE)
	flight.tween_callback(treat.queue_free)

func _apply_gravity() -> void:
	for x in range(BOARD_SIZE):
		var write_y := BOARD_SIZE - 1
		for y in range(BOARD_SIZE - 1, -1, -1):
			if board[y][x] != -1:
				board[write_y][x] = board[y][x]
				write_y -= 1
		while write_y >= 0:
			board[write_y][x] = -1
			write_y -= 1

func _refill_board() -> void:
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			if board[y][x] == -1:
				board[y][x] = randi() % TILE_TEXTURES.size()

func _find_possible_move() -> Array[Vector2i]:
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var origin := Vector2i(x, y)
			for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
				var neighbor: Vector2i = origin + direction
				if neighbor.x >= BOARD_SIZE or neighbor.y >= BOARD_SIZE:
					continue
				_swap_cells(origin, neighbor)
				var creates_match := not _find_matches().is_empty()
				_swap_cells(origin, neighbor)
				if creates_match:
					return [origin, neighbor]
	return []

func _animate_shuffle() -> void:
	var banner := CenterContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_panel.add_child(banner)
	var card := PanelContainer.new()
	card.theme = UI_THEME
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(card)
	var message := Label.new()
	message.text = "Ходов нет!"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 22)
	card.add_child(message)

	var shuffle := create_tween()
	shuffle.tween_interval(0.85)
	shuffle.tween_callback(func(): message.text = "Перемешиваем…")
	for y in range(BOARD_SIZE):
		for tile: Button in tile_buttons[y]:
			var piece: TextureRect = tile.get_node("Piece")
			shuffle.parallel().tween_property(piece, "scale", Vector2.ONE * 0.25, 0.19).set_delay(y * 0.025)
			shuffle.parallel().tween_property(piece, "modulate:a", 0.0, 0.19).set_delay(y * 0.025)
	await shuffle.finished

	_shuffle_board()
	banner.hide()
	banner.queue_free()
	var reveal := create_tween().set_parallel()
	for y in range(BOARD_SIZE):
		for tile: Button in tile_buttons[y]:
			var piece: TextureRect = tile.get_node("Piece")
			reveal.tween_property(piece, "scale", Vector2.ONE, 0.24).set_delay((BOARD_SIZE - 1 - y) * 0.025)
			reveal.tween_property(piece, "modulate:a", 1.0, 0.20).set_delay((BOARD_SIZE - 1 - y) * 0.025)
	await reveal.finished

func _shuffle_board() -> void:
	# Сначала пробуем сохранить набор фишек, меняя только их расположение.
	var values: Array[int] = []
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			values.append(int(board[y][x]))
	values.shuffle()

	var found_playable_layout := false
	for attempt in range(100):
		var index := 0
		for y in range(BOARD_SIZE):
			for x in range(BOARD_SIZE):
				board[y][x] = values[index]
				index += 1
		if _find_matches().is_empty() and not _find_possible_move().is_empty():
			found_playable_layout = true
			break
		values.shuffle()

	# Крайний случай: создаём проверенную раскладку, в которой точно есть ход.
	if not found_playable_layout:
		_create_guaranteed_playable_board()

	_refresh_board()
	hint_label.text = "Фишки перемешаны — появились новые ходы!"

func _create_guaranteed_playable_board() -> void:
	# Базовый узор не содержит готовых троек по горизонтали и вертикали.
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			board[y][x] = (x + y * 2) % TILE_TEXTURES.size()

	# Подготавливаем ход: обмен (0, 1) с (1, 1) соберёт три фишки типа 0.
	board[0][0] = 0
	board[0][1] = 1
	board[0][2] = 0
	board[1][1] = 0
	board[2][1] = 0
	board[3][1] = 5

	# Защита от будущих изменений размера поля или палитры.
	if not _find_matches().is_empty() or _find_possible_move().is_empty():
		for y in range(BOARD_SIZE):
			for x in range(BOARD_SIZE):
				board[y][x] = (x + y) % TILE_TEXTURES.size()
		board[0][0] = 0
		board[0][1] = 1
		board[0][2] = 0
		board[1][1] = 0
		board[2][1] = 0
		board[3][1] = 4

func _refresh_tile(cell: Vector2i) -> void:
	var kind: int = board[cell.y][cell.x]
	var tile: Button = tile_buttons[cell.y][cell.x]
	var piece: TextureRect = tile.get_node("Piece")
	piece.texture = TILE_TEXTURES[kind]
	var style := StyleBoxFlat.new()
	style.bg_color = TILE_BACKGROUNDS[(cell.x + cell.y) % TILE_BACKGROUNDS.size()]
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	if cell in hinted_cells:
		style.set_border_width_all(3)
		style.bg_color = Color("#E1EAF1")
		style.border_color = Color("#174F91")
	elif selected_cell == cell:
		style.set_border_width_all(3)
		style.bg_color = Color("#F5D6C6")
		style.border_color = Color("#A84C30")
	tile.add_theme_stylebox_override("normal", style)
	tile.add_theme_stylebox_override("hover", style)
	tile.add_theme_stylebox_override("pressed", style)

func _refresh_board() -> void:
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			_refresh_tile(Vector2i(x, y))

func _update_score() -> void:
	var best_score: int = int(GameState.high_scores.get("match3", 0))
	if score > best_score:
		GameState.high_scores["match3"] = score
		GameState.save_game()
		best_score = score
	score_label.text = "Очки: %d   Рекорд: %d" % [score, best_score]


func _update_task_display() -> void:
	if task_label == null or moves_label == null:
		return
	task_label.text = "Для вечеринки: %d %s — %d / %d" % [TASK_AMOUNT, TILE_NAMES[target_kind], target_collected, TASK_AMOUNT]
	moves_label.text = "Осталось ходов: %d" % moves_left

func _finish_game(won: bool) -> void:
	if game_over:
		return
	game_over = true
	_set_busy(true)

	var panel = RESULT_PANEL.instantiate()
	add_child(panel)
	var summary := "Угощения для вечеринки: %d из %d" % [target_collected, TASK_AMOUNT]
	if won:
		GameState.complete_shop(purchases)
		panel.present_victory("Продукты собраны!", summary)
	else:
		panel.present("Партия проиграна", "Ходы закончились.\n" + summary, func():
			panel.queue_free()
			_new_game()
		)

func _return_to_map() -> void:
	GameState.return_to_map()
