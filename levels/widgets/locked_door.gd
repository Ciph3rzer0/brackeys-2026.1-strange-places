extends Area3D
## A door that won't open. Near it, the player sees "press e to open door"; trying it
## says the door is locked and plays JiggleSound.
##
## Only in the main world: the door isn't there in the dark world.

## Emitted each time the player tries the door.
signal tried()

@export var prompt_action := "open door"
@export var locked_text := "door is locked"
## How long the locked message shows before the prompt returns.
@export var locked_text_seconds := 1.5

## Placeholder for the doorknob jiggle: set its Stream in the scene and it plays on
## every try. With no stream it stays silent.
@onready var _jiggle: AudioStreamPlayer3D = $JiggleSound

var _prompt: InteractPrompt
var _player_nearby := false
var _tries := 0


func _ready() -> void:
	_prompt = InteractPrompt.new()
	add_child(_prompt)
	_prompt.set_text(InteractPrompt.action_text(prompt_action))
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GameWorld.portal_traversal_started.connect(func(_mirror_world: bool): _update_prompt())


func _available() -> bool:
	return _player_nearby and not GameWorld._in_mirror_world


func _update_prompt() -> void:
	_prompt.fade_to(1.0 if _available() else 0.0)


func _on_body_entered(_body: Node3D) -> void:
	_player_nearby = true
	_update_prompt()


func _on_body_exited(_body: Node3D) -> void:
	if get_overlapping_bodies().is_empty():
		_player_nearby = false
		_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _available():
		try_open()


func try_open() -> void:
	_tries += 1
	var this_try := _tries
	_prompt.set_text(locked_text)
	_prompt.flash()
	if _jiggle.stream:
		_jiggle.play()
	tried.emit()
	await get_tree().create_timer(locked_text_seconds).timeout
	# A newer try restarts the message's time.
	if this_try == _tries and is_inside_tree():
		_prompt.set_text(InteractPrompt.action_text(prompt_action))
		_update_prompt()
