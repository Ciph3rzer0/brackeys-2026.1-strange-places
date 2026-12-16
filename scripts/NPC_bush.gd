extends CharacterBody3D
## A bush creature that wanders around its starting spot, pausing now and then.
##
## It collides with dark-world geometry through move_and_slide(), and stays on the
## Terrain3D surface by reading the terrain's height directly. Terrain3D only builds
## collision near the camera, so this keeps bushes grounded anywhere on the map.

## How far from its starting spot the bush wanders, in meters.
@export var wander_radius := 8.0
## Walking speed in meters per second.
@export var walk_speed := 0.8
## How quickly the bush turns to face where it walks.
@export var turn_speed := 3.0
## Random pause between walks, in seconds (min, max).
@export var pause_time := Vector2(1.0, 4.0)
## Within this height above the terrain the bush sticks to it, so it walks
## downhill instead of hopping.
@export var ground_snap := 0.3

@onready var anim: AnimationPlayer = $NPC_bush/AnimationPlayer
@onready var _home := global_position

var _terrain: Node  # Terrain3D (a GDExtension class)
var _target := Vector3.ZERO
var _pause_left := 0.0
var _walk_left := 0.0  # Gives up on a target it can't reach in time.


func _ready() -> void:
	_terrain = _find_terrain()
	_snap_to_ground(INF)
	_home = global_position
	_start_pause()


func _physics_process(delta: float) -> void:
	if _pause_left > 0.0:
		_pause_left -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _pause_left <= 0.0:
			_pick_target()
	else:
		_walk_left -= delta
		var to_target := _target - global_position
		to_target.y = 0.0
		if to_target.length() < 0.5 or _walk_left <= 0.0 or is_on_wall():
			_start_pause()
		else:
			var dir := to_target.normalized()
			velocity.x = dir.x * walk_speed
			velocity.z = dir.z * walk_speed
			# -Z faces the way it walks, as with look_at().
			global_rotation.y = lerp_angle(global_rotation.y, atan2(-dir.x, -dir.z), turn_speed * delta)

	velocity.y += get_gravity().y * delta
	move_and_slide()
	_snap_to_ground(ground_snap)


func _pick_target() -> void:
	# Somewhere in the wander circle, not right where it stands.
	for attempt in 8:
		var angle := randf() * TAU
		var dist := sqrt(randf()) * wander_radius
		_target = _home + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if _target.distance_to(global_position) > 1.5:
			break
	_walk_left = _target.distance_to(global_position) / walk_speed * 1.5 + 1.0
	anim.play("walk", 0.3)


func _start_pause() -> void:
	_pause_left = randf_range(pause_time.x, pause_time.y)
	anim.play("idle", 0.3)


## Keeps the bush on the terrain surface: lifts it out if it sank below, and
## pulls it down if it is within `max_gap` above.
func _snap_to_ground(max_gap: float) -> void:
	if _terrain == null:
		return
	var height: float = _terrain.data.get_height(global_position)
	if is_nan(height):
		# Off the terrain (or a hole): don't fall forever.
		velocity.y = maxf(velocity.y, 0.0)
		return
	if global_position.y < height + max_gap and velocity.y <= 0.0:
		global_position.y = height
		velocity.y = 0.0


func _find_terrain() -> Node:
	var scene_root: Node = owner if owner else get_tree().root
	var found := scene_root.find_children("*", "Terrain3D", true, false)
	return found[0] if found else null
