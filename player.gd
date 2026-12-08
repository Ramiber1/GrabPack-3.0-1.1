extends CharacterBody3D

const SPEED = 4.5
const RUN_SPEED = 7.0
const JUMP_VELOCITY = 4.5
const GRAVITY = 18.0
const SENSITIVITY = 0.002

@export var anim_blend_time: float = 0.15

@export var walk_anim_name: String = "A_FirstPersonPlayer_Walk2"

@export_group("Walk Sound")
@export var walk_sound_path: NodePath = ^"Walk"
@export var walk_step_interval: float = 0.63
@export var run_step_interval: float = 0.3
@export var walk_pitch_scale: float = 1.0
@export var run_pitch_scale: float = 1.35

var _step_timer: float = 0.0

@onready var camera = $Camera3D
@onready var flashlight: SpotLight3D = $Camera3D/SpotLight3D
@onready var anim_player: AnimationPlayer = $Camera3D/Grabpack/AnimationPlayer2
@onready var walk_sound: Node = get_node_or_null(walk_sound_path)

@export var grabpack_pullback_distance: float = 1.2
@export var grabpack_pullback_speed: float = 14.0

@export_group("Grabpack Camera Sway")
@export var grabpack_sway_amount: float = -0.0025
@export var grabpack_sway_max_deg: float = 7.0
@export var grabpack_sway_return_speed: float = 15.0

@export_group("Motion Blur")
@export var motion_blur_rect: ColorRect
@export var motion_blur_strength: float = 0.0006
@export var motion_blur_max: float = 0.004
@export var motion_blur_decay: float = 18.0

var _blur_vel: Vector2 = Vector2.ZERO

@onready var grabpack_pivot: Node3D = $Camera3D/Grabpack
@onready var grabpack_wall_ray: RayCast3D = $Camera3D/GrabpackWallRay

var _grabpack_rest_pos: Vector3 = Vector3.ZERO
var _grabpack_rest_rot: Vector3 = Vector3.ZERO
var _sway_offset_x: float = 0.0
var _sway_offset_y: float = 0.0

var camera_rotation_x = 0.0
var was_on_floor: bool = true
var is_raising: bool = false
var is_jumping: bool = false
var is_landing: bool = false
var flashlight_on: bool = false

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	if grabpack_pivot != null:
		_grabpack_rest_pos = grabpack_pivot.position
		_grabpack_rest_rot = grabpack_pivot.rotation
	if grabpack_wall_ray != null:
		grabpack_wall_ray.enabled = true
	
	if flashlight != null:
		flashlight.visible = flashlight_on
	if anim_player != null:
		anim_player.playback_default_blend_time = anim_blend_time
		anim_player.animation_finished.connect(_on_animation_finished)
		if anim_player.has_animation("A_FirstPersonPlayer_Raise"):
			is_raising = true
			anim_player.play("A_FirstPersonPlayer_Raise", 0.0)
		else:
			anim_player.play("A_FirstPersonPlayer_Idle", anim_blend_time)

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		var add_blur := Vector2(event.relative.x, event.relative.y) * motion_blur_strength
		_blur_vel = (_blur_vel + add_blur).limit_length(motion_blur_max)

		rotate_y(-event.relative.x * SENSITIVITY)

		camera_rotation_x -= event.relative.y * SENSITIVITY
		camera_rotation_x = clamp(camera_rotation_x, deg_to_rad(-90), deg_to_rad(90))
		camera.rotation.x = camera_rotation_x

		var max_rad := deg_to_rad(grabpack_sway_max_deg)
		_sway_offset_y = clampf(_sway_offset_y - event.relative.x * grabpack_sway_amount, -max_rad, max_rad)
		_sway_offset_x = clampf(_sway_offset_x - event.relative.y * grabpack_sway_amount, -max_rad, max_rad)

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		_toggle_flashlight()

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	_update_motion_blur(delta)

func _update_motion_blur(delta: float) -> void:
	_blur_vel = _blur_vel.lerp(Vector2.ZERO, clampf(motion_blur_decay * delta, 0.0, 1.0))
	if motion_blur_rect != null and motion_blur_rect.material is ShaderMaterial:
		var mat := motion_blur_rect.material as ShaderMaterial
		mat.set_shader_parameter("blur_dir", _blur_vel)

func _toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	if flashlight != null:
		flashlight.visible = flashlight_on

func _update_walk_sound(delta: float, is_moving: bool, is_running: bool, on_floor: bool) -> void:
	if walk_sound == null:
		return

	if not (on_floor and is_moving):
		_step_timer = 0.0
		return

	var interval := run_step_interval if is_running else walk_step_interval
	_step_timer -= delta

	if _step_timer <= 0.0:
		if "pitch_scale" in walk_sound:
			walk_sound.pitch_scale = run_pitch_scale if is_running else walk_pitch_scale
		walk_sound.play()
		_step_timer = interval

func _update_grabpack_wall_pullback(delta: float) -> void:
	if grabpack_pivot == null or grabpack_wall_ray == null:
		return

	var target_pos := _grabpack_rest_pos

	if grabpack_wall_ray.is_colliding():
		var hit_point: Vector3 = grabpack_wall_ray.get_collision_point()
		var ray_origin: Vector3 = grabpack_wall_ray.global_position
		var dist: float = ray_origin.distance_to(hit_point)
		var max_dist: float = absf(grabpack_wall_ray.target_position.z)

		if max_dist > 0.001:
			var factor := clampf(1.0 - (dist / max_dist), 0.0, 1.0)
			target_pos = _grabpack_rest_pos + Vector3(0.0, 0.0, grabpack_pullback_distance * factor)

	grabpack_pivot.position = grabpack_pivot.position.lerp(target_pos, clampf(grabpack_pullback_speed * delta, 0.0, 1.0))

func _update_grabpack_camera_sway(delta: float) -> void:
	if grabpack_pivot == null:
		return

	var return_weight := clampf(grabpack_sway_return_speed * delta, 0.0, 1.0)
	_sway_offset_x = lerpf(_sway_offset_x, 0.0, return_weight)
	_sway_offset_y = lerpf(_sway_offset_y, 0.0, return_weight)

	var target_x := _grabpack_rest_rot.x + _sway_offset_x
	var target_y := _grabpack_rest_rot.y + _sway_offset_y

	grabpack_pivot.rotation.x = lerp_angle(grabpack_pivot.rotation.x, target_x, return_weight)
	grabpack_pivot.rotation.y = lerp_angle(grabpack_pivot.rotation.y, target_y, return_weight)

func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()
	var just_jumped := false
	
	_update_grabpack_wall_pullback(delta)
	_update_grabpack_camera_sway(delta)
	
	if not on_floor:
		velocity.y -= GRAVITY * delta

	if Input.is_action_just_pressed("ui_accept") and on_floor:
		velocity.y = JUMP_VELOCITY
		just_jumped = true
		is_raising = false
		is_jumping = true
		is_landing = false

	var is_running := Input.is_key_pressed(KEY_SHIFT)
	var current_speed = RUN_SPEED if is_running else SPEED

	var input_dir := Input.get_vector("A", "D", "W", "S")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()

	var now_on_floor := is_on_floor()
	var just_landed := (not was_on_floor) and now_on_floor
	var is_moving := direction.length() > 0.0

	_update_walk_sound(delta, is_moving, is_running, now_on_floor)

	_update_animation(
		is_moving,
		is_running,
		now_on_floor,
		just_jumped,
		just_landed
	)

	was_on_floor = now_on_floor

func _update_animation(is_moving: bool, is_running: bool, on_floor: bool, just_jumped: bool, just_landed: bool) -> void:
	if anim_player == null:
		return

	if is_raising and anim_player.is_playing() and anim_player.current_animation == "A_FirstPersonPlayer_Raise":
		return
	is_raising = false

	if just_jumped:
		is_jumping = true
		is_landing = false
		anim_player.speed_scale = 1.0
		if anim_player.has_animation("A_FirstPersonPlayer_Jump"):
			anim_player.play("A_FirstPersonPlayer_Jump", anim_blend_time)
		return

	if not on_floor:
		is_landing = false
		if is_jumping and anim_player.is_playing() and anim_player.current_animation == "A_FirstPersonPlayer_Jump":
			return

		is_jumping = false
		anim_player.speed_scale = 1.0
		if anim_player.has_animation("A_FirstPersonPlayer_Falling") and anim_player.current_animation != "A_FirstPersonPlayer_Falling":
			anim_player.play("A_FirstPersonPlayer_Falling", anim_blend_time)
		return

	if just_landed:
		is_jumping = false
		if anim_player.has_animation("A_FirstPersonPlayer_Land"):
			is_landing = true
			anim_player.speed_scale = 1.0
			anim_player.play("A_FirstPersonPlayer_Land", anim_blend_time)
			return

	is_jumping = false

	if is_landing and anim_player.is_playing() and anim_player.current_animation == "A_FirstPersonPlayer_Land":
		if is_moving:
			is_landing = false
		else:
			return

	is_landing = false

	if not is_moving:
		anim_player.speed_scale = 1.0
		if anim_player.current_animation != "A_FirstPersonPlayer_Idle":
			anim_player.play("A_FirstPersonPlayer_Idle", anim_blend_time)
	else:
		anim_player.speed_scale = 2.0 if is_running else 1.0
		if anim_player.has_animation(walk_anim_name) and anim_player.current_animation != walk_anim_name:
			anim_player.play(walk_anim_name, anim_blend_time)

func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"A_FirstPersonPlayer_Raise":
		is_raising = false
		if anim_player != null and anim_player.has_animation("A_FirstPersonPlayer_Idle"):
			anim_player.play("A_FirstPersonPlayer_Idle", anim_blend_time)
	elif anim_name == &"A_FirstPersonPlayer_Jump":
		is_jumping = false
	elif anim_name == &"A_FirstPersonPlayer_Land":
		is_landing = false
