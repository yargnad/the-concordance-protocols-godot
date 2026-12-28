extends CharacterBody3D

# Hovering R2-D2 x Matrix Sentinel 3B-Model Harmonizer with real CharacterBody3D collision
# and weighted "weeble-wobble" gyroscopic physics!

var patrol_x: float = -1.5
var patrol_center_z: float = 31.0
var patrol_amp: float = 11.5
var patrol_speed: float = 0.32
var elapsed: float = 0.0
var wobble_impulse: float = 0.0
var alert_cooldown: float = 0.0

var chassis_pivot: Node3D
var head_pivot: Node3D
var thruster_ring: MeshInstance3D
var arm_l_root: Node3D
var arm_l_elbow: Node3D
var arm_r_root: Node3D
var arm_r_elbow: Node3D
var scan_cone: MeshInstance3D
var scan_light: SpotLight3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	position = Vector3(patrol_x, 0.0, patrol_center_z)

	# Solid physics cylinder so the Harmonizer NEVER passes through Jonas!
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.58
	cyl.height = 1.75
	col.shape = cyl
	col.position = Vector3(0, 0.95, 0)
	add_child(col)

	chassis_pivot = Node3D.new()
	chassis_pivot.position = Vector3(0, 0.24, 0)
	add_child(chassis_pivot)

	var hull_mat := MaterialLibrary.pbr("harm_hull", "res://assets/textures/harm_ceramic.jpg", Vector3(2, 2, 1), 0.36, 0.48, Color(0.72, 0.78, 0.84), 2.8, 0.35)
	var titanium_mat := MaterialLibrary.solid("harm_ti", Color(0.11, 0.14, 0.17), 0.32, 0.85)
	var chrome_mat := MaterialLibrary.solid("harm_chrome", Color(0.48, 0.55, 0.61), 0.22, 0.92)
	var cyan_glow := MaterialLibrary.solid("harm_cyan", Color(0.55, 0.92, 1.0), 0.1, 0.0, Color(0.45, 0.88, 1.0), 3.2)
	var amber_trim := MaterialLibrary.solid("harm_amber", Color(0.84, 0.56, 0.28), 0.35, 0.6, Color(0.88, 0.55, 0.22), 1.4)

	# Heavy-bottomed snowman/weeble-wobble chassis (weighted bell base + tapered mid-torso)
	var base_bell := MeshInstance3D.new()
	var sph_base := SphereMesh.new()
	sph_base.radius = 0.46
	sph_base.height = 0.78
	sph_base.radial_segments = 32
	sph_base.rings = 16
	base_bell.mesh = sph_base
	base_bell.position = Vector3(0, 0.36, 0)
	base_bell.material_override = hull_mat
	chassis_pivot.add_child(base_bell)

	var mid_torso := MeshInstance3D.new()
	var cyl_mid := CylinderMesh.new()
	cyl_mid.top_radius = 0.25
	cyl_mid.bottom_radius = 0.38
	cyl_mid.height = 0.62
	cyl_mid.radial_segments = 32
	mid_torso.mesh = cyl_mid
	mid_torso.position = Vector3(0, 0.88, 0)
	mid_torso.material_override = hull_mat
	chassis_pivot.add_child(mid_torso)

	var belly_band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.465
	band_mesh.bottom_radius = 0.472
	band_mesh.height = 0.15
	belly_band.mesh = band_mesh
	belly_band.position = Vector3(0, 0.36, 0)
	belly_band.material_override = titanium_mat
	chassis_pivot.add_child(belly_band)

	var collar_ring := MeshInstance3D.new()
	var c_torus := TorusMesh.new()
	c_torus.inner_radius = 0.23
	c_torus.outer_radius = 0.29
	collar_ring.mesh = c_torus
	collar_ring.position = Vector3(0, 1.08, 0)
	collar_ring.material_override = amber_trim
	chassis_pivot.add_child(collar_ring)

	# Magnetic cyan repulsor thruster ring underneath the weighted base
	thruster_ring = MeshInstance3D.new()
	var t_torus := TorusMesh.new()
	t_torus.inner_radius = 0.22
	t_torus.outer_radius = 0.31
	thruster_ring.mesh = t_torus
	thruster_ring.position = Vector3(0, 0.02, 0)
	thruster_ring.material_override = cyan_glow
	chassis_pivot.add_child(thruster_ring)

	var under_light := OmniLight3D.new()
	under_light.light_color = Color(0.48, 0.86, 1.0)
	under_light.light_energy = 2.8
	under_light.omni_range = 5.5
	under_light.position = Vector3(0, 0.08, 0)
	chassis_pivot.add_child(under_light)

	# Rotating R2-D2 Domed Optical Sensor Head + Cyclops Iris + Antenna
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 1.22, 0)
	chassis_pivot.add_child(head_pivot)

	var dome := MeshInstance3D.new()
	var d_sph := SphereMesh.new()
	d_sph.radius = 0.26
	d_sph.height = 0.48
	d_sph.is_hemisphere = true
	dome.mesh = d_sph
	dome.material_override = hull_mat
	head_pivot.add_child(dome)

	var eye_house := MeshInstance3D.new()
	var e_cyl := CylinderMesh.new()
	e_cyl.top_radius = 0.068
	e_cyl.bottom_radius = 0.078
	e_cyl.height = 0.09
	eye_house.mesh = e_cyl
	eye_house.rotation_degrees.x = 90.0
	eye_house.position = Vector3(0, 0.11, 0.22)
	eye_house.material_override = titanium_mat
	head_pivot.add_child(eye_house)

	var eye_lens := MeshInstance3D.new()
	var l_sph := SphereMesh.new()
	l_sph.radius = 0.052
	l_sph.height = 0.104
	eye_lens.mesh = l_sph
	eye_lens.position = Vector3(0, 0.11, 0.26)
	eye_lens.material_override = cyan_glow
	head_pivot.add_child(eye_lens)

	var ant := MeshInstance3D.new()
	var a_cyl := CylinderMesh.new()
	a_cyl.top_radius = 0.006
	a_cyl.bottom_radius = 0.009
	a_cyl.height = 0.24
	ant.mesh = a_cyl
	ant.position = Vector3(-0.14, 0.28, -0.05)
	ant.rotation_degrees.z = 12.0
	ant.material_override = chrome_mat
	head_pivot.add_child(ant)

	# Multi-Jointed Matrix Sentinel Manipulator Arms (Left & Right)
	var l_parts := _build_sentinel_arm(-1.0, titanium_mat, chrome_mat, cyan_glow)
	arm_l_root = l_parts[0]
	arm_l_elbow = l_parts[1]
	chassis_pivot.add_child(arm_l_root)

	var r_parts := _build_sentinel_arm(1.0, titanium_mat, chrome_mat, cyan_glow)
	arm_r_root = r_parts[0]
	arm_r_elbow = r_parts[1]
	chassis_pivot.add_child(arm_r_root)

	# Real Forward+ Volumetric Cyan Scanner SpotLight + Fresnel Cone
	scan_light = SpotLight3D.new()
	scan_light.light_color = Color(0.55, 0.86, 1.0)
	scan_light.light_energy = 6.5
	scan_light.spot_range = 11.0
	scan_light.spot_angle = 26.0
	scan_light.position = Vector3(0, 1.32, 0.28)
	scan_light.rotation_degrees.y = 180.0
	chassis_pivot.add_child(scan_light)

	scan_cone = MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.12
	cone_mesh.bottom_radius = 2.0
	cone_mesh.height = 6.0
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	scan_cone.mesh = cone_mesh
	scan_cone.rotation_degrees.x = -90.0
	scan_cone.position = Vector3(0, 1.32, 3.25)
	var cone_shader := load("res://shaders/fresnel_cone.gdshader")
	if cone_shader:
		var sm := ShaderMaterial.new()
		sm.shader = cone_shader
		sm.set_shader_parameter("cone_color", Color(0.56, 0.84, 1.0))
		sm.set_shader_parameter("cone_opacity", 0.22)
		scan_cone.material_override = sm
	chassis_pivot.add_child(scan_cone)

func _build_sentinel_arm(side_sign: float, ti_mat: Material, ch_mat: Material, glow_mat: Material) -> Array:
	var root := Node3D.new()
	root.position = Vector3(side_sign * 0.30, 1.02, 0.04)

	var sh := MeshInstance3D.new()
	var sh_s := SphereMesh.new()
	sh_s.radius = 0.058
	sh_s.height = 0.116
	sh.mesh = sh_s
	sh.material_override = ti_mat
	root.add_child(sh)

	var upper := MeshInstance3D.new()
	var u_c := CylinderMesh.new()
	u_c.top_radius = 0.026
	u_c.bottom_radius = 0.020
	u_c.height = 0.34
	upper.mesh = u_c
	upper.position = Vector3(side_sign * 0.08, -0.14, 0.08)
	upper.rotation_degrees = Vector3(22.0, 0.0, side_sign * 26.0)
	upper.material_override = ch_mat
	root.add_child(upper)

	var elbow := Node3D.new()
	elbow.position = Vector3(side_sign * 0.16, -0.28, 0.16)
	root.add_child(elbow)

	var el_ring := MeshInstance3D.new()
	var er_t := TorusMesh.new()
	er_t.inner_radius = 0.028
	er_t.outer_radius = 0.042
	el_ring.mesh = er_t
	el_ring.material_override = glow_mat
	elbow.add_child(el_ring)

	var fore := MeshInstance3D.new()
	var f_c := CylinderMesh.new()
	f_c.top_radius = 0.020
	f_c.bottom_radius = 0.014
	f_c.height = 0.30
	fore.mesh = f_c
	fore.position = Vector3(-side_sign * 0.04, -0.05, 0.14)
	fore.rotation_degrees = Vector3(68.0, 0.0, -side_sign * 14.0)
	fore.material_override = ch_mat
	elbow.add_child(fore)

	return [root, elbow]

func trigger_bump_wobble() -> void:
	wobble_impulse = minf(1.0, wobble_impulse + 0.72)

func _physics_process(delta: float) -> void:
	if GameState.modal_open or GameState.triptych_active:
		return
	elapsed += delta
	alert_cooldown = maxf(0.0, alert_cooldown - delta)
	wobble_impulse = maxf(0.0, wobble_impulse - delta * 1.45)

	var target_z := patrol_center_z + sin(elapsed * patrol_speed) * patrol_amp
	var vel_z := (target_z - global_position.z) / maxf(delta, 0.001)
	velocity = Vector3((patrol_x - global_position.x) * 4.0, 0.0, clampf(vel_z, -3.5, 3.5))
	move_and_slide()

	# Smooth yaw toward travel direction
	var target_yaw := 0.0 if vel_z >= 0.0 else PI
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 4.0, 0.0, 1.0))

	# Heavy-bottomed gyroscopic weeble-wobble hover physics
	chassis_pivot.position.y = 0.24 + sin(elapsed * 2.8) * 0.055
	chassis_pivot.rotation.x = absf(vel_z) * 0.032 + sin(elapsed * 5.2) * (0.035 + wobble_impulse * 0.22)
	chassis_pivot.rotation.z = cos(elapsed * 4.4) * (0.045 + wobble_impulse * 0.25)

	# R2-D2 dome sweep, repulsor pulse & Sentinel arm articulation
	head_pivot.rotation.y = sin(elapsed * 1.35) * 0.44
	var th := 0.94 + sin(elapsed * 12.0) * 0.08
	thruster_ring.scale = Vector3(th, 1.0, th)
	arm_l_root.rotation.x = sin(elapsed * 2.2) * 0.14
	arm_l_elbow.rotation.x = cos(elapsed * 3.1) * 0.18
	arm_r_root.rotation.x = cos(elapsed * 2.2 + 0.8) * 0.14
	arm_r_elbow.rotation.x = sin(elapsed * 3.1 + 0.8) * 0.18

	# Dim scanner during municipal brownout
	scan_light.light_energy = 1.2 if GameState.brownout_active else 6.5
	if scan_cone.material_override is ShaderMaterial:
		(scan_cone.material_override as ShaderMaterial).set_shader_parameter("cone_opacity", 0.05 if GameState.brownout_active else 0.22)
