extends Control

signal viewport_position_changed

func _ready() -> void:
	set_notify_transform(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		viewport_position_changed.emit()
