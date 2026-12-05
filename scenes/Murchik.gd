extends RefCounted

const SHEET := preload("res://assets/characters/murchik.png")
const GREETING := Vector2i(0, 0)
const ASKING := Vector2i(2, 0)
const HAPPY := Vector2i(5, 3)

static func pose(cell: Vector2i) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = SHEET
	texture.region = Rect2(Vector2(cell * 32), Vector2(32, 32))
	texture.filter_clip = true
	return texture
