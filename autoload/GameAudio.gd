extends Node

const PREFS_PATH := "user://audio.cfg"
const DEFAULT_LEVELS := {"Master": 80, "Music": 40, "Effects": 85}
const MIX_GAIN_DB := {"Music": -4.0, "Effects": 7.0}
const SoundButtonSlot := preload("res://scenes/SoundButtonSlot.gd")
const BUTTON_SIZE := Vector2(48, 44)
const BUTTON_INSET := 12.0
const HEADER_HEIGHT := BUTTON_SIZE.y + 2 * BUTTON_INSET

var preferences := ConfigFile.new()
var music := AudioStreamPlayer.new()
var sound_button := Button.new()
var sound_button_slot: SoundButtonSlot
var _application_paused := false
var _application_focused := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preferences.load(PREFS_PATH)
	for bus in DEFAULT_LEVELS:
		_apply_level(bus)
	AudioServer.set_bus_mute(0, not sound_enabled())
	music.bus = &"Music"
	music.stream = preload("res://assets/music/soft_paw_funk.wav")
	add_child(music)
	music.play()
	_update_music_playback()
	_build_settings_overlay()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_application_paused = true
		NOTIFICATION_APPLICATION_RESUMED:
			_application_paused = false
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_application_focused = false
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_application_focused = true
		_:
			return
	_update_music_playback()

func _update_music_playback() -> void:
	music.stream_paused = _application_paused or not _application_focused

func _build_settings_overlay() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 70
	add_child(overlay)
	var settings := preload("res://scenes/SoundSettings.gd").new()
	overlay.add_child(settings)
	sound_button.icon = load("res://assets/ui/settings.svg")
	sound_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sound_button.tooltip_text = "Настройки"
	sound_button.accessibility_name = sound_button.tooltip_text
	sound_button.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	overlay.add_child(sound_button)
	sound_button.pressed.connect(settings.open)
	get_viewport().size_changed.connect(_layout_sound_button, CONNECT_DEFERRED)
	_layout_sound_button()

func _layout_sound_button() -> void:
	if is_instance_valid(sound_button_slot):
		sound_button.size = BUTTON_SIZE.max(sound_button_slot.size)
		sound_button.position = sound_button_slot.get_global_transform_with_canvas().origin
		return
	sound_button.size = BUTTON_SIZE
	var safe := GameState.interface_safe_rect(get_viewport())
	var x := safe.end.x - BUTTON_INSET - BUTTON_SIZE.x
	sound_button.position = Vector2(x, safe.position.y + BUTTON_INSET)

func place_button_at(slot: SoundButtonSlot) -> void:
	sound_button_slot = slot
	slot.item_rect_changed.connect(_layout_sound_button)
	slot.viewport_position_changed.connect(_layout_sound_button)
	slot.tree_exiting.connect(func():
		if sound_button_slot == slot:
			sound_button_slot = null
			_layout_sound_button()
	)
	_layout_sound_button()

func level(bus: String) -> int:
	return clampi(int(preferences.get_value("levels", bus, DEFAULT_LEVELS[bus])), 0, 100)

func set_level(bus: String, value: float) -> void:
	preferences.set_value("levels", bus, clampi(roundi(value), 0, 100))
	_apply_level(bus)

func _apply_level(bus: String) -> void:
	var gain := level(bus) / 100.0
	var mix_gain_db := float(MIX_GAIN_DB.get(bus, 0.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(gain) + mix_gain_db)

func sound_enabled() -> bool:
	return preferences.get_value("audio", "enabled", true)

func set_sound_enabled(enabled: bool) -> void:
	preferences.set_value("audio", "enabled", enabled)
	AudioServer.set_bus_mute(0, not enabled)

func save_preferences() -> void:
	if preferences.save(PREFS_PATH) != OK:
		push_warning("Не удалось сохранить настройки звука.")
