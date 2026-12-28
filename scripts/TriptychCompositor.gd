extends CanvasLayer

# ANG LEE'S "HULK" (2003) LIVE 3-PANEL COMIC-BOOK TRIPTYCH COMPOSITOR!
# Uses 3 live SubViewports sharing the active 3D World3D + custom comic_triptych.gdshader
# to slice the real-time 3D scene into 3 angled graphic-novel panels with ink gutters,
# diagonal lens-flare slash pop, halftone shadows, and 3 distinct era color grades!

signal triptych_finished(triptych_id: String)

var root_ctrl: Control
var panels: Array[Dictionary] = []
var caption_box: PanelContainer
var lbl_eyebrow: Label
var lbl_title: Label
var lbl_narration: Label
var btn_continue: Button

var _active_id: String = ""
var _active_style: String = "temporal"
var _anim_t: float = 0.0
var _active: bool = false
var _focus_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	layer = 20
	visible = false

	root_ctrl = Control.new()
	add_child(root_ctrl)
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Dark graphic-novel ink gutter backdrop
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.035, 0.88)
	root_ctrl.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shader := load("res://shaders/comic_triptych.gdshader")
	var panel_specs := [
		{"anchor_l": 0.02, "anchor_r": 0.335, "mode": 0, "slant": 0.065, "border": Color(0.75, 0.90, 1.0)},
		{"anchor_l": 0.34, "anchor_r": 0.66,  "mode": 1, "slant": 0.0,   "border": Color(0.94, 0.72, 0.43)},
		{"anchor_l": 0.665,"anchor_r": 0.98,  "mode": 2, "slant": -0.065,"border": Color(0.92, 0.56, 0.28)},
	]

	for i in range(3):
		var spec: Dictionary = panel_specs[i]
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.anchor_left = spec["anchor_l"]
		svc.anchor_right = spec["anchor_r"]
		svc.anchor_top = 0.06
		svc.anchor_bottom = 0.75
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("panel_mode", spec["mode"])
		sm.set_shader_parameter("slant", spec["slant"])
		sm.set_shader_parameter("border_color", spec["border"])
		sm.set_shader_parameter("slice_reveal", 0.0)
		sm.set_shader_parameter("slash_flash", 1.0)
		svc.material = sm
		root_ctrl.add_child(svc)

		var sv := SubViewport.new()
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		sv.msaa_3d = Viewport.MSAA_DISABLED
		sv.use_occlusion_culling = false
		svc.add_child(sv)

		var cam := Camera3D.new()
		cam.fov = 50.0 if i == 1 else 60.0
		cam.near = 0.08
		cam.far = 260.0
		sv.add_child(cam)

		panels.append({"container": svc, "viewport": sv, "cam": cam, "mat": sm, "base_offset": i})

	# Clean Graphic-Novel Caption Strip across the bottom
	caption_box = PanelContainer.new()
	caption_box.anchor_left = 0.05
	caption_box.anchor_right = 0.95
	caption_box.anchor_top = 0.77
	caption_box.anchor_bottom = 0.95
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.94)
	style.border_color = Color(0.94, 0.72, 0.43, 0.80)
	style.set_border_width_all(2)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	caption_box.add_theme_stylebox_override("panel", style)
	root_ctrl.add_child(caption_box)

	var hbox := HBoxContainer.new()
	caption_box.add_child(hbox)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(vbox)

	lbl_eyebrow = Label.new()
	lbl_eyebrow.text = ""
	lbl_eyebrow.modulate = Color(0.94, 0.72, 0.43)
	lbl_eyebrow.add_theme_font_size_override("font_size", 12)
	vbox.add_child(lbl_eyebrow)

	lbl_title = Label.new()
	lbl_title.text = ""
	lbl_title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(lbl_title)

	lbl_narration = Label.new()
	lbl_narration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_narration.add_theme_font_size_override("font_size", 15)
	lbl_narration.modulate = Color(0.90, 0.88, 0.84)
	vbox.add_child(lbl_narration)

	btn_continue = Button.new()
	btn_continue.text = "  CONTINUE [SPACE / CLICK]  "
	btn_continue.custom_minimum_size = Vector2(230, 48)
	btn_continue.pressed.connect(close_triptych)
	hbox.add_child(btn_continue)

func play_triptych(triptych_id: String, focus_target: Vector3, title: String, subtitle: String, narration: String, style_mode: String = "temporal") -> void:
	_active_id = triptych_id
	_active_style = style_mode
	_focus_pos = focus_target
	_anim_t = 0.0
	_active = true
	GameState.triptych_active = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	lbl_eyebrow.text = subtitle
	lbl_title.text = title
	lbl_narration.text = narration

	# Share the live 3D World3D across all 3 SubViewports & slow-mo the engine!
	var main_world := get_viewport().world_3d
	for i in range(panels.size()):
		var p: Dictionary = panels[i]
		var sv: SubViewport = p["viewport"]
		var sm: ShaderMaterial = p["mat"]
		sv.world_3d = main_world
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if style_mode == "clue":
			# Cohesive high-contrast graphic-novel noir clue burst (non-temporal!)
			sm.set_shader_parameter("panel_mode", 1)
			sm.set_shader_parameter("border_color", Color(0.94, 0.72, 0.43) if i == 1 else Color(0.58, 0.76, 0.90))
		else:
			# Temporal 3-era split (Past / Present / Drift)
			sm.set_shader_parameter("panel_mode", i)
			var bcol := Color(0.75, 0.90, 1.0) if i == 0 else (Color(0.94, 0.72, 0.43) if i == 1 else Color(0.92, 0.56, 0.28))
			sm.set_shader_parameter("border_color", bcol)
		sm.set_shader_parameter("slice_reveal", 0.0)
		sm.set_shader_parameter("slash_flash", 1.0)

	Engine.time_scale = 0.10 # Dramatic Matrix / Ang Lee Hulk slow-motion!
	visible = true

func close_triptych() -> void:
	if not _active:
		return
	_active = false
	visible = false
	Engine.time_scale = 1.0
	GameState.triptych_active = false
	for p in panels:
		(p["viewport"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	triptych_finished.emit(_active_id)

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		close_triptych()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	_anim_t += real_dt

	var stagger := 0.09 if _active_style == "clue" else 0.14
	var dur := 0.24 if _active_style == "clue" else 0.34

	for i in range(3):
		var p: Dictionary = panels[i]
		var delay := float(i) * stagger
		var rev := clampf((_anim_t - delay) / dur, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - rev, 3.0)
		var flash := clampf(1.0 - (_anim_t - delay) / 0.42, 0.0, 1.0)
		var sm: ShaderMaterial = p["mat"]
		sm.set_shader_parameter("slice_reveal", eased)
		sm.set_shader_parameter("slash_flash", flash)

		var cam: Camera3D = p["cam"]
		var drift := sin(_anim_t * 0.48 + float(i) * 1.4) * 0.28
		if _active_style == "clue":
			# Punchy 3-angle graphic-novel clue burst: Tight Macro / Wide Context / Dramatic Side Angle
			if i == 0:
				cam.fov = 42.0
				cam.global_position = _focus_pos + Vector3(-1.05 + drift * 0.3, 0.35, 1.05)
			elif i == 1:
				cam.fov = 56.0
				cam.global_position = _focus_pos + Vector3(0.25 + drift * 0.4, 0.55, 2.2)
			else:
				cam.fov = 46.0
				cam.global_position = _focus_pos + Vector3(1.45 - drift * 0.3, -0.15, 1.35)
		else:
			if i == 0:
				cam.fov = 62.0
				cam.global_position = _focus_pos + Vector3(-2.6 + drift, 1.4, 2.8)
			elif i == 1:
				cam.fov = 52.0
				cam.global_position = _focus_pos + Vector3(0.4 + drift * 0.5, 0.25, 1.65)
			else:
				cam.fov = 60.0
				cam.global_position = _focus_pos + Vector3(2.4 - drift, 0.8, 2.2)
		cam.look_at(_focus_pos, Vector3.UP)
