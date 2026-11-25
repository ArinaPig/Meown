extends RefCounted

# Positions are relative to the whole background image. Sprite sizes are
# fractions of its shorter edge and stay consistent between orientations.
# The pixel step is in background image pixels for the two party rooms.
const LEVELS := [
	{
		"name": "Спальня",
		"portrait": preload("res://assets/minigames/hidden_object/bedroom/Пастельная пиксельная спальня с котиками.png"),
		"landscape": preload("res://assets/minigames/hidden_object/bedroom/background_wide.png"),
		"items": [
			{"texture": preload("res://assets/minigames/hidden_object/bedroom/targets/party_hat.png"), "position": Vector2(0.209, 0.425), "wide_position": Vector2(0.09, 0.552), "size": 0.175},
			{"texture": preload("res://assets/minigames/hidden_object/bedroom/targets/shoe.png"), "position": Vector2(0.739, 0.786), "wide_position": Vector2(0.775, 0.755), "size": 0.205},
			{"texture": preload("res://assets/minigames/hidden_object/bedroom/targets/callor.png"), "position": Vector2(0.88, 0.484), "wide_position": Vector2(0.616, 0.563), "size": 0.166},
			{"texture": preload("res://assets/minigames/hidden_object/bedroom/targets/bow.png"), "position": Vector2(0.897, 0.121), "wide_position": Vector2(0.60, 0.215), "size": 0.184},
		],
	},
	{
		"name": "Гостиная",
		"portrait": preload("res://assets/minigames/hidden_object/living_room/background.png"),
		"landscape": preload("res://assets/minigames/hidden_object/living_room/background_wide.png"),
		"pixel_step": 4.0,
		"items": [
			{"texture": preload("res://assets/minigames/hidden_object/living_room/targets/heart_balloon.png"), "position": Vector2(0.371, 0.224), "wide_position": Vector2(0.282, 0.237), "size": 0.105},
			{"texture": preload("res://assets/minigames/hidden_object/living_room/targets/gift_box.png"), "position": Vector2(0.356, 0.54), "wide_position": Vector2(0.467, 0.564), "size": 0.115},
			{"texture": preload("res://assets/minigames/hidden_object/living_room/targets/party_horn.png"), "position": Vector2(0.59, 0.605), "wide_position": Vector2(0.585, 0.742), "size": 0.125},
			{"texture": preload("res://assets/minigames/hidden_object/living_room/targets/garland.png"), "position": Vector2(0.48, 0.131), "wide_position": Vector2(0.715, 0.27), "size": 0.15},
		],
	},
	{
		"name": "Игровая комната",
		"portrait": preload("res://assets/minigames/hidden_object/playroom/background.png"),
		"landscape": preload("res://assets/minigames/hidden_object/playroom/background_wide.png"),
		"pixel_step": 4.0,
		"items": [
			{"texture": preload("res://assets/minigames/hidden_object/playroom/targets/yarn_ball.png"), "position": Vector2(0.383, 0.514), "wide_position": Vector2(0.316, 0.653), "size": 0.126},
			{"texture": preload("res://assets/minigames/hidden_object/playroom/targets/toy_fish.png"), "position": Vector2(0.702, 0.52), "wide_position": Vector2(0.644, 0.451), "size": 0.118},
			{"texture": preload("res://assets/minigames/hidden_object/playroom/targets/feather_toy.png"), "position": Vector2(0.16, 0.345), "wide_position": Vector2(0.126, 0.415), "size": 0.125},
			{"texture": preload("res://assets/minigames/hidden_object/playroom/targets/toy_ball.png"), "position": Vector2(0.832, 0.835), "wide_position": Vector2(0.85, 0.826), "size": 0.12},
		],
	},
]

