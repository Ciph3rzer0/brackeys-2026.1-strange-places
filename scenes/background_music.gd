extends Node

const BLEND_BUS_PREFIX : String = "Blend"

@onready var main_world: AudioStreamPlayer = $BackgroundMusicMainWorld
@onready var main_world_max_volume_db: float = main_world.volume_db

@onready var dark_world: AudioStreamPlayer = $BackgroundMusicDarkWorld
@onready var dark_world_max_volume_db: float = dark_world.volume_db

const SILENT_DB := -80.0

@export var parent_volume_bus: StringName = &"_BlendMusic"

@export var fade_background_tracks: bool = true
@export_range(0.0, 1.0, 0.01) var track_fade: float = 0.0:
	set(value):
		track_fade = clampf(value, 0.0, 1.0)
		_apply_track_fade()

@export var track_fade_curve: Curve = null

func _enter_tree() -> void:
	# Runs before the two players enter the tree, so the template's music controller
	# never sees them on the Music bus. It handles one track at a time: given both, it
	# would fade out and free the first. game_ui's empty Music player already fades out
	# the menu music.
	_assign_parent_volume_bus()


func _ready() -> void:
	GameWorld.set_background_music_player(self)
	#print("Main World:", main_world, " | Dark World:", dark_world)
	_apply_track_fade()


# Route both tracks through the template's blend bus, which sends to Music, so the
# music volume slider still controls them.
func _assign_parent_volume_bus() -> void:
	if parent_volume_bus == StringName():
		return

	if AudioServer.get_bus_index(parent_volume_bus) == -1:
		push_warning("Audio bus '%s' was not found. Keeping existing music buses." % parent_volume_bus)
		return

	for player: AudioStreamPlayer in [$BackgroundMusicMainWorld, $BackgroundMusicDarkWorld]:
		player.bus = parent_volume_bus


func _apply_track_fade() -> void:
	if not is_node_ready():
		return

	if fade_background_tracks:
		var main_sample := track_fade_curve.sample(track_fade)
		var dark_sample := track_fade_curve.sample(1 - track_fade)
		# print("Applying track fade: %.2f --- %.2f" % [main_sample, dark_sample])
		main_world.volume_db = lerpf(SILENT_DB, main_world_max_volume_db, main_sample)
		dark_world.volume_db = lerpf(SILENT_DB, dark_world_max_volume_db, dark_sample)
	else:
		main_world.volume_db = main_world_max_volume_db
		dark_world.volume_db = dark_world_max_volume_db
