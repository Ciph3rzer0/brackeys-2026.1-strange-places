extends Control
## Glowing motes that trail the mouse in the main menu and spiral into the portal at
## the centre of the screen, which flares as it swallows them. Clicking releases a
## burst. Decorative: it gives the menu something to play with while shaders compile
## in the background (see autoloads/shader_warmup.gd). Plain 2D drawing, so it adds
## next to nothing to compile itself.

const COLORS: Array[Color] = [Color("#c8a2e6"), Color("#9fd8ff"), Color("#ffb3d9"), Color("#e8f6ff")]

## Motes spawned per pixel of mouse movement.
@export var motes_per_pixel := 0.15
## Motes released by a click.
@export var burst_count := 36
## Most motes alive at once.
@export var max_motes := 600
## How strongly motes are drawn towards the portal.
@export var portal_pull := 160.0
## How much they swirl around it instead of falling straight in (0 to 1+).
@export var swirl := 0.9
## Motes closer than this to the centre are swallowed.
@export var portal_radius := 60.0


class Mote:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var radius: float
	var color: Color


var _motes: Array[Mote] = []
var _last_mouse := Vector2.INF
var _carry := 0.0
var _flare := 0.0
# One soft dot (bright core, faint glow) drawn as a quad per mote. Godot batches
# quads that share a texture; draw_circle builds a mesh per call, and two per mote
# cost about 22 ms a frame at 600 motes.
var _dot: Texture2D


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = gradient
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	_dot = dot


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and is_visible_in_tree():
		for i in burst_count:
			var direction := Vector2.from_angle(TAU * i / burst_count + randf() * 0.2)
			_spawn(get_local_mouse_position(), direction * randf_range(150.0, 380.0))


func _process(delta: float) -> void:
	# A shader compile can make one frame take seconds: step at most 1/30 s, so the
	# motes pause instead of jumping.
	var dt := minf(delta, 1.0 / 30.0)
	var mouse := get_local_mouse_position()
	if _last_mouse != Vector2.INF and is_visible_in_tree():
		var moved := mouse - _last_mouse
		_carry += moved.length() * motes_per_pixel
		while _carry >= 1.0:
			_carry -= 1.0
			var spread := Vector2.from_angle(randf() * TAU) * randf_range(10.0, 50.0)
			_spawn(_last_mouse.lerp(mouse, randf()), moved * 2.0 + spread)
	_last_mouse = mouse

	var centre := size / 2.0
	var i := _motes.size() - 1
	while i >= 0:
		var mote := _motes[i]
		mote.life -= dt
		var to_centre := centre - mote.pos
		var dist := maxf(to_centre.length(), 1.0)
		var inward := to_centre / dist
		# Pulled in harder the closer it gets, with a sideways swirl, so it spirals.
		var pull := portal_pull * clampf(300.0 / dist, 0.4, 5.0)
		mote.vel += (inward + inward.orthogonal() * swirl) * pull * dt
		mote.vel *= 1.0 - 0.8 * dt
		mote.pos += mote.vel * dt
		if dist < portal_radius:
			_flare = minf(_flare + 0.03, 1.0)
			mote.life = minf(mote.life, 0.12)
		if mote.life <= 0.0:
			_motes.remove_at(i)
		i -= 1
	_flare = maxf(_flare - dt * 1.2, 0.0)
	queue_redraw()


func _spawn(at: Vector2, velocity: Vector2) -> void:
	if _motes.size() >= max_motes:
		_motes.pop_front()
	var mote := Mote.new()
	mote.pos = at
	mote.vel = velocity
	mote.max_life = randf_range(1.4, 3.0)
	mote.life = mote.max_life
	mote.radius = randf_range(1.5, 3.5)
	mote.color = COLORS.pick_random()
	_motes.append(mote)


func _draw() -> void:
	if _flare > 0.0:
		var centre := size / 2.0
		var r := portal_radius * (2.0 + _flare)
		draw_texture_rect(_dot, Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(COLORS[0], 0.35 * _flare))
	for mote in _motes:
		var fade := clampf(mote.life / mote.max_life, 0.0, 1.0)
		# The dot's core is about a third of its size, so this matches the old
		# core-plus-glow look.
		var r := mote.radius * (0.4 + 0.6 * fade) * 3.0
		draw_texture_rect(_dot, Rect2(mote.pos - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(mote.color, 0.9 * fade))
