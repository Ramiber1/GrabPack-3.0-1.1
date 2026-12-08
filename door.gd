@tool
extends Node3D

const SAVE_PATH := "user://collected_keys.cfg"

@export var normal: bool = true:
	set(value):
		normal = value
		if normal and lock_by_key:
			lock_by_key = false
		elif not normal and not lock_by_key:
			normal = true
		notify_property_list_changed()

@export var lock_by_key: bool = false:
	set(value):
		lock_by_key = value
		if lock_by_key and normal:
			normal = false
		elif not lock_by_key and not normal:
			normal = true
		notify_property_list_changed()

@export var key: Node
@export var door_mesh_path: NodePath = ^"SM_Frame_Metal_CGrey_mo/SM_Door_F_Grey_mo_"
@export var door_group: StringName = &"door"

@onready var door_mesh: Node = get_node_or_null(door_mesh_path)

var _interact_ray: RayCast3D = null

func _validate_property(property: Dictionary) -> void:
	if property.name == "key" and not lock_by_key:
		property.usage = PROPERTY_USAGE_NO_EDITOR

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if door_mesh == null:
		door_mesh = find_child("SM_Door_F_Grey_mo*", true, false)
	_find_interact_ray()

func _get_required_key_name() -> String:
	if key == null or not is_instance_valid(key):
		return ""
	if "key_id" in key and str(key.get("key_id")).strip_edges() != "":
		return str(key.get("key_id")).strip_edges()
	return String(key.name)

func _has_required_key() -> bool:
	if normal and not lock_by_key:
		return true
	if not lock_by_key:
		return true

	var required_name := _get_required_key_name()
	if required_name == "":
		return false

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false

	var saved_keys: Array = cfg.get_value("inventory", "keys", [])
	return required_name in saved_keys

func _find_interact_ray() -> void:
	if get_tree() != null and get_tree().current_scene != null:
		_interact_ray = get_tree().current_scene.find_child("Interact", true, false) as RayCast3D
	if _interact_ray == null and get_tree() != null:
		_interact_ray = get_tree().root.find_child("Interact", true, false) as RayCast3D

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if _interact_ray == null:
			_find_interact_ray()
		if _is_player_looking_at_door() and door_mesh != null:
			if _has_required_key():
				if door_mesh.has_method("toggle_door"):
					door_mesh.toggle_door()
			else:
				if door_mesh.has_method("play_locked"):
					door_mesh.play_locked()

func _is_player_looking_at_door() -> bool:
	if _interact_ray == null:
		return false
	_interact_ray.force_raycast_update()
	if not _interact_ray.is_colliding():
		return false

	var collider := _interact_ray.get_collider() as Node
	if collider == null:
		return false

	if door_group != &"" and (collider.is_in_group(door_group) or is_in_group(door_group)):
		return true

	return collider == self or is_ancestor_of(collider) or collider.is_ancestor_of(self)
