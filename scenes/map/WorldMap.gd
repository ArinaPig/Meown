extends Control

const MURCHIK := preload("res://scenes/Murchik.gd")

const MAP_ASSET_LAYER_SCRIPT := preload("res://scenes/map/MapAssetLayer.gd")

const CAFE_BG := Color("#FAD2B8")
const CAFE_PANEL := Color("#FFF0D8")
const CAFE_BROWN := Color("#65372F")
const CAFE_PINK := Color("#F2A5B5")
const CAFE_SAGE := Color("#BDD2AA")
const CAFE_BLUE := Color("#A9C8E3")
const CAFE_YELLOW := Color("#F6CF79")
const LOCATION_LAYERS := {"shop": "shop_building", "search": "home_building", "catio": "party_picnic"}

var arrivals: Array[Sprite2D] = []
var picnic := Node2D.new()
var map_asset_layer: MAP_ASSET_LAYER_SCRIPT
var status_label: Label
var shop_button: Button
var home_button: Button
var party_button: Button
var location_icon_buttons: Dictionary[String, Button] = {}
var transition_overlay: ColorRect
var _transitioning: bool = false
var _animation_time: float = 0.0
var _map_scale: float = 1.0
var _map_origin: Vector2 = Vector2.ZERO
const PORTRAIT_DESIGN_SIZE := MAP_ASSET_LAYER_SCRIPT.PORTRAIT_CANVAS
const LANDSCAPE_DESIGN_SIZE := MAP_ASSET_LAYER_SCRIPT.LANDSCAPE_CANVAS
const MEADOW := Color("#A5BD84")
var _map_landscape := false
var _map_design_size := PORTRAIT_DESIGN_SIZE

func _process(delta: float) -> void:
	_animation_time += delta
	queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var meadow := ColorRect.new()
	meadow.color = MEADOW
	meadow.z_index = -30
	meadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(meadow)
	meadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	map_asset_layer = MAP_ASSET_LAYER_SCRIPT.new()
	map_asset_layer.name = "MapAssetLayer"
	add_child(map_asset_layer)
	add_child(picnic)
	picnic.z_index = 4
	picnic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_decorate_picnic()
	_build_interface()
	_create_transition_overlay()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()
	if not arrivals.is_empty():
		var arrival := GameState.picnic_arrival
		GameState.picnic_arrival = ""
		await _reveal_arrivals(arrival)
	GameState.introduce(self, "ending" if GameState.story_step == GameState.StoryStep.FINISHED else "intro")
	queue_redraw()

func _picnic_sprite(texture: Texture2D, at: Vector2, width: float, category: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = at
	sprite.scale = Vector2.ONE * width / texture.get_width()
	picnic.add_child(sprite)
	if GameState.picnic_arrival == category:
		arrivals.append(sprite)
		sprite.modulate.a = 0.0
	return sprite

func _decorate_picnic() -> void:
	if GameState.story_step >= GameState.StoryStep.GATHER:
		var served: Array[int] = []
		for kind in GameState.groceries:
			if kind not in served:
				served.append(kind)
		if served.is_empty():
			served.append(0)
		for i in mini(4, served.size()):
			_picnic_sprite(GameState.FOOD_TEXTURES[served[i]], Vector2((i - 1.5) * 14, 3), 18, "food")
	if GameState.story_step >= GameState.StoryStep.PARTY:
		_picnic_sprite(preload("res://assets/minigames/hidden_object/living_room/targets/garland.png"), Vector2(0,-38), 78, "decor")
		_picnic_sprite(preload("res://assets/minigames/hidden_object/living_room/targets/heart_balloon.png"), Vector2(46,-24), 22, "decor")
	if GameState.story_step == GameState.StoryStep.FINISHED:
		for i in 4:
			var guest := _picnic_sprite(MURCHIK.pose(MURCHIK.HAPPY), Vector2(-40+i*26,24), 25, "guests")
			guest.self_modulate = [Color.WHITE, CAFE_PINK, CAFE_BLUE, CAFE_YELLOW][i]

func _reveal_arrivals(category: String) -> void:
	_set_location_buttons_disabled(true)
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.18, 0.10, 0.12, 0.35)
	shade.z_index = picnic.z_index - 1
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.modulate.a = 0.0
	var reveal := create_tween()
	reveal.tween_property(shade, "modulate:a", 1.0, 0.25)
	status_label.text = {"food": "На столе появились угощения!", "decor": "На поляне появились украшения!", "guests": "На праздник пришли гости!"}[category]
	for i in arrivals.size():
		var sprite := arrivals[i]
		var destination := sprite.position
		var resting_scale := sprite.scale
		var offset := Vector2(0, -48)
		if category == "guests":
			offset = Vector2(-70 if i % 2 == 0 else 70, -12)
		elif category == "decor":
			offset = Vector2(0, 44 if i == 1 else -44)
		sprite.position += offset
		sprite.scale *= 1.8
		var delay := 0.15 + i * 0.26
		reveal.parallel().tween_property(sprite, "modulate:a", 1.0, 0.19).set_delay(delay)
		reveal.parallel().tween_property(sprite, "position", destination, 0.6).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		reveal.parallel().tween_property(sprite, "scale", resting_scale, 0.65).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	reveal.tween_interval(0.45)
	reveal.tween_property(shade, "modulate:a", 0.0, 0.25)
	await reveal.finished
	shade.queue_free()
	arrivals.clear()
	_refresh_locations()

func _draw() -> void:
	if map_asset_layer != null and map_asset_layer.is_asset_pack_active():
		return

	var size := get_viewport_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		size = PORTRAIT_DESIGN_SIZE
	draw_rect(Rect2(Vector2.ZERO, size), CAFE_BG)
	# Keep the pixel-art map in its 480x800 design space. The complete
	# composition is uniformly scaled and centered on every aspect ratio.
	draw_set_transform(_map_origin, 0.0, Vector2.ONE * _map_scale)
	if _map_landscape:
		_draw_landscape_map()
		return

	# Soft grass patches and tiny pixel flowers.
	for patch in [Rect2(12, 155, 105, 82), Rect2(330, 180, 130, 88), Rect2(18, 430, 92, 95), Rect2(350, 535, 112, 110)]:
		draw_rect(patch, Color("#F3C4A9"))
	for point in [Vector2(35, 180), Vector2(430, 210), Vector2(42, 490), Vector2(420, 610), Vector2(245, 720), Vector2(285, 250), Vector2(300, 565), Vector2(90, 590), Vector2(355, 720)]:
		_draw_flower(point)

	# A winding path connects the three places.
	var path_points := PackedVector2Array([
		Vector2(125, 295), Vector2(210, 335), Vector2(315, 405),
		Vector2(285, 475), Vector2(215, 530), Vector2(155, 625)
	])
	for i in range(path_points.size() - 1):
		draw_line(path_points[i], path_points[i + 1], Color("#E9B88F"), 30.0, true)
		draw_line(path_points[i], path_points[i + 1], Color("#F7DCC0"), 22.0, true)
	for i in range(1, 15):
		var t := float(i) / 15.0
		var p := Vector2(125, 295).lerp(Vector2(315, 405), t)
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("#D9A77F"))

	_draw_shop(Vector2(125, 285))
	_draw_house(Vector2(350, 430))
	_draw_party(Vector2(155, 625))
	_draw_tree(Vector2(48, 325))
	_draw_tree(Vector2(430, 330))
	_draw_tree(Vector2(385, 690))
	_draw_tree(Vector2(40, 690))
	_draw_bush(Vector2(275, 245))
	_draw_bush(Vector2(300, 575))
	_draw_bush(Vector2(75, 555))
	_draw_lamp(Vector2(235, 375))
	_draw_lamp(Vector2(245, 545))
	_draw_bench(Vector2(315, 655))
	_draw_resident_cat(Vector2(250, 270), Color("#F2B36F"), Color("#FFF0D8"), 0.0)
	_draw_resident_cat(Vector2(405, 535), Color("#A9C8E3"), Color("#FFF0D8"), 1.3)
	_draw_resident_cat(Vector2(285, 700), Color("#E58E82"), Color("#FFF0D8"), 2.6)
	_draw_pawprints(Vector2(205, 390), 4, Vector2(13, 15))
	_draw_pawprints(Vector2(260, 505), 3, Vector2(-12, 13))

func _draw_landscape_map() -> void:
	# Wide-tablet composition: all three destinations form a clear horizontal route.
	for patch in [Rect2(75, 190, 250, 130), Rect2(510, 175, 250, 145), Rect2(950, 195, 250, 130)]:
		draw_rect(patch, Color("#F3C4A9"))
	for point in [Vector2(115, 225), Vector2(385, 250), Vector2(560, 215), Vector2(850, 250), Vector2(1110, 220), Vector2(1200, 590), Vector2(80, 610)]:
		_draw_flower(point)
	draw_line(Vector2(300, 390), Vector2(640, 390), Color("#E9B88F"), 34.0, true)
	draw_line(Vector2(640, 390), Vector2(980, 390), Color("#E9B88F"), 34.0, true)
	draw_line(Vector2(300, 390), Vector2(640, 390), Color("#F7DCC0"), 25.0, true)
	draw_line(Vector2(640, 390), Vector2(980, 390), Color("#F7DCC0"), 25.0, true)
	_draw_shop(Vector2(300, 355))
	_draw_house(Vector2(640, 355))
	_draw_party(Vector2(980, 355))
	_draw_tree(Vector2(105, 420))
	_draw_tree(Vector2(1175, 420))
	_draw_tree(Vector2(470, 540))
	_draw_tree(Vector2(810, 540))
	_draw_bush(Vector2(430, 315))
	_draw_bush(Vector2(850, 315))
	_draw_lamp(Vector2(470, 390))
	_draw_lamp(Vector2(810, 390))
	_draw_resident_cat(Vector2(300, 270), Color("#F2B36F"), Color("#FFF0D8"), 0.0)
	_draw_resident_cat(Vector2(640, 270), Color("#A9C8E3"), Color("#FFF0D8"), 1.3)
	_draw_resident_cat(Vector2(980, 270), Color("#E58E82"), Color("#FFF0D8"), 2.6)

func _draw_shop(center: Vector2) -> void:
	# Awning, shop body, door and display window.
	draw_rect(Rect2(center + Vector2(-55, -34), Vector2(110, 72)), Color("#FFF0D8"))
	draw_rect(Rect2(center + Vector2(-61, -43), Vector2(122, 20)), CAFE_BROWN)
	for i in range(6):
		var awning_color: Color = CAFE_PINK if i % 2 == 0 else Color("#FFF0D8")
		draw_rect(Rect2(center + Vector2(-59 + i * 20, -41), Vector2(20, 17)), awning_color)
	draw_rect(Rect2(center + Vector2(-45, -8), Vector2(30, 28)), CAFE_BLUE)
	draw_rect(Rect2(center + Vector2(18, -12), Vector2(23, 50)), Color("#D99A72"))
	draw_rect(Rect2(center + Vector2(23, 8), Vector2(4, 4)), CAFE_YELLOW)
	draw_rect(Rect2(center + Vector2(-9, -59), Vector2(18, 12)), CAFE_YELLOW)
	draw_rect(Rect2(center + Vector2(-3, -56), Vector2(6, 6)), CAFE_BROWN)

func _draw_house(center: Vector2) -> void:
	draw_rect(Rect2(center + Vector2(-53, -23), Vector2(106, 65)), Color("#FFF0D8"))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-65, -22), center + Vector2(0, -72),
		center + Vector2(65, -22)
	]), Color("#E58E82"))
	draw_rect(Rect2(center + Vector2(-37, -5), Vector2(25, 25)), CAFE_BLUE)
	draw_rect(Rect2(center + Vector2(13, -9), Vector2(25, 51)), Color("#D99A72"))
	draw_rect(Rect2(center + Vector2(29, 15), Vector2(4, 4)), CAFE_YELLOW)
	# Cat-ear detail on the roof.
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-18, -57), center + Vector2(-13, -76), center + Vector2(-3, -62)
	]), CAFE_PINK)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(3, -62), center + Vector2(13, -76), center + Vector2(18, -57)
	]), CAFE_PINK)

func _draw_party(center: Vector2) -> void:
	# Picnic table and bunting.
	draw_rect(Rect2(center + Vector2(-62, 2), Vector2(124, 35)), Color("#D99A72"))
	draw_rect(Rect2(center + Vector2(-54, 36), Vector2(10, 20)), CAFE_BROWN)
	draw_rect(Rect2(center + Vector2(44, 36), Vector2(10, 20)), CAFE_BROWN)
	draw_line(center + Vector2(-68, -55), center + Vector2(68, -55), CAFE_BROWN, 3.0)
	for i in range(6):
		var x := center.x - 58 + i * 23
		var flag_color: Color = [CAFE_PINK, CAFE_BLUE, CAFE_YELLOW][i % 3]
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, center.y - 53), Vector2(x + 17, center.y - 53),
			Vector2(x + 8, center.y - 34)
		]), flag_color)
	# Cake on the table.
	draw_rect(Rect2(center + Vector2(-18, -13), Vector2(36, 18)), Color("#F2A5B5"))
	draw_rect(Rect2(center + Vector2(-18, -17), Vector2(36, 6)), CAFE_PANEL)
	draw_rect(Rect2(center + Vector2(-2, -27), Vector2(4, 10)), CAFE_YELLOW)

func _draw_tree(center: Vector2) -> void:
	draw_rect(Rect2(center + Vector2(-5, 10), Vector2(10, 24)), Color("#A7654F"))
	draw_rect(Rect2(center + Vector2(-17, -7), Vector2(34, 24)), CAFE_SAGE)
	draw_rect(Rect2(center + Vector2(-11, -17), Vector2(22, 14)), Color("#AFC58F"))
	draw_rect(Rect2(center + Vector2(-4, -4), Vector2(5, 5)), Color("#F6E4B9"))


func _draw_bush(center: Vector2) -> void:
	# Small layered shrubs in the same chunky pixel style.
	draw_rect(Rect2(center + Vector2(-19, -2), Vector2(38, 15)), Color("#8FAE7E"))
	draw_rect(Rect2(center + Vector2(-13, -9), Vector2(26, 12)), CAFE_SAGE)
	draw_rect(Rect2(center + Vector2(-4, -13), Vector2(8, 7)), Color("#D7DDAA"))
	draw_rect(Rect2(center + Vector2(8, -4), Vector2(5, 5)), CAFE_PINK)

func _draw_lamp(center: Vector2) -> void:
	# Warm little street lamps beside the winding path.
	draw_rect(Rect2(center + Vector2(-2, -2), Vector2(5, 30)), CAFE_BROWN)
	draw_rect(Rect2(center + Vector2(-8, -11), Vector2(17, 12)), CAFE_BROWN)
	draw_rect(Rect2(center + Vector2(-5, -8), Vector2(11, 7)), CAFE_YELLOW)
	draw_rect(Rect2(center + Vector2(-10, 27), Vector2(21, 4)), CAFE_BROWN)

func _draw_bench(center: Vector2) -> void:
	draw_rect(Rect2(center + Vector2(-22, -5), Vector2(44, 7)), Color("#D99A72"))
	draw_rect(Rect2(center + Vector2(-22, -15), Vector2(44, 7)), Color("#E7B184"))
	draw_rect(Rect2(center + Vector2(-17, 2), Vector2(5, 12)), CAFE_BROWN)
	draw_rect(Rect2(center + Vector2(12, 2), Vector2(5, 12)), CAFE_BROWN)


func _draw_resident_cat(center: Vector2, fur: Color, muzzle: Color, animation_phase: float) -> void:
	# Tiny pixel cats gently bob, sway their tails and blink at different moments.
	var bob := sin(_animation_time * 2.0 + animation_phase) * 2.0
	var animated_center := center + Vector2(0.0, bob)
	var tail_sway := sin(_animation_time * 2.8 + animation_phase) * 2.0
	var is_blinking := fposmod(_animation_time + animation_phase, 4.0) < 0.16

	# Tail is drawn first so it stays behind the body.
	draw_rect(Rect2(animated_center + Vector2(8, -1 + tail_sway), Vector2(5, 4)), CAFE_BROWN)
	draw_rect(Rect2(animated_center + Vector2(11, -4 + tail_sway), Vector2(4, 4)), fur)
	draw_rect(Rect2(animated_center + Vector2(-10, -7), Vector2(20, 17)), CAFE_BROWN)
	draw_rect(Rect2(animated_center + Vector2(-8, -11), Vector2(16, 17)), fur)
	draw_rect(Rect2(animated_center + Vector2(-9, -16), Vector2(6, 8)), CAFE_BROWN)
	draw_rect(Rect2(animated_center + Vector2(3, -16), Vector2(6, 8)), CAFE_BROWN)
	draw_rect(Rect2(animated_center + Vector2(-7, -13), Vector2(4, 6)), fur)
	draw_rect(Rect2(animated_center + Vector2(3, -13), Vector2(4, 6)), fur)

	if is_blinking:
		draw_rect(Rect2(animated_center + Vector2(-5, -5), Vector2(4, 1)), CAFE_BROWN)
		draw_rect(Rect2(animated_center + Vector2(2, -5), Vector2(4, 1)), CAFE_BROWN)
	else:
		draw_rect(Rect2(animated_center + Vector2(-5, -6), Vector2(3, 3)), CAFE_BROWN)
		draw_rect(Rect2(animated_center + Vector2(3, -6), Vector2(3, 3)), CAFE_BROWN)

	draw_rect(Rect2(animated_center + Vector2(-3, 0), Vector2(6, 4)), muzzle)
	draw_rect(Rect2(animated_center + Vector2(-2, 1), Vector2(3, 2)), CAFE_PINK)
	draw_rect(Rect2(animated_center + Vector2(-8, 9), Vector2(5, 4)), CAFE_BROWN)
	draw_rect(Rect2(animated_center + Vector2(3, 9), Vector2(5, 4)), CAFE_BROWN)

func _draw_pawprints(start: Vector2, count: int, step: Vector2) -> void:
	for i in range(count):
		var p := start + step * float(i)
		draw_rect(Rect2(p + Vector2(-3, 0), Vector2(6, 5)), Color("#D6A27F"))
		draw_rect(Rect2(p + Vector2(-5, -4), Vector2(3, 3)), Color("#D6A27F"))
		draw_rect(Rect2(p + Vector2(-1, -6), Vector2(3, 3)), Color("#D6A27F"))
		draw_rect(Rect2(p + Vector2(3, -4), Vector2(3, 3)), Color("#D6A27F"))

func _draw_flower(point: Vector2) -> void:
	draw_rect(Rect2(point + Vector2(-2, -2), Vector2(4, 9)), CAFE_SAGE)
	draw_rect(Rect2(point + Vector2(-5, -5), Vector2(10, 5)), CAFE_PINK)
	draw_rect(Rect2(point + Vector2(-2, -7), Vector2(4, 4)), CAFE_YELLOW)

func _build_interface() -> void:
	var title := Label.new()
	title.name = "MapTitle"
	title.text = "MEOWN"
	title.position = Vector2(0, 20)
	title.size = Vector2(480, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", CAFE_BROWN)
	title.add_theme_stylebox_override("normal", _button_style(CAFE_PANEL, CAFE_BROWN))
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.z_index = 10
	add_child(title)

	var subtitle := Label.new()
	subtitle.name = "MapSubtitle"
	subtitle.text = "Подготовь самую уютную вечеринку!"
	subtitle.position = Vector2(20, 66)
	subtitle.size = Vector2(440, 28)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", CAFE_BROWN)
	subtitle.z_index = 10
	add_child(subtitle)

	for game_key in LOCATION_LAYERS:
		var icon_button := Button.new()
		icon_button.self_modulate.a = 0.0
		icon_button.focus_mode = Control.FOCUS_NONE
		icon_button.pressed.connect(_play_location_transition.bind(game_key))
		add_child(icon_button)
		location_icon_buttons[game_key] = icon_button

	shop_button = _make_location_button("МАГАЗИН\nТри в ряд", Color("#FFEBCA"))
	shop_button.tooltip_text = "Магазин — игра «Три в ряд». "
	shop_button.pressed.connect(_open_shop)
	add_child(shop_button)

	home_button = _make_location_button("ДОМИК\nПоиск предметов", Color("#EDF1D2"))
	home_button.tooltip_text = "Домик — поиск предметов."
	home_button.pressed.connect(_open_search)
	add_child(home_button)

	party_button = _make_location_button("ВЕЧЕРИНКА\nCat.io", Color("#FAE0DB"))
	party_button.tooltip_text = "Вечеринка — Cat.io."
	party_button.pressed.connect(_open_party)
	add_child(party_button)

	status_label = Label.new()
	status_label.name = "MapStatus"
	status_label.position = Vector2(20, 750)
	status_label.size = Vector2(440, 34)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", CAFE_BROWN)
	status_label.add_theme_stylebox_override("normal", _button_style(CAFE_PANEL, CAFE_BROWN))
	status_label.z_index = 10
	add_child(status_label)
	_refresh_locations()


func _update_responsive_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	_map_landscape = viewport_size.x > viewport_size.y
	_map_design_size = LANDSCAPE_DESIGN_SIZE if _map_landscape else PORTRAIT_DESIGN_SIZE
	var safe := GameState.interface_safe_rect(get_viewport())
	_map_scale = minf(safe.size.x / _map_design_size.x, safe.size.y / _map_design_size.y)
	_map_origin = safe.get_center() - _map_design_size * _map_scale * 0.5

	picnic.position = _map_origin + (Vector2(980,350) if _map_landscape else Vector2(154,616)) * _map_scale
	picnic.scale = Vector2.ONE * _map_scale
	map_asset_layer.set_landscape_layout(_map_landscape)
	map_asset_layer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	map_asset_layer.position = _map_origin
	map_asset_layer.size = _map_design_size
	map_asset_layer.scale = Vector2.ONE * _map_scale
	_layout_location_icons()

	var header_offset_y := safe.position.y - _map_origin.y
	var title := get_node_or_null("MapTitle") as Label
	if title != null:
		var header_width := safe.size.x - 2.0 * (GameAudio.BUTTON_SIZE.x + GameAudio.BUTTON_INSET + 8.0)
		var title_width := minf(248.0, header_width / _map_scale)
		_layout_map_control(title, Rect2((_map_design_size.x - title_width) * 0.5, 8, title_width, 60), header_offset_y)
		title.add_theme_font_size_override("font_size", 42 if _map_landscape else 34)

	var subtitle := get_node_or_null("MapSubtitle") as Label
	if subtitle != null:
		_layout_map_control(subtitle, Rect2(24, 84, _map_design_size.x - 48, 28), header_offset_y)
		subtitle.add_theme_font_size_override("font_size", 20 if _map_landscape else 17)

	for button in [shop_button, home_button, party_button]:
		button.add_theme_font_size_override("font_size", 22 if _map_landscape else 18)
	status_label.add_theme_font_size_override("font_size", 18 if _map_landscape else 15)
	if _map_landscape:
		if is_instance_valid(shop_button):
			_layout_map_control(shop_button, Rect2(170, 424, 260, 76))
		if is_instance_valid(home_button):
			_layout_map_control(home_button, Rect2(510, 424, 260, 76))
		if is_instance_valid(party_button):
			_layout_map_control(party_button, Rect2(850, 424, 260, 76))
		if is_instance_valid(status_label):
			_layout_map_control(status_label, Rect2(340, 725, 600, 52))
	else:
		if is_instance_valid(shop_button):
			_layout_map_control(shop_button, Rect2(48, 346, 154, 68))
		if is_instance_valid(home_button):
			_layout_map_control(home_button, Rect2(253, 478, 194, 68))
		if is_instance_valid(party_button):
			_layout_map_control(party_button, Rect2(66, 664, 178, 68))
		if is_instance_valid(status_label):
			_layout_map_control(status_label, Rect2(20, 748, 440, 46))

	if is_instance_valid(transition_overlay):
		transition_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(not map_asset_layer.is_asset_pack_active())
	queue_redraw()

func _layout_map_control(control: Control, design_rect: Rect2, offset_y := 0.0) -> void:
	control.position = _map_origin + design_rect.position * _map_scale + Vector2(0, offset_y)
	control.size = design_rect.size
	control.scale = Vector2.ONE * _map_scale

func _layout_location_icons() -> void:
	var fallback := {
		"shop": Rect2(235, 290, 130, 110) if _map_landscape else Rect2(62, 221, 126, 110),
		"search": Rect2(574, 277, 132, 123) if _map_landscape else Rect2(284, 352, 132, 123),
		"catio": Rect2(908, 296, 144, 115) if _map_landscape else Rect2(83, 570, 144, 94)
	}
	for game_key in LOCATION_LAYERS:
		var art := map_asset_layer.get_node_or_null(LOCATION_LAYERS[game_key]) as TextureRect
		var rect: Rect2 = art.get_rect() if art != null else fallback[game_key]
		_layout_map_control(location_icon_buttons[game_key], rect)

func _make_location_button(caption: String, fill: Color) -> Button:
	var button := Button.new()
	button.theme = preload("res://scenes/minigames/MinigameTheme.tres")
	button.text = caption
	button.z_index = 10
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", CAFE_BROWN)
	button.add_theme_color_override("font_disabled_color", Color("#705348"))
	button.add_theme_stylebox_override("normal", _button_style(fill, CAFE_BROWN))
	button.add_theme_stylebox_override("hover", _button_style(Color("#FFF8EA"), CAFE_PINK))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#F6D6C7"), CAFE_BROWN))
	button.add_theme_stylebox_override("disabled", _button_style(Color("#E5CBBE"), Color("#B99D90")))
	return button

func _create_transition_overlay() -> void:
	transition_overlay = ColorRect.new()
	transition_overlay.name = "TransitionOverlay"
	transition_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transition_overlay.color = CAFE_BROWN
	transition_overlay.modulate.a = 0.0
	transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_overlay.z_index = 100
	add_child(transition_overlay)

func _set_location_buttons_disabled(disabled: bool) -> void:
	shop_button.disabled = disabled
	home_button.disabled = disabled or not GameState.is_unlocked("search")
	party_button.disabled = disabled or not GameState.is_unlocked("catio")
	for game_key in location_icon_buttons:
		location_icon_buttons[game_key].disabled = disabled or not GameState.is_unlocked(game_key)

func _play_location_transition(game_key: String) -> void:
	if _transitioning or not GameState.is_unlocked(game_key):
		return

	_transitioning = true
	_set_location_buttons_disabled(true)

	var fade_out := create_tween()
	fade_out.set_trans(Tween.TRANS_SINE)
	fade_out.set_ease(Tween.EASE_IN)
	fade_out.tween_property(transition_overlay, "modulate:a", 1.0, 0.18)
	await fade_out.finished

	if GameState.start_minigame(game_key):
		return

	if game_key == "search":
		status_label.text = "Сцена поиска пока не подключена. Добавим её, когда Алиса будет готова."
	elif game_key == "catio":
		status_label.text = "Не удалось открыть Cat.io."
	else:
		status_label.text = "Не удалось открыть мини-игру."

	var fade_in := create_tween()
	fade_in.set_trans(Tween.TRANS_SINE)
	fade_in.set_ease(Tween.EASE_OUT)
	fade_in.tween_property(transition_overlay, "modulate:a", 0.0, 0.18)
	await fade_in.finished

	_transitioning = false
	_set_location_buttons_disabled(false)

func _button_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.corner_detail = 2
	style.shadow_color = Color("#65463F32")
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _refresh_locations() -> void:
	_set_location_buttons_disabled(false)
	if GameState.story_step == GameState.StoryStep.FINISHED:
		status_label.text = "Праздник удался! Все мини-игры пройдены."
	elif GameState.story_step >= GameState.StoryStep.PARTY:
		status_label.text = "Всё готово! Время веселиться!"
	elif GameState.story_step >= GameState.StoryStep.GATHER:
		status_label.text = "Магазин пройден! Теперь загляни домой."
	else:
		status_label.text = "Начни с магазина и собери угощения для праздника."

func _open_shop() -> void:
	_play_location_transition("shop")

func _open_search() -> void:
	_play_location_transition("search")

func _open_party() -> void:
	_play_location_transition("catio")
