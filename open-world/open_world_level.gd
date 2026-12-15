extends Node

signal level_lost
signal level_won(level_path : String)
@warning_ignore("unused_signal")
signal level_changed(level_path : String)

## Optional path to the next level if using an open world level system.
@export_file("*.tscn") var next_level_path : String

const OPTIONS_MENU_SCENE := preload("res://scenes/windows/basic_options_menu.tscn")

var level_state : LevelState

func lose() -> void:
	level_lost.emit()

func win() -> void:
	level_won.emit(next_level_path)

#func open_tutorials() -> void:
	#%TutorialManager.open_tutorials()
	#level_state.tutorial_read = true
	#GlobalState.save()

func _ready() -> void:
	level_state = GameState.get_level_state(scene_file_path)
	# Run on its own ("Run Current Scene"), the level has no game UI around it
	# to provide the Escape menu, so it brings its own.
	if get_tree().current_scene == self:
		add_child(OPTIONS_MENU_SCENE.instantiate())
	#if not level_state.tutorial_read:
		#open_tutorials()

func _process(_delta: float) -> void:
	if (Input.is_key_pressed(Key.KEY_C) and Input.is_key_pressed(Key.KEY_G)):
		win()

#func _on_tutorial_button_pressed() -> void:
	#open_tutorials()
