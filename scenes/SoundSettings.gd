extends PopupPanel

var was_paused := false
var restart_story := false
var options := VBoxContainer.new()
var confirmation := VBoxContainer.new()
var close_button := Button.new()
var reset_button := Button.new()
var cancel_button := Button.new()
var prompt := Label.new()
const RESET_PROMPT := "Начать игру с нуля? Пройденные этапы, покупки и рекорды будут удалены."

func _ready() -> void:
	title = "Настройки"
	transient = true
	var card := PanelContainer.new()
	card.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation", 6)
	scroll.add_child(options)
	confirmation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(confirmation)
	confirmation.hide()
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	options.add_child(heading)
	var toggle := Button.new()
	toggle.toggle_mode = true
	toggle.button_pressed = GameAudio.sound_enabled()
	toggle.text = "Звук включён" if toggle.button_pressed else "Звук выключен"
	toggle.custom_minimum_size.y = 46
	options.add_child(toggle)
	toggle.toggled.connect(func(enabled: bool):
		GameAudio.set_sound_enabled(enabled)
		toggle.text = "Звук включён" if enabled else "Звук выключен"
	)
	_add_slider(options, "Master", "Общая громкость")
	_add_slider(options, "Music", "Музыка")
	_add_slider(options, "Effects", "Звуковые эффекты")
	close_button.text = "Готово"
	close_button.custom_minimum_size.y = 46
	options.add_child(close_button)
	close_button.pressed.connect(hide)

	reset_button.text = "Сбросить прогресс"
	var outline := card.theme.get_stylebox("normal", "Button").duplicate() as StyleBoxFlat
	outline.draw_center = false
	outline.set_border_width_all(1)
	outline.border_color = Color("#A88D81")
	reset_button.add_theme_stylebox_override("normal", outline)
	var active_outline := outline.duplicate() as StyleBoxFlat
	active_outline.border_color = Color("#765D54")
	reset_button.add_theme_stylebox_override("hover", active_outline)
	reset_button.add_theme_stylebox_override("pressed", active_outline)
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset_button.custom_minimum_size.y = 44
	reset_button.add_theme_font_size_override("font_size", 15)
	reset_button.add_theme_color_override("font_color", Color("#765D54"))
	options.add_child(reset_button)
	reset_button.pressed.connect(func():
		options.hide()
		confirmation.show()
		prompt.text = RESET_PROMPT
		cancel_button.grab_focus()
	)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", 20)
	confirmation.add_child(prompt)
	cancel_button.text = "Отмена"
	confirmation.add_child(cancel_button)
	cancel_button.pressed.connect(func():
		confirmation.hide()
		options.show()
		reset_button.grab_focus()
	)
	var confirm_button := Button.new()
	confirm_button.text = "Начать с нуля"
	confirmation.add_child(confirm_button)
	confirm_button.pressed.connect(_confirm_reset)
	popup_hide.connect(_on_closed)

func _add_slider(column: VBoxContainer, bus: String, caption: String) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 20)
	column.add_child(label)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 44
	slider.step = 1
	slider.value = GameAudio.level(bus)
	slider.accessibility_name = caption
	label.text = "%s · %d%%" % [caption, slider.value]
	column.add_child(slider)
	slider.value_changed.connect(func(value: float):
		GameAudio.set_level(bus, value)
		label.text = "%s · %d%%" % [caption, value]
	)

func open() -> void:
	if visible:
		return
	var safe := GameState.interface_safe_rect(get_parent().get_viewport())
	var width := mini(420, int(safe.size.x) - 32)
	was_paused = get_tree().paused
	get_tree().paused = true
	confirmation.hide()
	options.show()
	var height := mini(ceili(options.get_combined_minimum_size().y) + 52, int(safe.size.y) - 24)
	popup_centered(Vector2i(width, height))
	close_button.grab_focus()

func _confirm_reset() -> void:
	if GameState.reset_progress() != OK:
		prompt.text = "Не удалось удалить сохранение. Попробуй ещё раз."
		return
	restart_story = true
	was_paused = false
	hide()

func _on_closed() -> void:
	get_tree().paused = was_paused
	GameAudio.save_preferences()
	if restart_story:
		restart_story = false
		GameState.return_to_map()
