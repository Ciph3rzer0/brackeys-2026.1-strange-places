extends CanvasLayer
## Look-mode overlay: the reticle at normal view, and a crude vignette in its place
## while zoomed. The vignette deepens with each zoom step.

## Vignette opacity at the first zoom step and at the strongest one.
const VIGNETTE_ALPHA_RANGE := Vector2(0.6, 1.0)

@onready var _reticle: TextureRect = $TextureRect
var _vignette: TextureRect


func _ready():
	visible = false
	_vignette = _make_vignette()
	add_child(_vignette)
	move_child(_vignette, 0)  # under the reticle
	GameWorld.camera_mode_changed.connect(_on_camera_mode_changed)
	GameWorld.look_zoom_changed.connect(_on_look_zoom_changed)
	_on_look_zoom_changed(0, 1)


func _on_camera_mode_changed(look: bool) -> void:
	visible = look


func _on_look_zoom_changed(step: int, max_step: int) -> void:
	_reticle.visible = step == 0
	_vignette.visible = step > 0
	if step > 0:
		var t := float(step - 1) / maxf(max_step - 1, 1)
		_vignette.modulate.a = lerpf(VIGNETTE_ALPHA_RANGE.x, VIGNETTE_ALPHA_RANGE.y, t)


## A radial gradient stretched over the screen: clear in the middle, black at the edges
## and corners. A plain texture, so it needs no shader of its own.
func _make_vignette() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
	gradient.colors = PackedColorArray([
		Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.75), Color(0, 0, 0, 1)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
