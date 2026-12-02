class_name PauseMenu
extends CanvasLayer
## Esc / Start: pause. Works with mouse, keyboard arrows and gamepad (A to choose, B to resume).

var panel: Control
var first_button: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = ColorRect.new()
	(panel as ColorRect).color = Color(0, 0, 0, 0.55)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -170
	box.offset_right = 170
	box.offset_top = -150
	box.offset_bottom = 150
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	box.add_child(title)
	first_button = _button(box, "Resume", resume)
	_button(box, "Show controls (F1)", _show_controls)
	_button(box, "Main menu", _to_main_menu)
	_button(box, "Quit", _quit)
	panel.visible = false


func _show_controls() -> void:
	resume()
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.controls_panel.visible = true


func _to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _quit() -> void:
	get_tree().quit()


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 54)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if panel.visible:
			resume()
		else:
			pause()
	elif panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume()


func pause() -> void:
	panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	first_button.grab_focus()


func resume() -> void:
	panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	# pause automatically when the window loses focus
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not panel.visible and is_inside_tree():
		pause()
