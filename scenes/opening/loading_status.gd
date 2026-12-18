extends VBoxContainer
## Splash-screen status: a bar for the shader warm-up's boot work (loading the level,
## then compiling the terrain's shader) and the time since the game started. A shader
## compile can freeze a frame for seconds in a browser, so both update in jumps there.

@onready var _text: Label = $Text
@onready var _bar: ProgressBar = $Bar


func _process(_delta: float) -> void:
	var warmup := get_node_or_null("/root/ShaderWarmup")
	_bar.value = (warmup.boot_progress if warmup else 1.0) * 100.0
	_text.text = "preparing the dream...   %.1f s" % (Time.get_ticks_msec() / 1000.0)
