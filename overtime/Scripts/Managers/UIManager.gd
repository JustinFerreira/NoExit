## No Exit
## Overtime Studios
## Last updated 10/21/26 by Justin Ferreira
## UI Manager (autoload "UiManager")
## - One place that turns every piece of UI on and off, so menus, dialog,
##   the crosshair and the HUD never fight each other.
##
## SCREENS - full-screen UI that takes over (pause, journal, game over):
##   UiManager.open_screen("pause")      UiManager.close_screen("pause")
##   UiManager.is_open("journal")        UiManager.any_screen_open()
##   The first screen to open remembers the game's state (paused, mouse,
##   crosshair, dialog) and hides the HUD; the last one to close puts it all
##   back exactly as it was. Opening the game over screen closes the rest.
##
## HUD - the crosshair, dialog, hints, stamina bar and inventory:
##   set_cursor_visible(bool)  set_cursor_hover(bool)   (hand vs crosshair)
##   hint(text)  say(text)  say_with_hint(text, hint)  say_lines(lines)
##   hide_dialog()  show_inventory(bool)  update_stamina(...)
##
## PANELS - minigame overlays (hotwire, gas intake, hood). Their scripts
## register them once, then anything can show/hide them by name:
##   register_panel("gas_intake", node)  show_panel("gas_intake", false)
##
## LOOK - every Control in the game uses res://Assets/UI/NoExitTheme.tres
## (set in Project Settings > GUI > Theme). Colours live below.
##
## SAFE AREA - on a phone the notch / home bar covers the screen's edges.
## The 3D picture still fills the screen, but every piece of UI is kept
## inside safe_rect: each UI root is re-anchored to it (see _apply_safe_area;
## backdrops - ColorRect, TextureRect, full-screen panels - stay full screen,
## and anything in the "full_bleed" group is left alone). TouchControls
## lays its buttons out inside safe_rect itself. On the web the insets come
## from the page (Safari's env(safe-area-inset-*), read from the site page
## around the game's iframe); in the native apps from the OS.
##
## MOUSE - _keep_mouse() owns the pointer: it's always shown on a screen
## (pause, journal, game over...) and on menus with no player, whatever a
## minigame or level left it as.

extends Node

signal screen_opened(id: String)
signal screen_closed(id: String)

## ---------------------------------------------------------------------
## Look
## ---------------------------------------------------------------------
const FONT_PATH := "res://Assets/Fonts/Perfect_DOS_VGA_437.ttf"
## Panel borders, selections, bars.
const ACCENT := Color("#990404")
## Titles ("PAUSED", "END SHIFT", "Game Over").
const TITLE_COLOR := Color(0.537255, 0.0156863, 0.0156863, 1)
## Red text that has to be readable on black (hints, equipped item).
const ACCENT_TEXT := Color("#d42020")
const TEXT_COLOR := Color(0.9, 0.9, 0.9)
const BUTTON_HOVER := Color(0.517647, 0.458824, 0.458824, 1)
const PANEL_BG := Color(0.06, 0.06, 0.06, 0.97)

## Draw order of the UI layers (higher = on top).
const LAYER_HUD := 5
const LAYER_MENU := 50
const LAYER_GAME_OVER := 60
const LAYER_BRIGHTNESS := 120

## ---------------------------------------------------------------------
## State
## ---------------------------------------------------------------------
var _screens: Array[String] = []          # open screens, last = on top
var _screen_opts: Dictionary = {}         # id -> {pauses, mouse}
var _screen_closed_physics_frame: int = -100   # when a screen last closed (see click_blocked)
var _saved: Dictionary = {}               # game state before the first screen
var _panels: Dictionary = {}              # id -> Control
var _cursor_wanted := true                # what gameplay asked for
var _scene_id := 0

var _hud: CanvasLayer
var _stamina_bar: Control
var _stamina_fill: ColorRect
var _stamina_alpha := 0.0
var _stamina_hide_timer := 0.0
## Shields: symbols under the stamina bar (ShieldHud.gd), shown only when
## one is found or used, or while the inventory is held open.
var _shield_hud: Control
var _shield_alpha := 0.0
var _shield_hide_timer := 0.0
const SHIELD_SHOW_TIME := 2.5
var _inventory: PanelContainer
var _inventory_row: HBoxContainer
var _inventory_held := false        # Tab is down
var _inventory_peek := 0.0          # seconds left of a "you switched items" peek

## ---------------------------------------------------------------------
## A line of dialog from clicking something (say / say_plain /
## say_with_hint - not a multi-line conversation, not an examined item):
## it stays until the player clicks (that click only closes it - it doesn't
## also click whatever's under the crosshair, so an NPC isn't clicked again
## straight away), walks LINE_WALK_AWAY from where it came up, gets
## LINE_SPEAKER_AWAY from whoever said it, or does something else (switches
## item, opens the inventory, a screen opens). speaker: the NPC saying it,
## if any (set_speaker) - a walking one stands still facing the player
## while it's up (OfficeWorker.is_talking).
## ---------------------------------------------------------------------
signal line_closed
const LINE_WALK_AWAY := 2.0
const LINE_SPEAKER_AWAY := 5.0
var line_open := false
var speaker: Node3D = null
## The next click goes through to the speaker instead of closing the line
## (Gus's "click again to buy").
var line_click_through := false
var _line_at := Vector3.ZERO


## ---------------------------------------------------------------------
## Safe area
## ---------------------------------------------------------------------
## The part of the screen no notch or home bar covers, in viewport pixels.
var safe_rect := Rect2()
## Tests / debugging: insets as fractions of the screen (left, top, right,
## bottom) to use instead of the device's. Vector4.ZERO = the device's.
var test_insets := Vector4.ZERO
var _insets := Vector4.ZERO        # px: left, top, right, bottom
var _safe_dirty := true            # new UI appeared: re-anchor it
var _safe_used := false            # insets were applied at some point
var _safe_poll := 0.0

## Safari only gives env(safe-area-inset-*) to the top page, so it's read
## there (the site page is the same origin) and cut down to the part that
## overlaps the game's iframe. Fractions of the game's size, "l,t,r,b".
## Only while the game fills the screen: in the page, scrolling would slide
## the UI around (tests/safe_area.mjs).
const SAFE_AREA_JS := """(function(){try{
var top=window,frame=null;
try{if(window.parent!==window&&window.frameElement){top=window.parent;frame=window.frameElement;}}catch(e){}
var d=top.document,p=d.createElement('div');
p.style.cssText='position:fixed;left:0;top:0;visibility:hidden;pointer-events:none;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
d.body.appendChild(p);var cs=top.getComputedStyle(p);
var L=parseFloat(cs.paddingLeft)||0,T=parseFloat(cs.paddingTop)||0,R=parseFloat(cs.paddingRight)||0,B=parseFloat(cs.paddingBottom)||0;
p.remove();var W=top.innerWidth,H=top.innerHeight;
var r=frame?frame.getBoundingClientRect():{left:0,top:0,right:W,bottom:H};
var fw=Math.max(r.right-r.left,1),fh=Math.max(r.bottom-r.top,1);
if(!((r.left<2&&r.right>W-2)||(r.top<2&&r.bottom>H-2)))return '0,0,0,0';
function over(n,gap){return Math.max(0,n-Math.max(0,gap));}
L=over(L,r.left);T=over(T,r.top);R=over(R,W-r.right);B=over(B,H-r.bottom);
return [L/fw,T/fh,R/fw,B/fh].join(',');}catch(e){return '';}})()"""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	_build_hud()
	# Z/X switching: update the strip right away (and flash it up if closed).
	PlayerManager.equipped_item_changed.connect(_on_equipped_item_changed)
	PlayerManager.shields_changed.connect(_on_shields_changed)


func _process(delta: float) -> void:
	# New level: everything from the old one is gone, start clean.
	var scene := get_tree().current_scene
	var id := scene.get_instance_id() if scene else 0
	if id != _scene_id:
		_scene_id = id
		_reset_for_new_scene()
	_fade_stamina(delta)
	_fade_shields(delta)
	if _inventory_peek > 0.0:
		_inventory_peek -= delta
		if _inventory_peek <= 0.0 and not _inventory_held:
			_inventory.visible = false
	_hide_inventory_if_busy()
	_watch_line()
	_update_safe_area(delta)
	_keep_mouse()

## ---------------------------------------------------------------------
## Safe area (see the top of this file)
## ---------------------------------------------------------------------

## The insets as fractions of the screen (left, top, right, bottom).
func _read_insets() -> Vector4:
	if test_insets != Vector4.ZERO:
		return test_insets
	if OS.has_feature("web"):
		var s := str(JavaScriptBridge.eval(SAFE_AREA_JS, true))
		var p := s.split(",")
		if p.size() == 4:
			return Vector4(p[0].to_float(), p[1].to_float(), p[2].to_float(), p[3].to_float())
		return Vector4.ZERO
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var win := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		if win.size.x <= 0 or win.size.y <= 0:
			return Vector4.ZERO
		return Vector4(maxf(safe.position.x - win.position.x, 0.0) / win.size.x,
			maxf(safe.position.y - win.position.y, 0.0) / win.size.y,
			maxf(win.end.x - safe.end.x, 0.0) / win.size.x,
			maxf(win.end.y - safe.end.y, 0.0) / win.size.y)
	return Vector4.ZERO

func _update_safe_area(delta: float) -> void:
	var view := get_viewport().get_visible_rect().size
	_safe_poll -= delta
	# A phone turning round changes the insets; checked twice a second.
	if _safe_poll <= 0.0 or safe_rect.size == Vector2.ZERO:
		_safe_poll = 0.5
		var f := _read_insets().clamp(Vector4.ZERO, Vector4.ONE * 0.3)
		var px := Vector4(f.x * view.x, f.y * view.y, f.z * view.x, f.w * view.y)
		if not px.is_equal_approx(_insets):
			_insets = px
			_safe_dirty = true
	var rect := Rect2(_insets.x, _insets.y, view.x - _insets.x - _insets.z, view.y - _insets.y - _insets.w)
	if rect != safe_rect:
		safe_rect = rect
	if _safe_dirty:
		_safe_dirty = false
		# (a desktop never has insets: no need to walk the tree)
		if _insets != Vector4.ZERO or _safe_used:
			_safe_used = true
			_apply_safe_area()

func _on_node_added(node: Node) -> void:
	if node is Control and not node.get_parent() is Control:
		_safe_dirty = true

## Re-anchors every UI root to the safe rect (nothing to do with no insets
## unless some were applied before).
func _apply_safe_area() -> void:
	for c in get_tree().root.find_children("*", "Control", true, false):
		if c.get_parent() is Control or c.get_viewport() != get_viewport():
			continue
		if TouchControls.is_ancestor_of(c):
			continue   # it lays itself out inside safe_rect
		_inset(c)

func _inset(c: Control) -> void:
	var full: bool = c.anchor_left == 0.0 and c.anchor_top == 0.0 and c.anchor_right == 1.0 and c.anchor_bottom == 1.0
	# Backdrops (dims, fades, the 3D view, centred menus) stay full screen.
	if c is ColorRect or c is TextureRect or c is SubViewportContainer or c.is_in_group("full_bleed") \
			or (full and (c is PanelContainer or c is CenterContainer)):
		return
	# Bigger than the screen already (the settings menu): it places itself.
	var view := get_viewport().get_visible_rect().size
	if not full and (c.size.x > view.x + 1.0 or c.size.y > view.y + 1.0):
		return
	# A plain full-screen holder: what's in it gets the margins instead (so a
	# dim inside it still covers the whole screen).
	if full and c.get_class() == "Control":
		for k in c.get_children():
			if k is Control:
				_inset(k)
		return
	var old: Vector4 = c.get_meta("safe_inset", Vector4.ZERO)
	if old == _insets:
		return
	c.set_meta("safe_inset", _insets)
	# Moves each anchor from the screen's frame into the safe rect's.
	c.offset_left += _shift(c.anchor_left, _insets.x, _insets.z) - _shift(c.anchor_left, old.x, old.z)
	c.offset_right += _shift(c.anchor_right, _insets.x, _insets.z) - _shift(c.anchor_right, old.x, old.z)
	c.offset_top += _shift(c.anchor_top, _insets.y, _insets.w) - _shift(c.anchor_top, old.y, old.w)
	c.offset_bottom += _shift(c.anchor_bottom, _insets.y, _insets.w) - _shift(c.anchor_bottom, old.y, old.w)

func _shift(anchor: float, near: float, far: float) -> float:
	return lerpf(near, -far, anchor)

## The mouse pointer: shown on every screen (hidden only for one that asks,
## a note being read) and on menus with no player, whatever a minigame or
## the last level left it as - it used to stay hidden/captured there.
func _keep_mouse() -> void:
	var want := -1
	if any_screen_open():
		want = Input.MOUSE_MODE_VISIBLE if _screen_opts[top_screen()].mouse else Input.MOUSE_MODE_HIDDEN
	elif not is_instance_valid(PlayerManager.player) and not GameState.is_changing_level():
		want = Input.MOUSE_MODE_VISIBLE
	if want != -1 and Input.mouse_mode != want:
		Input.mouse_mode = want

## Browsers only hand over the mouse right after a click or key press, so
## asking for it when a level has finished loading can be refused - and Esc or
## leaving full screen takes it back. The pointer then stayed on screen and
## turning stopped at the edge: ask again on the next click or key.
func _input(event: InputEvent) -> void:
	if not OS.has_feature("web") or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventMouseButton or event is InputEventKey) or event.is_action("ui_cancel"):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and wants_mouse():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Walking around, with nothing on screen that needs the pointer.
func wants_mouse() -> bool:
	return is_instance_valid(PlayerManager.player) and not any_screen_open() and not get_tree().paused \
		and not PlayerManager.MinigameMode and not GameState.is_changing_level() and not TouchControls.in_use()

func _open_line() -> void:
	line_open = true
	speaker = null
	line_click_through = false
	var p: Variant = PlayerManager.player
	_line_at = p.global_position if is_instance_valid(p) else Vector3.ZERO

## Who's saying the line just shown (an NPC) - see line_open.
func set_speaker(who: Node3D) -> void:
	if line_open:
		speaker = who

## Should this click only close the line on screen (not click anything)?
func click_closes_line() -> bool:
	return line_open and not line_click_through and PlayerManager.dialoging and not PlayerManager.multiDialog and not PlayerManager.examining

## Closes the line on screen now (walked off, did something else).
func dismiss_line() -> void:
	if not line_open:
		return
	var d: Variant = _dialog()
	if d and not PlayerManager.multiDialog and not PlayerManager.examining:
		if d.is_typing:
			d.skip_all_typewriter_effects()
		if d.timer:
			d.timer.stop()
		if d.visible:
			d.animation_player.play("hide")
		PlayerManager.dialoging = false
		PlayerManager.finishedDialogAnimation = false
		PlayerManager.startMultiDialog = true
	_close_line()

func _close_line() -> void:
	line_open = false
	speaker = null
	line_closed.emit()

func _watch_line() -> void:
	if not line_open:
		return
	# closed some other way (clicked away, a conversation took over)
	if not PlayerManager.dialoging or PlayerManager.multiDialog:
		_close_line()
		return
	if PlayerManager.examining:
		return
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p):
		_close_line()
		return
	var moved := Vector2(p.global_position.x - _line_at.x, p.global_position.z - _line_at.z).length()
	var far_speaker := is_instance_valid(speaker) and Vector2(p.global_position.x - speaker.global_position.x, p.global_position.z - speaker.global_position.z).length() > LINE_SPEAKER_AWAY
	if moved > LINE_WALK_AWAY or far_speaker or any_screen_open():
		dismiss_line()


## Called by the Player in its _ready(): a fresh level, a fresh player.
func on_player_ready(player: Node) -> void:
	PlayerManager.player = player
	var scene := get_tree().current_scene
	_scene_id = scene.get_instance_id() if scene else 0
	_reset_for_new_scene()
	set_cursor_visible(true)

func _reset_for_new_scene() -> void:
	_screens.clear()
	_screen_opts.clear()
	_saved.clear()
	for k: Variant in _panels.keys():
		if not is_instance_valid(_panels[k]):
			_panels.erase(k)
	show_inventory(false)
	_stamina_alpha = 0.0
	_shield_alpha = 0.0
	_shield_hide_timer = 0.0
	_hud.visible = true

## ---------------------------------------------------------------------
## Screens
## ---------------------------------------------------------------------

## Opens a full-screen UI. pauses = freeze the game; mouse = show the mouse
## (false hides it, e.g. while reading a note).
func open_screen(id: String, pauses: bool = true, mouse: bool = true) -> void:
	GameLog.event("UI", "open screen " + id)
	# Only the first screen remembers the game's state (re-opening one that's
	# already up must not overwrite it with the paused state).
	if _screens.is_empty():
		_save_game_state()
	_screens.erase(id)
	_screens.append(id)
	_screen_opts[id] = {"pauses": pauses, "mouse": mouse}
	show_inventory(false)
	_apply_screens()
	screen_opened.emit(id)

## Closes a screen; when the last one closes the game goes back to how it was.
func close_screen(id: String) -> void:
	GameLog.event("UI", "close screen " + id)
	if not id in _screens:
		return
	_screen_closed_physics_frame = Engine.get_physics_frames()
	_screens.erase(id)
	_screen_opts.erase(id)
	if _screens.is_empty():
		_restore_game_state()
	else:
		_apply_screens()
	screen_closed.emit(id)

## True if that screen is open.
func is_open(id: String) -> bool:
	return id in _screens

## True if any full-screen UI (pause, journal, ...) is open.
func any_screen_open() -> bool:
	return not _screens.is_empty()

## True while a click should not reach the world: a screen is open, or one
## closed a moment ago (the click that closed a note must not also click
## whatever the player is looking at), or the "click" is just a finger on
## the touch controls (TouchControls.eats_click).
func click_blocked() -> bool:
	return any_screen_open() or Engine.get_physics_frames() - _screen_closed_physics_frame <= 2 \
		or TouchControls.eats_click()

## The screen on top (the one getting input), or "".
func top_screen() -> String:
	return _screens.back() if not _screens.is_empty() else ""

## Can gameplay UI (journal, inventory) open right now?
func can_open_gameplay_ui() -> bool:
	if any_screen_open() or PlayerManager.MainMenu or not is_instance_valid(PlayerManager.player):
		return false
	return not (PlayerManager.dying or PlayerManager.examining or PlayerManager.MinigameMode or PlayerManager.InAnimation)

## The game over screen: closes every other screen and freezes the game.
func show_game_over() -> void:
	for s: Variant in _screens.duplicate():
		if s != "game_over":
			close_screen(s)
	var player: Variant = PlayerManager.player
	if player:
		player.GAMEOVER.layer = LAYER_GAME_OVER
		player.GAMEOVER.visible = true
	open_screen("game_over", true, true)
	_saved.clear()   # nothing to go back to

## Ends the current line of dialog for good (not just hidden): used when a
## journal entry opens, so the line doesn't come back after closing it.
## A multi-line conversation is left alone (it only hides, as for any screen).
func dismiss_dialog() -> void:
	var player: Variant = PlayerManager.player
	if not is_instance_valid(player) or PlayerManager.multiDialog:
		return
	var d: Variant = player.DIALOG
	if d.timer:
		d.timer.stop()
	d.skip_all_typewriter_effects()
	d.visible = false
	PlayerManager.dialoging = false
	PlayerManager.finishedDialogAnimation = false

func _save_game_state() -> void:
	var player: Variant = PlayerManager.player
	_saved = {
		"paused": get_tree().paused,
		"mouse": Input.get_mouse_mode(),
		"dialog": is_instance_valid(player) and player.DIALOG.visible,
	}

func _apply_screens() -> void:
	var pauses := false
	for s in _screens:
		pauses = pauses or _screen_opts[s].pauses
	get_tree().paused = pauses
	var top: Dictionary = _screen_opts[top_screen()]
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if top.mouse else Input.MOUSE_MODE_HIDDEN)
	_apply_cursor()
	# Hide the dialog box (even mid-typing) - it comes back on close.
	if is_instance_valid(PlayerManager.player):
		PlayerManager.player.DIALOG.visible = false
	_hud.visible = false

func _restore_game_state() -> void:
	if _saved.is_empty():
		return
	get_tree().paused = _saved.paused
	# (on the web the browser may have let go of the mouse before the screen opened)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if OS.has_feature("web") and wants_mouse() else _saved.mouse)
	_hud.visible = true
	_apply_cursor()
	if is_instance_valid(PlayerManager.player):
		PlayerManager.player.DIALOG.visible = _saved.dialog
	_saved.clear()

## ---------------------------------------------------------------------
## Crosshair
## ---------------------------------------------------------------------

## Show/hide the crosshair. Stays hidden while a screen is open or when the
## "hide cursor" dev setting is on, and comes back afterwards if wanted.
func set_cursor_visible(visible: bool) -> void:
	_cursor_wanted = visible
	_apply_cursor()

## Re-check the crosshair after the "show cursor" setting changes.
func refresh_cursor() -> void:
	_apply_cursor()

## true = the hand (aiming at something usable), false = the crosshair.
func set_cursor_hover(hand: bool) -> void:
	var player: Variant = PlayerManager.player
	if not is_instance_valid(player):
		return
	player._crosshair.visible = not hand
	player._hand.visible = hand

func _apply_cursor() -> void:
	var player: Variant = PlayerManager.player
	if not is_instance_valid(player) or player.CURSOR == null:
		return
	player.CURSOR.visible = _cursor_wanted and not PlayerManager.CursorInvisible and not any_screen_open()

## ---------------------------------------------------------------------
## Dialog
## ---------------------------------------------------------------------

func _dialog() -> Variant:
	var player: Variant = PlayerManager.player
	return player.DIALOG if is_instance_valid(player) else null

## Red hint text at the top of the screen.
func hint(text: String, duration: float = 10.0) -> void:
	var d: Variant = _dialog()
	if d:
		d.show_temporary_dialog("Hint: " + text, duration, "red")

## Plain line of dialog (no panel).
func say_plain(text: String) -> void:
	GameLog.event("SAY", text.left(140))
	_open_line()
	var d: Variant = _dialog()
	if d:
		PlayerManager.hint = false
		d.player_interact_dialog(text)

## A line of dialog in the character panel.
func say(text: String) -> void:
	GameLog.event("SAY", text.left(140))
	_open_line()
	var d: Variant = _dialog()
	if d:
		PlayerManager.hint = false
		d.player_interact_dialog_pic(text)

## A line of dialog plus a hint at the top.
func say_with_hint(text: String, hint_text: String) -> void:
	GameLog.event("SAY", text.left(140) + "  [hint: " + hint_text.left(80) + "]")
	_open_line()
	var d: Variant = _dialog()
	if d:
		PlayerManager.hint = true
		d.player_interact_dialog_pic_and_hint(text, hint_text)

## Several lines, clicked through one at a time.
func say_lines(lines: Array[String]) -> void:
	GameLog.event("SAY", "%d lines: %s" % [lines.size(), (lines[0] if lines.size() else "").left(120)])
	var d: Variant = _dialog()
	if d:
		d.player_interact_multi_dialog_pic(lines)

## Shows the next line of multi-line dialog (or ends it).
func next_line() -> void:
	var d: Variant = _dialog()
	if d:
		d.show_next_dialog()

## Hides the dialog box (plays its hide animation; reveal_dialog shows it again).
func hide_dialog() -> void:
	var d: Variant = _dialog()
	if d == null:
		return
	if d.timer:
		d.timer.stop()
	if PlayerManager.finishedDialogAnimation:
		d.animation_player.play("hide")
	PlayerManager.finishedDialogAnimation = false

## Shows the dialog box again if there's dialog to show.
func reveal_dialog() -> void:
	var d: Variant = _dialog()
	if d == null:
		return
	d.visible = true
	d.animation_player.play("reveal")
	PlayerManager.finishedDialogAnimation = true

## ---------------------------------------------------------------------
## Minigame panels
## ---------------------------------------------------------------------

## Registers a minigame overlay under a name, for show_panel().
func register_panel(id: String, panel: Control) -> void:
	if panel:
		_panels[id] = panel

## The overlay registered under this name, or null.
func get_panel(id: String) -> Control:
	var p: Variant = _panels.get(id)
	return p if is_instance_valid(p) else null

## Shows or hides a registered minigame overlay.
func show_panel(id: String, visible: bool) -> void:
	var p := get_panel(id)
	if p:
		p.visible = visible

## A minigame's words, the same in all of them: what to do in red along the
## top, how to stop small along the bottom. Returns the top label.
func minigame_text(parent: Node, text: String = "") -> Label:
	var top := Label.new()
	top.text = text
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 24
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_theme_color_override("font_color", ACCENT_TEXT)
	top.add_theme_color_override("font_outline_color", Color.BLACK)
	top.add_theme_constant_override("outline_size", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(top)
	var tip := Label.new()
	tip.text = "X - stop" if TouchControls.in_use() else "Esc - stop"
	tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tip.offset_top = -40
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 12)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tip)
	return top

## ---------------------------------------------------------------------
## HUD: inventory + stamina (built here so they share the game's look)
## ---------------------------------------------------------------------

## Shows the inventory strip (Tab). Ignored while a screen is open or the
## game has the player (inventory_allowed).
func show_inventory(visible: bool) -> void:
	if visible:
		dismiss_line()
	if _inventory == null:
		return
	_inventory_held = visible
	_inventory_peek = 0.0
	if visible and not inventory_allowed():
		visible = false
	_inventory.visible = visible
	if visible:
		_fill_inventory()

## Can the inventory strip show right now? Not over a screen, nor while
## the game has the player: a cutscene, a scripted animation (the janitor
## walking over, a kill), or dying.
func inventory_allowed() -> bool:
	if any_screen_open():
		return false
	return not (PlayerManager.cutscene or PlayerManager.InAnimation or PlayerManager.dying)

## Every frame: a cutscene / animation starting while the strip is open
## (Tab held, or a switch peek) hides it straight away; still holding Tab
## once it's over brings it back.
func _hide_inventory_if_busy() -> void:
	if _inventory == null:
		return
	var allowed := inventory_allowed()
	if _inventory.visible and not allowed:
		_inventory.visible = false
		_inventory_peek = 0.0
	elif _inventory_held and allowed and not _inventory.visible and is_instance_valid(PlayerManager.player):
		_inventory.visible = true
		_fill_inventory()

## Equipped item changed (Z/X, picking something up): redraw the strip if
## it's open. (Pickups don't pop it open - only an actual Z/X switch does.)
func _on_equipped_item_changed(_item_name: String) -> void:
	if _inventory and _inventory.visible:
		_fill_inventory()

## The player pressed Z/X: show the strip for a moment so the switch is
## visible (or just refresh it if Tab is already holding it open).
func on_item_switched() -> void:
	dismiss_line()
	if _inventory == null:
		return
	if _inventory.visible:
		_fill_inventory()
	elif inventory_allowed() and is_instance_valid(PlayerManager.player):
		_inventory.visible = true
		_fill_inventory()
		_inventory_peek = 1.5

## Redraw the inventory if it's showing (after picking up / switching items).
func refresh_inventory() -> void:
	if _inventory and _inventory.visible:
		_fill_inventory()

func _fill_inventory() -> void:
	for c in _inventory_row.get_children():
		c.queue_free()
	# coins: a count beside the items, not an item themselves
	var coins := Label.new()
	coins.text = "Coins: %d   |" % PlayerManager.coins
	coins.add_theme_color_override("font_color", BUTTON_HOVER)
	_inventory_row.add_child(coins)
	if PlayerManager.Inventory.is_empty():
		var empty := Label.new()
		empty.text = "Inventory empty"
		empty.add_theme_color_override("font_color", BUTTON_HOVER)
		_inventory_row.add_child(empty)
		return
	# several of the same thing (stamina charges) show once, with a count
	var counts := {}
	var order: Array[String] = []
	for item: Variant in PlayerManager.Inventory:
		if not counts.has(item.name):
			order.append(item.name)
		counts[item.name] = counts.get(item.name, 0) + 1
	for item_name in order:
		var label := Label.new()
		var equipped: bool = item_name == PlayerManager.EquippedItem
		var shown: String = item_name if counts[item_name] == 1 else "%s x%d" % [item_name, counts[item_name]]
		label.text = ("[%s]" if equipped else " %s ") % shown
		label.add_theme_color_override("font_color", ACCENT_TEXT if equipped else TEXT_COLOR)
		_inventory_row.add_child(label)

## Called by the Player every frame. ratio 0-1; red while fatigued; fades
## out a moment after it's full.
func update_stamina(ratio: float, fatigued: bool, in_use: bool, enabled: bool) -> void:
	if _stamina_fill == null:
		return
	ratio = clampf(ratio, 0.0, 1.0)
	_stamina_fill.anchor_right = ratio
	_stamina_fill.offset_right = -1.0 if ratio >= 1.0 else 0.0
	_stamina_fill.color = ACCENT if fatigued else Color(0.85, 0.85, 0.85)
	if in_use:
		_stamina_hide_timer = 1.5
	_stamina_bar.set_meta("enabled", enabled)

func _on_shields_changed(count: int, used: bool) -> void:
	if _shield_hud == null:
		return
	_shield_hud.set_count(count, used)
	_shield_hide_timer = SHIELD_SHOW_TIME + (1.0 if used else 0.0)

func _fade_shields(delta: float) -> void:
	if _shield_hud == null:
		return
	_shield_hide_timer = maxf(_shield_hide_timer - delta, 0.0)
	var want := (_shield_hide_timer > 0.0 or (_inventory and _inventory.visible)) and is_instance_valid(PlayerManager.player)
	_shield_alpha = move_toward(_shield_alpha, 1.0 if want else 0.0, delta * 4.0)
	_shield_hud.modulate.a = _shield_alpha

func _fade_stamina(delta: float) -> void:
	if _stamina_bar == null:
		return
	_stamina_hide_timer = maxf(_stamina_hide_timer - delta, 0.0)
	var enabled: bool = _stamina_bar.get_meta("enabled", true)
	var target := 1.0 if _stamina_hide_timer > 0.0 and enabled and is_instance_valid(PlayerManager.player) else 0.0
	_stamina_alpha = move_toward(_stamina_alpha, target, delta * 3.0)
	_stamina_bar.modulate.a = _stamina_alpha

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HUD"
	_hud.layer = LAYER_HUD
	add_child(_hud)

	# Health: the screen's red tint and cracks (DamageOverlay.gd).
	var damage := CanvasLayer.new()
	damage.name = "DamageOverlay"
	damage.set_script(load("res://Scripts/UI/DamageOverlay.gd"))
	add_child(damage)

	# Stamina: small bar in the top-left corner, clear of the dialog box.
	_stamina_bar = Control.new()
	_stamina_bar.name = "StaminaBar"
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.offset_left = 16.0
	_stamina_bar.offset_top = 16.0
	_stamina_bar.offset_right = 136.0
	_stamina_bar.offset_bottom = 22.0
	_stamina_bar.modulate.a = 0.0
	_hud.add_child(_stamina_bar)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.15)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stamina_bar.add_child(back)
	_stamina_fill = ColorRect.new()
	_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_fill.anchor_bottom = 1.0
	_stamina_fill.offset_left = 1.0
	_stamina_fill.offset_top = 1.0
	_stamina_fill.offset_bottom = -1.0
	_stamina_bar.add_child(_stamina_fill)

	# Shields: symbols just under the stamina bar.
	_shield_hud = Control.new()
	_shield_hud.name = "Shields"
	_shield_hud.set_script(load("res://Scripts/UI/ShieldHud.gd"))
	_shield_hud.position = Vector2(16.0, 30.0)
	_shield_hud.modulate.a = 0.0
	_hud.add_child(_shield_hud)

	# Inventory: a panel across the top centre, like the dialog box.
	var top := MarginContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", 84)   # below the hint line
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(center)
	_inventory = PanelContainer.new()
	_inventory.name = "Inventory"
	_inventory.theme_type_variation = "FramePanel"
	_inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory.visible = false
	center.add_child(_inventory)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	_inventory.add_child(inner)
	var title := Label.new()
	title.text = "INVENTORY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ACCENT_TEXT)
	inner.add_child(title)
	_inventory_row = HBoxContainer.new()
	_inventory_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_inventory_row.add_theme_constant_override("separation", 10)
	inner.add_child(_inventory_row)
	var tip := Label.new()
	tip.text = "[Z/X] Switch item"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", BUTTON_HOVER)
	tip.add_theme_font_size_override("font_size", 12)
	inner.add_child(tip)

