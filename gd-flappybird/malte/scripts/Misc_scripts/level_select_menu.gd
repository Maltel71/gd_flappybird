# level_select_menu.gd
@tool
extends Control

## Level select that builds its own buttons from the lists below.
## To add a student's level: add one entry to `level_scenes` in the Inspector.
## Optionally add matching entries to `level_names` (button label) and
## `level_thumbnails` (preview image). Entries are matched by index, so
## element 0 of each array belongs to the same level.
##
## Assign `level_button_scene` to your panel scene (LevelButton_Control.tscn).
## If it's left empty, plain Buttons are used as a fallback.
##
## Expected scene tree (node names are case-sensitive):
##   LevelSelectMenu      (Control, this script)
##   ├── Panel
##   │   └── ScrollContainer
##   │       └── MarginContainer
##   │           └── GridContainer
##   ├── VBoxContainer
##   │   └── MainMenuButton
##   └── AudioStreamPlayer

## The panel scene instantiated once per level. Root should use level_button.gd.
@export var level_button_scene: PackedScene:
	set(value):
		level_button_scene = value
		_queue_editor_preview()

@export_file("*.tscn") var level_scenes: Array[String] = []:
	set(value):
		level_scenes = value
		_queue_editor_preview()

@export var level_names: Array[String] = []:
	set(value):
		level_names = value
		_queue_editor_preview()

## One thumbnail per level, in the same order as `level_scenes`.
@export var level_thumbnails: Array[Texture2D] = []:
	set(value):
		level_thumbnails = value
		_queue_editor_preview()

@export_group("Grid Layout")

## How many panels per row. 0 leaves the GridContainer's own setting alone.
@export_range(1, 8) var grid_columns: int = 7:
	set(value):
		grid_columns = value
		_queue_editor_preview()

## Stretch the GridContainer to fill the Panel (minus Grid Margin).
## Turn off if you want to position the GridContainer by hand.
## How many rows fit before you have to scroll. Buttons shrink to fit
## Grid Columns across and this many rows down, keeping their shape.
@export_range(1, 8) var visible_rows: int = 5:
	set(value):
		visible_rows = value
		_queue_editor_preview()

## Height divided by width of one level button (the panel art is 360 x 260).
@export_range(0.3, 2.0, 0.01) var button_aspect: float = 0.72:
	set(value):
		button_aspect = value
		_queue_editor_preview()

## Width of the scroll bar on the right, in pixels.
@export var scrollbar_width: int = 16:
	set(value):
		scrollbar_width = value
		_queue_editor_preview()

## Extra room around the buttons inside the scroll area, so the hover
## grow + tilt isn't cut off at the edges.
@export var hover_padding: int = 16:
	set(value):
		hover_padding = value
		_queue_editor_preview()

## Size and place the scroll area inside the Panel automatically.
## Turn off if you want to position the ScrollContainer by hand.
@export var fit_grid_to_panel: bool = true:
	set(value):
		fit_grid_to_panel = value
		_queue_editor_preview()

## Empty space between the Panel edge and the level buttons, in pixels.
@export var grid_margin: int = 40:
	set(value):
		grid_margin = value
		_queue_editor_preview()

## Gap between level buttons, in pixels.
@export var grid_spacing: int = 24:
	set(value):
		grid_spacing = value
		_queue_editor_preview()

@export_group("")

@export var hover_sound: AudioStream
@export_range(-80, 24) var hover_volume: float = 0.0

## Set this to the bus name that actually exists in this project.
## Leave empty to use the default Master bus.
@export var sfx_bus: String = "sfx"

@export_file("*.tscn") var main_menu_scene: String = "uid://1tgo7xcytvyx"  # start_menu.tscn

var _first_entry: Control = null
var _preview_queued: bool = false

@onready var main_menu_button: Button = $VBoxContainer/MainMenuButton
@onready var panel: Control = $Panel
@onready var scroll_container: ScrollContainer = $Panel/ScrollContainer
@onready var grid_padding: MarginContainer = $Panel/ScrollContainer/MarginContainer
@onready var grid_container: GridContainer = $Panel/ScrollContainer/MarginContainer/GridContainer

var _cell_size: Vector2 = Vector2(360, 260)
@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer


func _ready() -> void:
	# In the editor: just draw the buttons so you can see the layout.
	# The preview panels have no owner, so they are never saved into the scene.
	if not panel.resized.is_connected(_on_panel_resized):
		panel.resized.connect(_on_panel_resized)

	if Engine.is_editor_hint():
		_build_level_buttons()
		return

	process_mode = Node.PROCESS_MODE_ALWAYS

	_setup_audio()

	main_menu_button.pressed.connect(_on_main_menu_pressed)
	main_menu_button.mouse_entered.connect(_on_button_hover)

	_build_level_buttons()


## Rebuilds the editor preview (once per frame at most) when a setting changes.
func _queue_editor_preview() -> void:
	if not Engine.is_editor_hint() or not is_node_ready() or _preview_queued:
		return
	_preview_queued = true
	_rebuild_editor_preview.call_deferred()


func _rebuild_editor_preview() -> void:
	_preview_queued = false
	if is_inside_tree():
		_build_level_buttons()


func _setup_audio() -> void:
	if audio_player == null:
		return
	if sfx_bus == "":
		return
	if AudioServer.get_bus_index(sfx_bus) == -1:
		push_warning("Audio bus '%s' does not exist. Falling back to Master." % sfx_bus)
		return
	audio_player.bus = sfx_bus


func _build_level_buttons() -> void:
	# Clear anything placed in the grid by hand, so the list is the only source of truth.
	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.queue_free()

	_layout_grid()

	var first_entry: Control = null

	for i in level_scenes.size():
		var path: String = level_scenes[i]
		var is_valid: bool = path != "" and ResourceLoader.exists(path)

		if not is_valid and not Engine.is_editor_hint():
			push_warning("Level select: scene not found at '%s' (index %d)." % [path, i])

		var entry: Control = _make_entry(i, path, is_valid)
		_apply_cell_size(entry)
		grid_container.add_child(entry)

		if first_entry == null and is_valid:
			first_entry = entry

	# Nothing is focused at startup, so no panel looks selected before the
	# player does anything. The first arrow/controller press focuses this one.
	_first_entry = first_entry


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _first_entry == null:
		return
	if get_viewport().gui_get_focus_owner() != null:
		return  # something already has focus; normal navigation takes over

	var nav_pressed: bool = (
		event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")
		or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")
		or event.is_action_pressed("ui_focus_next")
	)
	if not nav_pressed:
		return

	if _first_entry.has_method("grab_button_focus"):
		_first_entry.call("grab_button_focus")
	else:
		_first_entry.grab_focus()
	get_viewport().set_input_as_handled()


func _on_panel_resized() -> void:
	_layout_grid()
	for child in grid_container.get_children():
		_apply_cell_size(child)


func _layout_grid() -> void:
	grid_container.columns = grid_columns
	grid_container.add_theme_constant_override("h_separation", grid_spacing)
	grid_container.add_theme_constant_override("v_separation", grid_spacing)
	grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		grid_padding.add_theme_constant_override(side, hover_padding)
	grid_padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll_container.follow_focus = true  # arrow keys / controller scroll to the selected level
	scroll_container.get_v_scroll_bar().custom_minimum_size.x = scrollbar_width

	# Biggest button size that fits Grid Columns across and Visible Rows down.
	var cols: int = grid_columns
	var rows: int = visible_rows
	var room: Vector2 = panel.size - Vector2.ONE * (grid_margin * 2 + hover_padding * 2)
	room.x -= scrollbar_width
	var cell_w: float = (room.x - grid_spacing * (cols - 1)) / cols
	var cell_h: float = (room.y - grid_spacing * (rows - 1)) / rows
	if cell_w * button_aspect <= cell_h:
		cell_h = cell_w * button_aspect
	else:
		cell_w = cell_h / button_aspect
	_cell_size = Vector2(maxf(floorf(cell_w), 40.0), maxf(floorf(cell_h), 30.0))

	if not fit_grid_to_panel:
		return

	# Scroll area exactly Visible Rows tall, centred in the Panel.
	var area := Vector2(
		_cell_size.x * cols + grid_spacing * (cols - 1) + hover_padding * 2 + scrollbar_width,
		_cell_size.y * rows + grid_spacing * (rows - 1) + hover_padding * 2)
	scroll_container.set_anchors_preset(Control.PRESET_CENTER)
	scroll_container.offset_left = -floorf(area.x / 2.0)
	scroll_container.offset_right = ceilf(area.x / 2.0)
	scroll_container.offset_top = -floorf(area.y / 2.0)
	scroll_container.offset_bottom = ceilf(area.y / 2.0)


## Shrinks one level button (and its text) to the current cell size.
func _apply_cell_size(entry: Control) -> void:
	var k: float = _cell_size.x / 360.0  # 360 = the button's original width
	if entry.get("panel_min_size") != null:
		_set_if_present(entry, "expand_to_fill", false)
		_set_if_present(entry, "thumbnail_margin", int(round(20 * k)))
		_set_if_present(entry, "title_height", int(round(56 * k)))
		_set_if_present(entry, "title_font_size", maxi(12, int(round(36 * k))))
		_set_if_present(entry, "title_outline_size", maxi(2, int(round(8 * k))))
		_set_if_present(entry, "panel_min_size", _cell_size)
	else:
		entry.custom_minimum_size = _cell_size
		entry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		entry.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _make_entry(index: int, path: String, is_valid: bool) -> Control:
	if level_button_scene == null:
		return _make_plain_button(index, path, is_valid)

	var panel: Control = level_button_scene.instantiate() as Control
	if panel == null:
		push_error("level_button_scene root must be a Control.")
		return _make_plain_button(index, path, is_valid)

	# Set properties directly so this still works if you use your own script,
	# as long as the property names match.
	_set_if_present(panel, "title", _label_for(index, path))
	_set_if_present(panel, "thumbnail", _thumbnail_for(index))
	_set_if_present(panel, "disabled", not is_valid)

	if Engine.is_editor_hint():
		return panel  # preview only: no clicks or sounds in the editor

	if not is_valid:
		if panel.has_method("set_tooltip"):
			panel.call("set_tooltip", "Missing scene: %s" % path)
		else:
			panel.tooltip_text = "Missing scene: %s" % path
	elif panel.has_signal("pressed"):
		panel.connect("pressed", _on_level_pressed.bind(path))

	if is_valid and panel.has_signal("hovered"):
		panel.connect("hovered", _on_button_hover)

	return panel


func _make_plain_button(index: int, path: String, is_valid: bool) -> Button:
	var btn := Button.new()
	btn.text = _label_for(index, path)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var tex: Texture2D = _thumbnail_for(index)
	if tex != null:
		btn.icon = tex
		btn.expand_icon = true
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP

	if not is_valid:
		btn.disabled = true
		btn.tooltip_text = "Missing scene: %s" % path
	elif Engine.is_editor_hint():
		pass  # preview only: no clicks or sounds in the editor
	else:
		btn.pressed.connect(_on_level_pressed.bind(path))
		btn.mouse_entered.connect(_on_button_hover)

	return btn


func _set_if_present(node: Node, property: String, value: Variant) -> void:
	for prop in node.get_property_list():
		if prop.name == property:
			node.set(property, value)
			return


## The button title is exactly what you typed in Level Names.
## Left empty (or no entry), the button simply has no title.
func _label_for(index: int, _path: String) -> String:
	if index < level_names.size():
		return level_names[index]
	return ""


func _thumbnail_for(index: int) -> Texture2D:
	if index < level_thumbnails.size():
		return level_thumbnails[index]
	return null


func _on_level_pressed(path: String) -> void:
	# If you use a MusicManager autoload, stop the menu music here, e.g.
	# MusicManager.stop_music()
	get_tree().change_scene_to_file(path)


const START_MENU_UID := "uid://1tgo7xcytvyx"
const START_MENU_PATH := "res://malte/scenes/malte_menus/start_menu.tscn"


func _on_main_menu_pressed() -> void:
	# Try the Inspector value first, then fall back to the known start menu,
	# so an old or wrong path in the Inspector can't break the Back button.
	for candidate in [main_menu_scene, START_MENU_UID, START_MENU_PATH]:
		if candidate != "" and ResourceLoader.exists(candidate):
			if candidate != main_menu_scene:
				push_warning("Main Menu Scene '%s' not found, using %s instead." % [main_menu_scene, candidate])
			var err := get_tree().change_scene_to_file(candidate)
			if err == OK:
				return
			push_error("Could not open '%s' (error %d)." % [candidate, err])
	push_error("Back button: could not find the start menu scene. Main Menu Scene is '%s'." % main_menu_scene)


func _on_button_hover() -> void:
	if hover_sound and audio_player:
		audio_player.stream = hover_sound
		audio_player.volume_db = hover_volume
		audio_player.play()
