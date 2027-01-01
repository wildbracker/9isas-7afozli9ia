extends CharacterBody3D
## Adapted from Kenney's Starter Kit FPS. See assets/kenney/LICENSE.md.

signal jumped

const JUMP_SOUNDS := [
	preload("res://assets/kenney/jump_a.ogg"),
	preload("res://assets/kenney/jump_b.ogg"),
	preload("res://assets/kenney/jump_c.ogg"),
]
const GRAVITY := 20.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.14
const MAX_PITCH := deg_to_rad(88.0)

@export var movement_speed := 5.5
@export var sprint_speed := 8.0
@export var jump_height := 1.65
@export var sensitivity := 1.0

var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			_jump_buffer = 0.0
			_coyote = 0.0
			if is_node_ready():
				_steps.stop()
				camera.position = Vector3.ZERO

var _stride := 0.0
var _jump_buffer := 0.0
var _coyote := 0.0

@onready var camera: Camera3D = $Head/Camera
@onready var _steps: AudioStreamPlayer = $SoundFootsteps
@onready var _jump: AudioStreamPlayer = $Jump
@onready var _land: AudioStreamPlayer = $Land


func face(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	var horizontal := Vector2(direction.x, direction.z).length()
	if horizontal > 0.0:
		global_rotation.y = atan2(-direction.x, -direction.z)
	camera.rotation.x = clampf(atan2(direction.y, horizontal), -MAX_PITCH, MAX_PITCH)


func _input(event: InputEvent) -> void:
	if enabled and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Use unscaled pixels so changing the window size doesn't change sensitivity.
		_look(event.screen_relative * sensitivity / 700.0)


func _look(turn: Vector2) -> void:
	rotation.y -= turn.x
	camera.rotation.x = clampf(camera.rotation.x - turn.y, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	if not enabled:
		return

	var turn := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	_look(turn * deg_to_rad(140.0) * delta)

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := sprint_speed if Input.is_action_pressed("sprint") else movement_speed
	var target := global_basis * Vector3(input.x, 0.0, input.y) * speed
	var grounded := is_on_floor()
	var response := 20.0 if grounded else 10.0
	var weight := 1.0 - exp(-response * delta)
	velocity.x = lerpf(velocity.x, target.x, weight)
	velocity.z = lerpf(velocity.z, target.z, weight)

	if grounded:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	if _jump_buffer > 0.0 and _coyote > 0.0:
		_action_jump(delta)
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
		velocity.y -= GRAVITY * delta

	var impact_speed := -velocity.y
	move_and_slide()
	_update_sounds(delta, grounded, impact_speed, input.length())


func _action_jump(delta: float) -> void:
	_coyote = 0.0
	_jump_buffer = 0.0
	# Account for half a tick of gravity to hit the same apex at different rates.
	velocity.y = sqrt(2.0 * GRAVITY * jump_height) - 0.5 * GRAVITY * delta
	_jump.stream = JUMP_SOUNDS.pick_random()
	_jump.play()
	jumped.emit()


func _update_sounds(delta: float, was_grounded: bool, impact: float, effort: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and effort > 0.0 and horizontal > 0.5:
		_steps.pitch_scale = clampf(horizontal / movement_speed, 0.8, 1.3)
		if not _steps.playing:
			_steps.play()
	elif _steps.playing:
		_steps.stop()

	var offset := Vector3.ZERO
	if SaveState.shake and _steps.playing:
		_stride = fmod(_stride + horizontal * delta * 1.42, TAU)
		offset.x = .022 * sin(_stride)
		offset.y = -.029 * cos(2 * _stride)
	camera.position = camera.position.lerp(offset, 1.0 - exp(-14.0 * delta))
	if is_on_floor() and not was_grounded and impact > 2.5:
		_land.pitch_scale = randf_range(0.94, 1.06)
		_land.play()
		if SaveState.shake:
			camera.position.y = -minf(impact * 0.01, 0.12)
