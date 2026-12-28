extends CharacterBody3D

signal interactable_focused(data: Dictionary)
signal interact_triggered(data: Dictionary)
signal zone_changed(zone_id: String, zone_label: String)

const WALK_SPEED := 3.6
const SPRINT_SPEED := 5.6
const GRAVITY := 18.0

var yaw: float = 0.0
var pitch: float = 0.0
var bob_clock: float = 0.0
var focused_data: Dictionary = {}

var head_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var interact_ray: RayCast3D
var avatar_root: Node3D
var avatar_bones: Dictionary = {}
var avatar_base_q: Dictionary = {}

func _ready() -> void:
	collision_layer = 1
	collision_mask = 3 # Collides with World (1) AND Dynamic NPCs/Harmonizer (2)!
	position = Vector3(0.4, 0.05, 1.8)

	if not has_node("PlayerCollider"):
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.72
		col.shape = cap
		col.position = Vector3(0, 0.88, 0)
		add_child(col)

	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 1.62, 0)
	add_child(head_pivot)

	# SpringArm3D prevents 3rd-person camera from ever clipping through walls!
	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 0.0
	spring_arm.margin = 0.25
	spring_arm.collision_mask = 1
	head_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = GameState.config.get("fov", 70.0)
	camera.near = 0.08
	camera.far = 260.0
	camera.current = true
	spring_arm.add_child(camera)

	interact_ray = RayCast3D.new()
	interact_ray.target_position = Vector3(0, 0, -3.4)
	interact_ray.collision_mask = 4 # Interactables layer
	interact_ray.collide_with_areas = true
	interact_ray.collide_with_bodies = true
	camera.add_child(interact_ray)

	# 3rd-Person Playable Jonas Avatar (real rigged human GLB!)
	avatar_root = Node3D.new()
	avatar_root.visible = false
	add_child(avatar_root)
	_load_jonas_avatar()

	GameState.settings_changed.connect(_apply_camera_settings)
	_apply_camera_settings()

func _load_jonas_avatar() -> void:
	if not ResourceLoader.exists("res://assets/models/humans/avatarsdk.glb"):
		return
	var packed = load("res://assets/models/humans/avatarsdk.glb")
	if not packed:
		return
	var inst: Node3D = packed.instantiate()
	avatar_root.add_child(inst)
	inst.rotation.y = PI
	# Dark charcoal noir jacket tint while preserving realistic face/skin!
	_style_and_relax_avatar(inst, Color(0.24, 0.28, 0.32))

func _style_and_relax_avatar(root: Node3D, outfit_tint: Color) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var nm := mi.name.to_lower()
		if nm.contains("outfit") or nm.contains("top") or nm.contains("bottom") or nm.contains("shoe"):
			for s in range(mi.get_surface_override_material_count()):
				var m = mi.get_active_material(s)
				if m is StandardMaterial3D:
					var dup := m.duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color * outfit_tint
					dup.roughness = maxf(dup.roughness, 0.65)
					mi.set_surface_override_material(s, dup)
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel:
		for bname in ["LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "Spine2"]:
			var idx := skel.find_bone(bname)
			if idx != -1:
				avatar_bones[bname] = idx
				avatar_base_q[bname] = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
		# Lower arms from T-pose into natural relaxed standing pose using exact bone rest
		for side in ["Left", "Right"]:
			var aname: String = side + "Arm"
			if avatar_bones.has(aname):
				var rq: Quaternion = (avatar_base_q[aname] as Quaternion) * Quaternion(Vector3(1, 0, 0), 1.34)
				avatar_base_q[aname + "_relaxed"] = rq
				skel.set_bone_pose_rotation(avatar_bones[aname], rq)
			var fname: String = side + "ForeArm"
			if avatar_bones.has(fname):
				var bend := 0.20 if side == "Left" else -0.20
				var fq: Quaternion = (avatar_base_q[fname] as Quaternion) * Quaternion(Vector3(0, 0, 1), bend)
				skel.set_bone_pose_rotation(avatar_bones[fname], fq)
		skel.force_update_all_bone_transforms()
		avatar_bones["_skel"] = skel

func _apply_camera_settings() -> void:
	camera.fov = GameState.config.get("fov", 70.0)
	var is_third: bool = GameState.config.get("cam_mode", "first") == "third"
	avatar_root.visible = is_third
	if is_third:
		spring_arm.spring_length = 2.65
		var sh: String = GameState.config.get("shoulder", "right")
		var x_off := 0.52 if sh == "right" else (-0.52 if sh == "left" else 0.0)
		spring_arm.position = Vector3(x_off, 0.14, 0.0)
	else:
		spring_arm.spring_length = 0.0
		spring_arm.position = Vector3.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if GameState.modal_open or GameState.triptych_active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = float(GameState.config.get("sensitivity", 1.0)) * 0.0022
		var x_sign: float = -1.0 if GameState.config.get("invert_x", false) else 1.0
		var y_sign: float = 1.0 if GameState.config.get("invert_y", false) else -1.0
		yaw -= event.relative.x * sens * x_sign
		pitch = clampf(pitch + event.relative.y * sens * y_sign, -1.25, 1.25)
		rotation.y = yaw
		head_pivot.rotation.x = pitch
	elif event.is_action_pressed("toggle_camera"):
		GameState.config["cam_mode"] = "third" if GameState.config.get("cam_mode", "first") == "first" else "first"
		_apply_camera_settings()
		GameState.settings_changed.emit()
	elif event.is_action_pressed("toggle_shoulder"):
		var cur: String = GameState.config.get("shoulder", "right")
		GameState.config["shoulder"] = "left" if cur == "right" else ("center" if cur == "left" else "right")
		_apply_camera_settings()
		GameState.settings_changed.emit()
	elif event.is_action_pressed("interact") and not focused_data.is_empty():
		interact_triggered.emit(focused_data)

func _physics_process(delta: float) -> void:
	if GameState.modal_open or GameState.triptych_active:
		velocity = Vector3.ZERO
		return

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	var input_dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_forward", "move_back")
	)
	var move_vec := (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var spd := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if move_vec.length() > 0.01:
		velocity.x = lerpf(velocity.x, move_vec.x * spd, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_vec.z * spd, clampf(delta * 12.0, 0.0, 1.0))
		bob_clock += delta * (9.5 if Input.is_action_pressed("sprint") else 6.8)
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	move_and_slide()

	# Trigger Harmonizer weeble-wobble physics impulse if we collide with it!
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider and collider.has_method("trigger_bump_wobble"):
			collider.trigger_bump_wobble()
			if collider.alert_cooldown <= 0.0:
				collider.alert_cooldown = 4.5
				GameState.adjust_sync(-0.6, "Physical contact with 3B-Model Harmonizer repulsor field.")

	# Subtle 1st-person head-bob & 3rd-person walking stride
	var moving := Vector2(velocity.x, velocity.z).length() > 0.35
	if GameState.config.get("cam_mode", "first") == "first" and GameState.config.get("head_bob", true):
		head_pivot.position.y = 1.62 + (sin(bob_clock) * 0.032 if moving else 0.0)
	else:
		head_pivot.position.y = 1.62
	if global_position.y < -2.5:
		global_position = Vector3(0.0, 0.25, 42.0)
		velocity = Vector3.ZERO
	_animate_avatar_stride(moving)

	# Raycast interactable detection
	_update_focus()
	_update_zone()

func _animate_avatar_stride(moving: bool) -> void:
	if not avatar_root.visible or not avatar_bones.has("_skel"):
		return
	var skel: Skeleton3D = avatar_bones["_skel"]
	var swing := sin(bob_clock) * 0.35 if moving else 0.0
	if avatar_bones.has("LeftUpLeg"):
		skel.set_bone_pose_rotation(avatar_bones["LeftUpLeg"], avatar_base_q["LeftUpLeg"] * Quaternion(Vector3(1, 0, 0), swing))
	if avatar_bones.has("RightUpLeg"):
		skel.set_bone_pose_rotation(avatar_bones["RightUpLeg"], avatar_base_q["RightUpLeg"] * Quaternion(Vector3(1, 0, 0), -swing))
	if avatar_bones.has("LeftArm") and avatar_base_q.has("LeftArm_relaxed"):
		skel.set_bone_pose_rotation(avatar_bones["LeftArm"], avatar_base_q["LeftArm_relaxed"] * Quaternion(Vector3(0, 0, 1), -swing * 0.45))
	if avatar_bones.has("RightArm") and avatar_base_q.has("RightArm_relaxed"):
		skel.set_bone_pose_rotation(avatar_bones["RightArm"], avatar_base_q["RightArm_relaxed"] * Quaternion(Vector3(0, 0, 1), -swing * 0.45))

func _update_focus() -> void:
	var next_data: Dictionary = {}
	if interact_ray.is_colliding():
		var hit := interact_ray.get_collider()
		if hit and hit.has_meta("interact_data"):
			next_data = hit.get_meta("interact_data")
	if next_data != focused_data:
		focused_data = next_data
		interactable_focused.emit(focused_data)

var _wander_cooldown: float = 0.0

func _update_zone() -> void:
	if _wander_cooldown > 0.0:
		_wander_cooldown -= get_physics_process_delta_time()

	var x := global_position.x
	var z := global_position.z

	# Soft organic Echo / HAU wandering nudge instead of artificial barricades!
	if (z > 106.0 or absf(x) > 36.0) and _wander_cooldown <= 0.0:
		_wander_cooldown = 18.0
		if GameState.flags.get("has_ego_tunnel", false):
			GameState.callout_requested.emit(
				"// HAU · QUIET SUGGESTION",
				"STAY NEAR 4TH STREET",
				"Nothing out past Mercer but wet concrete and relay towers, Jonas. What we need is back at Bainbridge Books and Unit 3A.",
				Color(0.94, 0.72, 0.43)
			)
		else:
			GameState.callout_requested.emit(
				"ECHO // ROUTE ADVISORY",
				"OUTSIDE DOMESTIC RADIUS",
				"Recommended evening route remains within 4th Street and Building 04. Extended wandering beyond Mercer Ave may register as baseline drift.",
				Color(0.58, 0.80, 0.94)
			)

	# Gentle fog-edge clamp at the far outer limits of the open grid so you can never fall off
	if z > 138.0:
		global_position.z = 137.5
		velocity.z = minf(velocity.z, 0.0)
	if absf(x) > 53.0 and z >= 80.0 and z <= 108.0:
		global_position.x = clampf(x, -52.5, 52.5)
		velocity.x = 0.0

	var z_id := "street"
	var z_lbl := "OLD DISTRICT · 4TH STREET"
	if z < 4.0 and absf(x) < 6.5:
		z_id = "apartment"
		z_lbl = "JONAS'S APARTMENT · 3F"
	elif z < 14.0 and x > 6.0:
		z_id = "unit2b"
		z_lbl = "UNIT 2B · SEALED ARCHITECT"
	elif z < 14.0 and absf(x) < 6.5:
		z_id = "hallway"
		z_lbl = "BUILDING 04 · HALLWAY"
	elif x > 11.0 and z >= 14.0 and z <= 21.0:
		z_id = "street"
		z_lbl = "4TH STREET · EAST MAINTENANCE ALLEY"
	elif x < -11.0 and z >= 31.0 and z < 38.0:
		z_id = "bookshop"
		z_lbl = "BAINBRIDGE · SECRET ARCHIVE"
	elif x < -11.0 and z >= 38.0 and z <= 50.0:
		z_id = "bookshop"
		z_lbl = "BAINBRIDGE BOOKS · SANCTUARY"
	elif x > 12.0 and z >= 104.0:
		z_id = "street"
		z_lbl = "SECTOR 04 · RAIN PLAZA"
	elif z >= 81.0 and z <= 107.0 and absf(x) > 12.0:
		z_id = "street"
		z_lbl = "MERCER AVENUE · SECTOR 04"
	elif z > 78.0:
		z_id = "street"
		z_lbl = "4TH & MERCER INTERSECTION"

	if z_id != GameState.current_zone or z_lbl != GameState.current_zone_label:
		GameState.current_zone = z_id
		GameState.current_zone_label = z_lbl
		zone_changed.emit(z_id, z_lbl)
