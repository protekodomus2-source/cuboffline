extends AnimatedSprite2D

func _ready():
	play("Idle")

func play_swing():
	play("Run")
	await get_tree().create_timer(1.0).timeout
	play("Idle")
	
