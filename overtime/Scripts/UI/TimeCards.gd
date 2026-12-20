## No Exit
## Overtime Studios
## Time Cards
## - The save slots, drawn as time cards (SaveManager). Two ways to show them:
##     TimeCards.menu()   - all three, in the main menu: carry on or start over
##     TimeCards.clock()  - the one being played, at the time clock: clock out
## - Starting over on a card that has something on it asks first (the button
##   turns into "Erase?" and needs a second press).

extends Control

signal story_continued(slot: int)
signal story_started(slot: int)
signal rogue_continued(slot: int)
signal rogue_started(slot: int)
signal clocked_out
signal closed
signal left_to_menu

const CARD := Color(0.8, 0.74, 0.58)
const INK := Color(0.13, 0.1, 0.09)
const CARD_WIDTH := 192.0
## Tall enough for a thumb.
const BUTTON_HEIGHT := 32.0

var _at_clock := false
var _row: HBoxContainer
## Printed on the card in place of "Clock out" once it's been punched.
var _stamp := ""
## The "Erase?" button waiting for its second press.
var _asking: Button

static func menu() -> Control:
	return new()

static func clock() -> Control:
	var cards := new()
	cards._at_clock = true
	return cards

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.6)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dark)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	column.add_child(_row)
	var below := HBoxContainer.new()
	below.alignment = BoxContainer.ALIGNMENT_CENTER
	below.add_theme_constant_override("separation", 30)
	column.add_child(below)
	below.add_child(_button("Keep working" if _at_clock else "Back", closed.emit, UiManager.TEXT_COLOR, 20))
	if _at_clock:
		below.add_child(_button("Main menu", left_to_menu.emit, UiManager.TEXT_COLOR, 20))
	refresh()

## Draws the cards again from what's saved.
func refresh() -> void:
	_asking = null
	for old in _row.get_children():
		old.queue_free()
	for n in range(1, SaveManager.SLOTS + 1):
		if not _at_clock or n == SaveManager.slot:
			_row.add_child(_card(n))

func stamp(text: String) -> void:
	_stamp = text
	refresh()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()

func _card(n: int) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = CARD_WIDTH
	var paper := StyleBoxFlat.new()
	paper.bg_color = CARD
	paper.set_content_margin_all(10)
	paper.corner_detail = 1   # a cut corner, like the real thing
	paper.corner_radius_top_left = 14
	panel.add_theme_stylebox_override("panel", paper)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 3)
	panel.add_child(lines)
	_label(lines, "TIME CARD %d" % n, 20, UiManager.TITLE_COLOR).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var data := SaveManager.read(n)
	var secs := int(SaveManager.played if _at_clock else data.get("played", 0.0))
	_label(lines, "Played: %dh %02dm %02ds" % [secs / 3600, secs / 60 % 60, secs % 60], 14).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _at_clock:
		var rogue := RogueRun.active
		_section(lines, "ROGUE MODE" if rogue else "STORY", _rogue_lines(data) if rogue else _story_lines(data))
		if _stamp != "":
			var stamped := _label(lines, _stamp, 20, UiManager.ACCENT_TEXT)
			stamped.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stamped.custom_minimum_size.y = BUTTON_HEIGHT
		elif SaveManager.saving:
			lines.add_child(_button("Clock out", clocked_out.emit, UiManager.TITLE_COLOR, 20))
		else:
			_label(lines, "This shift isn't saved.", 14)
		return panel
	_section(lines, "STORY", _story_lines(data))
	_choices(lines, SaveManager.can_continue(n, "story"), not data.get("story", {}).is_empty(),
			story_continued.emit.bind(n), story_started.emit.bind(n))
	_section(lines, "ROGUE MODE", _rogue_lines(data))
	_choices(lines, SaveManager.can_continue(n, "rogue"), SaveManager.can_continue(n, "rogue"),
			rogue_continued.emit.bind(n), rogue_started.emit.bind(n))
	return panel

## Always three lines, so the cards line up.
func _section(lines: Control, title: String, text: Array[String]) -> void:
	var rule := ColorRect.new()
	rule.color = INK
	rule.custom_minimum_size.y = 1
	lines.add_child(rule)
	_label(lines, title, 16)
	for i in 3:
		_label(lines, text[i] if i < text.size() else "", 14)

func _story_lines(data: Dictionary) -> Array[String]:
	var story: Dictionary = data.get("story", {})
	if story.is_empty():
		return ["Not started"]
	var first := "Finished" if story.has("finished") else _place(story)
	return [first, "Deaths: %d" % int(story.get("deaths", 0)), _time(story)]

func _rogue_lines(data: Dictionary) -> Array[String]:
	var rogue: Dictionary = data.get("rogue", {})
	var best := "Best: %d" % int(rogue.get("best_rounds", 0))
	if not rogue.has("run"):
		return ["No run going", best]
	return ["Round %d, %s" % [int(rogue.run.get("round", 1)), _place(rogue.run)], best, _time(rogue.run)]

func _place(game: Dictionary) -> String:
	if game.level == SaveManager.OPENING:
		return "The garage, before"
	return "Garage" if game.level == SaveManager.GARAGE else "Office"

func _time(game: Dictionary) -> String:
	var bias: int = Time.get_time_zone_from_system().bias * 60
	var t := Time.get_datetime_dict_from_unix_time(int(game.get("saved_at", 0.0)) + bias)
	return "%02d/%02d  %d:%02d %s" % [t.month, t.day, posmod(t.hour - 1, 12) + 1, t.minute, "PM" if t.hour >= 12 else "AM"]

func _choices(lines: Control, can_continue: bool, ask: bool, carry_on: Callable, start: Callable) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	lines.add_child(row)
	if can_continue:
		row.add_child(_button("Continue", carry_on, UiManager.TITLE_COLOR))
	var fresh := _button("New", Callable(), INK)
	fresh.pressed.connect(func() -> void:
		if ask and _asking != fresh:
			if _asking:
				_asking.text = "New"
			_asking = fresh
			fresh.text = "Erase?"
			return
		start.call())
	row.add_child(fresh)

func _label(parent: Control, text: String, size_px: int, color := INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", load(UiManager.FONT_PATH))
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(text: String, pressed: Callable, color: Color, size_px := 16) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(62, BUTTON_HEIGHT)
	button.add_theme_font_override("font", load(UiManager.FONT_PATH))
	button.add_theme_font_size_override("font_size", size_px)
	for state: String in ["font_color", "font_focus_color"]:
		button.add_theme_color_override(state, color)
	button.add_theme_color_override("font_hover_color", UiManager.BUTTON_HOVER)
	button.add_theme_color_override("font_pressed_color", Color(0.85, 0.02, 0.02))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(func() -> void: AudioManager.play_sound(AudioManager.GetKeyPress()))
	if pressed.is_valid():
		button.pressed.connect(pressed)
	return button
