
extends Node2D

@onready var bow_target: Area2D = $Targets/BowTarget
@onready var hat_target: Area2D = $Targets/HatTarget
@onready var shoe_target: Area2D = $Targets/ShoeTarget
@onready var collar_target: Area2D = $Targets/CollarTarget

@onready var hat_icon: TextureRect = $UI/Interface/BottomPanel/HBoxContainer/HatIcon
@onready var shoe_icon: TextureRect = $UI/Interface/BottomPanel/HBoxContainer/ShoeIcon
@onready var collar_icon: TextureRect = $UI/Interface/BottomPanel/HBoxContainer/CollarIcon
@onready var bow_icon: TextureRect = $UI/Interface/BottomPanel/HBoxContainer/BowIcon


func _ready():
	bow_target.item_found.connect(_on_bow_found)
	hat_target.item_found.connect(_on_hat_found)
	shoe_target.item_found.connect(_on_shoe_found)
	collar_target.item_found.connect(_on_collar_found)


func _on_bow_found():
	bow_icon.modulate = Color.WHITE


func _on_hat_found():
	hat_icon.modulate = Color.WHITE


func _on_shoe_found():
	shoe_icon.modulate = Color.WHITE


func _on_collar_found():
	collar_icon.modulate = Color.WHITE
