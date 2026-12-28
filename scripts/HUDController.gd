extends CanvasLayer

signal keypad_unlocked()

var post_rect: ColorRect
var lbl_zone: Label
var lbl_perf: Label
var lbl_sync: Label
var sync_bar: ProgressBar
var reticle: ColorRect
var prompt_panel: PanelContainer
var lbl_prompt_title: Label
var lbl_prompt_sub: Label

# Front-and-center Graphic-Novel Slash Callout Banner (NOT tiny corner flyout!)
var callout_panel: PanelContainer
var lbl_co_eyebrow: Label
var lbl_co_title: Label
var lbl_co_body: Label
var _callout_timer: float = 0.0

# Dialogue Modal with 35mm Noir Character Portraits
var dlg_panel: PanelContainer
var dlg_portrait: TextureRect
var lbl_dlg_meta: Label
var lbl_dlg_speaker: Label
var lbl_dlg_text: Label
var dlg_choices_box: VBoxContainer

# Artifact Dossier Modal
var art_panel: PanelContainer
var lbl_art_cat: Label
var lbl_art_title: Label
var lbl_art_body: RichTextLabel

# Unit 2B Keypad Modal (1147)
var keypad_panel: PanelContainer
var lbl_keypad_disp: Label
var _keypad_code: String = ""

# Evidence Ledger (L) & Full Modern Settings Menu (P)
var ledger_panel: PanelContainer
var ledger_list: VBoxContainer
var settings_panel: PanelContainer

var _perf_timer: float = 0.0

func _ready() -> void:
	layer = 10
	_build_post_overlay()
	_build_hud_bars()
	_build_graphic_novel_callout()
	_build_dialogue_modal()
	_build_artifact_modal()
	_build_keypad_modal()
	_build_ledger_modal()
	_build_settings_modal()

	GameState.sync_changed.connect(func(v, _r): _update_sync_ui(v))
	GameState.callout_requested.connect(show_callout)
	_update_sync_ui(GameState.sync_score)

func _make_panel_style(bg := Color(0.05, 0.07, 0.095, 0.92), border := Color(0.94, 0.72, 0.43, 0.55), bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func _build_post_overlay() -> void:
	post_rect = ColorRect.new()
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_rect.visible = false
	var sh := load("res://shaders/post_shroud.gdshader")
	if sh:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		post_rect.material = sm
	add_child(post_rect)
	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_hud_bars() -> void:
	# Top-left Zone & Hardware Perf Telemetry
	var tl := HBoxContainer.new()
	tl.position = Vector2(20, 18)
	tl.add_theme_constant_override("separation", 10)
	add_child(tl)

	var z_box := PanelContainer.new()
	z_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.08, 0.84), Color(0.55, 0.72, 0.84, 0.4)))
	lbl_zone = Label.new()
	lbl_zone.text = GameState.current_zone_label
	lbl_zone.add_theme_font_size_override("font_size", 13)
	z_box.add_child(lbl_zone)
	tl.add_child(z_box)

	var p_box := PanelContainer.new()
	p_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.08, 0.84), Color(0.94, 0.72, 0.43, 0.45)))
	lbl_perf = Label.new()
	lbl_perf.text = "60 FPS · 16.6ms"
	lbl_perf.modulate = Color(0.94, 0.72, 0.43)
	lbl_perf.add_theme_font_size_override("font_size", 12)
	p_box.add_child(lbl_perf)
	tl.add_child(p_box)

	# Top-right Echo Sync Score
	var sync_box := PanelContainer.new()
	sync_box.anchor_left = 1.0
	sync_box.anchor_right = 1.0
	sync_box.offset_left = -280
	sync_box.offset_right = -20
	sync_box.offset_top = 18
	sync_box.offset_bottom = 86
	sync_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.08, 0.86), Color(0.55, 0.72, 0.84, 0.45)))
	add_child(sync_box)

	var sync_vbox := VBoxContainer.new()
	sync_box.add_child(sync_vbox)
	lbl_sync = Label.new()
	lbl_sync.text = "ECHO // SYNC SCORE   88.9%"
	lbl_sync.add_theme_font_size_override("font_size", 13)
	sync_vbox.add_child(lbl_sync)

	sync_bar = ProgressBar.new()
	sync_bar.min_value = 70.0
	sync_bar.max_value = 100.0
	sync_bar.value = 88.9
	sync_bar.show_percentage = false
	sync_bar.custom_minimum_size = Vector2(220, 8)
	sync_vbox.add_child(sync_bar)

	# Center Reticle + Interact Prompt
	reticle = ColorRect.new()
	reticle.anchor_left = 0.5
	reticle.anchor_right = 0.5
	reticle.anchor_top = 0.5
	reticle.anchor_bottom = 0.5
	reticle.offset_left = -3
	reticle.offset_right = 3
	reticle.offset_top = -3
	reticle.offset_bottom = 3
	reticle.color = Color(0.94, 0.96, 1.0, 0.75)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reticle)

	prompt_panel = PanelContainer.new()
	prompt_panel.anchor_left = 0.5
	prompt_panel.anchor_right = 0.5
	prompt_panel.anchor_top = 0.56
	prompt_panel.anchor_bottom = 0.56
	prompt_panel.offset_left = -150
	prompt_panel.offset_right = 150
	prompt_panel.offset_bottom = 56
	prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.10, 0.90), Color(0.94, 0.72, 0.43, 0.85), 2))
	prompt_panel.visible = false
	add_child(prompt_panel)

	var pv := VBoxContainer.new()
	prompt_panel.add_child(pv)
	lbl_prompt_title = Label.new()
	lbl_prompt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt_title.add_theme_font_size_override("font_size", 15)
	lbl_prompt_sub = Label.new()
	lbl_prompt_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt_sub.modulate = Color(0.94, 0.72, 0.43)
	lbl_prompt_sub.add_theme_font_size_override("font_size", 12)
	pv.add_child(lbl_prompt_title)
	pv.add_child(lbl_prompt_sub)

	# Bottom Controls Bar
	var hint := Label.new()
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -340
	hint.offset_right = 340
	hint.offset_top = -30
	hint.offset_bottom = -8
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "CLICK CAPTURE MOUSE · [WASD] MOVE · [E] INTERACT · [V] 1ST/3RD · [C] SHOULDER · [L] LEDGER · [P] SETTINGS"
	hint.modulate = Color(0.75, 0.82, 0.88, 0.72)
	hint.add_theme_font_size_override("font_size", 11)
	add_child(hint)

func _build_graphic_novel_callout() -> void:
	# Bold Front-and-Center Graphic-Novel Slash Banner!
	callout_panel = PanelContainer.new()
	callout_panel.anchor_left = 0.5
	callout_panel.anchor_right = 0.5
	callout_panel.anchor_top = 0.14
	callout_panel.anchor_bottom = 0.14
	callout_panel.offset_left = -320
	callout_panel.offset_right = 320
	callout_panel.offset_bottom = 112
	callout_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.09, 0.94), Color(0.94, 0.72, 0.43, 0.95), 3))
	callout_panel.visible = false
	add_child(callout_panel)

	var cv := VBoxContainer.new()
	callout_panel.add_child(cv)
	lbl_co_eyebrow = Label.new()
	lbl_co_eyebrow.modulate = Color(0.94, 0.72, 0.43)
	lbl_co_eyebrow.add_theme_font_size_override("font_size", 11)
	lbl_co_title = Label.new()
	lbl_co_title.add_theme_font_size_override("font_size", 20)
	lbl_co_body = Label.new()
	lbl_co_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_co_body.modulate = Color(0.88, 0.90, 0.92)
	lbl_co_body.add_theme_font_size_override("font_size", 14)
	cv.add_child(lbl_co_eyebrow)
	cv.add_child(lbl_co_title)
	cv.add_child(lbl_co_body)

func show_callout(eyebrow: String, title: String, body: String, accent := Color(0.94, 0.72, 0.43)) -> void:
	lbl_co_eyebrow.text = eyebrow
	lbl_co_eyebrow.modulate = accent
	lbl_co_title.text = title
	lbl_co_body.text = body
	callout_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.09, 0.95), accent, 3))
	callout_panel.visible = true
	_callout_timer = 5.2

func _build_dialogue_modal() -> void:
	dlg_panel = PanelContainer.new()
	dlg_panel.anchor_left = 0.5
	dlg_panel.anchor_right = 0.5
	dlg_panel.anchor_top = 0.5
	dlg_panel.anchor_bottom = 0.5
	dlg_panel.offset_left = -360
	dlg_panel.offset_right = 360
	dlg_panel.offset_top = -220
	dlg_panel.offset_bottom = 220
	dlg_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.10, 0.96), Color(0.94, 0.72, 0.43, 0.8), 2))
	dlg_panel.visible = false
	add_child(dlg_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	dlg_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 16)
	v.add_child(hdr)

	dlg_portrait = TextureRect.new()
	dlg_portrait.custom_minimum_size = Vector2(90, 120)
	dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hdr.add_child(dlg_portrait)

	var id_v := VBoxContainer.new()
	hdr.add_child(id_v)
	lbl_dlg_meta = Label.new()
	lbl_dlg_meta.modulate = Color(0.94, 0.72, 0.43)
	lbl_dlg_meta.add_theme_font_size_override("font_size", 12)
	lbl_dlg_speaker = Label.new()
	lbl_dlg_speaker.add_theme_font_size_override("font_size", 24)
	id_v.add_child(lbl_dlg_meta)
	id_v.add_child(lbl_dlg_speaker)

	lbl_dlg_text = Label.new()
	lbl_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_dlg_text.add_theme_font_size_override("font_size", 16)
	v.add_child(lbl_dlg_text)

	dlg_choices_box = VBoxContainer.new()
	dlg_choices_box.add_theme_constant_override("separation", 8)
	v.add_child(dlg_choices_box)

func open_dialogue(dialogue_id: String) -> void:
	var dlg: Dictionary = GameState.dialogue_data.get(dialogue_id, {})
	if dlg.is_empty():
		return
	var node_id: String = str(dlg.get("start", ""))
	var nodes: Dictionary = dlg.get("nodes", {})
	var guard := 0
	while guard < 10:
		guard += 1
		var cur: Dictionary = nodes.get(node_id, {})
		if cur.has("conditionFlag"):
			var f_key: String = cur["conditionFlag"]
			node_id = cur["trueNode"] if GameState.flags.get(f_key, false) else cur["falseNode"]
		else:
			break
	_render_dialogue_node(dlg, node_id)
	_set_modal_open(dlg_panel)

func _render_dialogue_node(dlg: Dictionary, node_id: String) -> void:
	var nodes: Dictionary = dlg.get("nodes", {})
	if not nodes.has(node_id):
		close_all_modals()
		return
	var node: Dictionary = nodes[node_id]
	if node.has("setFlag"):
		GameState.set_flag(str(node["setFlag"]), true)

	var speaker: String = str(dlg.get("speaker", "UNKNOWN"))
	lbl_dlg_speaker.text = speaker
	lbl_dlg_meta.text = str(dlg.get("meta", ""))
	lbl_dlg_text.text = str(node.get("text", ""))

	# Load 35mm Noir Character Portrait!
	var sp_l := speaker.to_lower()
	var p_key := ""
	if sp_l.contains("clara"): p_key = "clara"
	elif sp_l.contains("miles"): p_key = "miles"
	elif sp_l.contains("elena"): p_key = "elena"
	elif sp_l.contains("thorne"): p_key = "thorne"
	elif sp_l.contains("jonas"): p_key = "jonas"
	if p_key != "" and ResourceLoader.exists("res://assets/textures/portraits/%s.jpg" % p_key):
		dlg_portrait.texture = load("res://assets/textures/portraits/%s.jpg" % p_key)
		dlg_portrait.visible = true
	else:
		dlg_portrait.visible = false

	for ch in dlg_choices_box.get_children():
		ch.queue_free()
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		var b := Button.new()
		b.text = "Close [ESC]"
		b.pressed.connect(close_all_modals)
		dlg_choices_box.add_child(b)
		return
	for c in choices:
		var btn := Button.new()
		btn.text = str(c.get("label", "Continue"))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func():
			var sd: float = float(c.get("syncDelta", 0.0))
			if absf(sd) > 0.001:
				GameState.adjust_sync(sd, "Dialogue response logged with %s" % speaker)
			if c.has("next") and c["next"] != null:
				_render_dialogue_node(dlg, str(c["next"]))
			else:
				close_all_modals()
		)
		dlg_choices_box.add_child(btn)

func _build_artifact_modal() -> void:
	art_panel = PanelContainer.new()
	art_panel.anchor_left = 0.5
	art_panel.anchor_right = 0.5
	art_panel.anchor_top = 0.5
	art_panel.anchor_bottom = 0.5
	art_panel.offset_left = -340
	art_panel.offset_right = 340
	art_panel.offset_top = -230
	art_panel.offset_bottom = 230
	art_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.095, 0.96), Color(0.94, 0.72, 0.43, 0.85), 2))
	art_panel.visible = false
	add_child(art_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	art_panel.add_child(v)
	lbl_art_cat = Label.new()
	lbl_art_cat.modulate = Color(0.94, 0.72, 0.43)
	lbl_art_cat.add_theme_font_size_override("font_size", 12)
	lbl_art_title = Label.new()
	lbl_art_title.add_theme_font_size_override("font_size", 22)
	lbl_art_body = RichTextLabel.new()
	lbl_art_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_art_body.fit_content = false
	var btn := Button.new()
	btn.text = "LOG TO LEDGER & CLOSE [ESC]"
	btn.pressed.connect(close_all_modals)
	v.add_child(lbl_art_cat)
	v.add_child(lbl_art_title)
	v.add_child(lbl_art_body)
	v.add_child(btn)

func open_artifact(artifact_id: String) -> void:
	var art := GameState.collect_artifact(artifact_id)
	if art.is_empty():
		return
	lbl_art_cat.text = "%s // %s" % [str(art.get("category", "ARTIFACT")), str(art.get("location", ""))]
	lbl_art_title.text = str(art.get("title", "Artifact"))
	lbl_art_body.text = str(art.get("body", ""))
	_set_modal_open(art_panel)

func _build_keypad_modal() -> void:
	keypad_panel = PanelContainer.new()
	keypad_panel.anchor_left = 0.5
	keypad_panel.anchor_right = 0.5
	keypad_panel.anchor_top = 0.5
	keypad_panel.anchor_bottom = 0.5
	keypad_panel.offset_left = -160
	keypad_panel.offset_right = 160
	keypad_panel.offset_top = -180
	keypad_panel.offset_bottom = 180
	keypad_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.095, 0.96), Color(0.94, 0.48, 0.30, 0.85), 2))
	keypad_panel.visible = false
	add_child(keypad_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	keypad_panel.add_child(v)
	var hdr := Label.new()
	hdr.text = "UNIT 2B // ADMINISTRATIVE SEAL"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(0.94, 0.52, 0.34)
	v.add_child(hdr)

	lbl_keypad_disp = Label.new()
	lbl_keypad_disp.text = "_ _ _ _"
	lbl_keypad_disp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_keypad_disp.add_theme_font_size_override("font_size", 28)
	v.add_child(lbl_keypad_disp)

	var grid := GridContainer.new()
	grid.columns = 3
	v.add_child(grid)
	for k in ["1","2","3","4","5","6","7","8","9","CLR","0","OK"]:
		var b := Button.new()
		b.text = k
		b.custom_minimum_size = Vector2(84, 42)
		b.pressed.connect(func(): _on_keypad_btn(k))
		grid.add_child(b)

	var close_b := Button.new()
	close_b.text = "CANCEL [ESC]"
	close_b.pressed.connect(close_all_modals)
	v.add_child(close_b)

func open_keypad() -> void:
	_keypad_code = ""
	lbl_keypad_disp.text = "_ _ _ _"
	_set_modal_open(keypad_panel)

func _on_keypad_btn(k: String) -> void:
	if k == "CLR":
		_keypad_code = ""
	elif k == "OK":
		if _keypad_code == "1147":
			GameState.set_flag("unit2b_open", true)
			close_all_modals()
			keypad_unlocked.emit()
			return
		else:
			_keypad_code = ""
			lbl_keypad_disp.text = "DENIED"
			return
	elif _keypad_code.length() < 4:
		_keypad_code += k
	lbl_keypad_disp.text = _keypad_code.rpad(4, "_")

func _build_ledger_modal() -> void:
	ledger_panel = PanelContainer.new()
	ledger_panel.anchor_left = 0.5
	ledger_panel.anchor_right = 0.5
	ledger_panel.anchor_top = 0.5
	ledger_panel.anchor_bottom = 0.5
	ledger_panel.offset_left = -300
	ledger_panel.offset_right = 300
	ledger_panel.offset_top = -220
	ledger_panel.offset_bottom = 220
	ledger_panel.add_theme_stylebox_override("panel", _make_panel_style())
	ledger_panel.visible = false
	add_child(ledger_panel)

	var v := VBoxContainer.new()
	ledger_panel.add_child(v)
	var h := Label.new()
	h.text = "EVIDENCE LEDGER & DISCOVERED ARTIFACTS"
	h.modulate = Color(0.94, 0.72, 0.43)
	v.add_child(h)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ledger_list = VBoxContainer.new()
	sc.add_child(ledger_list)
	v.add_child(sc)

	var cb := Button.new()
	cb.text = "CLOSE [L / ESC]"
	cb.pressed.connect(close_all_modals)
	v.add_child(cb)

func toggle_ledger() -> void:
	if ledger_panel.visible:
		close_all_modals()
		return
	for c in ledger_list.get_children():
		c.queue_free()
	if GameState.collected_artifacts.is_empty():
		var empty := Label.new()
		empty.text = "No artifacts logged yet. Explore Jonas's Apartment, Building 04, 4th Street, and Bainbridge Books."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ledger_list.add_child(empty)
	else:
		for aid in GameState.collected_artifacts:
			var art: Dictionary = GameState.lore_data.get("artifacts", {}).get(aid, {})
			var b := Button.new()
			b.text = "• %s (%s)" % [str(art.get("title", aid)), str(art.get("category", ""))]
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(func(): open_artifact(aid))
			ledger_list.add_child(b)
	_set_modal_open(ledger_panel)

func _build_settings_modal() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.anchor_left = 0.5
	settings_panel.anchor_right = 0.5
	settings_panel.anchor_top = 0.5
	settings_panel.anchor_bottom = 0.5
	settings_panel.offset_left = -280
	settings_panel.offset_right = 280
	settings_panel.offset_top = -240
	settings_panel.offset_bottom = 240
	settings_panel.add_theme_stylebox_override("panel", _make_panel_style())
	settings_panel.visible = false
	add_child(settings_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	settings_panel.add_child(v)

	var hdr := Label.new()
	hdr.text = "FORWARD+ GRAPHICS & CONTROLS SETTINGS"
	hdr.modulate = Color(0.94, 0.72, 0.43)
	v.add_child(hdr)

	var presets := HBoxContainer.new()
	for p in ["low", "medium", "high", "ultra"]:
		var pb := Button.new()
		pb.text = p.to_upper()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(func(): GameState.apply_preset(p))
		presets.add_child(pb)
	v.add_child(presets)

	var toggles := [
		["invert_y", "Invert Mouse Y-Axis"],
		["invert_x", "Invert Mouse X-Axis"],
		["sdfgi", "Forward+ SDFGI Global Illumination"],
		["ssr", "Screen-Space Wet Reflections (SSR)"],
		["ssao", "Ambient Occlusion (SSAO)"],
		["volumetric_fog", "Volumetric Street Fog"],
		["bloom", "ACES Glow / Bloom"],
		["show_fps", "Show Live Hardware Perf Telemetry"],
	]
	for t in toggles:
		var cb := CheckButton.new()
		cb.text = t[1]
		cb.button_pressed = bool(GameState.config.get(t[0], false))
		cb.toggled.connect(func(on):
			GameState.config[t[0]] = on
			GameState.save_settings()
			GameState.settings_changed.emit()
		)
		v.add_child(cb)

	var done_b := Button.new()
	done_b.text = "RESUME GAME [P / ESC]"
	done_b.pressed.connect(close_all_modals)
	v.add_child(done_b)

func toggle_settings() -> void:
	if settings_panel.visible:
		close_all_modals()
	else:
		_set_modal_open(settings_panel)

func _set_modal_open(target: Control) -> void:
	for p in [dlg_panel, art_panel, keypad_panel, ledger_panel, settings_panel]:
		p.visible = (p == target)
	GameState.modal_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_all_modals() -> void:
	for p in [dlg_panel, art_panel, keypad_panel, ledger_panel, settings_panel]:
		p.visible = false
	GameState.modal_open = false
	if not GameState.triptych_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_zone_label(txt: String) -> void:
	lbl_zone.text = txt

func set_focus_prompt(data: Dictionary) -> void:
	if data.is_empty():
		prompt_panel.visible = false
		reticle.color = Color(0.94, 0.96, 1.0, 0.72)
	else:
		lbl_prompt_title.text = str(data.get("label", "Object"))
		lbl_prompt_sub.text = str(data.get("sublabel", "[E] Interact"))
		prompt_panel.visible = true
		reticle.color = Color(0.94, 0.72, 0.43, 1.0)

func _update_sync_ui(val: float) -> void:
	lbl_sync.text = "ECHO // SYNC SCORE   %.1f%%" % val
	sync_bar.value = val

func _unhandled_input(event: InputEvent) -> void:
	if GameState.triptych_active:
		return
	if event.is_action_pressed("ui_cancel") and GameState.modal_open:
		close_all_modals()
	elif event.is_action_pressed("toggle_ledger"):
		toggle_ledger()
	elif event.is_action_pressed("toggle_settings"):
		toggle_settings()

func _process(delta: float) -> void:
	if _callout_timer > 0.0:
		_callout_timer -= delta
		if _callout_timer <= 0.0:
			callout_panel.visible = false

	# Drive Roger Deakins post-processing overlay uniforms (only visible when Shroud/Brownout active)
	var show_fx := GameState.shroud_active or (GameState.brownout_active and GameState.current_zone == "street")
	post_rect.visible = show_fx
	if show_fx and post_rect.material is ShaderMaterial:
		var sm := post_rect.material as ShaderMaterial
		sm.set_shader_parameter("shroud_amount", 1.0 if GameState.shroud_active else 0.0)
		sm.set_shader_parameter("glitch_amount", 0.12 if (GameState.brownout_active and GameState.current_zone == "street") else 0.0)

	# Accurate Native Godot Hardware Perf Telemetry HUD!
	lbl_perf.visible = bool(GameState.config.get("show_fps", true))
	_perf_timer += delta
	if _perf_timer >= 0.4:
		_perf_timer = 0.0
		var fps := Engine.get_frames_per_second()
		var ms := 1000.0 / maxf(1.0, float(fps))
		var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var tri_str := "%.1fk" % (float(prims) / 1000.0) if prims >= 1000 else str(prims)
		lbl_perf.text = "%d FPS · %.1fms · %d DC · %s TRIS" % [fps, ms, dc, tri_str]
