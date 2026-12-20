## No Exit
## Overtime Studios
## Save Manager (autoload "SaveManager")
## - Three save slots, shown as time cards (TimeCards.gd). Each holds one
##   story playthrough and one rogue mode profile (best run, unlocks) with
##   the run in progress: user://slot_1.cfg .. slot_3.cfg.
## - Saves on its own every time a level has loaded (autosave), and when the
##   player clocks out at the office time clock (clock_out, TimeClock.gd).
##   Loading starts that level again from its start: at the desk, in the
##   elevator they arrived by, or at the time clock.
## - A save is written to a temp file first and the last good one is kept as
##   .bak, which is loaded if the save itself is broken or gone.
## - Only games started from a time card save (`saving`): Loop Select, the
##   review levels and dev jumps don't touch the slots.
## - The first time, what was saved before there were slots (user://rogue.cfg
##   and the Loop 1 unlock) goes into slot 1. rogue.cfg is only read.

extends Node

const EventDirector = preload("res://Scripts/Events/EventDirector.gd")
const SLOTS := 3
const VERSION := 1
const OLD_ROGUE := "rogue.cfg"
const OFFICE := "res://Levels/Fitted/Office_Fitted.tscn"
const GARAGE := "res://Levels/Fitted/ParkingGarage_Fitted.tscn"
const OPENING := "res://Levels/OpeningCutscene.tscn"
## Where a save puts the player.
const AT_START := "start"         # waking up at the desk (or the opening)
const AT_ELEVATOR := "elevator"   # just arrived by elevator
const AT_CLOCK := "clock"         # at the office time clock

## Folder the slots are in (the test points it somewhere else).
var dir := "user://"
## The slot being played, 1 to SLOTS.
var slot := 1
## Is this game saved? (See the top.)
var saving := false
## Set while the office loads for someone who clocked out at the time clock.
var resume_at_clock := false
## ...and whether they had talked to the janitor (he resets it as he loads).
var janitor_done := false
## Seconds played in this slot: counts while a saved game runs, not while
## the pause menu is up, and is written with every save.
var played := 0.0

func _ready() -> void:
	setup()
	GameState.level_changed.connect(_autosave)

func _process(delta: float) -> void:
	if saving and not UiManager.is_open("pause"):
		played += delta

## Picks the slot played last, and brings an old save into slot 1.
func setup() -> void:
	var newest := -1.0
	slot = 1
	for n in range(1, SLOTS + 1):
		if not FileAccess.file_exists(_path(n)) and not FileAccess.file_exists(_path(n) + ".bak"):
			continue
		var at: float = read(n).get("saved_at", 0.0)
		if at > newest:
			newest = at
			slot = n
	if newest < 0.0:
		_bring_in_old_save()

func _bring_in_old_save() -> void:
	var old := ConfigFile.new()
	var data := {}
	if old.load(dir.path_join(OLD_ROGUE)) == OK:
		data.rogue = {"best_rounds": int(old.get_value("rogue", "best_rounds", 0)),
				"flashlight": bool(old.get_value("unlocks", "flashlight", false))}
	if SettingsManager.Loop0Pass:
		data.story = {"level": OFFICE, "at": AT_START, "loop": 1, "saved_at": Time.get_unix_time_from_system()}
	if not data.is_empty():
		_write(1, data)

## ---------------------------------------------------------------------
## Files
## ---------------------------------------------------------------------

func _path(n: int) -> String:
	return dir.path_join("slot_%d.cfg" % n)

## What's in slot n: {story: {}, rogue: {}, saved_at, played} - empty if it's unused.
func read(n: int) -> Dictionary:
	for path: String in [_path(n), _path(n) + ".bak"]:
		var data := _parse(path)
		if not data.is_empty():
			return data
	return {}

func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or not cfg.has_section_key("save", "version"):
		GameLog.event("SAVE", "can't read %s" % path)
		return {}
	var data := {"version": cfg.get_value("save", "version"), "saved_at": cfg.get_value("save", "saved_at", 0.0),
			"played": float(cfg.get_value("save", "played", 0.0))}
	for mode: String in ["story", "rogue"]:
		var got: Variant = cfg.get_value("save", mode, {})
		data[mode] = got if got is Dictionary else {}
	return data

func _write(n: int, data: Dictionary) -> bool:
	var path := _path(n)
	var last_good := _parse(path)
	# made by a newer version of the game: leave it alone
	if int(last_good.get("version", 0)) > VERSION:
		GameLog.event("SAVE", "slot %d is from a newer version - not saved" % n)
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("save", "version", VERSION)
	cfg.set_value("save", "saved_at", Time.get_unix_time_from_system())
	cfg.set_value("save", "story", data.get("story", {}))
	cfg.set_value("save", "rogue", data.get("rogue", {}))
	cfg.set_value("save", "played", data.get("played", 0.0))
	if cfg.save(path + ".tmp") != OK or _parse(path + ".tmp").is_empty():
		GameLog.event("SAVE", "couldn't write slot %d" % n)
		return false
	if not last_good.is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

## Changes one mode ("story" / "rogue") of the slot being played.
func _put(mode: String, values: Dictionary) -> bool:
	var data := read(slot)
	data[mode] = values
	data.played = played
	return _write(slot, data)

## ---------------------------------------------------------------------
## Saving
## ---------------------------------------------------------------------

func _autosave() -> void:
	if not saving:
		return
	var at := AT_START
	if PlayerManager.ParkingGarage or EventManager.CameFromGarage:
		at = AT_ELEVATOR
	if resume_at_clock:
		at = AT_CLOCK
		resume_at_clock = false
	_save_game(at)

## The time clock: saves right here. False if it couldn't.
func clock_out() -> bool:
	return saving and _save_game(AT_CLOCK)

func _save_game(at: String) -> bool:
	var level: String = get_tree().current_scene.scene_file_path
	if level not in [OFFICE, GARAGE, OPENING]:
		return false
	var game := {
		"level": level, "at": at, "loop": GameState.loop, "deaths": GameState.deaths,
		"notes": GameState._found_notes.duplicate(), "flags": GameState._flags.duplicate(),
		"collected": GameState._collected.duplicate(), "inventory": PlayerManager.Inventory.duplicate(true),
		"equipped": PlayerManager.EquippedItem, "coins": PlayerManager.coins, "shields": PlayerManager.shields,
		"came_from_garage": EventManager.CameFromGarage, "saved_at": Time.get_unix_time_from_system(),
		"progress": GameState.progress.duplicate(true), "events": EventDirector.save_state(),
	}
	var ok := false
	if RogueRun.active:
		game.merge(RogueRun.run_state())
		var profile: Dictionary = read(slot).get("rogue", {})
		profile.run = game
		ok = _put("rogue", profile)
	else:
		ok = _put("story", game)
	GameLog.event("SAVE", "slot %d %s: %s" % [slot, at, "saved" if ok else "FAILED"])
	return ok

## The drive home: the story in this slot is done.
func finish_story() -> void:
	if saving:
		_put("story", {"finished": true, "loop": 1, "deaths": GameState.deaths, "saved_at": Time.get_unix_time_from_system()})

## Rogue mode's lasting part: best run and unlocks.
func rogue_profile() -> Dictionary:
	return read(slot).get("rogue", {})

func save_rogue_profile(best_rounds: int, flashlight: bool) -> void:
	var profile := rogue_profile()
	profile.best_rounds = best_rounds
	profile.flashlight = flashlight
	_put("rogue", profile)

## The run in this slot is over.
func forget_run() -> void:
	var profile := rogue_profile()
	if saving and profile.has("run"):
		profile.erase("run")
		_put("rogue", profile)

## ---------------------------------------------------------------------
## Loading
## ---------------------------------------------------------------------

## Is there a game to carry on with? mode is "story" or "rogue".
func can_continue(n: int, mode: String) -> bool:
	var game := read(n)
	if mode == "rogue":
		return game.get("rogue", {}).has("run")
	return game.get("story", {}).has("level")

## Plays slot n from here on (a new game or a saved one).
func use_slot(n: int) -> void:
	slot = n
	saving = true
	played = read(n).get("played", 0.0)
	RogueRun.load_profile()

func continue_story(n: int) -> void:
	use_slot(n)
	var game: Dictionary = read(n).story
	PlayerManager.MainMenu = false
	GameState.loop = game.loop
	SettingsManager.Loop0Pass = GameState.loop >= 1   # Loop Select goes by the slot played
	PlayerManager.ResetPlayer()
	restore(game)
	open(game)

func continue_rogue(n: int) -> void:
	use_slot(n)
	RogueRun.resume_run(read(n).rogue.run)

## Puts back what the player had. (Waking up at the desk the office clears
## the day's things again itself.)
func restore(game: Dictionary) -> void:
	GameState.deaths = int(game.get("deaths", 0))
	GameState._found_notes.assign(game.get("notes", []))
	GameState._flags = game.get("flags", {}).duplicate()
	GameState._collected = game.get("collected", {}).duplicate()
	GameState.progress = game.get("progress", {}).duplicate(true)
	if game.has("events"):
		EventDirector.load_state(game.events)
	if game.has("inventory"):
		PlayerManager.Inventory = game.inventory.duplicate(true)
		PlayerManager.EquippedItem = game.get("equipped", "")
	PlayerManager.coins = int(game.get("coins", 0))
	PlayerManager.coins_changed.emit(PlayerManager.coins)
	PlayerManager.shields = int(game.get("shields", 0))
	PlayerManager.shields_changed.emit(PlayerManager.shields, false)
	UiManager.refresh_inventory()

## Loads the saved game's level, with the player where it says.
func open(game: Dictionary) -> void:
	var at: String = game.get("at", AT_START)
	PlayerManager.InAnimation = false
	if at != AT_START:
		PlayerManager.firstdialog = false
	EventManager.Comingfromelevator = at == AT_ELEVATOR and game.level == OFFICE
	EventManager.CameFromGarage = bool(game.get("came_from_garage", false))
	resume_at_clock = at == AT_CLOCK
	janitor_done = PlayerManager.talkToJanitor
	GameState.change_level(game.level, "ElevatorSpawn" if at == AT_ELEVATOR else "")
