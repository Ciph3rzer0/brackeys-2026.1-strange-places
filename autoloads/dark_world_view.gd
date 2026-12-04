extends SubViewport

@export var PORTAL_RESOLUTION_SCALE: float = 0.5

var primary_camera: Camera3D
@onready var mirror_camera: Camera3D = $MirrorCamera3D

var _portal_animating: bool = false
var _initial_primary_cull_mask: int = 0
var _initial_mirror_cull_mask: int = 0
var _initial_primary_fov: float = 0.0
var _initial_primary_near: float = 0.0
var _initial_primary_far: float = 0.0
var _initial_mirror_fov: float = 0.0
var _initial_mirror_near: float = 0.0
var _initial_mirror_far: float = 0.0
var _initial_primary_environment: Environment
var _initial_mirror_environment: Environment
var _has_initial_primary_state: bool = false
var _has_initial_mirror_state: bool = false

func _ready() -> void:
	# Disable tonemapping in SubViewport to prevent double tonemapping
	# The SubViewport should output linear HDR, then the main viewport applies tonemapping
	if mirror_camera and mirror_camera.environment:
		var viewport_env = mirror_camera.environment.duplicate()
		viewport_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		mirror_camera.environment = viewport_env

	_capture_mirror_initial_state()
	
	# Match SubViewport size to main viewport
	_update_viewport_size()

	GameWorld.portal_traversal_started.connect(_on_portal_traversal_started)
	GameWorld.portal_traversal_finished.connect(_on_portal_traversal_finished)

#region Debug: identity test
# Press T (debug builds only) to make the mirror camera render exactly what the
# primary camera renders: same layers (minus the portal layer) and same Environment.
# The portal then shows the world you're standing in instead of the other world, so
# with a correct pipeline it becomes invisible; any visible edge is the error the
# portal path adds. Press T again to restore. Traversal turns it off.
const _IDENTITY_TEST_KEY := KEY_T
var _identity_test_active := false
var _identity_saved_cull_mask: int = 0
var _identity_saved_environment: Environment
var _identity_key_was_down := false

# Polled rather than using _input: this node is itself a SubViewport, so input
# callbacks on it only fire for events pushed into that viewport, which nothing does.
func _poll_identity_test_key() -> void:
	if not OS.is_debug_build():
		return
	var down := Input.is_physical_key_pressed(_IDENTITY_TEST_KEY)
	if down and not _identity_key_was_down:
		print("[DarkWorldView] Identity test key pressed")
		_set_identity_test(not _identity_test_active)
	_identity_key_was_down = down

func _set_identity_test(enabled: bool) -> void:
	if enabled == _identity_test_active:
		return
	if not (primary_camera and mirror_camera):
		print("[DarkWorldView] Identity test unavailable: primary=", primary_camera, " mirror=", mirror_camera)
		return
	_identity_test_active = enabled
	if enabled:
		_identity_saved_cull_mask = mirror_camera.cull_mask
		_identity_saved_environment = mirror_camera.environment
		var portal_layer := 1 << 14  # Layer 15: portal surfaces
		mirror_camera.cull_mask = primary_camera.cull_mask & ~portal_layer
		mirror_camera.environment = primary_camera.environment
	else:
		mirror_camera.cull_mask = _identity_saved_cull_mask
		mirror_camera.environment = _identity_saved_environment
		_identity_saved_environment = null
	print("[DarkWorldView] Identity test ", "ON" if enabled else "OFF")
#endregion

func _on_portal_traversal_started(mirror_world: bool) -> void:
	# The camera swap expects the real mirror settings.
	_set_identity_test(false)
	_portal_animating = true
	print("Portal traversal started. Mirror world: ", mirror_world)

func _on_portal_traversal_finished(_mirror_world) -> void:
	_portal_animating = false
	_switch_cameras()

func _update_viewport_size() -> void:
	var main_viewport = get_tree().root
	if main_viewport:
		size = main_viewport.size * PORTAL_RESOLUTION_SCALE

func set_primary_camera(camera: Camera3D) -> void:
	reset()
	primary_camera = camera
	if primary_camera and mirror_camera:
		mirror_camera.fov = primary_camera.fov
		mirror_camera.near = primary_camera.near
		mirror_camera.far = primary_camera.far

func _process(_delta: float) -> void:
	_poll_identity_test_key()
	if primary_camera and mirror_camera:
		mirror_camera.global_transform = primary_camera.global_transform
	
	_update_viewport_size()

func _switch_cameras() -> void:
	if primary_camera and mirror_camera:
		# Swap camera cull masks
		var temp_mask = primary_camera.cull_mask
		primary_camera.cull_mask = mirror_camera.cull_mask
		mirror_camera.cull_mask = temp_mask

		# Swap camera environments BUT maintain mirror camera's LINEAR tonemapping
		var temp_environment = primary_camera.environment
		primary_camera.environment = mirror_camera.environment
		
		# For mirror camera, duplicate the primary's environment and force LINEAR tonemap
		if temp_environment:
			var mirror_env = temp_environment.duplicate()
			mirror_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			mirror_camera.environment = mirror_env
		else:
			mirror_camera.environment = temp_environment

		# XOR to flip layer 15.  Which displays the portal
		var layer_15_mask = 1 << 14  # Layer 15 (0-indexed as bit 14)
		primary_camera.cull_mask ^= layer_15_mask
		mirror_camera.cull_mask ^= layer_15_mask

func _capture_mirror_initial_state() -> void:
	if not mirror_camera:
		return

	_initial_mirror_cull_mask = mirror_camera.cull_mask
	_initial_mirror_fov = mirror_camera.fov
	_initial_mirror_near = mirror_camera.near
	_initial_mirror_far = mirror_camera.far
	if mirror_camera.environment:
		_initial_mirror_environment = mirror_camera.environment.duplicate()
	else:
		_initial_mirror_environment = null
	_has_initial_mirror_state = true


func reset() -> void:
	_portal_animating = false

	if _has_initial_primary_state and primary_camera:
		primary_camera.cull_mask = _initial_primary_cull_mask
		primary_camera.fov = _initial_primary_fov
		primary_camera.near = _initial_primary_near
		primary_camera.far = _initial_primary_far
		if _initial_primary_environment:
			primary_camera.environment = _initial_primary_environment.duplicate()
		else:
			primary_camera.environment = null

	if _has_initial_mirror_state and mirror_camera:
		mirror_camera.cull_mask = _initial_mirror_cull_mask
		mirror_camera.fov = _initial_mirror_fov
		mirror_camera.near = _initial_mirror_near
		mirror_camera.far = _initial_mirror_far
		if _initial_mirror_environment:
			mirror_camera.environment = _initial_mirror_environment.duplicate()
		else:
			mirror_camera.environment = null
