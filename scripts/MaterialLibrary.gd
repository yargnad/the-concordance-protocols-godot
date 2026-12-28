class_name MaterialLibrary
extends RefCounted

static var _mat_cache: Dictionary = {}

static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			return res
	var img := Image.new()
	var abs_path := ProjectSettings.globalize_path(path)
	if img.load(abs_path) == OK:
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	return null

static func _build_normal_from_albedo(path: String, strength: float = 2.4) -> Texture2D:
	var tex := _load_tex(path)
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null:
		return null
	var copy := img.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	if copy.get_width() > 256 or copy.get_height() > 256:
		copy.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	copy.bump_map_to_normal_map(strength)
	copy.generate_mipmaps()
	return ImageTexture.create_from_image(copy)

static func pbr(key: String, tex_path: String, uv_scale := Vector3(1, 1, 1), roughness := 0.72, metallic := 0.08, tint := Color.WHITE, normal_strength := 2.2, clearcoat := 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = uv_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if clearcoat > 0.01:
		mat.clearcoat_enabled = true
		mat.clearcoat = clearcoat
		mat.clearcoat_roughness = 0.08
	var albedo := _load_tex(tex_path)
	if albedo:
		mat.albedo_texture = albedo
	var norm := _build_normal_from_albedo(tex_path, normal_strength)
	if norm:
		mat.normal_enabled = true
		mat.normal_texture = norm
		mat.normal_scale = 1.15
	_mat_cache[key] = mat
	return mat

static func solid(key: String, color: Color, roughness := 0.65, metallic := 0.1, emission := Color.BLACK, emission_energy := 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if color.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	_mat_cache[key] = mat
	return mat

static func create_diegetic_sign(parent: Node3D, pos: Vector3, rot_deg: Vector3, size_m: Vector2, bg_color: Color, border_color: Color, header: String, body_lines: String, header_color := Color(0.94, 0.72, 0.43)) -> MeshInstance3D:
	var frame := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size_m.x, size_m.y, 0.06)
	frame.mesh = box
	frame.position = pos
	frame.rotation_degrees = rot_deg
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = bg_color
	bg_mat.roughness = 0.35
	bg_mat.emission_enabled = true
	bg_mat.emission = bg_color * 1.3
	bg_mat.emission_energy_multiplier = 0.35
	frame.material_override = bg_mat
	parent.add_child(frame)

	# Crisp border trim
	var rim := MeshInstance3D.new()
	var rim_box := BoxMesh.new()
	rim_box.size = Vector3(size_m.x + 0.05, size_m.y + 0.05, 0.04)
	rim.mesh = rim_box
	rim.position = Vector3(0, 0, -0.015)
	rim.material_override = solid("sign_rim_%s" % border_color.to_html(), border_color, 0.3, 0.6, border_color, 0.4)
	frame.add_child(rim)

	# Razor-sharp SDF Label3D typography readable from any angle!
	var lbl_h := Label3D.new()
	lbl_h.text = header
	lbl_h.font_size = 38
	lbl_h.pixel_size = 0.0022 * minf(size_m.x, 1.5)
	lbl_h.modulate = header_color
	lbl_h.outline_size = 4
	lbl_h.outline_modulate = Color(0.02, 0.03, 0.04, 0.9)
	lbl_h.position = Vector3(0, size_m.y * 0.28, 0.036)
	lbl_h.shaded = false
	frame.add_child(lbl_h)

	var lbl_b := Label3D.new()
	lbl_b.text = body_lines
	lbl_b.font_size = 24
	lbl_b.pixel_size = 0.0018 * minf(size_m.x, 1.5)
	lbl_b.modulate = Color(0.86, 0.91, 0.95)
	lbl_b.outline_size = 3
	lbl_b.outline_modulate = Color(0.02, 0.03, 0.04, 0.85)
	lbl_b.position = Vector3(0, -size_m.y * 0.08, 0.036)
	lbl_b.shaded = false
	frame.add_child(lbl_b)

	return frame
