## No Exit
## Overtime Studios
## Game Log
## - A trace of what happened while playing, to find out where a crash or
##   bug comes from. On with Settings > Game > "Debug Log" (on by default
##   for playtesting - LOG_SETTING).
## - One file per play session in the same folder as Godot's own log:
##     Windows: %APPDATA%\Godot\app_userdata\Overtime\logs\trace_<date>.log
##   (the last KEEP_FILES are kept). Every line goes to disk straight away,
##   so after a crash the last lines show what was going on. A session that
##   ended normally ends with "SESSION END"; one that crashed doesn't - and
##   the next session's log then starts with a "CRASH?" line naming it.
##   Send it together with godot.log (Godot's own errors) from that folder.
## - What's in it:
##     at the start: the game, OS, graphics card, screen, memory
##     SCENE    - the level changing (and GameState's loading stages)
##     CLICK    - anything the player clicks (Interactable.interact)
##     SAY      - dialog lines shown
##     STATE    - the player's state flags flipping (cutscene, dying,
##                minigame, hiding, examining, grabbed, in an animation)
##     CAMERA   - which camera the screen shows, whenever it changes
##     HEALTH / ITEM / ENEMY / ROUND / UI - the bigger events
##     HITCH    - a frame that took HITCH_MS or more (loading, stutter)
##     BEAT     - every BEAT_SECONDS: FPS, memory, video memory, objects,
##                nodes, the level, where the player is
## - Anything can add a line: GameLog.event("CATEGORY", "what happened").
##   Costs next to nothing when it's off.

extends Node

const LOG_SETTING := "game/debug_log"
const KEEP_FILES := 60
const BEAT_SECONDS := 10.0
const HITCH_MS := 250
## Player state flags watched for changes (PlayerManager properties).
const WATCH := ["cutscene", "dying", "MinigameMode", "hiding", "examining", "grabbed", "InAnimation", "Office", "ParkingGarage"]

var _file: FileAccess
var _start_ms := 0
var _beat := 0.0
var _last_frame_ms := 0
var _scene_name := ""
var _flags := {}
var _camera: Camera3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_ms = Time.get_ticks_msec()
	_last_frame_ms = _start_ms
	# settings load after us: check once they have
	_open_if_enabled.call_deferred()

func _open_if_enabled() -> void:
	if has_node("/root/SettingsManager"):
		var sm := get_node("/root/SettingsManager")
		if sm.has_signal("setting_changed") and not sm.setting_changed.is_connected(_on_setting_changed):
			sm.setting_changed.connect(_on_setting_changed)
		if not bool(sm.get_value(LOG_SETTING)):
			return
	_open()

func _on_setting_changed(key: String, value: Variant) -> void:
	if key != LOG_SETTING:
		return
	if bool(value) and _file == null:
		_open()
		event("LOG", "debug log turned on")
	elif not bool(value) and _file != null:
		event("LOG", "debug log turned off")
		_file.close()
		_file = null

func is_on() -> bool:
	return _file != null

func _open() -> void:
	var dir := "user://logs"
	DirAccess.make_dir_recursive_absolute(dir)
	var unclean := _last_unclean(dir)
	_prune(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", ".")
	_file = FileAccess.open("%s/trace_%s.log" % [dir, stamp], FileAccess.WRITE)
	if _file == null:
		return
	_line("SESSION START " + Time.get_datetime_string_from_system(true) + " UTC")
	_line("game: %s %s" % [ProjectSettings.get_setting("application/config/name", "?"), ProjectSettings.get_setting("application/config/version", "")])
	_line("engine: Godot %s" % Engine.get_version_info().string)
	_line("os: %s %s (%s)" % [OS.get_name(), OS.get_version(), OS.get_model_name()])
	_line("cpu: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()])
	_line("gpu: %s / %s (driver api %s)" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	var mem := OS.get_memory_info()
	_line("ram: %.1f GB total, %.1f GB free" % [mem.get("physical", 0) / 1073741824.0, mem.get("free", 0) / 1073741824.0])
	_line("screen: %s, window %s, debug build %s" % [DisplayServer.screen_get_size(), get_window().size, OS.is_debug_build()])
	if unclean != "":
		_line("CRASH?  the last session didn't end normally: " + unclean)

## The newest trace log, if it has no "SESSION END" (the game crashed or was
## killed): "file (last line)". "" if it ended normally or there's none.
func _last_unclean(dir: String) -> String:
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("trace_") and f.ends_with(".log"):
			files.append(f)
	if files.is_empty():
		return ""
	files.sort()
	var newest: String = files.back()
	var text := FileAccess.get_file_as_string(dir + "/" + newest).strip_edges()
	if text == "" or text.ends_with("SESSION END"):
		return ""
	var last := text.substr(text.rfind("\n") + 1)
	return "%s (last line: %s)" % [newest, last.strip_edges()]

## Keeps only the newest KEEP_FILES trace logs.
func _prune(dir: String) -> void:
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("trace_") and f.ends_with(".log"):
			files.append(f)
	files.sort()
	while files.size() >= KEEP_FILES:
		DirAccess.remove_absolute(dir + "/" + files.pop_front())

## Adds a line: "[time] CATEGORY  text".
func event(category: String, text: String) -> void:
	if _file == null:
		return
	_line("%-7s %s" % [category, text])

func _line(text: String) -> void:
	var t := (Time.get_ticks_msec() - _start_ms) / 1000.0
	_file.store_line("[%8.2f] %s" % [t, text])
	_file.flush()

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var frame := now - _last_frame_ms
	_last_frame_ms = now
	if _file == null:
		return
	if frame >= HITCH_MS:
		event("HITCH", "frame took %d ms (%s)" % [frame, _scene_name])
	var scene := get_tree().current_scene
	var sname := String(scene.name) if scene else "<none>"
	if sname != _scene_name:
		_scene_name = sname
		event("SCENE", "now in " + sname + ((" (" + scene.scene_file_path + ")") if scene else ""))
	_watch_flags()
	var cam := get_viewport().get_camera_3d()
	if cam != _camera:
		_camera = cam
		event("CAMERA", "view now from %s" % [cam.get_path() if cam else "<no camera>"])
	_beat -= delta
	if _beat <= 0.0:
		_beat = BEAT_SECONDS
		_heartbeat()

func _watch_flags() -> void:
	var pm := get_node_or_null("/root/PlayerManager")
	if pm == null:
		return
	for f: Variant in WATCH:
		if not f in pm:
			continue
		var v: Variant = pm.get(f)
		if _flags.get(f) != v:
			if _flags.has(f):
				event("STATE", "%s -> %s" % [f, v])
			_flags[f] = v

func _heartbeat() -> void:
	var pm := get_node_or_null("/root/PlayerManager")
	var where := ""
	if pm and is_instance_valid(pm.player):
		where = " player at %s" % [pm.player.global_position.snapped(Vector3.ONE * 0.1)]
	event("BEAT", "fps %d, mem %.0f MB, vram %.0f MB, objects %d, nodes %d, orphans %d, scene %s%s" % [
		Engine.get_frames_per_second(),
		OS.get_static_memory_usage() / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		_scene_name, where])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _file:
			_line("SESSION END")
			_file.close()
			_file = null
