extends Node2D

@onready var parallax_background: ParallaxBackground = $ParallaxBackground

var speed: float = 100.0
var scroll_offset: float = 0.0
var enabled: bool = false

func _process(delta):
	if enabled:
		update_parallax_movement(delta)

func update_parallax_movement(delta):
	scroll_offset -= speed * delta
	parallax_background.scroll_offset.x = scroll_offset

func set_speed(new_speed: float):
	speed = new_speed
