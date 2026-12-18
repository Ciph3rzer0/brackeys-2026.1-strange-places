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
	_connect_strange_thing("Shack/StrangeTV/Pulsar", "Portals/Portal2")
	#if not level_state.tutorial_read:
		#open_tutorials()

## Opens a portal once the player has stared a strange thing's Pulsar full. Done here
## rather than as a scene connection so that saving the level can't drop it.
func _connect_strange_thing(pulsar_path: NodePath, portal_path: NodePath) -> void:
	var pulsar := get_node_or_null(pulsar_path)
	var portal := get_node_or_null(portal_path)
	if pulsar == null or portal == null:
		push_warning("Level: can't link %s to %s; was one renamed or moved?" % [pulsar_path, portal_path])
		return
	if not pulsar.fully_strange.is_connected(portal.open):
		pulsar.fully_strange.connect(portal.open)


func _process(_delta: float) -> void:
	if (Input.is_key_pressed(Key.KEY_C) and Input.is_key_pressed(Key.KEY_G)):
		win()

#func _on_tutorial_button_pressed() -> void:
	#open_tutorials()
