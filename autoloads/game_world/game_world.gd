extends Node

const BACKGROUND_MUSIC_FADE_DISTANCE := 10.0

var _all_portals: Array = []

var _in_mirror_world: bool = false
var _active_portal: Node3D = null
var _portal_traversal_in_progress: bool = false
var _player: Player = null
var _background_music_player: Node = null

@warning_ignore_start("unused_signal")
signal camera_mode_changed(look: bool)

func set_look_mode(look: bool) -> void:
	print("Emitting camera_mode_changed signal with look_mode: ", look)
	emit_signal("camera_mode_changed", look)

## Look-mode zoom: step 0 is no zoom, max_step the strongest.
signal look_zoom_changed(step: int, max_step: int)

func set_look_zoom(step: int, max_step: int) -> void:
	look_zoom_changed.emit(step, max_step)

signal portal_traversal_started(mirror_world: bool)
signal portal_traversal_finished(mirror_world: bool)
signal no_clip_changed(enabled: bool)

## Collisionless flight for the player. Kept here so it survives a restart.
var no_clip: bool = false

func set_no_clip(enabled: bool) -> void:
	if no_clip == enabled:
		return
	no_clip = enabled
	no_clip_changed.emit(enabled)

## The Master bus's reverb, which is on only while the player is in the dark world.
## Tune its settings in the Audio panel (default_bus_layout.tres).
const REVERB_BUS := &"Master"
var _reverb_bus := -1
var _reverb_slot := -1

func _ready() -> void:
	_reverb_bus = AudioServer.get_bus_index(REVERB_BUS)
	for i in AudioServer.get_bus_effect_count(_reverb_bus):
		if AudioServer.get_bus_effect(_reverb_bus, i) is AudioEffectReverb:
			_reverb_slot = i
			break
	if _reverb_slot < 0:
		push_warning("GameWorld: no reverb effect on the %s bus; the dark world will sound dry." % REVERB_BUS)
	_update_reverb()

func _update_reverb() -> void:
	if _reverb_slot >= 0:
		AudioServer.set_bus_effect_enabled(_reverb_bus, _reverb_slot, _in_mirror_world)

func start_portal_traversal():
	if _portal_traversal_in_progress:
		print("Portal traversal already in progress. Ignoring new traversal start.")
		return

	print("Start Portal Traversal --- Emitting signal.")
	_in_mirror_world = !_in_mirror_world
	_update_reverb()
	_portal_traversal_in_progress = true
	portal_traversal_started.emit(_in_mirror_world)

func finish_portal_traversal():
	print("Finishing Portal Traversal --- Emitting signal.")
	_portal_traversal_in_progress = false
	portal_traversal_finished.emit(_in_mirror_world)

func set_active_portal(node: Node3D, should_enable: bool):
	if should_enable:
		print("Setting active portal to: ", node.name)
		assert(node not in _all_portals, "Trying to activate a portal that is already active.")
		_all_portals.append(node)
		_active_portal = node
	else:
		print("Deactivating portal: ", node.name)
		#assert(node in _all_portals, "Trying to deactivate a portal that is not in the list of active portals.")
		_all_portals.erase(node)
		if _active_portal == node:
			_active_portal = null

func set_player(player: Player):
	_in_mirror_world = false
	_update_reverb()
	# A restart can free a portal mid-traversal, which would leave this stuck on.
	_portal_traversal_in_progress = false
	_player = player

func set_background_music_player(music: Node):
	_background_music_player = music


func _process(_delta: float) -> void:
	if !(_player and _active_portal):
		# if !_player:
		# 	print("game_world.gd: No player set.")
		# if !_active_portal:
		# 	print("game_world.gd: No active portal.")
		return

	var pre_active_portal = _active_portal
	_active_portal = _find_closest_portal_to_camera()
	if pre_active_portal != _active_portal:
		print("Active portal changed to: ", (str(_active_portal.name) if _active_portal else "null"))
	
	var portal_to_camera = DarkWorldView.mirror_camera.global_position - _active_portal.global_position
	var distance = portal_to_camera.length()
	# Set the near frustum of DarkWorldView.mirror_camera to distance
	# This prevents objects between the camera and the portal
	# from rendering in the portal.
	DarkWorldView.mirror_camera.near = max(0.05, distance - 2)
	if DarkWorldView._portal_animating:
		DarkWorldView.mirror_camera.near = 0.05
	
	var portal_to_player_distance = (_player.global_position - _active_portal.global_position).length()
	var fade = clampf(1 - (portal_to_player_distance / BACKGROUND_MUSIC_FADE_DISTANCE), 0, 0.5)
	if _in_mirror_world:
		fade = 1 - fade
	if _background_music_player:
		_background_music_player.track_fade = fade

func _find_closest_portal_to_camera() -> Node3D:
	if not _player:
		return null
	var closest_portal: Node3D = null
	var closest_distance: float = INF
	for portal in _all_portals:
		var distance = portal.global_position.distance_to(_player.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest_portal = portal
	return closest_portal
