extends Node3D

const SAVE_PATH := "user://collected_keys.cfg"

@export var key_id: String = "" # se deixar vazio, usa o nome do nó (ex.: "Key")
@export var key_group: StringName = &"key"

@onready var collect_sound: Node = get_node_or_null("Collect")

var _interact_ray: RayCast3D = null
var _collected: bool = false

func _get_key_name() -> String:
	if key_id.strip_edges() != "":
		return key_id.strip_edges()
	return String(name)

func _ready() -> void:
	if collect_sound == null:
		collect_sound = find_child("Collect", true, false)
	_find_interact_ray()

	# Limpa save de partidas anteriores ao iniciar a cena do zero
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("collected_keys.cfg"):
		dir.remove("collected_keys.cfg")

	_collected = false
	visible = true

func _find_interact_ray() -> void:
	if get_tree() != null and get_tree().current_scene != null:
		_interact_ray = get_tree().current_scene.find_child("Interact", true, false) as RayCast3D
	if _interact_ray == null and get_tree() != null:
		_interact_ray = get_tree().root.find_child("Interact", true, false) as RayCast3D

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_reset_saved_key()
		return

	if _collected:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if _interact_ray == null:
			_find_interact_ray()
		if _is_player_looking_at_key():
			_collect_and_save()

func _is_player_looking_at_key() -> bool:
	if _interact_ray == null:
		return false
	_interact_ray.force_raycast_update()
	if not _interact_ray.is_colliding():
		return false

	var collider := _interact_ray.get_collider() as Node
	if collider == null:
		return false

	if key_group != &"" and collider.is_in_group(key_group):
		return collider == self or is_ancestor_of(collider)

	return collider == self or is_ancestor_of(collider)

func _collect_and_save() -> void:
	_collected = true
	_save_key_to_disk(_get_key_name())

	visible = false
	for child in find_children("*", "CollisionObject3D", true, false):
		var body := child as CollisionObject3D
		body.collision_layer = 0
		body.collision_mask = 0

	if collect_sound != null and collect_sound.has_method("play"):
		collect_sound.play()
		if "finished" in collect_sound:
			await collect_sound.finished

	process_mode = Node.PROCESS_MODE_DISABLED

func _hide_key_immediately() -> void:
	_collected = true
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	for child in find_children("*", "CollisionObject3D", true, false):
		var body := child as CollisionObject3D
		body.collision_layer = 0
		body.collision_mask = 0

func _reset_saved_key() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var saved_keys: Array = cfg.get_value("inventory", "keys", [])
		var k_name := _get_key_name()
		if k_name in saved_keys:
			saved_keys.erase(k_name)
			cfg.set_value("inventory", "keys", saved_keys)
			cfg.save(SAVE_PATH)

	_collected = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	for child in find_children("*", "CollisionObject3D", true, false):
		var body := child as CollisionObject3D
		body.collision_layer = 1
		body.collision_mask = 1

func _is_already_saved() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	var saved_keys: Array = cfg.get_value("inventory", "keys", [])
	return _get_key_name() in saved_keys

func _save_key_to_disk(key_name: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var saved_keys: Array = cfg.get_value("inventory", "keys", [])
	if not (key_name in saved_keys):
		saved_keys.append(key_name)
	cfg.set_value("inventory", "keys", saved_keys)
	cfg.save(SAVE_PATH)
