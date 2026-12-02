extends Control
## Title screen. Uses the original hand-drawn "NewGame" and "Quit" buttons and the
## menu music from the 2019 demo. Works with mouse, keyboard and gamepad.

var music: AudioStreamPlayer
var buttons: Array[TextureButton] = []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.24, 0.18))
	grad.set_color(1, Color(0.03, 0.06, 0.05))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.offset_left = -420
	col.offset_right = 420
	col.offset_top = -330
	col.offset_bottom = 330
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	add_child(col)

	var title := Label.new()
	title.text = "Big Bayou Boat"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 86)
	title.add_theme_color_override("font_color", Color(0.98, 0.9, 0.66))
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	title.add_theme_constant_override("outline_size", 14)
	col.add_child(title)

	var sub := Label.new()
	sub.text = "Haul cargo through the bayou on an old paddle steamer"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.78, 0.85, 0.74))
	col.add_child(sub)

	col.add_child(_spacer(30))
	buttons.append(_image_button(col, "res://assets/ui/NewGame.png", 430, _on_new_game))
	buttons.append(_image_button(col, "res://assets/ui/Quit.png", 220, _on_quit))

	col.add_child(_spacer(20))
	var hint := Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.7, 0.76, 0.68))
	hint.text = "Keyboard & mouse or an Xbox-style controller.  Press F1 in game for controls."
	col.add_child(hint)

	music = AudioStreamPlayer.new()
	music.stream = WorldBuilder.load_loop("res://assets/audio/Iloinen_musiikki.ogg")
	music.volume_db = -6.0
	add_child(music)
	music.play()

	buttons[0].grab_focus()


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


func _image_button(parent: Control, path: String, width: float, cb: Callable) -> TextureButton:
	var tex: Texture2D = load(path)
	var b := TextureButton.new()
	b.texture_normal = tex
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(width, width * tex.get_height() / tex.get_width())
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	b.focus_entered.connect(_highlight.bind(b, true))
	b.focus_exited.connect(_highlight.bind(b, false))
	b.mouse_entered.connect(b.grab_focus)
	b.pivot_offset = b.custom_minimum_size * 0.5
	parent.add_child(b)
	return b


func _highlight(b: TextureButton, on: bool) -> void:
	b.modulate = Color(1.0, 0.85, 0.45) if on else Color(1, 1, 1)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * (1.08 if on else 1.0), 0.12)


func _on_new_game() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _on_quit() -> void:
	get_tree().quit()
