extends Node2D

func _ready():
	$Button/AnimatedSprite2D.play("Idle")
	$Button.button_down.connect(_on_pressed)
	$Button.button_up.connect(_on_released)

func _on_pressed():
	$Button/AnimatedSprite2D.play("Run")

func _on_released():
	$Button/AnimatedSprite2D.play("Idle")
