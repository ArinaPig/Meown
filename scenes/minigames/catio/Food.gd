extends Area2D

var food_value := 5.0
var consumed := false
var texture: Texture2D
var bonus := ""

func consume() -> bool:
	if consumed:
		return false
	consumed = true
	queue_free()
	return true

func _ready() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * (26.0 if bonus != "" else 24.0) / maxf(texture.get_width(), texture.get_height())
	add_child(sprite)

func _draw() -> void:
	if bonus != "":
		draw_circle(Vector2.ZERO, 20.0, Color("#c78d38"))
		draw_circle(Vector2.ZERO, 18.0, Color("#fff0d8"))
