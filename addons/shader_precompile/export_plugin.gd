@tool
extends EditorExportPlugin
## After a web export: adds shader_precompile.js and the recorded shader list to the
## exported page, then records the list again so it matches this build. In the editor
## the recording runs in the background; the build works meanwhile with the old list.

const SCRIPT_NAME := "shader_precompile.js"
const LIST_NAME := "shader_programs.bin"
const DIR := "res://addons/shader_precompile/"
const LOG_PATH := "user://shader_precompile_record.log"
const NAME := "Shader precompile: "

var _page := ""  # The exported .html, or empty if this isn't a web page export.
var _recorder_pid := -1


func _get_name() -> String:
	return "ShaderPrecompile"


func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_page = ""
	if features.has("web") and path.get_extension() == "html":
		_page = path if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path)


## Godot calls this once the web files are written.
func _export_end() -> void:
	if _page.is_empty() or not FileAccess.file_exists(_page):
		return
	for file in [SCRIPT_NAME, LIST_NAME]:
		if FileAccess.file_exists(DIR + file):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(DIR + file), _page.get_base_dir().path_join(file))
	if not _add_script_tag():
		push_warning(NAME + "no <head> in the exported page; shaders will compile one by one.")
		return
	# Not for the editor's one-click browser run, nor where it's switched off.
	if _page.get_file().begins_with("tmp_js_export") or OS.get_environment("SHADER_PRECOMPILE_RECORD") == "0":
		return
	_record()


func _add_script_tag() -> bool:
	var html := FileAccess.get_file_as_string(_page)
	var tag := "<script src=\"%s\"></script>" % SCRIPT_NAME
	if html.contains(tag):
		return true
	if not html.contains("</head>"):
		return false
	var file := FileAccess.open(_page, FileAccess.WRITE)
	file.store_string(html.replace("</head>", "\t%s\n\t</head>" % tag))
	return true


func _record() -> void:
	var arguments := PackedStringArray([
		ProjectSettings.globalize_path(DIR + "record.mjs"), _page, ProjectSettings.globalize_path(DIR + LIST_NAME)])
	if DisplayServer.get_name() == "headless":
		# A command-line export quits when it's done, so wait here.
		print(NAME + "recording the shader list, about a minute...")
		var output := []
		var code := OS.execute("node", arguments, output, true)
		_report(code, "".join(output))
		return
	if _recorder_pid > 0 and OS.is_process_running(_recorder_pid):
		OS.kill(_recorder_pid)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG_PATH))
	arguments.append(ProjectSettings.globalize_path(LOG_PATH))
	_recorder_pid = OS.create_process("node", arguments)
	if _recorder_pid < 0:
		_report(-1, "")
		return
	print(NAME + "recording the shader list in the background, about a minute. Upload the build once it says it's recorded.")


## Called every frame by plugin.gd, to report when a background recording ends.
func check_recorder() -> void:
	if _recorder_pid < 0 or OS.is_process_running(_recorder_pid):
		return
	var code := OS.get_process_exit_code(_recorder_pid)
	_recorder_pid = -1
	_report(code, FileAccess.get_file_as_string(LOG_PATH))


func _report(code: int, message: String) -> void:
	if code == 0:
		print(NAME + message.strip_edges())
	elif message.strip_edges().is_empty():
		push_warning(NAME + "could not record the shader list (is Node 22+ installed?); the build uses the old one.")
	else:
		push_warning(NAME + message.strip_edges())
