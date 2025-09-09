extends CharacterBody2D


const SPEED = 300.0
const JUMP_VELOCITY = -400.0
const MIN_JUMP_VELOCITY = -200.0
const JUMP_CUT_MULTIPLIER = 0.5

@onready var sfx : AudioStreamPlayer = $SFX
@export var player_id : int = 1
@export var sprite_scene : PackedScene
var sprite_instance : AnimatedSprite2D

var is_started : bool = false
var is_alive : bool = true
var is_jumping : bool = false
var was_on_floor : bool = true
var can_variable_jump := false

# Death variables
var is_dead : bool = false
var death_velocity : Vector2
var death_horizontal_speed : float = 400.0
var death_jump_velocity : float = -600.0
var death_gravity : float = 980.0
var death_slide_speed : float = 150.0
var is_sliding : bool = false

# Sounds
const SFX_JUMP = preload("res://sounds/se/SFX-SACO.wav")
const SFX_DIE = preload("res://sounds/se/SFX-FALL.wav")

func _ready() -> void:
	sprite_instance = sprite_scene.instantiate()
	add_child(sprite_instance)
	sprite_instance.play("idle")

func _physics_process(delta: float) -> void:
	if not is_started:
		return
		
	# Handle death state
	if is_dead:
		_handle_death_physics(delta)
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	var jump_action = "p" + str(player_id) + "_jump"
	
	if Input.is_action_just_pressed(jump_action) and is_on_floor():
		velocity.y = JUMP_VELOCITY
		is_jumping = true
		can_variable_jump = true
		sprite_instance.play("jump")
		play_sfx("jump")

	if can_variable_jump and Input.is_action_just_released(jump_action):
		if velocity.y < MIN_JUMP_VELOCITY:
			velocity.y *= JUMP_CUT_MULTIPLIER
		can_variable_jump = false

	handle_animations()
	move_and_slide()
	was_on_floor = is_on_floor()

func handle_animations() -> void:
	if is_on_floor():
		if not was_on_floor:
			is_jumping = false
			can_variable_jump = false
			sprite_instance.play("running")
		elif sprite_instance.animation != "running" and not is_jumping:
			sprite_instance.play("running")
		return

	if velocity.y > 0:
		is_jumping = false
		can_variable_jump = false
		if sprite_instance.animation != "land":
			sprite_instance.play("land")
	elif velocity.y < 0 and is_jumping:
		if sprite_instance.animation != "jump":
			sprite_instance.play("jump")

func start_running() -> void:
	sprite_instance.play("running")
	is_started = true

func set_animation_speed(speed: float) -> void:
	if sprite_instance:
		sprite_instance.speed_scale = speed

func _handle_death_physics(delta: float) -> void:
	if not is_sliding:
		# Death jump physics (parabolic movement)
		death_velocity.y += death_gravity * delta
		velocity = death_velocity
		move_and_slide()
		
		# Check if player hits the ground
		if is_on_floor() and death_velocity.y > 0:
			is_sliding = true
			velocity.y = 0
			death_velocity = Vector2.ZERO
	else:
		if Global.game_over:
			return
		# Sliding on the ground
		velocity.x = -death_slide_speed
		velocity.y = 0
		move_and_slide()

func die() -> void:
	if is_dead:
		return  # Already dead
		
	play_sfx("die")
	is_dead = true
	is_alive = false
	is_sliding = false
	
	# Set initial death velocity (thrown to the right and up)
	death_velocity = Vector2(death_horizontal_speed, death_jump_velocity)
	
	# Play death animation (don't loop)
	if sprite_instance:
		sprite_instance.play("die", 1.0, false)  # Play once, don't loop

func play_sfx(sfx_type: String) -> void:
	match sfx_type:
		"jump":
			sfx.stream = SFX_JUMP
		"die":
			sfx.stream = SFX_DIE
		_:
			return  # Unknown sound type
	sfx.play()
