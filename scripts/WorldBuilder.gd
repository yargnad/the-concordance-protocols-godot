extends Node3D

# Seamless Half-Life 2-style continuous Night 1 District 04 world in native Godot 4 Forward+!
# Features SDFGI, true SSR on wet asphalt, SSAO, SSIL, Volumetric Fog, GPUParticles3D rain,
# Poly Haven CC0 photoscanned props, realistic rigged GLB NPCs, and razor-sharp SDF signage.

var world_env: WorldEnvironment
var apt_lamp: OmniLight3D
var hall_light: OmniLight3D
var unit2b_door: StaticBody3D
var unit2b_seal: MeshInstance3D
var archive_door: StaticBody3D
var ego_book_node: Node3D
var wine_glass_node: Node3D
var transit_pod: Node3D
var searchlight_pivot: Node3D
var sky_traffic: Array[Dictionary] = []
var street_spotlights: Array[SpotLight3D] = []
var noodle_light: OmniLight3D
var npcs: Array[Dictionary] = []
var rain_particles: GPUParticles3D

var _elapsed: float = 0.0
var _brownout_clock: float = 0.0

func _ready() -> void:
	_setup_forward_plus_environment()
	_build_skyline_and_zephyr()
	_build_jonas_apartment()
	_build_hallway_and_unit2b()
	_build_continuous_fourth_street()
	_build_bainbridge_books_and_archive()
	_spawn_harmonizer()
	_spawn_gpu_rain()
	GameState.settings_changed.connect(_apply_graphics_settings)
	_apply_graphics_settings()

func _setup_forward_plus_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()

	# Procedural Stormy Night Sky
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.055, 0.09)
	sky_mat.sky_horizon_color = Color(0.08, 0.125, 0.175)
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.04)
	sky_mat.ground_horizon_color = Color(0.06, 0.09, 0.13)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72

	# Roger Deakins ACES Filmic Tonemap + Forward+ GI / SSR / SSAO / SSIL / Volumetric Fog!
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.45
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 1.05
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssao_enabled = true
	env.ssao_intensity = 0.95
	env.ssil_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.18, 0.26, 0.34)
	env.volumetric_fog_emission = Color(0.03, 0.05, 0.07)
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 1.05

	world_env.environment = env
	add_child(world_env)

	# Cool moonlight directional light with soft shadows
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.66, 0.80, 0.96)
	moon.light_energy = 1.20
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	add_child(moon)

func _apply_graphics_settings() -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	env.sdfgi_enabled = bool(GameState.config.get("sdfgi", true))
	env.ssr_enabled = bool(GameState.config.get("ssr", true))
	env.ssao_enabled = bool(GameState.config.get("ssao", true))
	env.volumetric_fog_enabled = bool(GameState.config.get("volumetric_fog", true))
	env.glow_enabled = bool(GameState.config.get("bloom", true))

func _add_box(size: Vector3, pos: Vector3, mat: Material, collide: bool = true, interact_data: Dictionary = {}) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1 if collide else 0
	if not interact_data.is_empty():
		body.collision_layer |= 4
		body.set_meta("interact_data", interact_data)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	if collide or not interact_data.is_empty():
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)

	add_child(body)
	return body

func _place_prop(res_path: String, target_h: float, pos: Vector3, rot_y_deg: float = 0.0, collide_size: Vector3 = Vector3.ZERO) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed = load(res_path)
	if not packed:
		return null
	var wrapper := Node3D.new()
	wrapper.position = pos
	wrapper.rotation_degrees.y = rot_y_deg
	var inst: Node3D = packed.instantiate()
	wrapper.add_child(inst)
	add_child(wrapper)

	# Compute combined AABB to uniformly scale & ground at y = 0
	var aabb := _calc_aabb(inst)
	if aabb.size.y > 0.001:
		var s := target_h / aabb.size.y
		inst.scale = Vector3(s, s, s)
		var center := aabb.get_center()
		inst.position = Vector3(-center.x * s, -aabb.position.y * s, -center.z * s)

	if collide_size != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = collide_size
		cs.shape = bs
		cs.position.y = collide_size.y * 0.5
		sb.add_child(cs)
		wrapper.add_child(sb)
	return wrapper

func _calc_aabb(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var a := (mi as MeshInstance3D).get_aabb()
		if first:
			result = a
			first = false
		else:
			result = result.merge(a)
	return result

func _spawn_human_npc(res_path: String, height: float, pos: Vector3, rot_y_deg: float, outfit_tint: Color, interact_data: Dictionary, hair_tint := Color.WHITE, hide_glasses := false, add_spectacles := false) -> Node3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees.y = rot_y_deg
	body.collision_layer = 2 | 4 # Dynamic NPC collision (2) + Interactable (4)
	body.set_meta("interact_data", interact_data)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = height
	col.shape = cap
	col.position.y = height * 0.5
	body.add_child(col)

	var npc_entry := {"body": body, "skel": null, "phase": randf() * TAU}
	if ResourceLoader.exists(res_path):
		var packed = load(res_path)
		if packed:
			var inst: Node3D = packed.instantiate()
			body.add_child(inst)
			var aabb := _calc_aabb(inst)
			if aabb.size.y > 0.001:
				var s := height / aabb.size.y
				inst.scale = Vector3(s, s, s)
				inst.position.y = -aabb.position.y * s

			# Tint outfit/hair while preserving photorealistic face & skin!
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				var mesh_i := mi as MeshInstance3D
				if mesh_i == null or mesh_i.mesh == null:
					continue
				var nm := mesh_i.name.to_lower()
				if hide_glasses and nm.contains("glass"):
					mesh_i.visible = false
					continue
				for s_idx in range(mesh_i.get_surface_override_material_count()):
					var m = mesh_i.get_active_material(s_idx)
					if m is StandardMaterial3D:
						var dup := m.duplicate() as StandardMaterial3D
						if nm.contains("outfit") or nm.contains("look") or nm.contains("top") or nm.contains("bottom") or nm.contains("shoe"):
							dup.albedo_color = dup.albedo_color * outfit_tint
							dup.roughness = maxf(dup.roughness, 0.65)
							mesh_i.set_surface_override_material(s_idx, dup)
						elif hair_tint != Color.WHITE and nm.contains("hair"):
							dup.albedo_color = dup.albedo_color * hair_tint
							mesh_i.set_surface_override_material(s_idx, dup)

			npc_entry["skel"] = inst.find_child("Skeleton3D", true, false) as Skeleton3D

	if add_spectacles:
		var gold := MaterialLibrary.solid("miles_gold", Color(0.84, 0.70, 0.45), 0.2, 0.92)
		for sx in [-0.036, 0.036]:
			var rim := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.018
			t.outer_radius = 0.023
			rim.mesh = t
			rim.rotation_degrees.x = 90.0
			rim.position = Vector3(sx, height * 0.905, 0.105)
			rim.material_override = gold
			body.add_child(rim)

	add_child(body)

	# Apply relaxed arm/forearm poses AFTER entering the scene tree so Godot 4.4-4.8 never resets Skeleton3D to T-pose!
	if npc_entry.get("skel") != null:
		var skel: Skeleton3D = npc_entry["skel"]
		for side in ["Left", "Right"]:
			var arm_idx := skel.find_bone(side + "Arm")
			if arm_idx != -1:
				var rest_y := skel.get_bone_global_rest(arm_idx).basis.y.y
				var lower_rad := 1.34 if rest_y > -0.35 else 0.34
				var base_q := skel.get_bone_rest(arm_idx).basis.get_rotation_quaternion()
				var relaxed_q := base_q * Quaternion(Vector3(1, 0, 0), lower_rad)
				skel.set_bone_pose_rotation(arm_idx, relaxed_q)
				npc_entry[side + "Arm_idx"] = arm_idx
				npc_entry[side + "Arm_q"] = relaxed_q
			var fore_idx := skel.find_bone(side + "ForeArm")
			if fore_idx != -1:
				var fbase := skel.get_bone_rest(fore_idx).basis.get_rotation_quaternion()
				var bend := 0.22 if side == "Left" else -0.22
				var fore_q := fbase * Quaternion(Vector3(0, 0, 1), bend)
				skel.set_bone_pose_rotation(fore_idx, fore_q)
				npc_entry[side + "Fore_idx"] = fore_idx
				npc_entry[side + "Fore_q"] = fore_q
		var head_idx := skel.find_bone("Head")
		if head_idx != -1:
			npc_entry["head_idx"] = head_idx
			npc_entry["head_base"] = skel.get_bone_rest(head_idx).basis.get_rotation_quaternion()
		skel.force_update_all_bone_transforms()
		npcs.append(npc_entry)

	return body

func _build_skyline_and_zephyr() -> void:
	var facade_mat := MaterialLibrary.pbr("sky_facade", "res://assets/textures/facade.jpg", Vector3(3, 5, 1), 0.52, 0.28, Color(0.45, 0.54, 0.64))
	var towers := [
		[Vector3(14, 42, 12), Vector3(-34, 21, -34)],
		[Vector3(12, 34, 12), Vector3(-18, 17, -40)],
		[Vector3(14, 38, 12), Vector3(18, 19, -38)],
		[Vector3(15, 46, 13), Vector3(36, 23, -32)],
		[Vector3(14, 36, 16), Vector3(-48, 18, -12)],
		[Vector3(14, 38, 16), Vector3(48, 19, -10)],
	]
	var red_glow := MaterialLibrary.solid("av_red", Color(1.0, 0.22, 0.16), 0.1, 0.0, Color(1.0, 0.2, 0.12), 4.0)
	for td in towers:
		_add_box(td[0], td[1], facade_mat, false)
		var b := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.35
		s.height = 0.70
		b.mesh = s
		b.position = Vector3(td[1].x, td[1].y + td[0].y * 0.5 + 0.5, td[1].z)
		b.material_override = red_glow
		add_child(b)

	# Zephyr Tower Monolith with glowing cyan architectural bands & spire
	var z_dark := MaterialLibrary.solid("z_dark", Color(0.11, 0.16, 0.21), 0.26, 0.72)
	var z_band := MaterialLibrary.solid("z_band", Color(0.75, 0.90, 1.0), 0.1, 0.0, Color(0.65, 0.88, 1.0), 3.4)
	_add_box(Vector3(15, 22, 11), Vector3(-1.5, 11, -46), z_dark, false)
	_add_box(Vector3(11.5, 36, 9.5), Vector3(-1.5, 38, -46), z_dark, false)
	_add_box(Vector3(8.0, 14, 7.5), Vector3(-1.5, 62, -46), z_dark, false)
	_add_box(Vector3(0.8, 56, 9.8), Vector3(-1.5, 38, -46), z_band, false)
	for by in [16.0, 26.0, 36.0, 46.0, 56.0, 65.0]:
		var bw := 15.4 if by < 24.0 else (11.9 if by < 54.0 else 8.4)
		_add_box(Vector3(bw, 0.42, 10.1), Vector3(-1.5, by, -46), z_band, false)

	# Sweeping Blade Runner sky searchlight
	searchlight_pivot = Node3D.new()
	searchlight_pivot.position = Vector3(-1.5, 66, -46)
	var beam := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.8
	c.bottom_radius = 9.0
	c.height = 82.0
	c.cap_top = false
	c.cap_bottom = false
	beam.mesh = c
	beam.position = Vector3(0, -40, 20)
	beam.rotation_degrees.x = 64.0
	var cone_sh := load("res://shaders/fresnel_cone.gdshader")
	if cone_sh:
		var sm := ShaderMaterial.new()
		sm.shader = cone_sh
		sm.set_shader_parameter("cone_color", Color(0.76, 0.90, 1.0))
		sm.set_shader_parameter("cone_opacity", 0.16)
		beam.material_override = sm
	searchlight_pivot.add_child(beam)
	add_child(searchlight_pivot)

	# Drifting Aerial Traffic Beacons across the rainy skyline
	var t_specs := [
		{"y": 13.0, "z": -28.0, "dir": 1.0,  "spd": 5.5, "x": -30.0, "col": Color(1.0, 0.74, 0.42)},
		{"y": 17.5, "z": -33.0, "dir": -1.0, "spd": 6.8, "x": 24.0,  "col": Color(1.0, 0.30, 0.25)},
		{"y": 9.8,  "z": -22.0, "dir": 1.0,  "spd": 4.4, "x": 8.0,   "col": Color(0.62, 0.88, 1.0)},
	]
	for ts in t_specs:
		var craft := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 0.24, 0.36)
		craft.mesh = bm
		craft.position = Vector3(ts["x"], ts["y"], ts["z"])
		craft.material_override = MaterialLibrary.solid("tr_%s" % ts["col"].to_html(), ts["col"], 0.1, 0.0, ts["col"], 3.2)
		add_child(craft)
		ts["node"] = craft
		sky_traffic.append(ts)

func _build_jonas_apartment() -> void:
	var dark_conc := MaterialLibrary.pbr("apt_conc", "res://assets/textures/apt_concrete_dark.jpg", Vector3(3, 2, 1), 0.78, 0.06, Color(0.84, 0.88, 0.92))
	var apt_floor := MaterialLibrary.pbr("apt_wood", "res://assets/textures/oakfloor.jpg", Vector3(4, 4, 1), 0.42, 0.08, Color(0.62, 0.54, 0.46), 2.0, 0.25)
	var walnut := MaterialLibrary.pbr("walnut", "res://assets/textures/walnut.jpg", Vector3(2, 2, 1), 0.46, 0.08, Color(0.88, 0.78, 0.68))
	var steel := MaterialLibrary.solid("steel", Color(0.56, 0.61, 0.66), 0.28, 0.85)
	var dark_metal := MaterialLibrary.solid("dark_metal", Color(0.14, 0.16, 0.20), 0.36, 0.82)
	var leather := MaterialLibrary.solid("leather", Color(0.18, 0.16, 0.15), 0.42, 0.08)

	# Floor, ceiling, structural beams & walls
	_add_box(Vector3(12, 0.2, 10), Vector3(0, -0.1, -1), apt_floor, true)
	_add_box(Vector3(12, 0.2, 10), Vector3(0, 3.6, -1), dark_conc, true)
	for bz in [-4.5, -1.0, 2.5]:
		_add_box(Vector3(12, 0.22, 0.32), Vector3(0, 3.42, bz), dark_conc, false)
	_add_box(Vector3(0.3, 3.6, 10), Vector3(-6, 1.8, -1), dark_conc, true)
	_add_box(Vector3(0.3, 3.6, 10), Vector3(6, 1.8, -1), walnut, true)
	# South wall with open doorway to Building 04 Hallway
	_add_box(Vector3(4.9, 3.6, 0.3), Vector3(-3.55, 1.8, 4), dark_conc, true)
	_add_box(Vector3(4.9, 3.6, 0.3), Vector3(3.55, 1.8, 4), dark_conc, true)
	_add_box(Vector3(2.2, 1.1, 0.3), Vector3(0, 3.05, 4), dark_conc, false)

	# North Panoramic Rain-Refracting Window + Venetian Blinds
	_add_box(Vector3(2.2, 3.6, 0.35), Vector3(-4.9, 1.8, -6), dark_conc, true)
	_add_box(Vector3(2.2, 3.6, 0.35), Vector3(4.9, 1.8, -6), dark_conc, true)
	_add_box(Vector3(7.6, 0.78, 0.35), Vector3(0, 0.39, -6), dark_conc, true)
	_add_box(Vector3(7.6, 0.55, 0.35), Vector3(0, 3.325, -6), dark_conc, false)
	var rain_glass_mat := ShaderMaterial.new()
	rain_glass_mat.shader = load("res://shaders/rain_glass.gdshader")
	_add_box(Vector3(7.6, 2.3, 0.06), Vector3(0, 1.9, -6), rain_glass_mat, false, {
		"id": "apt_window", "label": "Rain-Streaked Window", "sublabel": "[E] Look Out Over District 04", "type": "flavor",
		"flavor": "Zephyr Tower cuts through the rain two miles north. Every lit window belongs to someone maintaining their baseline."
	})
	for i in range(5):
		_add_box(Vector3(7.5, 0.025, 0.08), Vector3(0, 2.98 - i * 0.075, -5.82), dark_metal, false)

	# Soft cool rain-sky fill bouncing in from the north panoramic window
	var win_fill := OmniLight3D.new()
	win_fill.light_color = Color(0.56, 0.74, 0.92)
	win_fill.light_energy = 3.6
	win_fill.omni_range = 12.0
	win_fill.position = Vector3(-1.2, 2.3, -3.2)
	add_child(win_fill)

	# Dark Minimalist Mid-Century Leather Sofa
	_add_box(Vector3(2.4, 0.36, 0.92), Vector3(-0.3, 0.18, -0.55), leather, true)
	_add_box(Vector3(2.4, 0.52, 0.22), Vector3(-0.3, 0.58, -0.18), leather, true)
	_add_box(Vector3(0.22, 0.48, 0.92), Vector3(-1.42, 0.42, -0.55), leather, false)
	_add_box(Vector3(0.22, 0.48, 0.92), Vector3(0.82, 0.42, -0.55), leather, false)

	# Photoscanned Poly Haven Armchair, Coffee Table & Articulated Architect Desk Lamp
	_place_prop("res://assets/models/props/ArmChair_01/ArmChair_01_1k.gltf", 0.96, Vector3(2.35, 0.0, -2.3), -32.0, Vector3(0.95, 0.9, 0.9))
	_add_box(Vector3(0.95, 0.85, 0.9), Vector3(2.35, 0.45, -2.3), MaterialLibrary.solid("inv_chair", Color(0,0,0,0)), false, {
		"id": "reading_chair", "label": "Worn Leather Armchair", "sublabel": "[E] Sit / Rest", "type": "read_book"
	})
	_place_prop("res://assets/models/props/CoffeeTable_01/CoffeeTable_01_1k.gltf", 0.44, Vector3(0.2, 0.0, -2.2), 0.0, Vector3(1.6, 0.45, 0.9))
	_place_prop("res://assets/models/props/desk_lamp_arm_01/desk_lamp_arm_01_1k.gltf", 0.54, Vector3(5.28, 0.86, -2.8), -90.0)

	# Architect's Walnut Desk + Interactive Lamp + 1:1 Diegetic 2057 Commendation Plaque + Recessed Conduit Seam
	_add_box(Vector3(1.1, 0.82, 4.2), Vector3(5.25, 0.41, -2.1), walnut, true)
	apt_lamp = OmniLight3D.new()
	apt_lamp.light_color = Color(1.0, 0.78, 0.50)
	apt_lamp.light_energy = 7.8
	apt_lamp.omni_range = 14.5
	apt_lamp.shadow_enabled = true
	apt_lamp.position = Vector3(4.65, 1.55, -2.6)
	add_child(apt_lamp)

	var inv_sign := MaterialLibrary.solid("inv_sign", Color(0, 0, 0, 0))
	MaterialLibrary.create_diegetic_sign(self, Vector3(5.82, 1.78, -3.2), Vector3(0, -90, 0), Vector2(0.74, 0.52), Color(0.18, 0.21, 0.24), Color(0.65, 0.72, 0.78),
		"2057 TEAM HYBRID", "JONAS VANCE\nLead Systems Architect\nConcordance Echo Layer\n[ARCHIVED SERVICE]", Color(0.92, 0.95, 0.98))
	_add_box(Vector3(0.12, 0.54, 0.76), Vector3(5.80, 1.78, -3.2), inv_sign, false, {
		"id": "comm_plaque", "label": "2057 Steel Commendation Plaque", "sublabel": "[E] Examine", "type": "artifact", "artifact_id": "comm_plaque"
	})

	_add_box(Vector3(0.10, 0.55, 0.65), Vector3(5.82, 1.42, -1.2), steel, false, {
		"id": "conduit_2057", "label": "Recessed Panel Seam", "sublabel": "[E] Examine", "type": "artifact", "artifact_id": "invoice_2057"
	})

	# 1:1 Razor-Sharp Wall Echo Terminal
	MaterialLibrary.create_diegetic_sign(self, Vector3(-5.80, 1.55, -1.5), Vector3(0, 90, 0), Vector2(1.22, 0.80), Color(0.06, 0.11, 0.16), Color(0.45, 0.72, 0.88),
		"CONCORDANCE NODE // UNIT 3A", "SYNC BASELINE: 88.9%  (TOLERANCE 85%–92%)\nRESIDENT: VANCE, JONAS\nPENDING: 1 CIVIC WELLNESS BULLETIN\n[E] ACCESS DOMESTIC LOGS", Color(0.94, 0.72, 0.43))
	_add_box(Vector3(0.12, 0.84, 1.26), Vector3(-5.78, 1.55, -1.5), inv_sign, false, {
		"id": "wall_terminal", "label": "Domestic Echo Terminal", "sublabel": "[E] Read Logs", "type": "artifact", "artifact_id": "wall_terminal"
	})

	# Glass of Apathic Wine on Coffee Table
	wine_glass_node = _add_box(Vector3(0.14, 0.24, 0.14), Vector3(0.65, 0.56, -2.05), MaterialLibrary.solid("wine_g", Color(0.85, 0.78, 0.55), 0.12, 0.0, Color(0.6, 0.52, 0.25), 0.4), false, {
		"id": "apathic_wine", "label": "Glass of Apathic Wine", "sublabel": "[E] Drink (+1.4% Sync)", "type": "wine"
	})

func _build_hallway_and_unit2b() -> void:
	var dark_conc := MaterialLibrary.pbr("apt_conc", "res://assets/textures/apt_concrete_dark.jpg", Vector3(3, 2, 1), 0.78, 0.06, Color(0.84, 0.88, 0.92))
	var walnut := MaterialLibrary.pbr("walnut", "res://assets/textures/walnut.jpg", Vector3(2, 2, 1), 0.46, 0.08, Color(0.88, 0.78, 0.68))
	var steel := MaterialLibrary.solid("steel", Color(0.56, 0.61, 0.66), 0.28, 0.85)
	var dark_metal := MaterialLibrary.solid("dark_metal", Color(0.14, 0.16, 0.20), 0.36, 0.82)

	# Building 04 Hallway (z: 4..14)
	_add_box(Vector3(12, 0.2, 10), Vector3(0, -0.1, 9), dark_conc, true)
	_add_box(Vector3(12, 0.2, 10), Vector3(0, 3.6, 9), dark_conc, true)
	_add_box(Vector3(0.3, 3.6, 10), Vector3(-6, 1.8, 9), dark_conc, true)
	# East wall with opening to Unit 2B (z: 10.6..12.4)
	_add_box(Vector3(0.3, 3.6, 6.6), Vector3(6, 1.8, 7.3), dark_conc, true)
	_add_box(Vector3(0.3, 3.6, 1.6), Vector3(6, 1.8, 13.2), dark_conc, true)
	_add_box(Vector3(0.3, 1.1, 1.8), Vector3(6, 3.05, 11.5), dark_conc, false)

	hall_light = OmniLight3D.new()
	hall_light.light_color = Color(0.74, 0.86, 0.96)
	hall_light.light_energy = 5.8
	hall_light.omni_range = 14.0
	hall_light.position = Vector3(0, 3.2, 9.0)
	add_child(hall_light)

	# Unit 3A & Unit 2B Door Plates + Hallway Notice Board
	MaterialLibrary.create_diegetic_sign(self, Vector3(-1.4, 1.85, 4.18), Vector3(0, 0, 0), Vector2(0.42, 0.22), Color(0.14, 0.17, 0.20), Color(0.65, 0.72, 0.78), "3A", "", Color(0.90, 0.95, 1.0))
	MaterialLibrary.create_diegetic_sign(self, Vector3(5.80, 1.85, 10.25), Vector3(0, -90, 0), Vector2(0.42, 0.22), Color(0.14, 0.17, 0.20), Color(0.90, 0.46, 0.30), "2B", "", Color(1.0, 0.58, 0.40))
	MaterialLibrary.create_diegetic_sign(self, Vector3(5.80, 1.55, 7.2), Vector3(0, -90, 0), Vector2(0.92, 0.62), Color(0.12, 0.14, 0.16), Color(0.65, 0.52, 0.36),
		"FACILITIES NOTICE #09-B", "UNIT 2B SEALED PENDING AUDIT\nMAINTENANCE OVERRIDE: 1147\nREPORT ALL ANOMALIES TO ECHO", Color(0.94, 0.72, 0.43))
	_add_box(Vector3(0.10, 0.65, 0.96), Vector3(5.78, 1.55, 7.2), MaterialLibrary.solid("inv_sign", Color(0, 0, 0, 0)), false, {
		"id": "maint_board", "label": "Hallway Notice Board", "sublabel": "[E] Read Facilities Slip", "type": "artifact", "artifact_id": "maint_slip"
	})

	# Unit 2B Sealed Door + Working 1147 Keypad!
	unit2b_door = _add_box(Vector3(0.18, 2.5, 1.8), Vector3(6.0, 1.25, 11.5), steel, true, {
		"id": "unit_2b_keypad", "label": "Unit 2B — Sealed Door", "sublabel": "[E] Enter Keypad Code", "type": "keypad"
	})
	unit2b_seal = MaterialLibrary.create_diegetic_sign(self, Vector3(5.86, 1.38, 11.5), Vector3(0, -90, 0), Vector2(1.55, 0.34), Color(0.22, 0.08, 0.05), Color(0.95, 0.42, 0.24),
		"SEALED // CONCORDANCE DIRECTORATE", "UNIT 2B — AUTHORIZED KEYPAD ONLY", Color(1.0, 0.56, 0.36))

	# Unit 2B Time Capsule Interior Room (x: 6..13, z: 8..14.5)
	_add_box(Vector3(7, 0.2, 6.5), Vector3(9.5, -0.1, 11.25), dark_conc, true)
	_add_box(Vector3(7, 0.2, 6.5), Vector3(9.5, 3.6, 11.25), dark_conc, true)
	_add_box(Vector3(0.3, 3.6, 6.5), Vector3(13, 1.8, 11.25), dark_conc, true)
	_add_box(Vector3(7, 3.6, 0.3), Vector3(9.5, 1.8, 8.0), dark_conc, true)
	_add_box(Vector3(7, 3.6, 0.3), Vector3(9.5, 1.8, 14.5), dark_conc, true)
	var u2b_light := OmniLight3D.new()
	u2b_light.light_color = Color(0.95, 0.76, 0.50)
	u2b_light.light_energy = 5.6
	u2b_light.omni_range = 11.0
	u2b_light.position = Vector3(9.8, 2.6, 11.2)
	add_child(u2b_light)

	_add_box(Vector3(1.1, 0.78, 2.4), Vector3(11.8, 0.39, 11.2), walnut, true)
	_add_box(Vector3(0.28, 0.05, 0.38), Vector3(11.7, 0.81, 10.6), MaterialLibrary.solid("j_cov", Color(0.45, 0.24, 0.14)), false, {
		"id": "unit2b_journal", "label": "Leather Notebook", "sublabel": "[E] Read", "type": "artifact", "artifact_id": "unit2b_journal"
	})
	_add_box(Vector3(0.26, 0.04, 0.34), Vector3(11.7, 0.81, 11.8), MaterialLibrary.solid("whet", Color(0.86, 0.82, 0.72), 0.5, 0.1, Color(0.8, 0.74, 0.56), 0.6), false, {
		"id": "whetstone_proto", "label": "Matte E-Ink Slate", "sublabel": "[E] Inspect Hardware", "type": "artifact", "artifact_id": "whetstone_proto"
	})

func _build_continuous_fourth_street() -> void:
	# SEAMLESS HALF-LIFE 2-STYLE CONTINUOUS AVENUE (extends visually to z = 160, curfew checkpoint at z = 92!)
	var asphalt := MaterialLibrary.pbr("asphalt", "res://assets/textures/asphalt.jpg", Vector3(4, 34, 1), 0.14, 0.18, Color(0.76, 0.80, 0.86), 2.5, 0.92)
	var sidewalk := MaterialLibrary.pbr("sidewalk", "res://assets/textures/sidewalk_wet.jpg", Vector3(2, 36, 1), 0.22, 0.12, Color(0.80, 0.84, 0.88), 2.4, 0.65)
	var facade := MaterialLibrary.pbr("facade", "res://assets/textures/facade.jpg", Vector3(6, 3, 1), 0.58, 0.18, Color(0.76, 0.80, 0.84))
	var dark_metal := MaterialLibrary.solid("dark_metal", Color(0.14, 0.16, 0.20), 0.36, 0.82)
	var steel := MaterialLibrary.solid("steel", Color(0.56, 0.61, 0.66), 0.28, 0.85)

	# Continuous Rain-Slicked Asphalt & Wet Basalt Sidewalks along 4th Street (z: 13..145)
	_add_box(Vector3(12, 0.2, 134), Vector3(0, -0.12, 80), asphalt, true)
	_add_box(Vector3(5, 0.26, 68), Vector3(-8.5, -0.08, 47), sidewalk, true)
	_add_box(Vector3(5, 0.26, 68), Vector3(8.5, -0.08, 47), sidewalk, true)
	_add_box(Vector3(5, 0.26, 44), Vector3(-8.5, -0.08, 125), sidewalk, true)
	_add_box(Vector3(5, 0.26, 44), Vector3(8.5, -0.08, 125), sidewalk, true)

	# OPEN WORLD EXPANSION: Mercer Avenue Cross-Street (x: -58..+58, z: 82..106) — NO hard curfew wall!
	_add_box(Vector3(116, 0.2, 16), Vector3(0, -0.12, 94), asphalt, true)
	_add_box(Vector3(116, 0.26, 5), Vector3(0, -0.08, 83.5), sidewalk, true)
	_add_box(Vector3(116, 0.26, 5), Vector3(0, -0.08, 104.5), sidewalk, true)

	# Sector 04 Rain Plaza (East of 4th & Mercer, x: 14..48, z: 106..134)
	_add_box(Vector3(38, 0.26, 30), Vector3(31, -0.08, 120), sidewalk, true)
	# Glowing Concordance Civic Obelisk in Rain Plaza
	_add_box(Vector3(2.2, 0.45, 2.2), Vector3(26, 0.22, 118), dark_metal, true)
	_add_box(Vector3(0.95, 5.4, 0.95), Vector3(26, 3.1, 118), steel, true, {
		"id": "civic_obelisk", "label": "Sector 04 Harmonic Obelisk", "sublabel": "[E] Inspect Broadcast Pillar", "type": "flavor",
		"flavor": "A low sub-audible hum vibrates through your soles. The plaque reads: 'EQUILIBRIUM IS KINDNESS — CONCORDANCE INFRASTRUCTURE 2059.'"
	})
	_add_box(Vector3(1.02, 0.25, 1.02), Vector3(26, 5.2, 118), MaterialLibrary.solid("ob_cyan", Color(0.55, 0.88, 1.0), 0.1, 0.0, Color(0.45, 0.84, 1.0), 3.4), false)
	var plaza_l := OmniLight3D.new()
	plaza_l.light_color = Color(0.58, 0.84, 1.0)
	plaza_l.light_energy = 7.5
	plaza_l.omni_range = 18.0
	plaza_l.position = Vector3(26, 4.8, 118)
	add_child(plaza_l)
	_place_prop("res://assets/models/props/modular_street_seating/modular_street_seating_1k.gltf", 0.56, Vector3(22.0, 0.0, 115.0), 45.0, Vector3(0.7, 0.6, 2.0))
	_place_prop("res://assets/models/props/modular_street_seating/modular_street_seating_1k.gltf", 0.56, Vector3(30.0, 0.0, 115.0), -45.0, Vector3(0.7, 0.6, 2.0))

	# Concordance Wellness Clinic Facade (West of 4th & Mercer, x: -38..-16, z: 74..82)
	_add_box(Vector3(22, 14, 10), Vector3(-28, 7.0, 76), facade, true)
	MaterialLibrary.create_diegetic_sign(self, Vector3(-26, 3.8, 81.1), Vector3(0, 0, 0), Vector2(6.4, 0.92), Color(0.08, 0.14, 0.18), Color(0.55, 0.85, 0.96),
		"CONCORDANCE WELLNESS CLINIC // WING 04", "VOLUNTARY BASELINE RECALIBRATION · COOPERATIVE RE-TRAINING INTAKE", Color(0.82, 0.95, 1.0))
	_add_box(Vector3(2.4, 2.8, 0.25), Vector3(-26, 1.4, 81.05), MaterialLibrary.solid("inv_sign", Color(0, 0, 0, 0)), false, {
		"id": "wellness_clinic", "label": "Wellness Clinic Wing 04", "sublabel": "[E] Read Intake Notice", "type": "flavor",
		"flavor": "Frost coats the glass doors. Inside, a silent waiting room glows sterile white. Citizens whose Sync drifts below 85% are scheduled here before sunrise."
	})

	# Solid East Maintenance Alley floor & brick back wall (x: 11..18, z: 14..21) so player never falls off!
	_add_box(Vector3(8, 0.26, 8), Vector3(14.5, -0.08, 17.5), sidewalk, true)
	_add_box(Vector3(0.4, 12, 8), Vector3(18.0, 6.0, 17.5), facade, true)
	_add_box(Vector3(8, 12, 0.4), Vector3(14.5, 6.0, 13.8), facade, true)

	# Building 04 Front Facade (with doorway to Hallway at z=14)
	_add_box(Vector3(5.5, 14, 0.5), Vector3(-8.75, 7, 14), facade, true)
	_add_box(Vector3(5.5, 14, 0.5), Vector3(8.75, 7, 14), facade, true)
	_add_box(Vector3(12, 10.4, 0.5), Vector3(0, 8.8, 14), facade, false)

	# Continuous Brutalist Avenue Facades (leaving East Alley z:15..20, Bainbridge Books z:38..50, and Mercer Ave z:81..107 open!)
	_add_box(Vector3(1.2, 18, 24), Vector3(-11.4, 9, 26), facade, true)
	_add_box(Vector3(1.2, 18, 31), Vector3(-11.4, 9, 65.5), facade, true)
	_add_box(Vector3(1.2, 18, 34), Vector3(-11.4, 9, 124), facade, true)
	_add_box(Vector3(1.2, 18, 61), Vector3(11.4, 9, 50.5), facade, true)

	# Overhead Skyway & Gliding Concordance Transit Pod
	_add_box(Vector3(26, 0.65, 3.0), Vector3(0, 7.6, 30), dark_metal, false)
	transit_pod = Node3D.new()
	transit_pod.position = Vector3(-14, 8.55, 30)
	var pod_body := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(5.4, 1.15, 1.5)
	pod_body.mesh = pb
	pod_body.material_override = steel
	var pod_win := MeshInstance3D.new()
	var pw := BoxMesh.new()
	pw.size = Vector3(4.2, 0.36, 1.54)
	pod_win.mesh = pw
	pod_win.position.y = 0.14
	pod_win.material_override = MaterialLibrary.solid("pod_w", Color(0.85, 0.95, 1.0), 0.1, 0.0, Color(0.75, 0.92, 1.0), 3.0)
	transit_pod.add_child(pod_body)
	transit_pod.add_child(pod_win)
	add_child(transit_pod)

	# Sodium-Vapor Streetlamps along 4th Street & Mercer Ave (Real Forward+ SpotLights + Fresnel Volumetric Cones!)
	var cone_shader := load("res://shaders/fresnel_cone.gdshader")
	for lp in [
		Vector2(-6.8, 20), Vector2(6.8, 20), Vector2(-6.8, 32), Vector2(6.8, 32),
		Vector2(-6.8, 46), Vector2(6.8, 46), Vector2(-6.8, 62), Vector2(6.8, 62),
		Vector2(-6.8, 80), Vector2(6.8, 80), Vector2(-6.8, 112), Vector2(6.8, 112),
		Vector2(-24.0, 84), Vector2(-40.0, 84), Vector2(24.0, 84), Vector2(40.0, 84)
	]:
		_add_box(Vector3(0.14, 5.4, 0.14), Vector3(lp.x, 2.7, lp.y), dark_metal, true)
		var arm_x: float = lp.x + (0.75 if lp.x < 0 else -0.75)
		_add_box(Vector3(1.5, 0.1, 0.12), Vector3(arm_x, 5.35, lp.y), dark_metal, false)
		var bulb_x: float = arm_x + (0.5 if lp.x < 0 else -0.5)
		var sl := SpotLight3D.new()
		sl.light_color = Color(1.0, 0.72, 0.42)
		sl.light_energy = 18.0
		sl.spot_range = 24.0
		sl.spot_angle = 58.0
		sl.position = Vector3(bulb_x, 5.1, lp.y)
		sl.rotation_degrees.x = -90.0
		add_child(sl)
		street_spotlights.append(sl)

		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.14
		cm.bottom_radius = 3.2
		cm.height = 5.1
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		cone.position = Vector3(bulb_x, 2.55, lp.y)
		if cone_shader:
			var sm := ShaderMaterial.new()
			sm.shader = cone_shader
			sm.set_shader_parameter("cone_color", Color(1.0, 0.72, 0.40))
			sm.set_shader_parameter("cone_opacity", 0.22)
			cone.material_override = sm
		add_child(cone)

	# Closed "SYNTH-BROTH · NOODLES" Counter + Flickering Warm Neon Sign
	_add_box(Vector3(2.0, 0.14, 4.2), Vector3(-9.8, 2.95, 33.5), dark_metal, false)
	_add_box(Vector3(1.3, 1.0, 3.6), Vector3(-9.9, 0.5, 33.5), steel, true)
	MaterialLibrary.create_diegetic_sign(self, Vector3(-8.82, 2.98, 33.5), Vector3(0, 90, 0), Vector2(3.4, 0.62), Color(0.14, 0.08, 0.04), Color(1.0, 0.60, 0.24),
		"SYNTH-BROTH · NOODLES", "DISTRICT 04 NIGHT COUNTER — CLOSED", Color(1.0, 0.72, 0.36))
	noodle_light = OmniLight3D.new()
	noodle_light.light_color = Color(1.0, 0.60, 0.24)
	noodle_light.light_energy = 4.0
	noodle_light.omni_range = 9.0
	noodle_light.position = Vector3(-8.2, 2.4, 33.5)
	add_child(noodle_light)

	# Shuttered Line 04 Subway Gate + Crisp 1:1 Readable Schedule Board!
	var inv_sign := MaterialLibrary.solid("inv_sign", Color(0, 0, 0, 0))
	_add_box(Vector3(0.9, 3.0, 4.2), Vector3(10.6, 1.5, 44), dark_metal, true)
	MaterialLibrary.create_diegetic_sign(self, Vector3(10.08, 1.55, 44), Vector3(0, -90, 0), Vector2(1.6, 1.12), Color(0.05, 0.08, 0.11), Color(0.94, 0.72, 0.43),
		"LINE 04 SUBWAY // SHUTTERED", "SUSPENDED BY DIRECTORATE ORDER #44-B\n00:00 ZEPHYR SKYWAY PODS .... ACTIVE\n00:15 OLD DISTRICT TUNNEL ... SEALED\n[E] INSPECT TRANSIT BULLETIN", Color(0.94, 0.72, 0.43))
	_add_box(Vector3(0.14, 1.16, 1.66), Vector3(10.05, 1.55, 44), inv_sign, false, {
		"id": "subway_schedule", "label": "Line 04 Transit Schedule Board", "sublabel": "[E] Read Bulletin", "type": "artifact", "artifact_id": "subway_schedule"
	})

	# Civic Sync Kiosk CRM-114 & Digital Debutante Poster
	_add_box(Vector3(1.3, 2.6, 1.1), Vector3(9.2, 1.3, 23), steel, true)
	MaterialLibrary.create_diegetic_sign(self, Vector3(8.50, 1.48, 23), Vector3(0, -90, 0), Vector2(0.88, 1.65), Color(0.10, 0.16, 0.22), Color(0.65, 0.85, 0.96),
		"CIVIC KIOSK // CRM-114", "HARMONY IS CLARITY\nTOLERANCE: 85.0% — 92.0%\n[E] LOG CIVIC MICRO-TASK", Color(0.84, 0.95, 1.0))
	_add_box(Vector3(0.12, 1.7, 0.92), Vector3(8.48, 1.48, 23), inv_sign, false, {
		"id": "sync_kiosk", "label": "Civic Kiosk // CRM-114", "sublabel": "[E] Use Terminal", "type": "kiosk"
	})

	# Utility Junction 04-W
	_add_box(Vector3(0.75, 1.35, 0.9), Vector3(-9.8, 0.68, 27.5), dark_metal, true, {
		"id": "utility_junction", "label": "Utility Junction 04-W", "sublabel": "[E] Inspect Port", "type": "brownout_terminal"
	})

	# Photoscanned Poly Haven Street Props (Payphone, Bench, Trash Can, Alley Barrel)
	_place_prop("res://assets/models/props/korean_public_payphone_01/korean_public_payphone_01_1k.gltf", 2.25, Vector3(-9.2, 0.0, 22.0), 90.0, Vector3(0.9, 2.2, 0.9))
	_place_prop("res://assets/models/props/metal_trash_can/metal_trash_can_1k.gltf", 0.88, Vector3(-6.4, 0.0, 29.5), 24.0, Vector3(0.6, 0.9, 0.6))
	_place_prop("res://assets/models/props/modular_street_seating/modular_street_seating_1k.gltf", 0.56, Vector3(7.6, 0.0, 29.0), -90.0, Vector3(0.7, 0.6, 2.0))
	_place_prop("res://assets/models/props/Barrel_01/Barrel_01_1k.gltf", 0.92, Vector3(14.2, 0.0, 15.6), 30.0, Vector3(0.7, 0.95, 0.7))

	# Elena V. under Overpass Alcove (Photorealistic rigged Avaturn female!)
	_add_box(Vector3(3.4, 0.22, 4.6), Vector3(9.2, 3.2, 34), steel, false)
	var alc_light := OmniLight3D.new()
	alc_light.light_color = Color(0.80, 0.90, 0.98)
	alc_light.light_energy = 3.5
	alc_light.omni_range = 8.0
	alc_light.position = Vector3(8.8, 2.9, 34)
	add_child(alc_light)
	_spawn_human_npc("res://assets/models/humans/avaturn.glb", 1.71, Vector3(9.1, 0.05, 34.0), -90.0, Color(0.32, 0.38, 0.45), {
		"id": "elena_npc", "label": "Elena V.", "sublabel": "[E] Speak", "type": "dialogue", "dialogue_id": "elena"
	})

func _build_bainbridge_books_and_archive() -> void:
	var walnut := MaterialLibrary.pbr("walnut", "res://assets/textures/walnut.jpg", Vector3(2, 2, 1), 0.46, 0.08, Color(0.72, 0.62, 0.54))
	var oak_floor := MaterialLibrary.pbr("oak_shop", "res://assets/textures/oakfloor.jpg", Vector3(3, 4, 1), 0.38, 0.06, Color(0.68, 0.56, 0.46), 2.2, 0.3)
	var shelf_mat := MaterialLibrary.pbr("bookshelf", "res://assets/textures/bookshelf.jpg", Vector3(2, 1, 1), 0.68, 0.04, Color(0.78, 0.70, 0.62))
	var dark_metal := MaterialLibrary.solid("dark_metal", Color(0.09, 0.11, 0.14), 0.36, 0.82)
	var rain_glass_mat := ShaderMaterial.new()
	rain_glass_mat.shader = load("res://shaders/rain_glass.gdshader")

	# Storefront Awning, Warm Amber "BAINBRIDGE BOOKS" Signboard & Diegetic Chalkboard
	_add_box(Vector3(1.8, 0.16, 11.6), Vector3(-10.1, 3.45, 44), dark_metal, false)
	MaterialLibrary.create_diegetic_sign(self, Vector3(-9.22, 3.82, 44.0), Vector3(0, 90, 0), Vector2(4.6, 0.85), Color(0.14, 0.09, 0.05), Color(0.90, 0.70, 0.40),
		"BAINBRIDGE BOOKS", "USED · RARE · UNINDEXED ANALOG ARCHIVES", Color(0.95, 0.78, 0.48))
	MaterialLibrary.create_diegetic_sign(self, Vector3(-8.2, 0.72, 41.2), Vector3(0, 108, 0), Vector2(0.92, 1.24), Color(0.08, 0.09, 0.10), Color(0.32, 0.22, 0.14),
		"BAINBRIDGE BOOKS", "\"THE CAGE HAS THE ANSWERS.\nTHE KEY HAS THE QUESTIONS.\"\n\nOPEN LATE", Color(0.94, 0.88, 0.74))
	_add_box(Vector3(0.16, 1.28, 0.96), Vector3(-8.2, 0.72, 41.2), dark_metal, true, {
		"id": "chalkboard_sign", "label": "Wooden Chalkboard", "sublabel": "[E] Read", "type": "flavor",
		"flavor": "\"THE CAGE HAS THE ANSWERS. THE KEY HAS THE QUESTIONS.\" — Your Echo briefly blurs the chalk."
	})

	# Storefront Glass & Warm Sanctuary Interior (x: -21..-11, z: 38..50)
	_add_box(Vector3(0.2, 3.6, 5.2), Vector3(-11, 1.8, 40.6), rain_glass_mat, true)
	_add_box(Vector3(0.2, 3.6, 4.8), Vector3(-11, 1.8, 47.6), rain_glass_mat, true)
	_add_box(Vector3(0.25, 1.0, 2.0), Vector3(-11, 3.1, 44.2), walnut, false)
	_add_box(Vector3(10, 0.2, 12), Vector3(-16, -0.1, 44), oak_floor, true)
	_add_box(Vector3(10, 0.2, 12), Vector3(-16, 3.6, 44), walnut, true)
	_add_box(Vector3(0.3, 3.6, 12), Vector3(-21, 1.8, 44), walnut, true)
	_add_box(Vector3(2.0, 3.6, 0.3), Vector3(-20.0, 1.8, 38), walnut, true)
	_add_box(Vector3(6.4, 3.6, 0.3), Vector3(-14.2, 1.8, 38), walnut, true)
	_add_box(Vector3(1.6, 1.1, 0.3), Vector3(-18.2, 3.05, 38), walnut, false)
	_add_box(Vector3(10, 3.6, 0.3), Vector3(-16, 1.8, 50), walnut, true)

	for pl in [Vector3(-14, 2.8, 42), Vector3(-18, 2.7, 46.8)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.76, 0.46)
		l.light_energy = 8.8
		l.omni_range = 16.0
		l.position = pl
		add_child(l)

	# 3D Oak Bookcases with Protruding Walnut Shelf Ledges & Dividers
	_add_box(Vector3(0.7, 3.0, 9.6), Vector3(-20.4, 1.5, 44), shelf_mat, true)
	_add_box(Vector3(6.4, 3.0, 0.7), Vector3(-16.8, 1.5, 49.4), shelf_mat, true)
	_add_box(Vector3(0.7, 2.6, 4.4), Vector3(-16.8, 1.3, 44.5), shelf_mat, true)
	for sy in [0.58, 1.15, 1.72, 2.28, 2.86]:
		_add_box(Vector3(0.24, 0.055, 9.6), Vector3(-19.96, sy, 44), walnut, false)
		_add_box(Vector3(6.4, 0.055, 0.24), Vector3(-16.8, sy, 48.96), walnut, false)
		if sy < 2.5:
			_add_box(Vector3(0.96, 0.055, 4.4), Vector3(-16.8, sy, 44.5), walnut, false)

	# Thin Realistic 3D Hardcover Books resting naturally on the 3D shelf ledges
	_spawn_book(Vector3(-19.92, 1.20, 43.2), Color(0.45, 0.18, 0.14), {
		"id": "book_burnout", "label": "Dog-Eared Paperback", "sublabel": "[E] Examine", "type": "artifact", "artifact_id": "book_burnout"
	})
	_spawn_book(Vector3(-16.38, 1.20, 44.5), Color(0.18, 0.30, 0.26), {
		"id": "book_sisyphus", "label": "Cracked Spine Volume", "sublabel": "[E] Examine", "type": "artifact", "artifact_id": "book_sisyphus"
	})
	_spawn_book(Vector3(-14.8, 1.20, 48.92), Color(0.16, 0.23, 0.32), {
		"id": "book_lem", "label": "Vintage Cloth Hardcover", "sublabel": "[E] Examine", "type": "artifact", "artifact_id": "book_lem"
	})
	ego_book_node = _spawn_book(Vector3(-19.90, 1.20, 48.1), Color(0.86, 0.78, 0.64), {
		"id": "ego_tunnel", "label": "Misplaced Cloth-Bound Book", "sublabel": "[E] Pull From Stack", "type": "ego_tunnel"
	})

	# Miles's Counter + Poly Haven Encyclopedia Set + Distinct Miles & Clara Rigged Humans!
	_add_box(Vector3(1.1, 1.0, 3.0), Vector3(-13.4, 0.5, 40.8), walnut, true)
	_place_prop("res://assets/models/props/book_encyclopedia_set_01/book_encyclopedia_set_01_1k.gltf", 0.28, Vector3(-13.25, 1.0, 41.9), 14.0)

	_spawn_human_npc("res://assets/models/humans/avatarsdk.glb", 1.77, Vector3(-14.4, 0.0, 40.8), 90.0, Color(0.46, 0.34, 0.24), {
		"id": "miles_npc", "label": "Miles Bainbridge", "sublabel": "[E] Speak", "type": "dialogue", "dialogue_id": "miles"
	}, Color(0.85, 0.88, 0.92), false, true)

	_spawn_human_npc("res://assets/models/humans/brunette.glb", 1.67, Vector3(-18.6, 0.0, 47.0), 62.0, Color(0.28, 0.30, 0.34), {
		"id": "clara_npc", "label": "Clara Bainbridge", "sublabel": "[E] Speak", "type": "dialogue", "dialogue_id": "clara"
	}, Color.WHITE, true, false)

	# Unlockable Back-Room Archive Door + Secret Archive Room
	archive_door = _add_box(Vector3(1.55, 2.5, 0.16), Vector3(-18.2, 1.25, 38.0), walnut, true, {
		"id": "archive_door", "label": "Unmarked Oak Door", "sublabel": "[E] Check Brass Latch", "type": "archive_door"
	})
	_add_box(Vector3(10, 0.2, 7), Vector3(-16, -0.1, 34.5), oak_floor, true)
	_add_box(Vector3(10, 0.2, 7), Vector3(-16, 3.6, 34.5), walnut, true)
	_add_box(Vector3(0.3, 3.6, 7), Vector3(-21, 1.8, 34.5), walnut, true)
	_add_box(Vector3(0.3, 3.6, 7), Vector3(-11, 1.8, 34.5), walnut, true)
	_add_box(Vector3(10, 3.6, 0.3), Vector3(-16, 1.8, 31.0), walnut, true)
	_add_box(Vector3(3.4, 0.82, 1.35), Vector3(-15.5, 0.41, 34.2), walnut, true)
	var arch_l := OmniLight3D.new()
	arch_l.light_color = Color(0.45, 0.88, 0.66)
	arch_l.light_energy = 3.8
	arch_l.omni_range = 10.0
	arch_l.position = Vector3(-15.5, 2.2, 34.2)
	add_child(arch_l)
	_place_prop("res://assets/models/props/vintage_radio_transceiver/vintage_radio_transceiver_1k.gltf", 0.34, Vector3(-14.3, 0.82, 34.2), 0.0)

func _spawn_book(pos: Vector3, cover_col: Color, interact_data: Dictionary) -> StaticBody3D:
	return _add_box(Vector3(0.21, 0.046, 0.29), pos, MaterialLibrary.solid("bk_%s" % cover_col.to_html(), cover_col, 0.68), false, interact_data)

func _spawn_harmonizer() -> void:
	var harm_script := load("res://scripts/Harmonizer3B.gd")
	var harm := CharacterBody3D.new()
	harm.set_script(harm_script)
	harm.name = "Harmonizer3B"
	add_child(harm)

func _spawn_gpu_rain() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 3200
	rain_particles.lifetime = 1.15
	rain_particles.position = Vector3(0, 11.5, 76.0)
	rain_particles.visibility_aabb = AABB(Vector3(-60, -14, -62), Vector3(120, 20, 140))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(10.5, 1.5, 60.0)
	proc.direction = Vector3(0.05, -1.0, 0.0)
	proc.spread = 2.0
	proc.initial_velocity_min = 14.0
	proc.initial_velocity_max = 18.0
	rain_particles.process_material = proc
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.48, 0.012)
	drop.material = MaterialLibrary.solid("rain_d", Color(0.66, 0.80, 0.92, 0.36), 0.1, 0.0, Color(0.5, 0.66, 0.8), 0.5)
	rain_particles.draw_pass_1 = drop
	add_child(rain_particles)

func unlock_unit2b() -> void:
	if unit2b_door:
		unit2b_door.position.z += 1.75
	if unit2b_seal:
		unit2b_seal.visible = false

func unlock_archive() -> void:
	if archive_door:
		archive_door.position.x -= 1.45

func _process(delta: float) -> void:
	_elapsed += delta
	if transit_pod:
		transit_pod.position.x = fmod(_elapsed * 4.5 + 16.0, 36.0) - 18.0
	if searchlight_pivot:
		searchlight_pivot.rotation.y = sin(_elapsed * 0.22) * 0.95
	for tc in sky_traffic:
		tc["x"] += tc["dir"] * tc["spd"] * delta
		if tc["dir"] > 0.0 and tc["x"] > 48.0: tc["x"] = -48.0
		if tc["dir"] < 0.0 and tc["x"] < -48.0: tc["x"] = 48.0
		(tc["node"] as Node3D).position.x = tc["x"]

	# Organic skeletal idle motion (head sway + subtle arm breathing so arms always stay naturally relaxed!)
	for npc in npcs:
		var skel: Skeleton3D = npc.get("skel")
		if skel == null:
			continue
		var ph: float = npc.get("phase", 0.0)
		var breath := sin(_elapsed * 1.15 + ph) * 0.03
		if npc.has("head_idx"):
			var base_q: Quaternion = npc.get("head_base", Quaternion.IDENTITY)
			var yaw_q := Quaternion(Vector3(0, 1, 0), sin(_elapsed * 0.65 + ph) * 0.14)
			var pitch_q := Quaternion(Vector3(1, 0, 0), sin(_elapsed * 0.42 + ph * 1.7) * 0.05)
			skel.set_bone_pose_rotation(npc["head_idx"], base_q * yaw_q * pitch_q)
		if npc.has("LeftArm_idx"):
			skel.set_bone_pose_rotation(npc["LeftArm_idx"], (npc["LeftArm_q"] as Quaternion) * Quaternion(Vector3(1, 0, 0), breath))
		if npc.has("RightArm_idx"):
			skel.set_bone_pose_rotation(npc["RightArm_idx"], (npc["RightArm_q"] as Quaternion) * Quaternion(Vector3(1, 0, 0), breath))
		if npc.has("LeftFore_idx"):
			skel.set_bone_pose_rotation(npc["LeftFore_idx"], npc["LeftFore_q"])
		if npc.has("RightFore_idx"):
			skel.set_bone_pose_rotation(npc["RightFore_idx"], npc["RightFore_q"])

	# City Brownout Cycle (every 34s, dips for 8s)
	if not GameState.modal_open and not GameState.triptych_active:
		_brownout_clock += delta
		var should_dip := fmod(_brownout_clock, 34.0) > 26.0
		GameState.brownout_active = should_dip
		var dim := (0.28 + randf() * 0.12) if should_dip else 1.0
		for sl in street_spotlights:
			sl.light_energy = 18.0 * dim
		if noodle_light:
			var nf := sin(_elapsed * 7.3) * sin(_elapsed * 23.1)
			var flick := 0.35 if nf > 0.86 else 1.0
			noodle_light.light_energy = 4.0 * flick * dim
