extends StaticBody2D

signal player_hit(body: Node2D)

@export var speed := 200
@onready var area_2d: Area2D = $Area2D
var obstacle_layer : int = 1

func _ready() -> void:
	# Connect to body_entered signal if this obstacle has an Area2D child
	area_2d.body_entered.connect(_on_area_2d_body_entered)

func _physics_process(delta):
	position.x -= speed * delta

	if position.x < -100:
		queue_free()

func _on_area_2d_body_entered(body: Node2D) -> void:
	# Check if the colliding body name contains "Player"
	if body.name.contains("Player"):
		# Emit signal with the obstacle's collision layer
		player_hit.emit(body)
		queue_free()

func set_speed(_speed):
	speed = _speed

func set_collision_layer_bit(layer: int, value: bool) -> void:
	z_index = layer-1
	collision_layer = collision_layer & ~(1 << layer) | (int(value) << layer)
	if area_2d:
		area_2d.collision_layer = area_2d.collision_layer & ~(1 << layer) | (int(value) << layer)
	if value:
		obstacle_layer = layer-1

func set_collision_mask_bit(layer: int, value: bool) -> void:
	collision_mask = collision_mask & ~(1 << layer) | (int(value) << layer)
	if area_2d:
		area_2d.collision_mask = area_2d.collision_mask & ~(1 << layer) | (int(value) << layer)