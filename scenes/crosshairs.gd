extends CanvasLayer
## Look-mode overlay: the reticle at normal view, and the binocular view in its place
## while zoomed.

const BINOCULAR_OVERLAY := preload("res://scenes/binocular_overlay.tscn")
## Seconds the binocular view takes to fade in or out.
const FADE_TIME := 0.15

@onready var _reticle: TextureRect = $TextureRect
var _binoculars: Node2D
var _fade: Tween


func _ready():
	visible = false
	_binoculars = BINOCULAR_OVERLAY.instantiate()
	add_child(_binoculars)
	move_child(_binoculars, 0)  # under the reticle
	_binoculars.visible = false
	_binoculars.modulate.a = 0.0
	GameWorld.camera_mode_changed.connect(_on_camera_mode_changed)
	GameWorld.look_zoom_changed.connect(_on_look_zoom_changed)


func _on_camera_mode_changed(look: bool) -> void:
	visible = look


func _on_look_zoom_changed(step: int, _max_step: int) -> void:
	var zoomed := step > 0
	_reticle.visible = not zoomed
	if _fade and _fade.is_valid():
		_fade.kill()
	if zoomed:
		_binoculars.visible = true
	_fade = create_tween()
	_fade.tween_property(_binoculars, "modulate:a", 1.0 if zoomed else 0.0, FADE_TIME)
	if not zoomed:
		_fade.tween_callback(_binoculars.hide)
