class_name CameraManager
extends Node3D

signal camera_mode_changed(mode_name: String)

enum CameraMode { FIRST_PERSON, THIRD_PERSON }

var mode: CameraMode = CameraMode.THIRD_PERSON
var lock_target: Node3D = null
var yaw: float = 0.0:
	set(v):
		yaw = v
		if not _updating_smooth_look:
			_target_yaw = v
var pitch: float = -0.14:
	set(v):
		pitch = clampf(v, min_pitch, max_pitch)
		if not _updating_smooth_look:
			_target_pitch = pitch
var mouse_sensitivity: float = 0.0028
var touch_sensitivity: float = 0.0048
var sensitivity_scale: float = 1.0
var invert_y: bool = false
var invert_x: bool = false
var look_smoothing: float = 24.0
var min_pitch: float = -1.25
var max_pitch: float = 1.28
var look_enabled: bool = true
var external_touch_pad_active: bool = false

var camera: Camera3D = null

var _head_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _fp_weapon_pivot: Node3D = null
var _fp_weapon_holder: Node3D = null
var _fp_arm_node: Node3D = null
var _fp_sleeve_mat: StandardMaterial3D = null
var _fp_glove_mat: StandardMaterial3D = null
var _character_visual: Node3D = null
var _look_touch_index: int = -1
var _target_yaw: float = 0.0
var _target_pitch: float = -0.14
var _updating_smooth_look: bool = false

var _cam_blend: float = 1.0 # 0.0 = FPP, 1.0 = TPP
var _swing_timer: float = 0.0
var _swing_duration: float = 0.28
var _swing_style: int = 1
var _use_item_timer: float = 0.0
var _swap_timer: float = 0.0
var _bob_phase: float = 0.0
var _sway_offset: Vector2 = Vector2.ZERO
var _strafe_tilt: float = 0.0
var _land_dip: float = 0.0
var _land_vel: float = 0.0
var _shake_amount: float = 0.0
var _base_head_y: float = 1.56
const TPP_SPRING_LENGTH := 4.4


func _ready() -> void:
	ensure_rig()


func ensure_rig() -> void:
	if _head_pivot != null:
		return
	_build_rig()
	set_camera_mode(CameraMode.THIRD_PERSON, true)


func _build_rig() -> void:
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, _base_head_y, 0.0)
	add_child(_head_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraSpringArm"
	_spring_arm.spring_length = 0.0
	_spring_arm.margin = 0.22
	var cam_shape := SphereShape3D.new()
	cam_shape.radius = 0.24
	_spring_arm.shape = cam_shape
	_spring_arm.collision_mask = 4 | 8
	_head_pivot.add_child(_spring_arm)

	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 74.0
	camera.near = 0.08
	camera.far = 180.0
	_spring_arm.add_child(camera)

	_fp_weapon_pivot = Node3D.new()
	_fp_weapon_pivot.name = "FPWeaponPivot"
	_fp_weapon_pivot.position = Vector3(0.42, -0.34, -0.62)
	camera.add_child(_fp_weapon_pivot)

	# Stylized First-Person Forearm + Gauntlet holding the weapon/axe
	_fp_arm_node = Node3D.new()
	_fp_arm_node.name = "FPHandVisual"
	_fp_weapon_pivot.add_child(_fp_arm_node)

	_fp_sleeve_mat = StandardMaterial3D.new()
	_fp_sleeve_mat.albedo_color = Color(0.24, 0.26, 0.28)
	_fp_sleeve_mat.roughness = 0.80

	_fp_glove_mat = StandardMaterial3D.new()
	_fp_glove_mat.albedo_color = Color(0.32, 0.22, 0.15)
	_fp_glove_mat.roughness = 0.72

	var forearm := MeshInstance3D.new()
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.062
	arm_mesh.height = 0.42
	forearm.mesh = arm_mesh
	forearm.position = Vector3(0.05, -0.14, 0.16)
	forearm.rotation_degrees = Vector3(68.0, -14.0, 12.0)
	forearm.material_override = _fp_sleeve_mat
	forearm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fp_arm_node.add_child(forearm)

	var hand := MeshInstance3D.new()
	var hand_mesh := BoxMesh.new()
	hand_mesh.size = Vector3(0.11, 0.11, 0.13)
	hand.mesh = hand_mesh
	hand.position = Vector3(0.0, -0.02, -0.01)
	hand.material_override = _fp_glove_mat
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fp_arm_node.add_child(hand)

	_fp_weapon_holder = Node3D.new()
	_fp_weapon_holder.name = "FPWeaponHolder"
	_fp_weapon_pivot.add_child(_fp_weapon_holder)


func bind_character_visual(char_node: Node3D) -> void:
	_character_visual = char_node
	_sync_mode_visibility()


func set_fp_armor_style(armor_id: String) -> void:
	const _WVH := preload("res://systems/weapon_visual_helper.gd")
	var cols := _WVH.get_fp_armor_colors(armor_id)
	if _fp_sleeve_mat != null:
		_fp_sleeve_mat.albedo_color = cols["sleeve"] as Color
		_fp_sleeve_mat.metallic = float(cols["metallic"])
		_fp_sleeve_mat.roughness = float(cols["roughness"])
	if _fp_glove_mat != null:
		_fp_glove_mat.albedo_color = cols["glove"] as Color
		_fp_glove_mat.metallic = float(cols["metallic"]) * 0.75
		_fp_glove_mat.roughness = float(cols["roughness"])


func set_fp_weapon_model(model_path: String, weapon_id: String = "", upgrade_level: int = 0, enable_light: bool = false) -> void:
	if _fp_weapon_holder == null:
		return
	for ch in _fp_weapon_holder.get_children():
		ch.queue_free()
	if model_path == "":
		return
	const _WVH := preload("res://systems/weapon_visual_helper.gd")
	var wnode := _WVH.build_weapon_node(model_path, weapon_id, upgrade_level, true, enable_light)
	if wnode != null:
		_fp_weapon_holder.add_child(wnode)
		_swap_timer = 0.24


static func build_torch_visual(with_light: bool = true) -> Node3D:
	var root := Node3D.new()
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.46, 0.28, 0.14)
	shaft_mat.roughness = 0.88

	var wrap_mat := StandardMaterial3D.new()
	wrap_mat.albedo_color = Color(0.28, 0.30, 0.34)
	wrap_mat.roughness = 0.65
	wrap_mat.metallic = 0.4

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.72, 0.22)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.52, 0.12)
	flame_mat.emission_energy_multiplier = 2.8

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.028
	sm.bottom_radius = 0.022
	sm.height = 0.44
	sm.radial_segments = 6
	shaft.mesh = sm
	shaft.position = Vector3(0.0, 0.14, -0.02)
	shaft.material_override = shaft_mat
	root.add_child(shaft)

	var wrap := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.040
	wm.bottom_radius = 0.032
	wm.height = 0.09
	wm.radial_segments = 6
	wrap.mesh = wm
	wrap.position = Vector3(0.0, 0.34, -0.02)
	wrap.material_override = wrap_mat
	root.add_child(wrap)

	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.055
	fm.height = 0.14
	fm.radial_segments = 8
	fm.rings = 5
	flame.mesh = fm
	flame.position = Vector3(0.0, 0.44, -0.02)
	flame.material_override = flame_mat
	root.add_child(flame)

	if with_light:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.34)
		light.light_energy = 1.85
		light.omni_range = 11.5
		light.shadow_enabled = false
		light.position = Vector3(0.0, 0.48, -0.04)
		root.add_child(light)
	return root


func set_fp_held_prop(prop_kind: String) -> void:
	if _fp_weapon_holder == null:
		return
	for ch in _fp_weapon_holder.get_children():
		ch.queue_free()
	if prop_kind == "":
		_swap_timer = 0.18
		return

	var root := Node3D.new()
	match prop_kind:
		"torch":
			root = CameraManager.build_torch_visual(true)
			root.rotation_degrees = Vector3(-16.0, 10.0, 8.0)
		"berries":
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.92, 0.20, 0.34)
			bmat.roughness = 0.28
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(0.24, 0.68, 0.28)
			lmat.roughness = 0.72
			var sph := SphereMesh.new()
			sph.radius = 0.055
			sph.height = 0.11
			sph.radial_segments = 8
			sph.rings = 5
			var offsets: Array[Vector3] = [
				Vector3(-0.04, 0.06, -0.02),
				Vector3(0.04, 0.06, -0.02),
				Vector3(0.0, 0.11, -0.04),
			]
			for off in offsets:
				var m := MeshInstance3D.new()
				m.mesh = sph
				m.position = off
				m.material_override = bmat
				root.add_child(m)
			var leaf := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.11, 0.018, 0.06)
			leaf.mesh = lm
			leaf.position = Vector3(0.0, 0.15, -0.02)
			leaf.rotation_degrees = Vector3(12.0, 20.0, -14.0)
			leaf.material_override = lmat
			root.add_child(leaf)
		"wood":
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(0.54, 0.34, 0.18)
			wmat.roughness = 0.88
			var lg_m := CylinderMesh.new()
			lg_m.top_radius = 0.045
			lg_m.bottom_radius = 0.048
			lg_m.height = 0.28
			lg_m.radial_segments = 7
			var lg1 := MeshInstance3D.new()
			lg1.mesh = lg_m
			lg1.position = Vector3(0.0, 0.07, -0.04)
			lg1.rotation_degrees = Vector3(14.0, 28.0, 76.0)
			lg1.material_override = wmat
			root.add_child(lg1)
			var lg2 := MeshInstance3D.new()
			lg2.mesh = lg_m
			lg2.position = Vector3(0.02, 0.13, -0.05)
			lg2.rotation_degrees = Vector3(8.0, -18.0, 82.0)
			lg2.material_override = wmat
			root.add_child(lg2)
		"stone":
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(0.56, 0.59, 0.63)
			smat.roughness = 0.90
			var rock := MeshInstance3D.new()
			var rm := SphereMesh.new()
			rm.radius = 0.095
			rm.height = 0.15
			rm.radial_segments = 7
			rm.rings = 4
			rock.mesh = rm
			rock.position = Vector3(0.0, 0.09, -0.04)
			rock.scale = Vector3(1.15, 0.85, 0.95)
			rock.material_override = smat
			root.add_child(rock)
		"ore":
			var omat := StandardMaterial3D.new()
			omat.albedo_color = Color(0.26, 0.29, 0.35)
			omat.roughness = 0.82
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(0.28, 0.90, 1.0)
			cmat.emission_enabled = true
			cmat.emission = Color(0.22, 0.86, 1.0)
			cmat.emission_energy_multiplier = 2.0
			var base := MeshInstance3D.new()
			var bm := SphereMesh.new()
			bm.radius = 0.09
			bm.height = 0.14
			bm.radial_segments = 6
			bm.rings = 4
			base.mesh = bm
			base.position = Vector3(0.0, 0.09, -0.04)
			base.material_override = omat
			root.add_child(base)
			var cry := MeshInstance3D.new()
			var cm := PrismMesh.new()
			cm.size = Vector3(0.07, 0.14, 0.07)
			cry.mesh = cm
			cry.position = Vector3(0.02, 0.14, -0.05)
			cry.rotation_degrees = Vector3(12.0, 20.0, -18.0)
			cry.material_override = cmat
			root.add_child(cry)
		"campfire":
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(0.50, 0.30, 0.16)
			wmat.roughness = 0.88
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = Color(1.0, 0.56, 0.14)
			fmat.emission_enabled = true
			fmat.emission = Color(1.0, 0.48, 0.10)
			fmat.emission_energy_multiplier = 2.0
			var log_m := CylinderMesh.new()
			log_m.top_radius = 0.026
			log_m.bottom_radius = 0.028
			log_m.height = 0.26
			log_m.radial_segments = 6
			for i in range(2):
				var lg := MeshInstance3D.new()
				lg.mesh = log_m
				lg.position = Vector3(0.0, 0.05, -0.03)
				lg.rotation_degrees = Vector3(0.0, 45.0 if i == 0 else -45.0, 90.0)
				lg.material_override = wmat
				root.add_child(lg)
			var flame := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.065
			fm.height = 0.15
			fm.radial_segments = 8
			fm.rings = 5
			flame.mesh = fm
			flame.position = Vector3(0.0, 0.12, -0.03)
			flame.material_override = fmat
			root.add_child(flame)
		"shelter":
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(0.58, 0.39, 0.21)
			pmat.roughness = 0.86
			var plank := BoxMesh.new()
			plank.size = Vector3(0.048, 0.22, 0.042)
			for i in range(3):
				var p := MeshInstance3D.new()
				p.mesh = plank
				p.position = Vector3((float(i) - 1.0) * 0.055, 0.10, -0.04)
				p.material_override = pmat
				root.add_child(p)
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.20, 0.035, 0.055)
			bar.mesh = bm
			bar.position = Vector3(0.0, 0.09, -0.04)
			bar.material_override = pmat
			root.add_child(bar)

	_fp_weapon_holder.add_child(root)
	_swap_timer = 0.22


func trigger_fp_swing(style: int = 1) -> void:
	_swing_style = style
	_swing_duration = 0.34 if style == 3 else 0.27
	_swing_timer = _swing_duration


func trigger_fp_use_item() -> void:
	_use_item_timer = 0.42


func trigger_land_dip(strength: float = 0.16) -> void:
	_land_vel = -clampf(strength, 0.05, 0.30) * 6.5


func add_shake(intensity: float) -> void:
	_shake_amount = minf(1.0, _shake_amount + intensity)


func apply_performance_settings(perf: PerformanceManager) -> void:
	if camera != null and perf != null:
		camera.far = perf.get_float("camera_far", 160.0)


func set_camera_mode(new_mode: CameraMode, instant: bool = false) -> void:
	mode = new_mode
	if instant:
		_cam_blend = 0.0 if mode == CameraMode.FIRST_PERSON else 1.0
		if _spring_arm != null:
			_spring_arm.spring_length = _cam_blend * TPP_SPRING_LENGTH
	_sync_mode_visibility()
	camera_mode_changed.emit(get_mode_name())


func set_camera_mode_by_name(m_name: String) -> void:
	if m_name.to_upper() == "TPP" or m_name.to_upper() == "THIRD_PERSON":
		set_camera_mode(CameraMode.THIRD_PERSON, true)
	else:
		set_camera_mode(CameraMode.FIRST_PERSON, true)


func toggle_camera_mode() -> String:
	if mode == CameraMode.FIRST_PERSON:
		set_camera_mode(CameraMode.THIRD_PERSON, false)
	else:
		set_camera_mode(CameraMode.FIRST_PERSON, false)
	return get_mode_name()


func get_mode_name() -> String:
	return "FPP" if mode == CameraMode.FIRST_PERSON else "TPP"


func _sync_mode_visibility() -> void:
	var show_fp := _cam_blend < 0.24
	if _fp_weapon_pivot != null:
		_fp_weapon_pivot.visible = show_fp
	if _character_visual != null:
		_character_visual.visible = not show_fp


func bind_player_collider(player_body: PhysicsBody3D) -> void:
	if _spring_arm != null and player_body != null:
		_spring_arm.add_excluded_object(player_body.get_rid())


func apply_control_settings(settings: ControlSettings) -> void:
	if settings == null:
		return
	sensitivity_scale = clampf(settings.camera_sensitivity, 0.25, 2.5)
	invert_y = settings.invert_camera_y
	invert_x = settings.invert_camera_x


func apply_mouse_look(relative: Vector2) -> void:
	if not look_enabled:
		return
	var sens := mouse_sensitivity * sensitivity_scale
	var sx := -1.0 if invert_x else 1.0
	var sy := -1.0 if invert_y else 1.0
	_target_yaw -= relative.x * sens * sx
	_target_pitch = clampf(_target_pitch - relative.y * sens * sy, min_pitch, max_pitch)
	_sway_offset.x = clampf(_sway_offset.x - relative.x * 0.0014, -0.09, 0.09)
	_sway_offset.y = clampf(_sway_offset.y + relative.y * 0.0012, -0.07, 0.07)


func apply_touch_look(relative: Vector2) -> void:
	if not look_enabled:
		return
	var sens := touch_sensitivity * sensitivity_scale
	var sx := -1.0 if invert_x else 1.0
	var sy := -1.0 if invert_y else 1.0
	_target_yaw -= relative.x * sens * sx
	_target_pitch = clampf(_target_pitch - relative.y * sens * sy, min_pitch, max_pitch)
	_sway_offset.x = clampf(_sway_offset.x - relative.x * 0.0018, -0.09, 0.09)
	_sway_offset.y = clampf(_sway_offset.y + relative.y * 0.0015, -0.07, 0.07)


func get_spring_arm() -> SpringArm3D:
	return _spring_arm


func _input(event: InputEvent) -> void:
	if not look_enabled or (is_inside_tree() and get_tree() != null and get_tree().paused):
		return

	if event is InputEventMouseMotion:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			var mm := event as InputEventMouseMotion
			apply_mouse_look(mm.relative)
	elif not external_touch_pad_active:
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if not st.pressed and st.index == _look_touch_index:
				_look_touch_index = -1
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if sd.index == _look_touch_index:
				apply_touch_look(sd.relative)


func _unhandled_input(event: InputEvent) -> void:
	if external_touch_pad_active or not look_enabled or (is_inside_tree() and get_tree() != null and get_tree().paused):
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _look_touch_index == -1:
			var vp_size := get_viewport().get_visible_rect().size if (is_inside_tree() and get_viewport() != null) else Vector2(1280.0, 720.0)
			if st.position.x > vp_size.x * 0.44 and st.position.y > vp_size.y * 0.14:
				_look_touch_index = st.index


func set_lock_target(target: Node3D) -> void:
	lock_target = target


func is_locked_on() -> bool:
	return lock_target != null and is_instance_valid(lock_target)


func get_lock_screen_pos() -> Dictionary:
	if camera == null or not is_locked_on() or not camera.is_inside_tree():
		return {"visible": false, "pos": Vector2.ZERO}
	var target_pt: Vector3 = lock_target.call("get_lock_on_point") as Vector3 if lock_target.has_method("get_lock_on_point") else (lock_target.global_position + Vector3(0.0, 1.1, 0.0))
	if camera.is_position_behind(target_pt):
		return {"visible": false, "pos": Vector2.ZERO}
	return {"visible": true, "pos": camera.unproject_position(target_pt)}


func update_rig(delta: float, is_moving: bool, is_sprinting: bool, strafe_input: float = 0.0) -> void:
	if _head_pivot == null or camera == null:
		return

	if lock_target != null and is_instance_valid(lock_target):
		var self_pos := global_position if is_inside_tree() else position
		var origin_p := _head_pivot.global_position if _head_pivot.is_inside_tree() else (self_pos + Vector3(0.0, _base_head_y, 0.0))
		var lt_pos := lock_target.global_position if lock_target.is_inside_tree() else lock_target.position
		var tgt_p: Vector3 = lock_target.call("get_lock_on_point") as Vector3 if lock_target.has_method("get_lock_on_point") else (lt_pos + Vector3(0.0, 1.1, 0.0))
		var to_t := tgt_p - origin_p
		if to_t.length_squared() > 0.05:
			var desired_yaw := atan2(-to_t.x, -to_t.z)
			_target_yaw = lerp_angle(_target_yaw, desired_yaw, minf(1.0, delta * 9.5))
			var flat_l := maxf(0.5, Vector2(to_t.x, to_t.z).length())
			var desired_pitch := clampf(atan2(to_t.y, flat_l) - 0.14, min_pitch, max_pitch)
			_target_pitch = lerpf(_target_pitch, desired_pitch, minf(1.0, delta * 8.0))

	# Smooth camera rotation (eliminates touchscreen & high-DPI mouse micro-jitter while staying snappy)
	var smooth_t := 1.0 - exp(-look_smoothing * maxf(delta, 0.001))
	_updating_smooth_look = true
	yaw = lerp_angle(yaw, _target_yaw, smooth_t)
	pitch = clampf(lerpf(pitch, _target_pitch, smooth_t), min_pitch, max_pitch)
	if absf(angle_difference(yaw, _target_yaw)) < 0.0001:
		yaw = _target_yaw
	if absf(_target_pitch - pitch) < 0.0001:
		pitch = _target_pitch
	_updating_smooth_look = false

	# Smooth FPP <-> TPP transition along SpringArm3D
	var target_blend := 0.0 if mode == CameraMode.FIRST_PERSON else 1.0
	_cam_blend = lerpf(_cam_blend, target_blend, minf(1.0, delta * 9.5))
	if absf(_cam_blend - target_blend) < 0.005:
		_cam_blend = target_blend
	if _spring_arm != null:
		_spring_arm.spring_length = _cam_blend * TPP_SPRING_LENGTH
	_sync_mode_visibility()

	# Spring-damped landing head dip
	_land_vel += (-_land_dip * 58.0 - _land_vel * 11.0) * delta
	_land_dip += _land_vel * delta
	_land_dip = clampf(_land_dip, -0.26, 0.10)

	# Smooth strafe roll tilt
	var target_tilt := -strafe_input * lerpf(0.032, 0.012, _cam_blend)
	_strafe_tilt = lerpf(_strafe_tilt, target_tilt, minf(1.0, delta * 9.0))

	# Dynamic FOV blend + Sprint FOV kick
	var base_fov := lerpf(74.0, 64.0, _cam_blend)
	var target_fov := base_fov + (6.0 if is_sprinting else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 7.5))

	# Light FPP head walk-bob
	var head_bob_y := 0.0
	if is_moving and _cam_blend < 0.35:
		head_bob_y = sin(_bob_phase * 2.0) * (0.042 if is_sprinting else 0.024) * (1.0 - _cam_blend)

	var shake_off := Vector3.ZERO
	if _shake_amount > 0.005:
		_shake_amount = maxf(0.0, _shake_amount - delta * 4.5)
		shake_off = Vector3(
			randf_range(-1.0, 1.0) * _shake_amount * 0.045,
			randf_range(-1.0, 1.0) * _shake_amount * 0.045,
			0.0
		)

	var tpp_shoulder_x := lerpf(0.0, 0.24, _cam_blend)
	_head_pivot.position = Vector3(tpp_shoulder_x + shake_off.x, _base_head_y + _land_dip + head_bob_y + shake_off.y, 0.0)
	_head_pivot.rotation.y = yaw
	_head_pivot.rotation.x = pitch
	_head_pivot.rotation.z = _strafe_tilt

	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(1.0, delta * 9.5))

	if is_moving:
		_bob_phase += delta * (12.0 if is_sprinting else 8.0)
	else:
		_bob_phase += delta * 1.8

	if _fp_weapon_pivot != null and _fp_weapon_pivot.visible:
		var bob_amp := 0.034 if is_sprinting else (0.022 if is_moving else 0.006)
		var bob_x := sin(_bob_phase) * bob_amp
		var bob_y := absf(cos(_bob_phase)) * bob_amp * 1.1
		var sprint_drop := -0.05 if is_sprinting else 0.0
		var sprint_rot := Vector3(-0.18, 0.25, 0.14) if is_sprinting else Vector3.ZERO

		var swap_drop := 0.0
		if _swap_timer > 0.0:
			_swap_timer = maxf(0.0, _swap_timer - delta)
			swap_drop = -sin((_swap_timer / 0.24) * PI) * 0.34

		var base_pos := Vector3(0.42 + bob_x + _sway_offset.x, -0.34 - bob_y + _sway_offset.y + sprint_drop + swap_drop + _land_dip * 0.35, -0.62)
		var base_rot := sprint_rot + Vector3(_sway_offset.y * 1.4, _sway_offset.x * 1.6, 0.0)

		if _use_item_timer > 0.0:
			_use_item_timer = maxf(0.0, _use_item_timer - delta)
			var u_arc := sin((1.0 - _use_item_timer / 0.42) * PI)
			base_pos += Vector3(-0.26 * u_arc, 0.16 * u_arc, 0.12 * u_arc)
			base_rot += Vector3(0.45 * u_arc, 0.65 * u_arc, 0.25 * u_arc)
		elif _swing_timer > 0.0:
			_swing_timer = maxf(0.0, _swing_timer - delta)
			var t := 1.0 - (_swing_timer / maxf(0.01, _swing_duration))
			var arc := sin(t * PI)
			match _swing_style:
				2:
					base_pos += Vector3(-0.32 * arc, 0.05 * arc, -0.22 * arc)
					base_rot += Vector3(-0.65 * arc, -0.95 * arc, -0.55 * arc)
				3:
					var windup := sin(clampf(t * 2.5, 0.0, 1.0) * PI)
					base_pos += Vector3(-0.14 * arc, 0.16 * windup - 0.24 * arc, -0.28 * arc)
					base_rot += Vector3(-1.35 * arc, 0.25 * arc, 0.18 * arc)
				_:
					base_pos += Vector3(-0.26 * arc, -0.06 * arc, -0.20 * arc)
					base_rot += Vector3(-0.85 * arc, 0.72 * arc, 0.42 * arc)

		_fp_weapon_pivot.position = base_pos
		_fp_weapon_pivot.rotation = base_rot


func get_forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func get_right_flat() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()


func get_aim_origin() -> Vector3:
	if camera != null and camera.is_inside_tree():
		return camera.global_position
	var base_pos := global_position if is_inside_tree() else position
	return base_pos + Vector3(0.0, _base_head_y, 0.0)


func get_aim_direction() -> Vector3:
	if camera != null and camera.is_inside_tree():
		return (-camera.global_transform.basis.z).normalized()
	return get_forward_flat()


func get_camera_world_position() -> Vector3:
	return get_aim_origin()
