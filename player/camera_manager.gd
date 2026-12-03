class_name CameraManager
extends Node3D

signal camera_mode_changed(mode_name: String)

enum CameraMode { FIRST_PERSON, THIRD_PERSON }

var mode: CameraMode = CameraMode.FIRST_PERSON
var yaw: float = 0.0
var pitch: float = -0.08
var mouse_sensitivity: float = 0.0028
var touch_sensitivity: float = 0.0052
var min_pitch: float = -1.25
var max_pitch: float = 1.28
var look_enabled: bool = true

var camera: Camera3D = null

var _head_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _fp_weapon_pivot: Node3D = null
var _fp_weapon_holder: Node3D = null
var _character_visual: Node3D = null
var _look_touch_index: int = -1

var _swing_timer: float = 0.0
var _swing_duration: float = 0.28
var _swing_style: int = 1
var _swap_timer: float = 0.0
var _bob_phase: float = 0.0
var _sway_offset: Vector2 = Vector2.ZERO
var _strafe_tilt: float = 0.0
var _land_dip: float = 0.0
var _land_vel: float = 0.0
var _shake_amount: float = 0.0
var _base_head_y: float = 1.56


func _ready() -> void:
	_build_rig()
	set_camera_mode(CameraMode.FIRST_PERSON)


func _build_rig() -> void:
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, _base_head_y, 0.0)
	add_child(_head_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "ThirdPersonSpringArm"
	_spring_arm.spring_length = 4.6
	_spring_arm.margin = 0.25
	_spring_arm.collision_mask = 4 | 8
	_head_pivot.add_child(_spring_arm)

	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 74.0
	camera.near = 0.08
	camera.far = 180.0
	_head_pivot.add_child(camera)

	_fp_weapon_pivot = Node3D.new()
	_fp_weapon_pivot.name = "FPWeaponPivot"
	_fp_weapon_pivot.position = Vector3(0.42, -0.34, -0.62)
	camera.add_child(_fp_weapon_pivot)

	_fp_weapon_holder = Node3D.new()
	_fp_weapon_holder.name = "FPWeaponHolder"
	_fp_weapon_pivot.add_child(_fp_weapon_holder)


func bind_character_visual(char_node: Node3D) -> void:
	_character_visual = char_node
	_apply_mode_visuals()


func set_fp_weapon_model(model_path: String) -> void:
	if _fp_weapon_holder == null:
		return
	for ch in _fp_weapon_holder.get_children():
		ch.queue_free()
	if model_path == "":
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	inst.scale = Vector3.ONE * 0.58
	inst.rotation_degrees = Vector3(-18.0, 165.0, 12.0)
	_fp_weapon_holder.add_child(inst)
	_swap_timer = 0.24


func trigger_fp_swing(style: int = 1) -> void:
	_swing_style = style
	_swing_duration = 0.34 if style == 3 else 0.27
	_swing_timer = _swing_duration


func trigger_land_dip(strength: float = 0.16) -> void:
	_land_vel = -clampf(strength, 0.05, 0.30) * 6.5


func add_shake(intensity: float) -> void:
	_shake_amount = minf(1.0, _shake_amount + intensity)


func apply_performance_settings(perf: PerformanceManager) -> void:
	if camera != null and perf != null:
		camera.far = perf.get_float("camera_far", 160.0)


func set_camera_mode(new_mode: CameraMode) -> void:
	mode = new_mode
	_apply_mode_visuals()
	camera_mode_changed.emit(get_mode_name())


func set_camera_mode_by_name(m_name: String) -> void:
	if m_name.to_upper() == "TPP" or m_name.to_upper() == "THIRD_PERSON":
		set_camera_mode(CameraMode.THIRD_PERSON)
	else:
		set_camera_mode(CameraMode.FIRST_PERSON)


func toggle_camera_mode() -> String:
	if mode == CameraMode.FIRST_PERSON:
		set_camera_mode(CameraMode.THIRD_PERSON)
	else:
		set_camera_mode(CameraMode.FIRST_PERSON)
	return get_mode_name()


func get_mode_name() -> String:
	return "FPP" if mode == CameraMode.FIRST_PERSON else "TPP"


func _apply_mode_visuals() -> void:
	if camera == null:
		return
	var parent := camera.get_parent()
	if mode == CameraMode.FIRST_PERSON:
		if parent != _head_pivot:
			if parent != null:
				parent.remove_child(camera)
			_head_pivot.add_child(camera)
		camera.position = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		camera.fov = 74.0
		if _fp_weapon_pivot != null:
			_fp_weapon_pivot.visible = true
		if _character_visual != null:
			_character_visual.visible = false
	else:
		if parent != _spring_arm:
			if parent != null:
				parent.remove_child(camera)
			_spring_arm.add_child(camera)
		camera.position = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		camera.fov = 64.0
		if _fp_weapon_pivot != null:
			_fp_weapon_pivot.visible = false
		if _character_visual != null:
			_character_visual.visible = true


func _input(event: InputEvent) -> void:
	if not look_enabled or get_tree().paused:
		return

	if event is InputEventMouseMotion:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			var mm := event as InputEventMouseMotion
			yaw -= mm.relative.x * mouse_sensitivity
			pitch = clampf(pitch - mm.relative.y * mouse_sensitivity, min_pitch, max_pitch)
			_sway_offset.x = clampf(_sway_offset.x - mm.relative.x * 0.0014, -0.09, 0.09)
			_sway_offset.y = clampf(_sway_offset.y + mm.relative.y * 0.0012, -0.07, 0.07)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var vp_size := get_viewport().get_visible_rect().size
		if st.pressed:
			if _look_touch_index == -1 and st.position.x > vp_size.x * 0.44 and st.position.y > vp_size.y * 0.16:
				_look_touch_index = st.index
		else:
			if st.index == _look_touch_index:
				_look_touch_index = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _look_touch_index:
			yaw -= sd.relative.x * touch_sensitivity
			pitch = clampf(pitch - sd.relative.y * touch_sensitivity, min_pitch, max_pitch)
			_sway_offset.x = clampf(_sway_offset.x - sd.relative.x * 0.0018, -0.09, 0.09)
			_sway_offset.y = clampf(_sway_offset.y + sd.relative.y * 0.0015, -0.07, 0.07)


func update_rig(delta: float, is_moving: bool, is_sprinting: bool, strafe_input: float = 0.0) -> void:
	if _head_pivot == null or camera == null:
		return

	# Spring-damped landing head dip
	_land_vel += (-_land_dip * 58.0 - _land_vel * 11.0) * delta
	_land_dip += _land_vel * delta
	_land_dip = clampf(_land_dip, -0.26, 0.10)

	# Smooth strafe roll tilt (FPP immersion)
	var target_tilt := -strafe_input * (0.032 if mode == CameraMode.FIRST_PERSON else 0.012)
	_strafe_tilt = lerpf(_strafe_tilt, target_tilt, minf(1.0, delta * 9.0))

	# Dynamic Sprint FOV kick
	var base_fov := 74.0 if mode == CameraMode.FIRST_PERSON else 64.0
	var target_fov := base_fov + (6.0 if is_sprinting else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 7.5))

	# Micro camera shake decay
	var shake_off := Vector3.ZERO
	if _shake_amount > 0.005:
		_shake_amount = maxf(0.0, _shake_amount - delta * 4.5)
		shake_off = Vector3(
			randf_range(-1.0, 1.0) * _shake_amount * 0.045,
			randf_range(-1.0, 1.0) * _shake_amount * 0.045,
			0.0
		)

	_head_pivot.position = Vector3(shake_off.x, _base_head_y + _land_dip + shake_off.y, 0.0)
	_head_pivot.rotation.y = yaw
	_head_pivot.rotation.x = pitch
	_head_pivot.rotation.z = _strafe_tilt

	# Smooth weapon sway decay
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(1.0, delta * 9.5))

	if _fp_weapon_pivot != null and _fp_weapon_pivot.visible:
		if is_moving:
			_bob_phase += delta * (12.0 if is_sprinting else 8.0)
		else:
			_bob_phase += delta * 1.8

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

		if _swing_timer > 0.0:
			_swing_timer = maxf(0.0, _swing_timer - delta)
			var t := 1.0 - (_swing_timer / maxf(0.01, _swing_duration))
			var arc := sin(t * PI)
			match _swing_style:
				2:
					# Left-to-right diagonal slash
					base_pos += Vector3(-0.32 * arc, 0.05 * arc, -0.22 * arc)
					base_rot += Vector3(-0.65 * arc, -0.95 * arc, -0.55 * arc)
				3:
					# Heavy overhead chop finisher
					var windup := sin(clampf(t * 2.5, 0.0, 1.0) * PI)
					base_pos += Vector3(-0.14 * arc, 0.16 * windup - 0.24 * arc, -0.28 * arc)
					base_rot += Vector3(-1.35 * arc, 0.25 * arc, 0.18 * arc)
				_:
					# Crisp right-to-left horizontal slash
					base_pos += Vector3(-0.26 * arc, -0.06 * arc, -0.20 * arc)
					base_rot += Vector3(-0.85 * arc, 0.72 * arc, 0.42 * arc)

		_fp_weapon_pivot.position = base_pos
		_fp_weapon_pivot.rotation = base_rot


func get_forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func get_right_flat() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()


func get_aim_origin() -> Vector3:
	return camera.global_position if camera != null else global_position + Vector3(0.0, _base_head_y, 0.0)


func get_aim_direction() -> Vector3:
	if camera != null:
		return (-camera.global_transform.basis.z).normalized()
	return get_forward_flat()
