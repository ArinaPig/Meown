extends PopupPanel

var was_paused := false

func _ready() -> void:
	title = "Настройки звука"
	transient = true
	var card := PanelContainer.new()
	card.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	column.add_child(heading)
	var toggle := Button.new()
	toggle.toggle_mode = true
	toggle.button_pressed = GameAudio.sound_enabled()
	toggle.text = "Звук включён" if toggle.button_pressed else "Звук выключен"
	toggle.custom_minimum_size.y = 46
	column.add_child(toggle)
	toggle.toggled.connect(func(enabled: bool):
		GameAudio.set_sound_enabled(enabled)
		toggle.text = "Звук включён" if enabled else "Звук выключен"
	)
	_add_slider(column, "Master", "Общая громкость")
	_add_slider(column, "Music", "Музыка")
	_add_slider(column, "Effects", "Звуковые эффекты")
	var close_button := Button.new()
	close_button.text = "Готово"
	close_button.custom_minimum_size.y = 46
	column.add_child(close_button)
	close_button.pressed.connect(hide)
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
	popup_centered(Vector2i(width, 0))

func _on_closed() -> void:
	get_tree().paused = was_paused
	GameAudio.save_preferences()
