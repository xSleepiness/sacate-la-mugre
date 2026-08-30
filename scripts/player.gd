extends CharacterBody2D


const SPEED = 300.0
const JUMP_VELOCITY = -400.0
const MIN_JUMP_VELOCITY = -200.0
const JUMP_CUT_MULTIPLIER = 0.5

@onready var sfx : AudioStreamPlayer = $SFX
@export var player_id : int = 1
@export var sprite_scene : PackedScene
@export var is_cpu : bool = false
# Chance that the CPU fails to react to an obstacle, so matches can end
@export var cpu_miss_chance : float = 0.08
# Seconds before contact at which the CPU jumps (full jump clears the block in ~0.13s)
@export var cpu_jump_lead_time : float = 0.25
var sprite_instance : AnimatedSprite2D
var cpu_target_obstacle : Node2D = null
var cpu_will_miss : bool = false
var cpu_reaction_offset : float = 0.0

# Touch/click jump input, queued until the next physics frame
var tap_jump_pressed : bool = false
var tap_jump_released : bool = false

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

func _unhandled_input(event: InputEvent) -> void:
	# Touches arrive as emulated mouse events, so this covers mobile and mouse
	if is_cpu or not is_started or is_dead or Global.game_over:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			tap_jump_pressed = true
		else:
			tap_jump_released = true

func _physics_process(delta: float) -> void:
	if not is_started:
		return
		
	# Handle death state
	if is_dead:
		_handle_death_physics(delta)
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	var jump_pressed : bool
	var jump_released : bool
	if is_cpu:
		jump_pressed = _cpu_wants_jump()
		jump_released = false  # CPU always does full jumps
	else:
		var jump_action = "p" + str(player_id) + "_jump"
		jump_pressed = Input.is_action_just_pressed(jump_action) or tap_jump_pressed
		jump_released = Input.is_action_just_released(jump_action) or tap_jump_released
		tap_jump_pressed = false
		tap_jump_released = false

	if jump_pressed and is_on_floor():
		velocity.y = JUMP_VELOCITY
		is_jumping = true
		can_variable_jump = true
		sprite_instance.play("jump")
		play_sfx("jump")

	if can_variable_jump and jump_released:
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

func _cpu_wants_jump() -> bool:
	if not is_on_floor():
		return false
	var obstacle := _cpu_find_nearest_obstacle()
	if obstacle == null:
		return false
	# New obstacle in the lane: decide once whether to miss it and vary the timing
	if obstacle != cpu_target_obstacle:
		cpu_target_obstacle = obstacle
		cpu_will_miss = randf() < cpu_miss_chance
		# Only ever jump EARLIER than the lead time, never later
		cpu_reaction_offset = randf_range(0.0, 0.1)
	if cpu_will_miss:
		return false
	var obstacle_speed : float = obstacle.speed if "speed" in obstacle else 200.0
	# Gap between the player's front edge (+12 from origin) and the
	# obstacle's near edge (-16 from origin), not center-to-center
	var gap : float = obstacle.global_position.x - global_position.x - 28.0
	var time_to_contact : float = gap / obstacle_speed
	return time_to_contact <= cpu_jump_lead_time + cpu_reaction_offset

func _cpu_find_nearest_obstacle() -> Node2D:
	var nearest : Node2D = null
	for obstacle in get_tree().get_nodes_in_group("obstacle"):
		if not obstacle is CollisionObject2D:
			continue
		# Only obstacles in this player's lane share a collision layer bit
		if (obstacle.collision_layer & collision_layer) == 0:
			continue
		if obstacle.global_position.x <= global_position.x:
			continue
		if nearest == null or obstacle.global_position.x < nearest.global_position.x:
			nearest = obstacle
	return nearest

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
