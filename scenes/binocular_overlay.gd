@tool
extends Node2D
## Full-screen binocular view: two overlapping lenses, black around them. Put it on a
## CanvasLayer. Tune the look in the Lenses node's material (shaders/binocular.gdshader).
##
## The shader sits on a plain ColorRect rather than on this node, so it still draws, and
## its shader compiles, when the shader warm-up copies the level without scripts.

@onready var _lenses: ColorRect = $Lenses


func _ready() -> void:
	if not Engine.is_editor_hint():
		get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var size := _screen_size()
	_lenses.position = Vector2.ZERO
	_lenses.size = size
	var material := _lenses.material as ShaderMaterial
	if material:
		material.set_shader_parameter("screen_size", size)


func _screen_size() -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	return get_viewport_rect().size
