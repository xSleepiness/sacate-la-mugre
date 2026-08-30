extends Node2D

var players_alive : int = 4
var game_started : bool = false
var countdown : int = 3

# Speed increase variables
var game_time : float = 0.0
var initial_speed : float = 1.0
var current_speed_multiplier : float = 1.0
var speed_start_time : float = 20.0  # Speed starts increasing after 20 seconds
var max_speed_time : float = 90.0    # Max speed reached at 90 seconds
var max_speed_multiplier : float = 3.0  # Cap at 3x speed

@onready var crowd : AudioStreamPlayer = $CROWD
@onready var music : AudioStreamPlayer = $MUSIC
@onready var sfx : AudioStreamPlayer = $SFX
@onready var parallax : Node2D = $Parallax
@onready var players : Array = [ $Player1, $Player2, $Player3, $Player4 ]
@onready var spawners : Array = [ $Spawners/Spawn1, $Spawners/Spawn2, $Spawners/Spawn3, $Spawners/Spawn4 ]
@onready var label : Label = $Label
@onready var hint_label : Label = $HintLabel
@onready var countdown_timer : Timer = $CountdownTimer
@export var obstacle_scene : PackedScene

@onready var menu : Node2D = $MenuFinish
@onready var buttons : Array[Sprite2D] = [$MenuFinish/BtnRetry, $MenuFinish/BtnMenu]

const BUTTON_RETRY = preload("res://sprites/menu/btn_retry.png")
const BUTTON_RETRY_HOVER = preload("res://sprites/menu/btn_retry_hover.png")
const BUTTON_MENU = preload("res://sprites/menu/btn_inicio.png")
const BUTTON_MENU_HOVER = preload("res://sprites/menu/btn_inicio_hover.png")

const SFX_CHEER = preload("res://sounds/se/SFX-CHEER.wav")

var spawn_timers : Array[Timer] = []

# Menu variables
var current_button_index : int = 0
var menu_active : bool = false

func _process(delta: float) -> void:
	if game_started:
		_update_game_speed(delta)

func _input(event: InputEvent) -> void:
	if Global.game_over and menu_active:
		if event.is_action_pressed("ui_left"):
			_navigate_menu_button(-1)
		elif event.is_action_pressed("ui_right"):
			_navigate_menu_button(1)
		elif event.is_action_pressed("ui_accept"):
			_select_menu_button()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_menu_tap(event.position)

func _handle_menu_tap(screen_pos: Vector2) -> void:
	# Convert screen coordinates to world coordinates (touch arrives as emulated mouse)
	var world_pos : Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	for i in range(buttons.size()):
		if buttons[i] != null and buttons[i].get_rect().has_point(buttons[i].to_local(world_pos)):
			current_button_index = i
			_update_menu_button_visuals()
			_select_menu_button()
			return

func _update_game_speed(delta: float) -> void:
	# Increase game time
	game_time += delta
	
	# Calculate speed multiplier based on time
	if game_time < speed_start_time:
		# No speed increase before 20 seconds
		current_speed_multiplier = initial_speed
	elif game_time >= max_speed_time:
		# Max speed after 90 seconds
		current_speed_multiplier = max_speed_multiplier
	else:
		# Linear interpolation between 20s and 90s (70 second duration)
		var progress = (game_time - speed_start_time) / (max_speed_time - speed_start_time)
		current_speed_multiplier = lerp(initial_speed, max_speed_multiplier, progress)
	
	# Apply speed to parallax background
	if parallax:
		parallax.set_speed(100.0 * current_speed_multiplier)
	
	# Apply speed to players' animations
	for player in players:
		if player and player.has_method("set_animation_speed"):
			player.set_animation_speed(current_speed_multiplier)

func _ready() -> void:
	# Configure the countdown timer
	countdown_timer.wait_time = 1.0
	countdown_timer.one_shot = false
	countdown_timer.timeout.connect(_on_CountdownTimer_timeout)
	menu.visible = false
	if DisplayServer.is_touchscreen_available():
		hint_label.text = "Saltar = Tocar la pantalla"

	
	# Create spawn timers for each spawner
	_setup_spawn_timers()
	
	# Start the countdown
	label.text = str(countdown) + ".."
	countdown_timer.start()
	crowd.play()

func _on_CountdownTimer_timeout() -> void:
	countdown -= 1
	if countdown > 0:
		label.text = str(countdown) + ".."
	elif countdown == 0:
		sfx.play()
		label.text = "GO!"
		game_started = true
	else:
		countdown_timer.stop()
		label.visible = false  # Hide the label after "Go"
		hint_label.visible = false
		_start_game()

func _start_game() -> void:
	music.play()
	game_started = true
	Global.game_over = false
	for player in players:
		if player is CharacterBody2D:
			player.start_running()
	parallax.enabled = true
	
	# Reset game time when starting
	game_time = 0.0
	current_speed_multiplier = initial_speed
	
	# Start spawning obstacles
	_start_obstacle_spawning()

func _setup_spawn_timers() -> void:
	# Create a timer for each spawner
	for i in range(spawners.size()):
		var timer = Timer.new()
		timer.one_shot = false
		timer.autostart = false
		add_child(timer)
		
		# Connect the timeout signal with the spawner index
		timer.timeout.connect(_on_spawn_timer_timeout.bind(i))
		spawn_timers.append(timer)

func _start_obstacle_spawning() -> void:
	# Start all spawn timers with random intervals
	for timer in spawn_timers:
		_set_random_spawn_time(timer)
		timer.start()

func _set_random_spawn_time(timer: Timer) -> void:
	# Set random interval between 1.0 and 1.5 seconds, adjusted by speed multiplier
	var base_min_time = 1.0 / current_speed_multiplier
	var base_max_time = 1.5 / current_speed_multiplier
	timer.wait_time = randf_range(base_min_time, base_max_time)

func _on_spawn_timer_timeout(spawner_index: int) -> void:
	if not game_started:
		return
	if players[spawner_index].is_dead:
		return
		
	# Spawn obstacle at the specified spawner location
	if obstacle_scene and spawner_index < spawners.size():
		var obstacle = obstacle_scene.instantiate()
		var spawner = spawners[spawner_index]
		
		# Set obstacle position to spawner position
		obstacle.global_position = spawner.global_position
		
		# Add obstacle to the scene
		add_child(obstacle)
		
		# Set collision layer and mask based on spawner (1-4)
		var collision_bit = spawner_index + 0  # Spawner 0 -> bit 1, Spawner 1 -> bit 2, etc.
		if obstacle.has_method("set_collision_layer_bit"):
			obstacle.set_collision_layer_bit(collision_bit, true)
		if obstacle.has_method("set_collision_mask_bit"):
			obstacle.set_collision_mask_bit(collision_bit, true)
		
		# Connect to player hit signal
		if obstacle.has_signal("player_hit"):
			obstacle.player_hit.connect(_on_obstacle_player_hit)
		
		# Apply current speed multiplier to obstacle
		if obstacle.has_method("set_speed"):
			obstacle.set_speed(200 * current_speed_multiplier)
		
		# Set new random time for next spawn (faster spawning with speed)
		_set_random_spawn_time(spawn_timers[spawner_index])

func _on_obstacle_player_hit(body: Node2D) -> void:
	body.die()
	players_alive -= 1
	if players_alive <= 1:
		play_sfx("cheer")
		game_started = false
		Global.game_over = true
		parallax.enabled = false
		for child in get_children():
			print(child.name)
			if child.is_in_group("obstacle"):
				child.queue_free()
		for player in players:
			if not player.is_dead:
				label.text = "PLAYER " + str(player.player_id) + " WINS!"
				label.visible = true
		
		# Start 5-second timer to show menu
		_start_menu_timer()
	# Handle player collision here
	# You can determine which player was hit based on the layer_number
	# Layer 1 = Player 1, Layer 2 = Player 2, etc.

func play_sfx(sound_type: String) -> void:
	match sound_type:
		"cheer":
			sfx.stream = SFX_CHEER
		_:
			return  # Unknown sound type
	sfx.play()

# Menu functions
func _start_menu_timer() -> void:
	# Create a 5-second delay before showing menu
	var menu_tween = create_tween()
	menu_tween.tween_interval(5.0)
	menu_tween.tween_callback(_show_finish_menu)

func _show_finish_menu() -> void:
	menu.visible = true
	menu_active = true
	current_button_index = 0
	_update_menu_button_visuals()

func _navigate_menu_button(direction: int) -> void:
	# Move selection left or right
	current_button_index += direction
	
	# Wrap around the button selection
	if current_button_index < 0:
		current_button_index = buttons.size() - 1
	elif current_button_index >= buttons.size():
		current_button_index = 0
	
	# Update visual feedback
	_update_menu_button_visuals()

func _update_menu_button_visuals() -> void:
	# Update button sprites based on selection
	for i in range(buttons.size()):
		if buttons[i] == null:
			print("Button at index ", i, " is null")
			continue
			
		if i == current_button_index:
			# Highlight selected button
			if i == 0:  # Retry button
				buttons[i].texture = BUTTON_RETRY_HOVER
			elif i == 1:  # Menu button
				buttons[i].texture = BUTTON_MENU_HOVER
		else:
			# Normal button state
			if i == 0:  # Retry button
				buttons[i].texture = BUTTON_RETRY
			elif i == 1:  # Menu button
				buttons[i].texture = BUTTON_MENU

func _select_menu_button() -> void:
	if current_button_index == 0:  # Retry button
		_retry_game()
	elif current_button_index == 1:  # Menu button
		_go_to_main_menu()

func _retry_game() -> void:
	get_tree().reload_current_scene()

func _go_to_main_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
