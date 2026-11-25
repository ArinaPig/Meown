
extends Area2D

signal item_found

var found: bool = false


func try_find_at(viewport_point: Vector2) -> bool:
	if found or not input_pickable:
		return false
	for child in get_children():
		var hitbox := child as CollisionShape2D
		if hitbox == null or hitbox.disabled or hitbox.shape == null:
			continue
		var point := hitbox.get_global_transform_with_canvas().affine_inverse() * viewport_point
		if hitbox.shape.get_rect().has_point(point):
			_mark_found()
			return true
	return false


func _input_event(_viewport, event, _shape_idx):
	if found or not input_pickable:
		return

	var pressed := false

	if event is InputEventMouseButton:
		pressed = event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed

	if pressed:
		_mark_found()


func _mark_found() -> void:
	found = true
	hide()
	input_pickable = false
	item_found.emit()
