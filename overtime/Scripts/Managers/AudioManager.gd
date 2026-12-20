## No Exit
## Overtime Studios
## Last updated  5/4/26 by Justin Ferreira
## AudioManager Script
## - This Script contains functions for
## controling Music and Sound effects
## also storing many sound effects to be
## used across the project
## This does not control all sound this is
## specfically for 2D sound that plays in the
## players ears 3D sound is stored on seperately


extends Node

var MusicAudio: AudioStreamPlayer = AudioStreamPlayer.new()
var OfficeMusicAudio: AudioStreamPlayer = AudioStreamPlayer.new()
var looping_players: Dictionary = {}
var OfficeMusicOn: bool = false

var KillerShutUp := false

## MUSIC
var MainMenuMusic: AudioStream = load("res://Assets/Audio/Music/NoExitMenu_v1.mp3")

var OfficeWhiteNoise: AudioStream = load("res://Assets/Audio/SFX/WhiteNoise.mp3")

var ElevatorMusic: AudioStream = load("res://Assets/Audio/Music/elevator_wip3.mp3")

## SFX

var step: AudioStream = load("res://Assets/Audio/SFX/Footsteps/SoftStep1.wav")

var heartbeat: AudioStream = load("res://Assets/Audio/SFX/heartbeat-single-383748.mp3")

var breathing: AudioStream = load("res://Assets/Audio/SFX/breathing_dev.wav")


var elevator_whitenoise: AudioStream = load("res://Assets/Audio/SFX/elevator_WhiteNoise.mp3")

var keypress1: AudioStream = load("res://Assets/Audio/SFX/Keyboard/Single/KeyboardSingle1.wav")
var keypress2: AudioStream = load("res://Assets/Audio/SFX/Keyboard/Single/KeyboardSingle2.wav")
var keypress3: AudioStream = load("res://Assets/Audio/SFX/Keyboard/Single/KeyboardSingle3.wav")
var keypress4: AudioStream = load("res://Assets/Audio/SFX/Keyboard/Single/KeyboardSingle4.wav")
var keypress5: AudioStream = load("res://Assets/Audio/SFX/Keyboard/Single/KeyboardSingle5.wav")

var CarDoorLocked: AudioStream = load("res://Assets/Audio/SFX/CarDoor/LockedCarDoor.mp3")

var CarDoorOpen: AudioStream = load("res://Assets/Audio/SFX/CarDoor/OpenCarDoor.mp3")

var CarDoorClose: AudioStream = load("res://Assets/Audio/SFX/CarDoor/CloseCarDoor.mp3")

var Glug: AudioStream = load("res://Assets/Audio/SFX/gas_glug.mp3")


var socket1: AudioStream = load("res://Assets/Audio/SFX/SocketWrench/Socket1.mp3")
var socket2: AudioStream = load("res://Assets/Audio/SFX/SocketWrench/Socket2.mp3")
var socket3: AudioStream = load("res://Assets/Audio/SFX/SocketWrench/Socket3.mp3")

var ItemPickup: AudioStream = load("res://Assets/Audio/SFX/ItemPickup.mp3")

var ElevatorDing: AudioStream = load("res://Assets/Audio/SFX/Elevator/elevator_Ding.mp3")

var ElevatorOpenDoor: AudioStream = load("res://Assets/Audio/SFX/Elevator/elevator_DingDoorOpen.mp3")

var ElevatorCloseDoor: AudioStream = load("res://Assets/Audio/SFX/Elevator/elevator_DoorClose.mp3")

var SkullCrush: AudioStream = load("res://Assets/Audio/SFX/SkullCrush.mp3")
var HeavyDamage: AudioStream = load("res://Assets/Audio/SFX/HeavyDamage.mp3")

var HoodOpen: AudioStream = load("res://Assets/Audio/SFX/car_hood-open_metalic-hollow-springy-91593.mp3")

var ElectricSpark1: AudioStream = load("res://Assets/Audio/SFX/Electric Spark/ElectricSpark1.mp3")
var ElectricSpark2: AudioStream = load("res://Assets/Audio/SFX/Electric Spark/ElectricSpark2.mp3")
var ElectricSpark3: AudioStream = load("res://Assets/Audio/SFX/Electric Spark/ElectricSpark3.mp3")

var Thud4: AudioStream = load("res://Assets/Audio/SFX/thud4.wav")

var GasCapClose: AudioStream = load("res://Assets/Audio/SFX/gascapdoor_close1.mp3")

var GasCapOpen: AudioStream = load("res://Assets/Audio/SFX/gascapdoor_open2.mp3")

var CarStartNoGas: AudioStream = load("res://Assets/Audio/SFX/car-engine-fail.mp3")

var CarStart: AudioStream = load("res://Assets/Audio/SFX/car-engine-success.mp3")

# Stingers

var ImportantItemStinger: AudioStream = load("res://Assets/Audio/Stingers/spookystinger.mp3")

var BassStinger1: AudioStream = load("res://Assets/Audio/Stingers/bassSting_1.mp3")
var BassStinger2: AudioStream = load("res://Assets/Audio/Stingers/bassSting_2.mp3")
var BassStinger3: AudioStream = load("res://Assets/Audio/Stingers/bassSting_3.mp3")
var BassStinger4: AudioStream = load("res://Assets/Audio/Stingers/bassSting_4.mp3")

var StringStinger: AudioStream = load("res://Assets/Audio/Stingers/stringSting_1.mp3")

var HeavyBreath: AudioStream = load("res://Assets/Audio/SFX/HeavyBreath.wav")

var BearTrap: AudioStream = load("res://Assets/Audio/SFX/BearTrap.mp3")

var GlassBreak1: AudioStream = load("res://Assets/Audio/SFX/Glass1.mp3")
var GlassBreak2: AudioStream = load("res://Assets/Audio/SFX/Glass2.mp3")
var GlassBreak3: AudioStream = load("res://Assets/Audio/SFX/Glass3.mp3")
var GlassBreak4: AudioStream = load("res://Assets/Audio/SFX/Glass4.mp3")
var GlassBreak5: AudioStream = load("res://Assets/Audio/SFX/Glass5.mp3")
var GlassBreak6: AudioStream = load("res://Assets/Audio/SFX/Glass6.mp3")


func _ready() -> void:
	## At creation of project assign the MusicAudio Player to the bus Music
	MusicAudio.bus = "Music"
	## Add the MusicAudio Player to child highest level of the project
	add_child(MusicAudio)

	OfficeMusicAudio.bus = "Music"  # or whatever bus it should use
	add_child(OfficeMusicAudio)

	# bus the outside world is moved to while the elevator doors are shut
	AudioServer.add_bus()
	_shut_out_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_shut_out_bus, SHUT_OUT_BUS)
	AudioServer.set_bus_send(_shut_out_bus, "Master")
	GameState.leaving_level.connect(_on_leaving_level)
	# heartbeat and breathing each on their own bus, with a pitch shift that
	# undoes the pitch their speed-up adds (faster, not higher - set_loop_tempo)
	for loop_name: Variant in TEMPO_LOOPS:
		AudioServer.add_bus()
		var b := AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, TEMPO_LOOPS[loop_name])
		AudioServer.set_bus_send(b, "SFX")
		AudioServer.add_bus_effect(b, AudioEffectPitchShift.new())


## ---------------------------------------------------------------------
## Elevator ride: once the doors close with the player inside, only the
## elevator is heard (its music, doors, ding). Every other sound - the
## level's own 3D sounds, music, loops, and anything that starts during the
## ride - is moved to the "ShutOut" bus, which fades to silence.
## Ends by itself when the level changes.
## ---------------------------------------------------------------------
const SHUT_OUT_BUS := "ShutOut"
var _shut_out_bus: int = -1
var _shut_out_keep: Node = null
## player -> the bus it was on before
var _shut_out_players: Dictionary = {}
var _shut_out_tween: Tween

func shut_out_world(elevator: Node, fade_time: float = 1.2) -> void:
	if _shut_out_keep != null:
		return
	_shut_out_keep = elevator
	AudioServer.set_bus_volume_db(_shut_out_bus, 0.0)
	for n in get_tree().root.find_children("*", "", true, false):
		_shut_out(n)
	get_tree().node_added.connect(_shut_out)
	if _shut_out_tween:
		_shut_out_tween.kill()
	_shut_out_tween = create_tween()
	_shut_out_tween.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(_shut_out_bus, linear_to_db(v)),
		1.0, 0.0, fade_time)

func let_world_back_in() -> void:
	if _shut_out_keep == null:
		return
	_shut_out_keep = null
	if get_tree().node_added.is_connected(_shut_out):
		get_tree().node_added.disconnect(_shut_out)
	if _shut_out_tween:
		_shut_out_tween.kill()
	for p: Variant in _shut_out_players:
		if is_instance_valid(p):
			p.bus = _shut_out_players[p]
	_shut_out_players.clear()
	AudioServer.set_bus_volume_db(_shut_out_bus, 0.0)

func _shut_out(n: Node) -> void:
	if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D):
		return
	if not is_instance_valid(_shut_out_keep) or _shut_out_keep.is_ancestor_of(n) or _is_elevator_sound(n.stream):
		return
	if n.bus == SHUT_OUT_BUS:
		return
	_shut_out_players[n] = n.bus
	n.bus = SHUT_OUT_BUS

func _is_elevator_sound(s: AudioStream) -> bool:
	return s != null and s in [ElevatorMusic, ElevatorDing, ElevatorOpenDoor, ElevatorCloseDoor]

## Leaving the level: everything in it is about to go (and must stay silent
## until it does), so only sounds that carry on - AudioManager's own
## players - go back on their bus. The level's own are just forgotten:
## switching dozens of playing 3D sounds' buses at once, right as the level
## changes, locked the game up (the audio thread holds the same lock).
func _on_leaving_level() -> void:
	if _shut_out_keep == null:
		return
	var keep := {}
	for p: Variant in _shut_out_players.keys():
		if is_instance_valid(p) and is_ancestor_of(p):
			keep[p] = _shut_out_players[p]
	_shut_out_players = keep
	let_world_back_in()


## ---------------------------------------------------------------------
## Elevator music between levels: when the player rides an elevator, its
## music is handed over here (a plain 2D player that lives through the level
## change) so it keeps playing while the next level loads, then handed back
## to the next elevator's music from where it's got to (ElevatorMusic.gd).
## ---------------------------------------------------------------------
var _carry_music: AudioStreamPlayer

func carry_elevator_music(stream: AudioStream, from: float, volume_db: float, bus: StringName) -> void:
	if stream == null:
		return
	if _carry_music == null:
		_carry_music = AudioStreamPlayer.new()
		_carry_music.name = "CarriedElevatorMusic"
		_carry_music.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_carry_music)
	_carry_music.stream = stream
	_carry_music.bus = bus
	_carry_music.volume_db = volume_db
	_carry_music.play(from)

## The next elevator takes the music back: where it's got to (-1 = nothing
## carried). The carried one stops a moment later (no gap between them).
func take_carried_elevator_music() -> float:
	if _carry_music == null or not _carry_music.playing:
		return -1.0
	var at := _carry_music.get_playback_position() + AudioServer.get_time_since_last_mix()
	var cm := _carry_music
	get_tree().create_timer(0.05).timeout.connect(func() -> void: if is_instance_valid(cm): cm.stop())
	return at

## play_sound
## plays a singluar instance of a sound
## then removes the player from queue
## also allows for volume and pitch modification
## these values do have defaults though so not nessacary for calling
func play_sound(sound_stream: AudioStream, volume_db: float = -8.0, pitch_scale: float = 1) -> void:
	var new_player := AudioStreamPlayer.new()
	new_player.volume_db = volume_db
	new_player.pitch_scale = pitch_scale
	new_player.bus = "SFX"
	new_player.stream = sound_stream
	# a sound started while paused (menu clicks) plays now, not on unpause
	if get_tree().paused:
		new_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(new_player)
	new_player.play()
	# Automatically remove after playback
	await new_player.finished
	new_player.queue_free()

## play_music
## starts the playing of music
## this does not loop the music
## the file used for this function
## should be an mp3 that has loopable turned on
func play_music(sound_stream: AudioStream) -> void:
	if sound_stream == OfficeWhiteNoise:
		OfficeMusicAudio.volume_db = -12
		OfficeMusicAudio.stream = sound_stream
		OfficeMusicAudio.play()
	else:
		MusicAudio.stream = sound_stream
		MusicAudio.play()

## play_sound_loop
## this function plays a sound
## and once that sound is complete
## it will immediatelt play it again
## it saves the sound with a name
## and this information is stored
## in the looping_players
## this function also allows to change the pitch
## and volume
## there is also a wait parameter that can
## be used to give time between the last sound played
## and the next
func play_sound_loop(sound_stream: AudioStream, sound_name: String, pitch_scale: float = 1.0, volume_db: float = 1.0, wait: float = 0.0) -> Variant:
	if looping_players.has(sound_name):
		looping_players[sound_name].pitch_scale = pitch_scale
		looping_players[sound_name].volume_db = volume_db
		return

	var new_player := AudioStreamPlayer.new()
	if TEMPO_LOOPS.has(sound_name):
		new_player.bus = TEMPO_LOOPS[sound_name]
	else:
		new_player.bus = "SFX"
	new_player.stream = sound_stream
	new_player.pitch_scale = pitch_scale  # Add pitch control
	new_player.volume_db = volume_db


	if wait > 0:
		new_player.finished.connect(_on_player_finished.bind(new_player, wait))
	else:
		new_player.finished.connect(_on_player_finished.bind(new_player))

	add_child(new_player)
	new_player.play()

	# Store reference if you want to control it later
	if sound_name!= "":
		looping_players[sound_name] = new_player

	return new_player

## set_loop_pitch
## If a loop is already playing
## this fucntion can find that loop by name
## and chnage its pitch
## Loops that speed up without going up in pitch (sound name -> its bus).
const TEMPO_LOOPS := {"heartbeat": "Heartbeat", "breathing": "Breathing"}

## Plays a loop (heartbeat / breathing) faster or slower without changing its
## pitch: its speed goes up and its bus's pitch shift brings the pitch back.
func set_loop_tempo(sound_name: String, tempo: float) -> void:
	if not looping_players.has(sound_name) or tempo <= 0.0:
		return
	looping_players[sound_name].pitch_scale = tempo
	if TEMPO_LOOPS.has(sound_name):
		var b := AudioServer.get_bus_index(TEMPO_LOOPS[sound_name])
		if b >= 0 and AudioServer.get_bus_effect_count(b) > 0:
			var fx := AudioServer.get_bus_effect(b, 0) as AudioEffectPitchShift
			if fx:
				fx.pitch_scale = 1.0 / tempo

func set_loop_pitch(sound_name: String, pitch: float) -> void:
	if looping_players.has(sound_name) && pitch > 0.0:
		looping_players[sound_name].pitch_scale = pitch

## stop loop
## this function will
## shut off a looping sound by name
func stop_loop(sound_name: String) -> void:
	if looping_players.has(sound_name):
		var player: Variant = looping_players[sound_name]
		player.stop()
		player.queue_free()
		looping_players.erase(sound_name)

## _on_player_finished
## this is used to either wait before
## next sound is played when the first is finished
## or just play the next sound
func _on_player_finished(player: AudioStreamPlayer, wait: float = 0.0) -> void:
	if not is_instance_valid(player):
		return

	if wait > 0:
		if player.has_meta("restart_timer") and is_instance_valid(player.get_meta("restart_timer")):
			return

		var timer := Timer.new()
		timer.wait_time = wait
		timer.one_shot = true
		add_child(timer)

		# Store weak reference to avoid holding a freed object
		var player_ref: Variant = weakref(player)
		var timer_ref: Variant = weakref(timer)

		timer.timeout.connect(func() -> void:
			var p: Variant = player_ref.get_ref()
			var t: Variant = timer_ref.get_ref()
			if is_instance_valid(p) and p.is_inside_tree():
				p.play()
			if is_instance_valid(t):
				t.queue_free()
		)

		player.set_meta("restart_timer", timer)
		timer.start()
	else:
		if is_instance_valid(player) and player.is_inside_tree():
			player.play()

## set_loop_volume
## If a loop is already playing
## this fucntion can find that loop by name
## and change its volume
func set_loop_volume(sound_name: String, volume_db: float) -> void:
	if looping_players.has(sound_name):
		looping_players[sound_name].volume_db = volume_db

## fade_loop_volume
## If a loop is already playing
## this fucntion can find that loop by name
## and fade its volume to a new value
func fade_loop_volume(sound_name: String, target_volume: float, duration: float = 1.0) -> void:
	if looping_players.has(sound_name):
		var tween := create_tween()
		tween.tween_property(looping_players[sound_name], "volume_db", target_volume, duration)

## cancel_music
## this function turns off all music playing
func cancel_music() -> void:
	if OfficeMusicOn:
		OfficeMusicAudio.playing = false
	MusicAudio.playing = false

## cancel_loop_sfx
## turns off all looping sounds
func cancel_loop_sfx() -> void:
	# Collect all keys first
	var keys := []
	for loop: Variant in looping_players:
		keys.append(loop)

	# Then iterate over the collected keys
	for loop: Variant in keys:
		var player: Variant = looping_players[loop]
		player.stop()
		player.queue_free()
		looping_players.erase(loop)


## GetKeyPress
## randomly returns a keypress sound
func GetKeyPress() -> Variant:
	var keypress_sounds := [keypress1, keypress2, keypress3, keypress4, keypress5]
	var random_index := randi() % keypress_sounds.size()
	return keypress_sounds[random_index]

## GetSocket
## randomly returns a socket sound
func GetSocket() -> Variant:
	var socket_sounds := [socket1, socket2, socket3]
	var random_index := randi() % socket_sounds.size()
	return socket_sounds[random_index]

## A random spark sound.
func GetSpark() -> Variant:
	var spark_sounds := [ElectricSpark1, ElectricSpark2, ElectricSpark3]
	var random_index := randi() % spark_sounds.size()
	return spark_sounds[random_index]

## A random bass stinger.
func GetBassStinger() -> Variant:
	var bass_sounds := [BassStinger1,BassStinger2,BassStinger3,BassStinger4]
	var random_index := randi() % bass_sounds.size()
	return bass_sounds[random_index]

## A random glass-break sound.
func GetGlassBreak() -> Variant:
	var glass_break_sounds := [GlassBreak1,GlassBreak2, GlassBreak3, GlassBreak4,GlassBreak5,GlassBreak6]
	var random_index := randi() % glass_break_sounds.size()
	return glass_break_sounds[random_index]
