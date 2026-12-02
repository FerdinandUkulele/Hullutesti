class_name Hud
extends CanvasLayer
## On-screen info: money, cargo delivered, the current objective, interaction prompts
## (which switch between keyboard and gamepad labels automatically) and short messages.

var money_label: Label
var cargo_label: Label
var objective_label: Label
var prompt_label: Label
var message_label: Label
var controls_panel: PanelContainer
var controls_label: Label
var crosshair: ColorRect
var _msg_time := 0.0
var _shown_money := 0.0


func _ready() -> void:
	add_to_group("hud")
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := VBoxContainer.new()
	top.position = Vector2(28, 22)
	root.add_child(top)
	money_label = _label(34, Color(1.0, 0.88, 0.45))
	top.add_child(money_label)
	cargo_label = _label(20, Color(0.92, 0.95, 0.85))
	top.add_child(cargo_label)
	objective_label = _label(18, Color(0.8, 0.86, 0.78))
	objective_label.text = "Find cargo around the bayou and ship it to the HARBOR MARKET (look for the beam of light)."
	objective_label.custom_minimum_size.x = 520
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(objective_label)

	prompt_label = _label(24, Color.WHITE)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_top = -170
	prompt_label.offset_bottom = -90
	prompt_label.offset_left = -500
	prompt_label.offset_right = 500
	root.add_child(prompt_label)

	message_label = _label(26, Color(1.0, 0.95, 0.75))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	message_label.offset_top = 90
	message_label.offset_bottom = 190
	message_label.offset_left = -560
	message_label.offset_right = 560
	root.add_child(message_label)

	crosshair = ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.75)
	crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -2
	crosshair.offset_top = -2
	crosshair.offset_right = 2
	crosshair.offset_bottom = 2
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	controls_panel = PanelContainer.new()
	controls_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	controls_panel.offset_left = -470
	controls_panel.offset_top = 20
	controls_panel.offset_right = -20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.06, 0.72)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	controls_panel.add_theme_stylebox_override("panel", sb)
	controls_label = _label(16, Color(0.9, 0.93, 0.88))
	controls_panel.add_child(controls_label)
	root.add_child(controls_panel)

	GameState.money_changed.connect(func(_t, _d, _r): _refresh())
	GameState.message.connect(show_message)
	Controls.device_changed.connect(func(_p): _refresh_controls())
	_refresh()
	_refresh_controls()
	# show the controls for the first few seconds, then F1 toggles them
	get_tree().create_timer(12.0).timeout.connect(func(): controls_panel.visible = false)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("show_controls"):
		controls_panel.visible = not controls_panel.visible


func _refresh() -> void:
	cargo_label.text = "Cargo delivered: %d / %d" % [GameState.delivered_count(), GameState.total_cargo]


func _refresh_controls() -> void:
	var L := func(a): return Controls.label(a)
	controls_label.text = "\n".join([
		"ON FOOT",
		"  %s move   %s look   %s jump   %s sprint" % [L.call("move"), L.call("look"), L.call("jump"), L.call("sprint")],
		"  %s use / board   %s pick up / drop   %s throw" % [L.call("interact"), L.call("grab"), L.call("throw")],
		"BOAT",
		"  %s throttle   %s steer   %s camera   %s leave" % [L.call("throttle"), L.call("steer"), L.call("camera_toggle"), L.call("exit_vehicle")],
		"WINCH",
		"  %s swing   %s hook   %s grab / release" % [L.call("swing"), L.call("hook"), L.call("grab")],
		"%s pause    [F1] show / hide this" % L.call("pause"),
	])


func set_prompt(text: String) -> void:
	prompt_label.text = text


func set_crosshair(on: bool) -> void:
	crosshair.visible = on


func show_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	_msg_time = 4.5


func _process(delta: float) -> void:
	_shown_money = move_toward(_shown_money, GameState.money, maxf(20.0, absf(GameState.money - _shown_money) * 4.0) * delta)
	money_label.text = "Money $%d" % int(round(_shown_money))
	if _msg_time > 0.0:
		_msg_time -= delta
		if _msg_time < 1.0:
			message_label.modulate.a = maxf(0.0, _msg_time)
