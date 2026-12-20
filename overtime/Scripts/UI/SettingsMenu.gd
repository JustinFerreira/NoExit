##No Exit
## Overtime Studios
## Last updated 10/18/26 by Justin Ferreira
## Settings Menu Script
## - Builds its rows from SettingsManager.DEFS - nothing to edit here when
##   adding a setting.
## - Rows are copies of the slider / checkbox already in this scene, so they
##   keep the red/black folder look. Restyle those in the scene and every
##   row follows.

extends Control

const TAB_PATH := "CenterContainer/ColorRect/TabContainer"
## Where each tab's rows go (the VBoxes already in the scene).
const TAB_VBOXES := {
	"VOLUME": "VOLUME/SoundSettingsVbox",
	"VISUAL": "VISUAL/VisualSettingsVbox",
	"GAME": "GAME/GameSettingsVbox",
}
const MUTED_COLOR := Color.RED
const ACCENT := Color(0.6, 0.0156863, 0.0156863)
## Brighter red for clickable text - ACCENT is too dark to read on black.
const ACCENT_TEXT := Color("#d42020")

@onready var tabs: TabContainer = get_node(TAB_PATH)

## Templates copied from the scene's own Master Volume block and Mute box.
var _slider_template: Control
var _toggle_template: CheckBox
var _font: Font
## setting key -> the control showing it
var _widgets: Dictionary = {}
var _option_labels: Dictionary = {}
## Remap rows: [action, device, button] for each binding button.
var _bind_buttons: Array = []
## The binding waiting for a key/button press, or empty.
var _listening: Dictionary = {}


## Which device each GAME row belongs to. Rows for a device not in use are hidden
## unless "Show All Control Options" is on.
const DEVICE_OF := {
	"controls/touch_size": "touch", "controls/touch_opacity": "touch", "controls/touch_look": "touch",
	"controls/stick_look": "pad",
	"game/mouse_sensitivity": "kbm", "game/invert_y": "kbm", "game/hold_shift": "kbm",
}
var _device_rows := {"touch": [], "pad": [], "kbm": [], "binds": []}

func _ready() -> void:
	_take_templates()
	for tab in SettingsManager.TABS:
		_build_tab(tab)
	# Templates were only needed to build the rows.
	_slider_template.free()
	_toggle_template.free()
	SettingsManager.setting_changed.connect(_on_setting_changed)
	ControlsManager.bindings_changed.connect(_refresh_bindings)
	_refresh_mute_state()
	_refresh_devices()
	tabs.tab_changed.connect(func(i: int) -> void: _fit_tab_fill("tab_selected", i))
	tabs.get_tab_bar().tab_hovered.connect(func(i: int) -> void: _fit_tab_fill("tab_hovered", i))
	_fit_tab_fill.call_deferred("tab_selected", tabs.current_tab)
	# fitted while hidden it lands a tab off (no layout yet): refit when shown or laid out again
	visibility_changed.connect(func() -> void: if is_visible_in_tree(): _fit_tab_fill.call_deferred("tab_selected", tabs.current_tab))
	tabs.get_tab_bar().resized.connect(func() -> void: _fit_tab_fill.call_deferred("tab_selected", tabs.current_tab))
	Input.joy_connection_changed.connect(func(_id: int, _on: bool) -> void: _refresh_devices())
	_center()
	get_viewport().size_changed.connect(_center)
	visibility_changed.connect(_on_visibility_changed)


func _input(event: InputEvent) -> void:
	# Back closes the touch layout editor first (TouchControls handles it).
	if TouchControls.is_editing():
		return
	if not _listening.is_empty() and is_visible_in_tree():
		_listen_input(event)
		return
	if is_visible_in_tree() and _touch_scroll(event):
		get_viewport().set_input_as_handled()
		return
	if visible and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


## ---------------------------------------------------------------------
## Touch scrolling
## ---------------------------------------------------------------------
## A finger on the list comes in as a mouse click (DEVICE_ID_EMULATION). On
## its own that grabs whatever slider or button is under the finger, so
## dragging the list didn't scroll and touching a slider jumped its value.
## Here the press is held back until the finger shows what it's doing: up or
## down scrolls (and flings on release), sideways hands the press to the
## slider, and a tap without moving clicks as normal.

## Pixels the finger moves before it counts as a drag.
const DRAG_START := 8.0
## How fast a fling slows (fraction of speed kept per second).
const FLING_KEEP := 0.03

var _press: InputEventMouseButton
var _drag_mode := ""   # "" undecided, "scroll", or "pass" (to the control)
var _scroll: ScrollContainer
var _scroll_pos := 0.0
var _fling := 0.0
var _last_y := 0.0
var _replaying := false

## True if the event was used for scrolling (and shouldn't reach the controls).
func _touch_scroll(event: InputEvent) -> bool:
	if _replaying or not (event is InputEventMouse) or event.device != InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_scroll = _current_scroll()
			if not _scroll or not _scroll.get_global_rect().has_point(event.position):
				_press = null
				return false
			_press = event.duplicate()
			_drag_mode = ""
			_fling = 0.0
			_scroll_pos = _scroll.scroll_vertical
			_last_y = event.position.y
			return true
		if not _press:
			return false
		var mode := _drag_mode
		var press := _press
		_press = null
		if mode == "scroll":
			return true
		if mode == "":
			_replay(press)   # a tap: click it now, then let the release through
		return false
	if event is InputEventMouseMotion and _press:
		if _drag_mode == "":
			var moved: Vector2 = event.position - _press.position
			if absf(moved.y) > DRAG_START and absf(moved.y) >= absf(moved.x):
				_drag_mode = "scroll"
			elif absf(moved.x) > DRAG_START:
				_drag_mode = "pass"
				_replay(_press)
				return false
			else:
				return true
		if _drag_mode == "scroll":
			var dy: float = event.position.y - _last_y
			_last_y = event.position.y
			_set_scroll(_scroll_pos - dy)
			var dt := maxf(get_process_delta_time(), 0.001)
			_fling = lerpf(_fling, -dy / dt, 0.5)
			return true
	return false

func _process(delta: float) -> void:
	if _press or absf(_fling) < 5.0 or not is_instance_valid(_scroll):
		return
	_set_scroll(_scroll_pos + _fling * delta)
	_fling *= pow(FLING_KEEP, delta)

func _set_scroll(y: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	_scroll_pos = clampf(y, 0.0, maxf(bar.max_value - bar.page, 0.0))
	_scroll.scroll_vertical = int(_scroll_pos)

## Sends the held-back press to the control under it.
func _replay(press: InputEventMouseButton) -> void:
	_replaying = true
	get_viewport().push_input(press, true)
	_replaying = false

func _current_scroll() -> ScrollContainer:
	var tab := tabs.get_current_tab_control()
	if not tab or not $CenterContainer.visible:
		return null
	for child in tab.get_children():
		if child is ScrollContainer:
			return child
	return null


## Close (X) button - connected in the scene.
func _on_button_pressed() -> void:
	_close()

func _close() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	SettingsManager.save_settings()
	visible = false

func _on_visibility_changed() -> void:
	if not visible:
		SettingsManager.save_settings()
	else:
		_refresh_devices()

func _on_tab_container_tab_clicked(_tab: int) -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())


## ---------------------------------------------------------------------
## Building rows
## ---------------------------------------------------------------------

func _take_templates() -> void:
	var volume_box := tabs.get_node(TAB_VBOXES.VOLUME)
	# Copy without signal connections - the old per-slider handlers are gone.
	var flags := Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION
	_slider_template = volume_box.get_node("MasterVbox").duplicate(flags)
	_toggle_template = volume_box.get_node("MuteCheckBox").duplicate(flags)
	_font = _toggle_template.get_theme_font("font")
	# Clear the hand-made rows; they're rebuilt from SettingsManager.DEFS.
	for tab: Variant in TAB_VBOXES.values():
		for child in tabs.get_node(tab).get_children():
			child.get_parent().remove_child(child)
			child.queue_free()


func _build_tab(tab: String) -> void:
	var box: VBoxContainer = tabs.get_node(TAB_VBOXES[tab])
	box.add_theme_constant_override("separation", 6)
	_wrap_in_scroll(box)
	var top_gap := Control.new()
	top_gap.custom_minimum_size.y = 6
	box.add_child(top_gap)

	for def in SettingsManager.get_defs_for_tab(tab):
		match def.type:
			SettingsManager.Type.SLIDER:
				box.add_child(_make_slider(def))
			SettingsManager.Type.TOGGLE:
				box.add_child(_make_toggle(def))
			SettingsManager.Type.OPTION:
				box.add_child(_make_option(def))
		if DEVICE_OF.has(def.key):
			_device_rows[DEVICE_OF[def.key]].append(box.get_child(-1))

	if tab == "GAME":
		_build_bindings(box)

	var reset := _make_text_button("Reset To Defaults")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(func() -> void:
		AudioManager.play_sound(AudioManager.GetKeyPress())
		if tab == "GAME":
			ControlsManager.reset_all()
		SettingsManager.reset_tab(tab))
	box.add_child(reset)


func _make_slider(def: Dictionary) -> Control:
	var row := _slider_template.duplicate()
	# The scene's spacer above each slider is taller than needed - drop it,
	# and move the bar sprite (placed by hand, not by the layout) up to match.
	var removed := 0.0
	for child in row.get_children():
		if child is MarginContainer:
			removed = maxf(child.custom_minimum_size.y,
				child.get_theme_constant("margin_top") + child.get_theme_constant("margin_bottom"))
			removed += row.get_theme_constant("separation")
			row.remove_child(child)
			child.queue_free()
	for child in row.get_children():
		if child is Node2D:
			child.position.y -= removed
	for child in row.get_children():
		if child is Label and child.get_script() == null:
			child.text = def.label
		elif child is HSlider:
			var slider: HSlider = child
			slider.min_value = def.min
			slider.max_value = def.max
			slider.step = 1
			slider.set_value_no_signal(SettingsManager.get_value(def.key))
			slider.value_changed.connect(func(v: Variant) -> void:
				SettingsManager.set_value(def.key, v)
				AudioManager.play_sound(AudioManager.GetKeyPress()))
			_widgets[def.key] = slider
		elif child is Label:   # the number under the bar (SettingsLabel.gd)
			child.suffix = def.suffix
	return row


func _make_toggle(def: Dictionary) -> CheckBox:
	var box: CheckBox = _toggle_template.duplicate()
	box.text = def.label
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.set_pressed_no_signal(SettingsManager.get_value(def.key))
	box.toggled.connect(func(on: Variant) -> void:
		AudioManager.play_sound(AudioManager.GetKeyPress())
		SettingsManager.set_value(def.key, on))
	_widgets[def.key] = box
	return box


## "Label:  < Choice >" - click the arrows to cycle through the choices.
func _make_option(def: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override("separation", 6)
	row.add_child(_make_label(def.label + ":"))
	var left := _make_text_button("<")
	row.add_child(left)
	var value_label := _make_label("")
	value_label.custom_minimum_size.x = 150
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value_label)
	var right := _make_text_button(">")
	row.add_child(right)
	_option_labels[def.key] = value_label
	_show_option(def.key)
	var count: int = def.choices.size()
	left.pressed.connect(func() -> void:
		AudioManager.play_sound(AudioManager.GetKeyPress())
		SettingsManager.set_value(def.key, posmod(SettingsManager.get_value(def.key) - 1, count)))
	right.pressed.connect(func() -> void:
		AudioManager.play_sound(AudioManager.GetKeyPress())
		SettingsManager.set_value(def.key, posmod(SettingsManager.get_value(def.key) + 1, count)))
	return row


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 25)
	return label

func _make_text_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_color_override("font_color", ACCENT_TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	return button


## Puts a tab's VBox in a ScrollContainer at the same spot, so tabs with
## lots of settings scroll instead of running off the folder.
func _wrap_in_scroll(box: VBoxContainer) -> void:
	var tab := box.get_parent()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The built-in bar would sit on the right - hide it and use our own on
	# the left instead (mouse wheel still scrolls).
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# Fill the tab's full height, so tabs that only just fit don't scroll.
	scroll.anchor_bottom = 1.0
	scroll.offset_left = box.position.x
	scroll.offset_top = box.position.y
	scroll.offset_right = box.position.x + box.size.x
	scroll.offset_bottom = -6
	tab.remove_child(box)
	tab.add_child(scroll)
	scroll.add_child(box)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.x = 413

	# Scroll bar on the left, kept in sync with the hidden built-in one.
	var bar := VScrollBar.new()
	bar.custom_minimum_size.x = 0
	# Shorter than the list and centred beside it.
	var bar_height := 260.0
	bar.anchor_top = 0.5
	bar.anchor_bottom = 0.5
	bar.offset_left = box.position.x - 14
	bar.offset_right = box.position.x - 9
	bar.offset_top = -bar_height / 2.0 + box.position.y / 2.0
	bar.offset_bottom = bar_height / 2.0 + box.position.y / 2.0
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0, 0)
	# Same red as the folder's tabs and borders.
	var grab := StyleBoxFlat.new()
	grab.bg_color = ACCENT
	# Fixed handle length (top + bottom margin) - with page = 0 below, the
	# handle stays this size and travels the whole bar.
	grab.content_margin_top = 12
	grab.content_margin_bottom = 12
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab)
	bar.add_theme_stylebox_override("grabber_pressed", grab)
	tab.add_child(bar)

	var inner := scroll.get_v_scroll_bar()
	var sync := func() -> void:
		# Range = how far the list can actually scroll, and no "page", so
		# the top of the bar is the top of the list and the bottom of the
		# bar is the bottom of the list.
		bar.max_value = maxf(inner.max_value - inner.page, 0.0)
		bar.page = 0
		bar.set_value_no_signal(inner.value)
		# Only show it when there's something to scroll.
		bar.visible = inner.max_value - inner.page > 8.0
	inner.changed.connect(sync)
	inner.value_changed.connect(func(_v: Variant) -> void: sync.call())
	bar.value_changed.connect(func(v: Variant) -> void: scroll.scroll_vertical = int(v))


## ---------------------------------------------------------------------
## GAME tab (for now): touch layout button and remapping
## ---------------------------------------------------------------------

func _build_bindings(box: VBoxContainer) -> void:
	var edit := _make_text_button("Edit Touch Layout")
	edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit.pressed.connect(func() -> void:
		AudioManager.play_sound(AudioManager.GetKeyPress())
		# The folder is hidden while editing so the controls aren't drawn
		# over it, and comes back when the editor closes.
		var folder: Control = $CenterContainer
		folder.visible = false
		TouchControls.edit_finished.connect(func() -> void: folder.visible = true, CONNECT_ONE_SHOT)
		TouchControls.start_edit())
	box.add_child(edit)
	_device_rows.touch.append(edit)

	var hint := _make_label("Click a binding, then press the new key or button. Esc cancels.")
	hint.add_theme_font_size_override("font_size", 20)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size.x = 400
	box.add_child(hint)
	_device_rows.binds.append(hint)
	box.add_child(_binding_row("", "Keyboard/Mouse", "Controller"))
	for entry: Variant in ControlsManager.CONTROLS:
		var action: String = entry[0]
		var row := _binding_row(entry[1], "", "")
		var buttons := row.get_children().filter(func(c: Variant) -> bool: return c is Button)
		for i in 2:
			var device: String = ["kbm", "pad"][i]
			var button: Button = buttons[i]
			_bind_buttons.append([action, device, button])
			button.pressed.connect(func() -> void: _start_listen(action, device, button))
		box.add_child(row)
	_refresh_bindings()

## "Label   [binding]   [binding]". With no label it's the header row (titles, not buttons).
func _binding_row(label: String, kbm: String, pad: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_device_rows.binds.append(row)
	var name_label := _make_label(label)
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.custom_minimum_size.x = 170
	row.add_child(name_label)
	for i in 2:
		var text: String = [kbm, pad][i]
		var width: float = [200.0, 170.0][i]
		if label == "":
			var title := _make_label(text)
			title.add_theme_font_size_override("font_size", 20)
			title.custom_minimum_size.x = width
			row.add_child(title)
			_device_rows[["kbm", "pad"][i]].append(title)
			continue
		var button := _make_text_button("")
		_device_rows[["kbm", "pad"][i]].append(button)
		button.add_theme_font_size_override("font_size", 22)
		button.custom_minimum_size.x = width
		button.clip_text = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(button)
	return row

func _refresh_bindings() -> void:
	for b: Variant in _bind_buttons:
		var button: Button = b[2]
		if is_instance_valid(button):
			button.text = ControlsManager.describe(b[0], b[1])
			button.tooltip_text = button.text

func _start_listen(action: String, device: String, button: Button) -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	_refresh_bindings()
	button.text = "Press a key..." if device == "kbm" else "Press a button..."
	# Wait a frame, so the click that pressed this is not taken as the new binding.
	await get_tree().process_frame
	_listening = {"action": action, "device": device}

func _listen_input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_listening = {}
		_refresh_bindings()
		return
	if ControlsManager.accepts(event, _listening.device):
		var action: String = _listening.action
		var device: String = _listening.device
		_listening = {}
		ControlsManager.rebind(action, device, event)
		AudioManager.play_sound(AudioManager.GetKeyPress())


## ---------------------------------------------------------------------
## Keeping rows in sync
## ---------------------------------------------------------------------

## A setting changed (from this menu, Reset, or code) - update its row
## without firing its signal again.
func _on_setting_changed(key: String, value: Variant) -> void:
	var widget: Variant = _widgets.get(key)
	if widget is HSlider and widget.value != value:
		widget.set_value_no_signal(value)
		_refresh_slider_visuals(widget)
	elif widget is CheckBox and widget.button_pressed != value:
		widget.set_pressed_no_signal(value)
	if _option_labels.has(key):
		_show_option(key)
	if key == "audio/muted":
		_refresh_mute_state()
	if key == "controls/show_all" or key == "controls/touch":
		_refresh_devices()

## The folder art's tab openings, in folder_overlay.png pixels (x from, x to).
# 4 px under each solid wall (the art draws over the tabs) so rounding leaves no black sliver
const TAB_OPENINGS := [[356, 556], [560, 760], [764, 904]]

## A tab's box doesn't line up with the opening drawn for it in the folder art,
## so its red fill would spill past or fall short of the outline. Transparent
## side borders and expand margins fit the fill to the opening without
## changing the tab's size or text position.
func _fit_tab_fill(style_name: String, i: int) -> void:
	var style := tabs.get_theme_stylebox(style_name) as StyleBoxFlat
	var overlay: Sprite2D = $CenterContainer/ColorRect/Folder_Overlay
	if style == null or i < 0 or i >= TAB_OPENINGS.size():
		return
	var bar := tabs.get_tab_bar()
	var rect := bar.get_tab_rect(i)
	var to_bar := bar.get_global_transform().affine_inverse() * overlay.get_global_transform()
	var half: float = overlay.texture.get_width() / 2.0
	var left: float = (to_bar * Vector2(TAB_OPENINGS[i][0] - half, 0)).x
	var right: float = (to_bar * Vector2(TAB_OPENINGS[i][1] - half, 0)).x
	# Positive: trim inside the tab with a border. Negative: grow past it.
	var trim_l: float = left - rect.position.x
	var trim_r: float = rect.end.x - right
	style.border_width_left = maxi(0, roundi(trim_l))
	style.border_width_right = maxi(0, roundi(trim_r))
	style.expand_margin_left = maxf(0.0, -trim_l)
	style.expand_margin_right = maxf(0.0, -trim_r)

## Shows only the GAME rows for the devices this player has: touch when touch is
## in use, controller when one is plugged in, keyboard/mouse unless on a phone.
func _refresh_devices() -> void:
	var all: bool = SettingsManager.get_value("controls/show_all")
	var shown := {
		"touch": all or TouchControls.in_use(),
		"pad": all or not Input.get_connected_joypads().is_empty(),
		"kbm": all or not OS.has_feature("mobile"),
	}
	shown.binds = shown.pad or shown.kbm
	for device: String in _device_rows:
		for node: Control in _device_rows[device]:
			if is_instance_valid(node):
				node.visible = shown[device]

## The bar sprite and number listen to value_changed, which
## set_value_no_signal skips - poke them directly.
func _refresh_slider_visuals(slider: HSlider) -> void:
	for sibling in slider.get_parent().get_children():
		if sibling.has_method("update_sprite"):
			sibling.update_sprite(slider.value)
		elif sibling.has_method("update_text"):
			sibling.update_text(slider.value)

func _show_option(key: String) -> void:
	var def: Dictionary = SettingsManager._defs_by_key[key]
	_option_labels[key].text = def.choices[SettingsManager.get_value(key)]

## Muted: volume sliders locked and the Mute box red (also right on open).
func _refresh_mute_state() -> void:
	var muted: bool = SettingsManager.get_value("audio/muted")
	for key: Variant in ["audio/master_volume", "audio/music_volume", "audio/sfx_volume"]:
		if _widgets.has(key):
			_widgets[key].editable = not muted
	var mute_box: Variant = _widgets.get("audio/muted")
	if mute_box:
		if muted:
			mute_box.add_theme_color_override("font_color", MUTED_COLOR)
		else:
			mute_box.remove_theme_color_override("font_color")


## Keep the folder centered on wide windows.
func _center() -> void:
	var view := get_viewport_rect().size
	var shown := size * scale
	position = ((view - shown) / 2.0).floor()
