extends Node2D

@onready var logo : Sprite2D = $Logo
@onready var characters : Array[AnimatedSprite2D] = [$Characters/Chancho, $Characters/Perro, $Characters/Gallina, $Characters/Rana]
@onready var buttons : Array[Sprite2D] = [$Buttons/BtnStart, $Buttons/BtnExit]
@onready var sfx : AudioStreamPlayer = $SFX

const BUTTON_START = preload("res://sprites/menu/btn_inicio.png")
const BUTTON_START_HOVER = preload("res://sprites/menu/btn_inicio_hover.png")
const BUTTON_EXIT = preload("res://sprites/menu/btn_salir.png")
const BUTTON_EXIT_HOVER = preload("res://sprites/menu/btn_salir_hover.png")

const SFX_NAVIGATE = preload("res://sounds/se/SFX-SACO.wav")
const SFX_SELECT = preload("res://sounds/se/SFX-POINT.wav")

var tween : Tween
var logo_original_position : Vector2

# Character movement variables
var character_timer : Timer
var character_queue : Array[int] = [0, 1, 2, 3]  # Queue of character indices
var current_queue_index : int = 0

# Button navigation variables
var current_button_index : int = 0
var is_transitioning : bool = false

func _ready() -> void:
	# Store the original position of the logo
	logo_original_position = logo.position
	
	# Start the floating animation
	_start_logo_float()
	
	# Setup character movement system
	_setup_character_movement()
	
	# Shuffle the initial queue for randomness
	character_queue.shuffle()
	
	# Setup button navigation
	_setup_buttons()
	_update_button_visuals()

func _start_logo_float() -> void:
	# Create a new tween
	tween = create_tween()
	tween.set_loops()  # Make it loop infinitely
	
	# Float up (2 seconds) with smooth easing
	tween.tween_property(logo, "position:y", logo_original_position.y - 5, 2.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	# Float down (2 seconds) with smooth easing
	tween.tween_property(logo, "position:y", logo_original_position.y + 5, 2.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _setup_character_movement() -> void:
	# Create timer for character movement
	character_timer = Timer.new()
	character_timer.wait_time = 5.0  # Every 5 seconds
	character_timer.timeout.connect(_move_next_character)
	character_timer.autostart = true
	add_child(character_timer)
	
	# Set initial positions for all characters (off-screen left)
	for character in characters:
		character.position.x = -91.0

func _move_next_character() -> void:
	# Get the next character from the queue
	var character_index = character_queue[current_queue_index]
	var selected_character = characters[character_index]
	
	# Move to next character in queue
	current_queue_index += 1
	
	# If we've used all characters, shuffle the queue and reset
	if current_queue_index >= character_queue.size():
		current_queue_index = 0
		character_queue.shuffle()
	
	# Animate the character from left to right
	_animate_character_movement(selected_character)

func _animate_character_movement(character: AnimatedSprite2D) -> void:
	# Reset position to starting point
	character.position.x = -91.0
	character.visible = true
	
	# Play running animation if available
	if character.sprite_frames.has_animation("running"):
		character.play("running")
	
	# Create movement tween (2 seconds to cross screen) - linear movement
	var movement_tween = create_tween()
	movement_tween.tween_property(character, "position:x", 690.0, 2.0)
	
	# Hide character after movement completes
	movement_tween.tween_callback(func(): character.visible = false)

func _input(event: InputEvent) -> void:
	if is_transitioning:
		return
		
	if event.is_action_pressed("ui_up"):
		_navigate_button(-1)
	elif event.is_action_pressed("ui_down"):
		_navigate_button(1)
	elif event.is_action_pressed("ui_accept"):
		_select_current_button()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_tap(event.position)

func _handle_tap(screen_pos: Vector2) -> void:
	# Convert screen coordinates to world coordinates (touch arrives as emulated mouse)
	var world_pos : Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	for i in range(buttons.size()):
		if buttons[i].get_rect().has_point(buttons[i].to_local(world_pos)):
			current_button_index = i
			_update_button_visuals()
			_select_current_button()
			return

func _setup_buttons() -> void:
	# Set initial button states
	current_button_index = 0

func _update_button_visuals() -> void:
	# Update button sprites based on selection
	for i in range(buttons.size()):
		if i == current_button_index:
			# Highlight selected button
			if i == 0:  # Start button
				buttons[i].texture = BUTTON_START_HOVER
			elif i == 1:  # Exit button
				buttons[i].texture = BUTTON_EXIT_HOVER
		else:
			# Normal button state
			if i == 0:  # Start button
				buttons[i].texture = BUTTON_START
			elif i == 1:  # Exit button
				buttons[i].texture = BUTTON_EXIT

func _navigate_button(direction: int) -> void:
	# Move selection up or down
	current_button_index += direction
	
	# Wrap around the button selection
	if current_button_index < 0:
		current_button_index = buttons.size() - 1
	elif current_button_index >= buttons.size():
		current_button_index = 0
	
	# Update visual feedback
	_update_button_visuals()
	play_sfx("navigate")

func _select_current_button() -> void:
	if current_button_index == 0:  # Start button
		_start_game_transition()
	elif current_button_index == 1:  # Exit button
		_exit_game()

func _start_game_transition() -> void:
	play_sfx("select")
	is_transitioning = true
	
	# Create transition tween (2 seconds delay)
	var transition_tween = create_tween()
	transition_tween.tween_interval(2.0)
	transition_tween.tween_callback(_change_to_game_scene)

func _change_to_game_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _exit_game() -> void:
	play_sfx("select")
	var transition_tween = create_tween()
	transition_tween.tween_interval(2.0)
	transition_tween.tween_callback(_exit_game_selected)

func _exit_game_selected() -> void:
	get_tree().quit()

func play_sfx(sound_type: String) -> void:
	match sound_type:
		"navigate":
			sfx.stream = SFX_NAVIGATE
		"select":
			sfx.stream = SFX_SELECT
		_:
			return  # Unknown sound type
	sfx.play()
