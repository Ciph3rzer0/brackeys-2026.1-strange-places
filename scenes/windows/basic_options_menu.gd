extends CanvasLayer

@onready var options: Control = %Options
@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_value: Label = %SensitivityValue
@onready var dev_mode_button: Button = %DevModeButton
@onready var resume_button: Button = %ResumeButton
@onready var capture_hint: Label = %CaptureHint

## Audio bus name -> [slider, value label].
@onready var _volume_controls := {
	&"Master": [%MasterSlider, %MasterValue],
	&"Music": [%MusicSlider, %MusicValue],
	&"SFX": [%SfxSlider, %SfxValue],
}

var _is_web := OS.has_feature("web")
var _was_mouse_captured := false


func _ready() -> void:
	%WebHint.visible = _is_web
	for bus_name: StringName in _volume_controls:
		var slider: HSlider = _volume_controls[bus_name][0]
		slider.value_changed.connect(_on_volume_changed.bind(bus_name))
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	dev_mode_button.toggled.connect(_on_dev_mode_toggled)
	resume_button.pressed.connect(resume)
	%RestartButton.pressed.connect(_on_restart_pressed)
	%MainMenuButton.pressed.connect(_on_main_menu_pressed)
	get_window().focus_exited.connect(pause)


func _input(event: InputEvent) -> void:
	if not event.is_action("ui_cancel") or (get_tree().paused and not options.visible):
		return
	get_viewport().set_input_as_handled()
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if options.visible:
		# Escape is the browser's pointer-lock exit gesture. Recapture only
		# through Resume, never in response to that same Escape gesture.
		if not _is_web:
			resume()
	else:
		pause()


func _process(_delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Browsers may consume Escape before Godot receives a key event.
	if _was_mouse_captured and not captured:
		pause()
	_was_mouse_captured = captured
	capture_hint.visible = (
		_is_web and not captured and not options.visible and not get_tree().paused
	)


func pause() -> void:
	if options.visible or get_tree().paused:
		return
	for bus_name: StringName in _volume_controls:
		var slider: HSlider = _volume_controls[bus_name][0]
		slider.set_value_no_signal(AppSettings.get_bus_volume(AudioServer.get_bus_index(bus_name)))
	sensitivity_slider.set_value_no_signal(
		PlayerConfig.get_config(AppSettings.INPUT_SECTION, "MouseSensitivity", 0.6)
	)
	dev_mode_button.set_pressed_no_signal(GameWorld.dev_mode)
	_update_values()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_mouse_captured = false
	capture_hint.hide()
	options.show()
	resume_button.grab_focus()


func resume() -> void:
	# Resume uses button-press activation so this runs inside a user input
	# callback, as required for pointer lock in a web build. Do not defer it.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_was_mouse_captured = false
	options.hide()
	get_tree().paused = false


func _update_values() -> void:
	for bus_name: StringName in _volume_controls:
		var slider: HSlider = _volume_controls[bus_name][0]
		var label: Label = _volume_controls[bus_name][1]
		label.text = "%d%%" % roundi(slider.value * 100.0)
	sensitivity_value.text = "%.2fx" % sensitivity_slider.value
	dev_mode_button.text = "Dev Mode: %s" % ("On" if dev_mode_button.button_pressed else "Off")


func _on_volume_changed(value: float, bus_name: StringName) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	AppSettings.set_bus_volume(bus_index, value)
	# Same key AppSettings.set_audio_from_config() reads back at startup.
	PlayerConfig.set_config(AppSettings.AUDIO_SECTION, String(bus_name).to_pascal_case(), value)
	_update_values()


func _on_sensitivity_changed(value: float) -> void:
	PlayerConfig.set_config(AppSettings.INPUT_SECTION, "MouseSensitivity", value)
	_update_values()


func _on_dev_mode_toggled(enabled: bool) -> void:
	GameWorld.set_dev_mode(enabled)
	_update_values()


func _on_restart_pressed() -> void:
	# Like Resume, this runs on button press so a web build can relock the pointer.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	options.hide()
	get_tree().paused = false
	SceneLoader.reload_current_scene()


func _on_main_menu_pressed() -> void:
	options.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneLoader.load_scene(AppConfig.main_menu_scene_path)


func _exit_tree() -> void:
	if options.visible:
		get_tree().paused = false
