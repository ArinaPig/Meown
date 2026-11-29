extends CanvasLayer

const MURCHIK := preload("res://scenes/Murchik.gd")

signal acknowledged

const LINES := {
	"intro": ["Привет! Я Мурчик. Сегодня ко мне придут друзья, а на полянке пока пусто…", "Поможешь мне устроить вечеринку? Вместе мы успеем к приходу гостей!"],
	"shop": ["Сначала заглянем в магазин! Собирай угощения по три в ряд. Всё, что купим, возьмём на пикник!"],
	"search": ["Ой, куда я разложил вещи для праздника? Помоги найти их в комнатах. На полянке они нам пригодятся!"],
	"search_practice": ["Давай потренируемся искать предметы! Найди в комнате всё, что показано в списке."],
	"catio": ["Ура, гости собрались! Набери массу 200 на наших угощениях. Найденные вещи в золотых рамках дают бонусы. Берегись больших котов и края поля!"],
	"catio_practice": ["Хочешь потренироваться? Собирай угощения, чтобы набрать массу 200. Берегись больших котов и края поля!"],
	"ending": ["Помнишь, какой пустой была полянка? А теперь под нашей гирляндой сидят все, кого я ждал!", "Спасибо, что помог мне собрать угощения и найти украшения. Я приберёг для тебя место рядом со мной. Мур-р!"]
}

func play(key: String) -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	tree.paused = true
	var shade := ColorRect.new()
	shade.color = Color(0.16, 0.11, 0.13, 0.36)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var footer := Control.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(footer)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_END
	stack.add_theme_constant_override("separation", 16)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	stack.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	row.add_theme_constant_override("separation", 12)
	var portrait := TextureRect.new()
	portrait.texture = MURCHIK.pose(MURCHIK.GREETING if key == "intro" else (MURCHIK.HAPPY if key in ["catio", "ending"] else MURCHIK.ASKING))
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(96, 96)
	row.add_child(portrait)
	var fit_footer := func():
		var safe := GameState.interface_safe_rect(get_viewport()).grow(-16)
		var width := minf(safe.size.x, 720)
		footer.position = Vector2(safe.get_center().x - width * 0.5, safe.position.y)
		footer.size = Vector2(width, safe.size.y)
		portrait.custom_minimum_size = Vector2.ONE * (64 if width < 390 else 96)
	get_viewport().size_changed.connect(fit_footer)
	fit_footer.call()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var speaker := Label.new()
	speaker.text = "Мурчик"
	speaker.add_theme_font_override("font", panel.get_theme_font("bold_font", "RichTextLabel"))
	speaker.add_theme_font_size_override("font_size", 22)
	column.add_child(speaker)
	var speech := Label.new()
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.add_theme_font_size_override("font_size", 20)
	column.add_child(speech)
	var next := Button.new()
	next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next.custom_minimum_size.y = 48
	column.add_child(next)
	next.grab_focus()
	var entrance := create_tween()
	entrance.tween_property(portrait, "modulate:a", 1.0, 0.25).from(0.0)
	for line in LINES[key]:
		speech.text = line
		next.text = "Помогу!" if key == "intro" and line == LINES[key].back() else "Дальше"
		if key == "ending" and line == LINES[key].back():
			_show_end_title(stack)
			next.text = "Остаться на поляне"
		await next.pressed
	tree.paused = false
	acknowledged.emit()
	queue_free()

func _show_end_title(stack: VBoxContainer) -> void:
	var plaque := PanelContainer.new()
	plaque.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(plaque)
	stack.move_child(plaque, 0)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = "Конец истории"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.add_child(title)
	var reveal := create_tween()
	reveal.tween_property(plaque, "modulate:a", 1.0, 0.4).from(0.0)
