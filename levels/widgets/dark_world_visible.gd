extends Node3D
## Shows everything under this node in the dark world too, and makes its bodies solid
## there. Subtrees listed in `exclude` keep their main-world-only setup.
##
## Applied when the node is ready, so it also covers children a level adds to an
## instance of this scene. The shader warm-up calls apply() on its copy as well.

## Render layer the dark-world camera draws (DarkWorldView's mirror camera).
const DARK_WORLD_RENDER_LAYER := 1 << 5
## Physics layer the player collides with in the dark world ("Mirror Terrain").
const DARK_WORLD_COLLISION_LAYER := 1 << 4

## Subtrees left out: they stay invisible and passable in the dark world.
@export var exclude: Array[NodePath] = []
## Also add the dark-world collision layer to bodies (not areas).
@export var solid_in_dark_world := true


func _ready() -> void:
	apply()


func apply() -> void:
	var skip: Array[Node] = []
	for path in exclude:
		var node := get_node_or_null(path)
		if node:
			skip.append(node)
	_apply_to(self, skip)


func _apply_to(node: Node, skip: Array[Node]) -> void:
	if node in skip:
		return
	if node is GeometryInstance3D:
		node.layers |= DARK_WORLD_RENDER_LAYER
	elif solid_in_dark_world and node is PhysicsBody3D:
		node.collision_layer |= DARK_WORLD_COLLISION_LAYER
	for child in node.get_children():
		_apply_to(child, skip)
