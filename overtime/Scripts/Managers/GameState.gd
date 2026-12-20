## No Exit
## Overtime Studios
## Last updated 10/18/26 by Justin Ferreira
## Game State Script (autoload)
## - The one place that knows where the player is in the story:
##     * loop      - which loop we're on (opening cutscene, loop 0, loop 1...)
##     * flags     - named milestones ("got_keys", "hotwire_done", ...)
##     * deaths
## - Moves the player between levels with change_level(), carrying their
##   facing, stamina and sprint over and placing them at a spawn marker.
##
## Old variables like PlayerManager.Loop0 / gotKeys still work - they just
## read and write through here now.
##
## ---------------------------------------------------------------------
## Spawn markers
## ---------------------------------------------------------------------
## A spawn marker is any Node3D (usually a Marker3D) in a level, put in
## the "spawn_points" group. Its node name is its id.
##   GameState.change_level("res://Levels/Fitted/Office_Fitted.tscn", "ElevatorSpawn")
## puts the player on the marker named ElevatorSpawn in the Office.
## Its -Z (the blue arrow) is the way the player faces - unless
## keep_facing_from is given, see change_level().

extends Node

signal loop_changed(loop: int)
signal flag_changed(flag: String, value: bool)
signal note_found(note: NoteData)
## Emitted by change_level() just before the old level goes away (things
## that hand state to the next level, like the elevator music, listen).
signal leaving_level

## Every NoteData in this folder is a note in the game.
const NOTES_DIR: String = "res://Assets/Notes"

## Not in a run (main menu, dev test levels).
const LOOP_NONE: int = -2
## The opening cutscene, before loop 0.
const LOOP_OPENING: int = -1

const SPAWN_GROUP: String = "spawn_points"

## Milestone flag names. Use these instead of typing strings, so a typo
## is an error instead of a silent bug.
const FLAG_GOT_KEYS := "got_keys"
const FLAG_GOT_BATTERY := "got_battery"
const FLAG_GOT_GAS_CANISTER := "got_gas_canister"
const FLAG_TALK_TO_JANITOR := "talk_to_janitor"
const FLAG_HOTWIRE_DONE := "hotwire_done"
const FLAG_GAS_DONE := "gas_done"
const FLAG_BATTERY_DONE := "battery_done"
const FLAG_LOOP0_STEERING_CLICKED := "loop0_steering_clicked"
const FLAG_BATTERY_POSITIVE := "battery_positive"   # a battery wire on its terminal
const FLAG_BATTERY_NEGATIVE := "battery_negative"

var loop: int = LOOP_NONE:
	set(value):
		if value == loop:
			return
		loop = value
		loop_changed.emit(loop)

var deaths: int = 0

## How an item left the world (see mark_collected).
const PICKED_UP := "picked_up"   # put in the inventory
const STORED := "stored"         # packed into the Box on the desk
const OPENED := "opened"         # an AnimatedInteractable left open (fridge door, drawer)
const SEARCHED := "searched"     # a SearchableInteractable already searched

## flag name -> true. Only set flags are stored.
var _flags: Dictionary = {}

## item id -> PICKED_UP / STORED. Items whose id is in here remove
## themselves when their level loads. Ids are strings, never nodes, so
## nothing goes stale when a level is unloaded.
var _collected: Dictionary = {}

## Ids of notes the player has found, in the order they found them. Not
## cleared by deaths/loops (the player remembers what they read) - only by
## forget_notes(), which a new game calls.
var _found_notes: Array[String] = []
## id -> NoteData for every note in NOTES_DIR (loaded on first use).
var _notes: Dictionary = {}

## Half-done things that aren't flags, saved with the game and cleared by
## PlayerManager.ResetPlayer(): "gas_fill" (gas minigame, 0-100), "car"
## (where the garage put the player's car, ParkingGarage.GetCar), "traps"
## (bear trap spots, ParkingGarage), "tire" (half-done tire change, FlatTire),
## "flat_wheel" (which wheel is flat, RogueRun).
var progress: Dictionary = {}

## Filled by change_level(), used once by the next level's Player.
var _pending_spawn: String = ""
var _carry: Dictionary = {}


## ---------------------------------------------------------------------
## Loop
## ---------------------------------------------------------------------

## True if the player is on loop n.
func is_loop(n: int) -> bool:
	return loop == n

## True during the opening cutscene.
func in_opening() -> bool:
	return loop == LOOP_OPENING


## ---------------------------------------------------------------------
## Flags
## ---------------------------------------------------------------------

## True if the milestone flag is set (use the FLAG_ constants).
func has_flag(flag: String) -> bool:
	return _flags.has(flag)

## Sets (or with value = false, clears) a milestone flag.
func set_flag(flag: String, value: bool = true) -> void:
	if has_flag(flag) == value:
		return
	if value:
		_flags[flag] = true
	else:
		_flags.erase(flag)
	flag_changed.emit(flag, value)

## Clears a milestone flag.
func clear_flag(flag: String) -> void:
	set_flag(flag, false)

## All flags currently set, e.g. for a debug overlay or a save file.
func get_flags() -> Array:
	return _flags.keys()

## Clears every milestone flag (a fresh run).
func clear_all_flags() -> void:
	for flag: Variant in _flags.keys():
		clear_flag(flag)


## ---------------------------------------------------------------------
## Collected items
## ---------------------------------------------------------------------
## Interactables call these with their get_persist_id(). Remembered until
## forget_collected() - PlayerManager.ResetPlayer() calls that, so a new
## loop / restart brings everything back.

## Remembers that the item with this id left the world (how = PICKED_UP, STORED, OPENED, SEARCHED).
func mark_collected(id: String, how: String = PICKED_UP) -> void:
	_collected[id] = how

## True if the item with this id was taken/used (it should remove itself).
func is_collected(id: String) -> bool:
	return _collected.has(id)

## How an id was marked (PICKED_UP, OPENED, ...), or "" if it wasn't.
func collected_how(id: String) -> String:
	return _collected.get(id, "")

## Forget one id (e.g. a door that was closed again).
func unmark_collected(id: String) -> void:
	_collected.erase(id)

## Ids of collected items, optionally only ones collected a certain way.
func get_collected(how: String = "") -> Array:
	if how == "":
		return _collected.keys()
	return _collected.keys().filter(func(id: Variant) -> bool: return _collected[id] == how)

## Forgets collected items - all of them, or only those with this how.
func forget_collected(how: String = "") -> void:
	if how == "":
		_collected.clear()
		return
	for id: Variant in get_collected(how):
		_collected.erase(id)


## ---------------------------------------------------------------------
## Notes
## ---------------------------------------------------------------------

## Has the player found (read) this note? Takes the note's id.
func has_note(id: String) -> bool:
	return _found_notes.has(id)

## Marks a note as found so it shows in the journal. Returns true the
## first time.
func find_note(note: NoteData) -> bool:
	if note == null or note.id == "":
		push_warning("GameState.find_note: note has no id.")
		return false
	_load_notes()
	if not _notes.has(note.id):
		_notes[note.id] = note
	if has_note(note.id):
		return false
	_found_notes.append(note.id)
	note_found.emit(note)
	return true

## Found notes, oldest first.
func get_found_notes() -> Array[NoteData]:
	_load_notes()
	var result: Array[NoteData] = []
	for id in _found_notes:
		if _notes.has(id):
			result.append(_notes[id])
	return result

## Every note in the game, found or not (handy for debugging).
func get_all_notes() -> Array[NoteData]:
	_load_notes()
	var result: Array[NoteData] = []
	result.assign(_notes.values())
	return result

## The NoteData with this id, or null.
func get_note(id: String) -> NoteData:
	_load_notes()
	return _notes.get(id)

## Forgets every found note (a new game).
func forget_notes() -> void:
	_found_notes.clear()

func _load_notes() -> void:
	if not _notes.is_empty():
		return
	var dir := DirAccess.open(NOTES_DIR)
	if dir == null:
		return
	for file in dir.get_files():
		# Exported games rename .tres files to .tres.remap.
		file = file.trim_suffix(".remap")
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue
		var note := load(NOTES_DIR.path_join(file)) as NoteData
		if note == null:
			continue
		if note.id == "":
			push_warning("GameState: note %s has no id." % file)
		elif _notes.has(note.id):
			push_warning("GameState: two notes use the id '%s'." % note.id)
		else:
			_notes[note.id] = note
	# the random notes found by searching, from the one sheet
	for entry: Variant in RANDOM_NOTES.NOTES:
		var note := NoteData.new()
		note.title = entry.title
		note.text = entry.text
		note.id = "random_" + str(entry.title).to_lower().replace(" ", "_")
		if _notes.has(note.id):
			push_warning("GameState: two random notes are called '%s'." % note.title)
			continue
		_notes[note.id] = note
		_random_note_ids.append(note.id)

## The random notes sheet (searching bins and bodies) - see RandomNotes.gd.
const RANDOM_NOTES := preload("res://Assets/Notes/RandomNotes.gd")
var _random_note_ids: Array[String] = []

## A random note from the sheet the player hasn't found yet (null if they
## have them all).
func random_unfound_note() -> NoteData:
	_load_notes()
	var left: Array[String] = []
	for id in _random_note_ids:
		if not has_note(id):
			left.append(id)
	if left.is_empty():
		return null
	return _notes[left.pick_random()]


## ---------------------------------------------------------------------
## Moving between levels
## ---------------------------------------------------------------------

## Loads a level and puts the player at the marker named `spawn` (see the
## top of this file). Stamina, fatigue, sprint and look up/down carry over.
##
## keep_facing_from: a marker in the level being left. If given, the
## player keeps the same facing AND the same spot relative to it - e.g.
## arriving in the other elevator standing where they stood, facing the same
## way (the two markers should sit at the same place in their elevators).
## Without it the player faces the way the spawn marker faces.
func change_level(path: String, spawn: String = "", keep_facing_from: Node3D = null) -> void:
	_pending_spawn = spawn
	_carry = {}
	var player: Variant = PlayerManager.player
	if is_instance_valid(player):
		_carry = player.get_carry_state()
		if keep_facing_from:
			_carry.relative_yaw = player.get_look_yaw() - _yaw_of(keep_facing_from)
			# where they stand relative to the marker too (sideways only - the
			# elevator may have moved up or down since)
			var local: Vector3 = keep_facing_from.global_transform.affine_inverse() * player.global_position
			# height too in a cutscene (the player's physics is paused, so nothing
			# would settle them; the two markers sit at the same height in their
			# elevators), otherwise sideways only and physics lands them
			if not PlayerManager.cutscene:
				local.y = 0.0
			_carry.relative_offset = local
			# in a cutscene, the exact height above the elevator floor too (its
			# physics is paused; the two cabins' floors sit a few mm differently
			# from their markers, which physics would correct with a visible bump)
			if PlayerManager.cutscene:
				var top := _cabin_floor_top(player.global_position)
				if not is_nan(top):
					_carry.floor_offset = player.global_position.y - top
	leaving_level.emit()
	_staged_change(path, keep_facing_from != null)

## ---------------------------------------------------------------------
## Changing level in stages
## ---------------------------------------------------------------------
## Never two levels in memory at once (loading the garage while the office
## was still up - textures, meshes, the lot - is what crashed weaker PCs):
##   1. the screen is frozen on the last frame (a cover over everything -
##      the player's in the closed elevator anyway) and the elevator music
##      carries on (ElevatorMusic / AudioManager.carry_elevator_music)
##   2. the old level is taken down completely (CLEAR_FRAMES frames for its
##      nodes, physics and navigation to go)
##   3. the new one is loaded on a background thread (_load_in_background -
##      the window stays responsive meanwhile) and swapped in
##   4. once it has drawn REVEAL_FRAMES frames and they've stopped hitching
##      (a phone's first frames take seconds while shaders compile) the cover
##      fades away (COVER_FADE) - after REVEAL_MAX seconds at most, drawn or
##      not, so the screen can't stay stuck on the old frame
## A change asked for while one is under way is ignored.
const CLEAR_FRAMES := 3
const REVEAL_FRAMES := 4
## A frame quicker than this (seconds) counts as no longer hitching.
const SMOOTH_FRAME := 0.1
const REVEAL_MAX := 6.0
const COVER_FADE := 0.3
## Above the brightness filter (UiManager.LAYER_BRIGHTNESS): the frozen frame
## already has brightness in it, so filtering it again darkened every ride.
const COVER_LAYER := 121
## Seconds an elevator ride may stay frozen before it says "Loading...".
const RIDE_WORDS_AFTER := 1.5
signal level_changed
var _changing := false
var _cover: CanvasLayer
var _cover_rect: TextureRect
var _cover_tween: Tween

## Is a level change under way (the old level gone, the new one coming)?
func is_changing_level() -> bool:
	return _changing

func _staged_change(path: String, riding: bool) -> void:
	if _changing:
		return
	_changing = true
	var tree := get_tree()
	var t0 := Time.get_ticks_msec()
	GameLog.event("SCENE", "change level -> %s (spawn %s)" % [path, _pending_spawn])
	_show_cover(riding)
	await tree.process_frame
	# 2. the old level goes, all of it, before anything new is loaded
	tree.unload_current_scene()
	for i in CLEAR_FRAMES:
		await tree.process_frame
	await tree.physics_frame
	GameLog.event("SCENE", "old level unloaded (%d ms)" % (Time.get_ticks_msec() - t0))
	# 3. the new one
	var packed: PackedScene = await _load_in_background(path)
	if packed == null:
		push_error("GameState: couldn't load level " + path)
		_changing = false
		_hide_cover()
		tree.change_scene_to_file("res://Menus/MainMenu.tscn")
		return
	GameLog.event("SCENE", "new level loaded (%d ms)" % (Time.get_ticks_msec() - t0))
	tree.change_scene_to_packed(packed)
	packed = null
	while tree.current_scene == null:
		await tree.process_frame
	# the loading paused the game: don't let the mouse moved meanwhile jerk the view
	var pl: Variant = PlayerManager.player
	if is_instance_valid(pl) and "_look_ready_frame" in pl:
		pl._look_ready_frame = Engine.get_process_frames() + 3
	# 4. a few frames of the new level under the cover, then show it. Counted
	# with frames_drawn and a time limit rather than waiting on frame_post_draw:
	# a browser that stopped drawing for a moment (seen in full screen on a
	# phone) left that wait - and the frozen cover - hanging for good.
	var drawn0 := Engine.get_frames_drawn()
	var give_up := Time.get_ticks_msec() + int(REVEAL_MAX * 1000.0)
	while Time.get_ticks_msec() < give_up:
		await tree.process_frame
		if Engine.get_frames_drawn() - drawn0 >= REVEAL_FRAMES and get_process_delta_time() < SMOOTH_FRAME:
			break
	_changing = false
	_hide_cover()
	GameLog.event("SCENE", "level change done (%d ms)" % (Time.get_ticks_msec() - t0))
	level_changed.emit()

## Loads a level on a background thread while the game keeps running
## behind the cover ("Loading... 42%" on it - headless loads directly, so
## the tests see plain "Loading..."): the window stays responsive (Windows doesn't call it
## "not responding" and nothing waits on a frozen main thread) and the
## elevator music carries on. Safe here: the old level is already gone and
## nothing changes scene until it's done (the Godot 4.3 deadlock was a
## background load still running at the scene switch). If it can't start or
## fails, a plain load. Slow loads are logged (every SLOW_LOAD_LOG seconds).
const SLOW_LOAD_LOG := 8.0
func _load_in_background(path: String) -> PackedScene:
	# the tests' --headless renderer keeps its meshes in a list with no lock (the
	# real renderers lock theirs): loading on threads crashed about 1 run in 100
	if DisplayServer.get_name() == "headless":
		return ResourceLoader.load(path, "PackedScene") as PackedScene
	# one loading thread, not sub-threads: with them the office load deadlocked at
	# ~93% about 1 run in 3 (Godot 4.8); this way it's ~1.4 s instead of ~0.9 s
	if ResourceLoader.load_threaded_request(path, "PackedScene", false) != OK:
		GameLog.event("SCENE", "background load wouldn't start - loading directly")
		return ResourceLoader.load(path, "PackedScene") as PackedScene
	var t0 := Time.get_ticks_msec()
	var next_log := SLOW_LOAD_LOG
	var progress := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, progress)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(path) as PackedScene
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			GameLog.event("SCENE", "background load failed (status %d) - loading directly" % st)
			return ResourceLoader.load(path, "PackedScene") as PackedScene
		var share: float = progress[0] if progress.size() > 0 else 0.0
		for c in _cover_rect.get_children():
			if c is Label:
				c.text = "Loading... %d%%" % int(share * 100.0)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		if secs >= next_log:
			next_log += SLOW_LOAD_LOG
			GameLog.event("SCENE", "still loading after %.0f s (%.0f%%)" % [secs, share * 100.0])
		await get_tree().process_frame
	return null

## Freezes the screen on the frame showing now (over everything).
func _show_cover(riding := false) -> void:
	if _cover == null:
		_cover = CanvasLayer.new()
		_cover.name = "LevelChangeCover"
		_cover.layer = COVER_LAYER
		_cover.process_mode = Node.PROCESS_MODE_ALWAYS
		_cover_rect = TextureRect.new()
		_cover_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_cover_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_cover_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cover.add_child(_cover_rect)
		add_child(_cover)
	if _cover_tween:
		_cover_tween.kill()
	var img := get_viewport().get_texture().get_image()
	_cover_rect.texture = ImageTexture.create_from_image(img) if img else null
	_cover_rect.modulate = Color.WHITE if img else Color.BLACK
	_cover_rect.self_modulate = Color.WHITE
	_cover.visible = true
	# an elevator ride carries on as one shot: words only if it hangs
	if riding:
		await get_tree().create_timer(RIDE_WORDS_AFTER).timeout
		if not _changing:
			return
	_cover_rect.add_child(loading_label())

## "Loading..." across the bottom of the screen.
static func loading_label() -> Label:
	var l := Label.new()
	l.text = "Loading..."
	l.add_theme_font_override("font", load("res://Assets/Fonts/Perfect_DOS_VGA_437.ttf"))
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 20)
	return l

func _hide_cover() -> void:
	if _cover == null:
		return
	if _cover_tween:
		_cover_tween.kill()
	# runs while paused too: pausing during a level change left the frozen
	# picture up, over the pause menu
	_cover_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_cover_tween.tween_property(_cover_rect, "modulate:a", 0.0, COVER_FADE)
	_cover_tween.tween_callback(func() -> void:
		_cover.visible = false
		for c in _cover_rect.get_children():
			c.queue_free()
		_cover_rect.texture = null)

## ---------------------------------------------------------------------
## Quitting
## ---------------------------------------------------------------------
## Quitting with a level still loaded could crash on the way out (Godot
## tearing the whole level down at exit - seen after a level with the
## killer in it). So the game quits in two steps: the level is unloaded
## first, like a level change, and only then the game closes. The window's
## close button comes here too (auto_accept_quit is off).
var _quitting := false

func _enter_tree() -> void:
	get_tree().auto_accept_quit = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()

## The game is closing (long-running routines - a grab's struggle - wrap up).
func is_quitting() -> bool:
	return _quitting

## Use this instead of get_tree().quit().
func quit_game(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	# a grab under way finishes first (its coroutines left hanging at exit
	# crashed the game on the way out)
	for i in 3:
		await get_tree().process_frame
	GameLog.event("QUIT", "quitting (level %s)" % (get_tree().current_scene.name if get_tree().current_scene else "none"))
	var tree := get_tree()
	tree.paused = false
	if tree.current_scene:
		tree.unload_current_scene()
	for i in CLEAR_FRAMES:
		await tree.process_frame
	await tree.physics_frame
	_keep_scripts("res://Scripts/")
	tree.quit(exit_code)

## Holds on to every loaded script for good. Godot 4.7 clears them one by one
## on the way out, and one freed along with the script before it leaves it
## reading freed memory: now and then that crashed the game as it closed.
func _keep_scripts(dir: String) -> void:
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			_keep_scripts(dir + f)
		elif f.ends_with(".gd") and ResourceLoader.has_cached(dir + f):
			ResourceLoader.get_cached_ref(dir + f).reference()

## Rests a character on the floor below it exactly as its own physics would
## (for when its physics is paused): the same move_and_slide step, floor
## snap and all - so nothing shifts when its physics starts again.
func settle_on_floor(body: CharacterBody3D) -> void:
	var vel := body.velocity
	for i in 2:
		body.velocity = Vector3.DOWN * 0.5
		body.move_and_slide()
	body.velocity = vel

## See place_player: waits for the floor collision, then settles the player
## onto it (only a tiny correction - never a fall).
func _settle_when_floor_ready(player: CharacterBody3D) -> void:
	for i in 3:
		await get_tree().physics_frame
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	var before := player.global_position
	settle_on_floor(player)
	if absf(player.global_position.y - before.y) > 0.05:
		player.global_position = before   # still no floor - leave it to physics

## Top of the elevator floor (an "ElevatorCollisions/FloorCollision" box) under
## a point, from its shape - works before its collision exists. NAN if none.
func _cabin_floor_top(pos: Vector3, root: Node = null) -> float:
	if root == null:
		root = get_tree().current_scene
	var best := NAN
	for f in root.find_children("FloorCollision", "", true, false):
		if not (f is VisualInstance3D):
			continue
		var b: AABB = f.global_transform * f.get_aabb()
		if pos.x < b.position.x or pos.x > b.end.x or pos.z < b.position.z or pos.z > b.end.z:
			continue
		if b.end.y > pos.y + 1.0:
			continue   # a floor above
		if is_nan(best) or b.end.y > best:
			best = b.end.y
	return best

## Called by the Player when it's ready in a new level. Places it and
## restores what change_level() carried over. Does nothing if the level
## was loaded some other way.
func place_player(player: Variant) -> void:
	if not _carry.is_empty():
		player.apply_carry_state(_carry)

	if _pending_spawn != "":
		var marker := _find_spawn(player, _pending_spawn)
		if marker:
			player.global_position = marker.global_transform * _carry.get("relative_offset", Vector3.ZERO)
			if _carry.has("floor_offset"):
				var root: Node = player.owner if player.owner else player.get_parent()
				var top := _cabin_floor_top(player.global_position, root)
				if not is_nan(top):
					player.global_position.y = top + _carry.floor_offset
				# then, as soon as the elevator's floor collision exists (its CSG
				# builds it a frame later), rest them on it exactly as physics will -
				# right at the scene switch, not with a bump when control comes back
				_settle_when_floor_ready(player)
			var yaw := _yaw_of(marker)
			if _carry.has("relative_yaw"):
				yaw += _carry.relative_yaw
			player.set_look_yaw(yaw)
		else:
			push_warning("GameState: no spawn marker named '%s' (group '%s') in this level." % [_pending_spawn, SPAWN_GROUP])

	# Skinned models (the elevator, whose doors animate) only get their pose
	# a frame late, so on the level's first frame they weren't drawn and
	# you saw straight through the elevator walls. Pose them now.
	var level: Node = player.owner if player.owner else player.get_parent()
	for skel in level.find_children("*", "Skeleton3D", true, false):
		skel.force_update_all_bone_transforms()
		skel.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)

	_pending_spawn = ""
	_carry = {}

func _find_spawn(player: Node, id: String) -> Node3D:
	for node in player.get_tree().get_nodes_in_group(SPAWN_GROUP):
		if node is Node3D and node.name == id and node.is_inside_tree():
			return node
	return null

func _yaw_of(node: Node3D) -> float:
	return node.global_basis.orthonormalized().get_euler().y
