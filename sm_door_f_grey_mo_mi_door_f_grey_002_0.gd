extends MeshInstance3D

@export var target_z_degrees: float = 101.1
@export var rotate_speed: float = 180.0
@export var close_speed: float = 320.0

@export_group("Locked Shake")
@export var shake_angle_degrees: float = 6.0
@export var shake_speed: float = 95.0

@onready var open_sound: AudioStreamPlayer3D = get_node_or_null("Open")
@onready var close_sound: AudioStreamPlayer3D = get_node_or_null("Close")
@onready var lock_sound: AudioStreamPlayer3D = get_node_or_null("Lock")

var _is_rotated: bool = false
var _rest_z_degrees: float = 0.0
var _shake_step: int = 0

func _ready() -> void:
	_rest_z_degrees = rotation_degrees.z

func toggle_door() -> void:
	_shake_step = 0
	rotation_degrees.z = _rest_z_degrees if not _is_rotated else rotation_degrees.z
	_is_rotated = not _is_rotated

	if _is_rotated:
		if close_sound != null and close_sound.playing:
			close_sound.stop()
		if open_sound != null:
			open_sound.play()
	else:
		if open_sound != null and open_sound.playing:
			open_sound.stop()
		if close_sound != null:
			close_sound.play()

func play_locked() -> void:
	if _is_rotated:
		return
	if lock_sound != null:
		if lock_sound.playing:
			lock_sound.stop()
		lock_sound.play()
	if _shake_step == 0:
		_shake_step = 1

func _process(delta: float) -> void:
	if _shake_step != 0 and not _is_rotated:
		var shake_goal := _rest_z_degrees
		if _shake_step == 1:
			shake_goal = _rest_z_degrees + absf(shake_angle_degrees)
		elif _shake_step == 2:
			shake_goal = _rest_z_degrees - absf(shake_angle_degrees)
		elif _shake_step == 3:
			shake_goal = _rest_z_degrees

		rotation_degrees.z = move_toward(rotation_degrees.z, shake_goal, shake_speed * delta)

		if is_equal_approx(rotation_degrees.z, shake_goal):
			if _shake_step < 3:
				_shake_step += 1
			else:
				rotation_degrees.z = _rest_z_degrees
				_shake_step = 0
		return

	var desired_z := target_z_degrees if _is_rotated else _rest_z_degrees
	var current_speed := rotate_speed if _is_rotated else close_speed
	rotation_degrees.z = move_toward(rotation_degrees.z, desired_z, current_speed * delta)
