extends Node
## Compiles the level's shaders a little at a time, starting at boot. Runs in web
## builds and desktop runs with --rendering-driver opengl3_angle (to test it locally).
##
## The Compatibility renderer compiles each shader the first time something using it
## is drawn, and in browsers on Windows (ANGLE translating to Direct3D 11) that is
## very slow: the level used to freeze for about a minute when it first appeared.
## This loads a copy of the level with its behaviour stripped out, puts it in the same
## world the game uses (compiled shader versions are tied to the world) and reveals
## its objects one new material at a time, pausing between compiles so the splash,
## menu and narrative stay responsive. The loaded scene is kept until the real level
## arrives, so its materials, and their compiled shaders, are the ones the game reuses.
##
## Web exports also compile a recorded list of these shaders in parallel while the page
## loads (addons/shader_precompile). This then waits for that, and drawing each material
## only picks up the finished shader; the pauses are left for any not on the list.

signal finished
## An object with materials not drawn before was just revealed (for profiling).
signal object_revealed(node: Node3D)

const LEVEL_PATH := "res://open-world/Open-World-Level.tscn"
const GAME_SCENE_PATH := "res://scenes/game_scene/game_ui.tscn"
## The longest to wait for the page's parallel compiling before carrying on without it.
const PRECOMPILE_TIMEOUT_MS := 120000

## Pause after each frame that compiled something, so other frames stay smooth.
@export var pause_after_compile := 0.75
## Frames slower than this count as having compiled something.
@export var compile_frame_threshold := 0.1
## Time per frame spent revealing objects whose shaders are already compiled.
@export var frame_budget_ms := 4.0

## 0 to 1, for anything that wants to show it.
var progress := 0.0
## 0 to 1 for the splash screen's bar: loading the level (to 0.75), then compiling
## its biggest shader, the terrain's (1.0). The rest happens during the menu.
var boot_progress := 0.0
var is_finished := false

var _loading := false
var _packed: PackedScene
var _level: Node3D
var _viewport: SubViewport
var _mirror_viewport: SubViewport
var _camera: Camera3D
var _mirror_camera: Camera3D
var _queue: Array[Node3D] = []
var _total := 0
var _seen := {}  # Signatures of objects already drawn once.
var _pause := 0.0
var _boot_scene: Node
var _revealed := 0
var _dark_view: SubViewport
var _dark_view_mode := SubViewport.UPDATE_ALWAYS
var _settle_frames := 0
var _started_at := 0
var _precompile: JavaScriptObject  # The page's window.shaderPrecompile, if it has one.
var _misses := 0


func _ready() -> void:
	set_process(false)
	# Only for a normal boot: not in headless runs, tests, or "Run Current Scene".
	if DisplayServer.get_name() == "headless":
		_finish()
		return
	_start_if_booting.call_deferred()


func _start_if_booting() -> void:
	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	if main.begins_with("uid://"):
		main = ResourceUID.get_id_path(ResourceUID.text_to_id(main))
	var scene := get_tree().current_scene
	# Native desktop drivers compile quickly and cache shaders on disk: no need there.
	if scene == null or scene.scene_file_path != main or not _compiles_slowly():
		_finish()
		return
	_boot_scene = scene
	is_finished = false
	progress = 0.0
	_started_at = Time.get_ticks_msec()
	if OS.has_feature("web"):
		_precompile = JavaScriptBridge.get_interface("shaderPrecompile")
	ResourceLoader.load_threaded_request(LEVEL_PATH)
	_loading = true
	set_process(true)


func _process(delta: float) -> void:
	if _loading:
		var load_progress := []
		var status := ResourceLoader.load_threaded_get_status(LEVEL_PATH, load_progress)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			boot_progress = 0.7 * float(load_progress[0]) if load_progress else 0.0
			return
		_loading = false
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			push_warning("Shader warm-up: could not load the level")
			_finish()
			return
		_setup(ResourceLoader.load_threaded_get(LEVEL_PATH))
		return
	if _is_precompiling():
		boot_progress = 0.75 + 0.25 * float(_precompile.ready) / maxf(_precompile.total, 1.0)
		return
	if delta > compile_frame_threshold and _just_compiled():
		_pause = pause_after_compile
	if _pause > 0.0:
		_pause -= minf(delta, compile_frame_threshold)
		return
	if _revealed > 0:
		boot_progress = 1.0
	if _revealed > 0 and _is_booting():
		# Only the terrain during the splash (a still image, so a long frame there just
		# looks like the logo staying up); the rest waits for the menu, so it appears sooner.
		return
	if _queue.is_empty():
		# A few more frames so particles run their first process step.
		_settle_frames -= 1
		_draw_once()
		if _settle_frames <= 0:
			_finish()
		return
	_reveal_some()


func _setup(packed: PackedScene) -> void:
	_packed = packed
	_level = packed.instantiate()
	boot_progress = 0.75
	# The game camera's settings decide which shader versions get compiled.
	var game_camera := _level.find_child("MainCamera3D", true, false) as Camera3D
	var main_env: Environment = game_camera.environment if game_camera else null
	var main_mask: int = game_camera.cull_mask if game_camera else 1
	_apply_runtime_materials(_level)
	_strip(_level)
	var spawn := Vector3.ZERO
	var player := _level.find_child("Player", false, false) as Node3D
	if player:
		spawn = player.position

	# Everything that draws starts hidden and is revealed one by one. The terrain goes
	# first (its shader is the biggest, and boot is the least noticeable time for a
	# long freeze), then objects nearest the spawn, which the player sees first.
	var terrain: Array[Node3D] = []
	for node in _level.find_children("*", "Node3D", true, false):
		var drawable: bool = node is GeometryInstance3D or node.get_class() == "Terrain3D"
		if drawable and node.visible and _is_visible_in_tree(node):
			if node.get_class() == "Terrain3D":
				terrain.append(node)
			else:
				_queue.append(node)
	# Hide only after collecting, so nested meshes still counted as visible above.
	for node in terrain + _queue:
		node.visible = false
	_queue.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return _local_position(a).distance_squared_to(spawn) < _local_position(b).distance_squared_to(spawn))
	_queue = terrain + _queue
	_total = _queue.size()
	print("Shader warm-up: %d objects to draw" % _total)

	# Both viewports use the root world, like the game's level and dark-world view,
	# and the same sizes (glow and other post-processing depend on it).
	var window_size := get_tree().root.size
	_viewport = _make_viewport(window_size)
	_viewport.add_child(_level)
	_camera = _make_camera(_viewport, main_env, main_mask)
	var mirror_env: Environment = null
	var mirror_mask := 1 << 5
	var mirror_size := window_size / 2
	var dark_view := get_node_or_null("/root/DarkWorldView")
	if dark_view and dark_view.get("mirror_camera"):
		mirror_env = dark_view.mirror_camera.environment
		mirror_mask = dark_view.mirror_camera.cull_mask
		mirror_size = dark_view.size
	_mirror_viewport = _make_viewport(mirror_size)
	_mirror_camera = _make_camera(_mirror_viewport, mirror_env, mirror_mask)
	# The game's own dark-world view redraws every frame, and during the menu the copy
	# is all there is in its world: pause it until the warm-up is done.
	if dark_view is SubViewport:
		_dark_view_mode = dark_view.render_target_update_mode
		dark_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_dark_view = dark_view
	_aim_at(spawn, 6.0)
	_settle_frames = 10
	get_tree().node_added.connect(_on_node_added)


## Still compiling the recorded shaders in parallel: drawing one now would have to wait
## for it, frozen, while this keeps the splash or menu moving.
func _is_precompiling() -> bool:
	return (_precompile != null and _precompile.active and not _precompile.done
			and Time.get_ticks_msec() - _started_at < PRECOMPILE_TIMEOUT_MS)


## Whether a slow frame can have been a compile. With a recorded list, only if the game
## had to compile a shader itself since the last check.
func _just_compiled() -> bool:
	if _precompile == null or not _precompile.active:
		return true
	var misses := int(_precompile.misses)
	var compiled := misses > _misses
	_misses = misses
	return compiled


## True where shaders go through ANGLE to Direct3D (Chrome and Edge on Windows, and
## desktop runs with the opengl3_angle driver), which compiles them very slowly.
func _compiles_slowly() -> bool:
	return OS.has_feature("web") or RenderingServer.get_current_rendering_driver_name() == "opengl3_angle"


## Some level scripts change materials when they start, which needs shaders the
## scene file alone doesn't: do the same to the copy before its scripts are removed.
func _apply_runtime_materials(root: Node) -> void:
	for node in [root] + root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script == null:
			continue
		match script.resource_path.get_file():
			"pulsar.gd":
				# Stencil-outlined copies of the mesh's materials, and grow once it
				# starts pulsing (levels/widgets/pulsar.gd).
				node._setup_material()
				for material in node._materials:
					material.grow = true
			"act_switch.gd":
				# A plain material override for the switch (levels/widgets/act_switch.gd).
				var mesh := node.get_node_or_null("Mesh") as MeshInstance3D
				if mesh and mesh.material_override == null:
					mesh.material_override = StandardMaterial3D.new()
			"crosshairs.gd":
				# The binocular overlay is added at runtime; draw it too, so its shader
				# compiles now rather than on the first zoom (scenes/crosshairs.gd).
				node.add_child(load("res://scenes/binocular_overlay.tscn").instantiate())
			"dark_world_visible.gd":
				# Adds the dark-world render layer, so the dark-world view's shader
				# versions compile too (levels/widgets/dark_world_visible.gd).
				node.apply()


## Removes everything but drawing: scripts, sounds, cameras, animations and collision
## (the copy shares the game's world, so it must not touch the player). UI stays:
## it draws into the hidden viewport, which compiles its 2D shaders too.
func _strip(root: Node) -> void:
	var doomed: Array[Node] = []
	for node in [root] + root.find_children("*", "", true, false):
		node.set_script(null)
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
			doomed.append(node)
		elif node is WorldEnvironment:
			# The cameras carry the game's environments; a second WorldEnvironment in
			# the shared world would fight the real level's.
			doomed.append(node)
		elif node is Camera3D:
			node.current = false
		elif node is AnimationPlayer:
			node.autoplay = ""
		elif node is AnimationTree:
			node.active = false
		elif node is CollisionObject3D:
			node.collision_layer = 0
			node.collision_mask = 0
			if node is Area3D:
				node.monitoring = false
				node.monitorable = false
		elif node.get_class() == "Terrain3D":
			node.set("collision_mode", 0)  # Disabled
	for node in doomed:
		if is_instance_valid(node) and node.get_parent():
			node.get_parent().remove_child(node)
			node.free()


func _reveal_some() -> void:
	var start := Time.get_ticks_msec()
	while not _queue.is_empty():
		var node: Node3D = _queue.pop_front()
		if not is_instance_valid(node):
			continue
		node.visible = true
		_revealed += 1
		var key := _signature(node)
		if not _seen.has(key):
			# New shaders to compile: draw it once to both cameras and stop for this frame.
			_seen[key] = true
			_aim_at_node(node)
			_draw_once()
			object_revealed.emit(node)
			break
		if Time.get_ticks_msec() - start > frame_budget_ms:
			break
	progress = 1.0 - float(_queue.size()) / maxf(_total, 1)


## What decides which shaders an object needs: its kind and its materials.
func _signature(node: Node3D) -> String:
	var parts: PackedStringArray = [node.get_class()]
	if node is MeshInstance3D:
		parts.append("skinned" if node.skin or node.get_parent() is Skeleton3D else "static")
		if node.mesh:
			for i in node.mesh.get_surface_count():
				var mat: Material = node.get_active_material(i)
				parts.append(str(mat.get_instance_id()) if mat else "none")
	if node is GeometryInstance3D:
		if node.material_override:
			parts.append("o" + str(node.material_override.get_instance_id()))
		if node.material_overlay:
			parts.append("v" + str(node.material_overlay.get_instance_id()))
	# Each of these compiles something of its own (generated meshes, the terrain shader).
	if node is CSGShape3D or node is MultiMeshInstance3D or node.get_class() == "Terrain3D":
		parts.append(str(node.get_instance_id()))
	return "|".join(parts)


func _aim_at_node(node: Node3D) -> void:
	var box := AABB(node.global_position - Vector3.ONE, Vector3.ONE * 2.0)
	if node is VisualInstance3D:
		box = node.global_transform * node.get_aabb()
	_aim_at(box.get_center(), clampf(box.size.length(), 2.0, 60.0))


func _aim_at(target: Vector3, distance: float) -> void:
	var offset := Vector3(0.4, 0.5, 1.0).normalized() * distance
	for camera in [_camera, _mirror_camera]:
		camera.global_position = target + offset
		camera.look_at(target)


## Draw the hidden viewports on the next frame only. Between compiles they stay idle,
## so the menu keeps its full frame rate.
func _draw_once() -> void:
	for viewport in [_viewport, _mirror_viewport]:
		if is_instance_valid(viewport):
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _make_viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.audio_listener_enable_3d = false
	add_child(viewport)
	return viewport


func _make_camera(viewport: SubViewport, environment: Environment, cull_mask: int) -> Camera3D:
	var camera := Camera3D.new()
	camera.environment = environment
	camera.cull_mask = cull_mask
	camera.fov = 50.0
	viewport.add_child(camera)
	camera.make_current()
	return camera


func _finish() -> void:
	if _total > 0 and not is_finished:
		print("Shader warm-up: done after %.1f s" % ((Time.get_ticks_msec() - _started_at) / 1000.0))
	set_process(false)
	is_finished = true
	progress = 1.0
	boot_progress = 1.0
	for viewport in [_viewport, _mirror_viewport]:
		if is_instance_valid(viewport):
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_dark_view):
		_dark_view.render_target_update_mode = _dark_view_mode
		_dark_view = null
	finished.emit()
	if _precompile != null and _precompile.recording:
		# Recording the list (addons/shader_precompile/record.mjs): go on to the level by
		# itself, for the shaders that only appear there.
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE_PATH)


## The real level is arriving: hide the copy at once so it never draws alongside it,
## and free it a few seconds later: freed straight away, shaders only the copy was
## still using could be released just before the real level needed them (that cost
## about 4 s of recompiling through ANGLE when entering the game).
func _on_node_added(node: Node) -> void:
	if node.scene_file_path != LEVEL_PATH or (_viewport and _viewport.is_ancestor_of(node)):
		return
	get_tree().node_added.disconnect(_on_node_added)
	if _precompile != null:
		_precompile.reachLevel()
	if not is_finished:
		_finish()
	if is_instance_valid(_level):
		_level.visible = false
	await get_tree().create_timer(5.0).timeout
	for viewport in [_mirror_viewport, _viewport]:
		if is_instance_valid(viewport):
			viewport.queue_free()
	_level = null
	_packed = null


## Still on the splash screen (the boot scene, or the switch to the menu after it).
func _is_booting() -> bool:
	var scene := get_tree().current_scene
	return scene == null or scene == _boot_scene


func _local_position(node: Node3D) -> Vector3:
	# Position relative to the level root, before the level is in the tree.
	var xform := node.transform
	var parent := node.get_parent()
	while parent and parent != _level:
		if parent is Node3D:
			xform = parent.transform * xform
		parent = parent.get_parent()
	return xform.origin


func _is_visible_in_tree(node: Node) -> bool:
	var parent := node.get_parent()
	while parent:
		if parent is Node3D and not parent.visible:
			return false
		parent = parent.get_parent()
	return true
