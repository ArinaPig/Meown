extends ColorRect

func _ready() -> void:
	resized.connect(_fit_panel)
	_fit_panel()

func _fit_panel() -> void:
	var safe := GameState.interface_safe_rect(get_viewport()).intersection(get_global_rect())
	$MapButton.position = safe.position - global_position + Vector2.ONE * GameAudio.BUTTON_INSET
	$Center.offset_left = safe.position.x - global_position.x
	$Center.offset_top = safe.position.y - global_position.y
	$Center.offset_right = safe.end.x - get_global_rect().end.x
	$Center.offset_bottom = safe.end.y - get_global_rect().end.y
	$Center/Panel.custom_minimum_size.x = clampf(safe.size.x - 32.0, 0.0, 400.0)

func present(title: String, summary: String, retry: Callable, advance := Callable(), advance_text := "Дальше") -> void:
	var content := $Center/Panel/Content
	content.get_node("Title").text = title
	content.get_node("Summary").text = summary
	var next: Button = content.get_node("Next")
	next.visible = advance.is_valid()
	if next.visible:
		next.text = advance_text
		next.pressed.connect(advance, CONNECT_ONE_SHOT)
	var retry_button: Button = content.get_node("Retry")
	retry_button.visible = retry.is_valid()
	if retry_button.visible:
		retry_button.pressed.connect(retry, CONNECT_ONE_SHOT)
	var done: Button = $MapButton
	done.pressed.connect(GameState.return_to_map, CONNECT_ONE_SHOT)
	var actions := [next, retry_button, done].filter(func(button: Button): return button.visible)
	for i in actions.size():
		var button: Button = actions[i]
		var previous := button.get_path_to(actions[i - 1])
		var following := button.get_path_to(actions[(i + 1) % actions.size()])
		button.focus_previous = previous
		button.focus_next = following
		button.focus_neighbor_top = previous
		button.focus_neighbor_bottom = following
		button.focus_neighbor_left = previous
		button.focus_neighbor_right = following
	actions[0].grab_focus()

func present_victory(title: String, summary: String) -> void:
	present(title, summary, Callable())
	var transition := create_tween()
	transition.tween_interval(2.0)
	transition.tween_callback(GameState.return_to_map)
