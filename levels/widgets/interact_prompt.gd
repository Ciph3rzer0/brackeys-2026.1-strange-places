class_name InteractPrompt
extends CanvasLayer
## Bottom-centre prompt text in the same style as act_switch's: fades in and out, and
## flashes when the player acts on it.

const KEY_COLOR := "#c8a2e6"
const FLASH_COLOR := Color("#c8a2e6")
const NORMAL_COLOR := Color(0.78, 0.78, 0.78, 1.0)

var _label: RichTextLabel
var _fade: Tween


## "press e to <action>", with the key highlighted.
static func action_text(action: String) -> String:
	return "press [i][color=%s]e[/color][/i] to %s" % [KEY_COLOR, action]


func _init() -> void:
	layer = 100
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.anchor_left = 0.0
	_label.anchor_right = 1.0
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_top = -80.0
	_label.offset_bottom = -30.0
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.add_theme_font_size_override("normal_font_size", 22)
	_label.add_theme_font_size_override("italics_font_size", 22)
	_label.add_theme_color_override("default_color", NORMAL_COLOR)
	_label.modulate = Color(1, 1, 1, 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Scale the flash about the label's centre.
	_label.resized.connect(func(): _label.pivot_offset = _label.size / 2.0)
	add_child(_label)


func set_text(bbcode: String) -> void:
	_label.text = bbcode


func get_text() -> String:
	return _label.text


func is_shown() -> bool:
	return _label.modulate.a > 0.0


func fade_to(alpha: float, duration := 0.25) -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_label, "modulate:a", alpha, duration)


## A brief scale-up and colour punch.
func flash() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_label, "scale", Vector2(1.15, 1.15), 0.08)
	tw.tween_property(_label, "modulate", Color(FLASH_COLOR, 1.0), 0.08)
	tw.chain().tween_property(_label, "scale", Vector2.ONE, 0.2)
	tw.tween_property(_label, "modulate", Color(1, 1, 1, 1), 0.2)
