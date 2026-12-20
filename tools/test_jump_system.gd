extends SceneTree
## Jump system regression test (flat ground, gentle slope, steep slope, spam, held button,
## in-air presses, landing re-jump, run+jump, dodge roll on slopes, keyboard + touch paths).
##
## Runs the REAL PlayerController against a mock world with real collision geometry.
## Run:  godot --headless --path . --script res://tools/test_jump_system.gd
##
## Pass criteria (every test also checks the global invariants):
##   * one press -> exactly one jump; a held button never re-triggers
##   * a second jump can only start after the previous landing was confirmed
##   * consecutive jumps are >= ~0.33 s apart (no slope-contact "landing" while still rising)
##   * never below the terrain surface, never floating off the floor while grounded

class MockWorld extends Node3D:
	func get_sea_level() -> float:
		return -1000.0

	func sample_ground_height(_x: float, _z: float) -> float:
		return 0.0

	func get_surface_type(_p: Vector3) -> String:
		return "grass"

	func spawn_step_vfx(_p: Vector3, _in_water: bool) -> void:
		pass


const MIN_CYCLE_FRAMES := 20
const GENTLE_DEG := 12.0
const STEEP_DEG := 40.0

var _ok := true
var _world: MockWorld = null
var _pc: PlayerController = null
var _frame := 0
var _jumps: Array[int] = []
var _lands: Array[int] = []
var _violations: Array[String] = []
var _ramp_angle := 0.0
var _ramp_start := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _off_floor_frames := 0
var _apex_rel := 0.0
var _input_kind := "key"  # "key" (Space) or "touch" (Android JUMP button)


func _initialize() -> void:
	print("=== Jump System Regression Test ===")
	_check_wiring()
	for kind in ["key", "touch"]:
		_input_kind = kind
		print("##### input path: %s #####" % kind)
		await _t_flat_single()
		await _t_slope_single(GENTLE_DEG)
		await _t_slope_single(STEEP_DEG)
		await _t_hold_spam(STEEP_DEG)
		await _t_hold_spam(GENTLE_DEG)
		await _t_mash(0.0, false)
		await _t_mash(GENTLE_DEG, false)
		await _t_mash(STEEP_DEG, false)
		await _t_mash(GENTLE_DEG, true)
		await _t_mash(STEEP_DEG, true)
		await _t_air_press()
		await _t_land_then_rejump()
		await _t_move_and_sprint_jump()
		await _t_roll(GENTLE_DEG, true)
		await _t_roll(GENTLE_DEG, false)
		await _t_roll(STEEP_DEG, true)
		await _t_roll(STEEP_DEG, false)
	_teardown()
	if _ok:
		print("=== JUMP SYSTEM TEST PASSED ===")
	else:
		push_error("=== JUMP SYSTEM TEST FAILED ===")
	quit(0 if _ok else 1)


# ---------------------------------------------------------------- infrastructure

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  [OK] " + msg)
	else:
		push_error("  [FAIL] " + msg)
		_ok = false


func _check_wiring() -> void:
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var hud_src := FileAccess.get_file_as_string("res://player/survival_hud.gd")
	_check(main_src.contains("jump_pressed.connect(p.trigger_jump)"), "main.gd wires HUD jump_pressed -> trigger_jump")
	_check(main_src.contains("jump_held_changed.connect(p.set_mobile_jump_held)"), "main.gd wires HUD jump_held_changed -> set_mobile_jump_held")
	_check(hud_src.contains("signal jump_held_changed") and hud_src.contains("_jump_btn.held_changed.connect"), "HUD forwards JUMP button hold state")
	_check(InputMap.has_action("jump"), "InputMap has 'jump' (Space)")


func _teardown() -> void:
	Input.action_release("jump")
	if _pc != null and is_instance_valid(_pc):
		_pc.free()
	if _world != null and is_instance_valid(_world):
		_world.free()
	_pc = null
	_world = null


func _add_box(parent: Node, size: Vector3, xform: Transform3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.transform = xform
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _surface_h(p: Vector3) -> float:
	if _ramp_angle <= 0.0:
		return 0.0
	var rel := p - _ramp_start
	var s := rel.x * _fwd.x + rel.z * _fwd.z
	if s <= 0.0:
		return 0.0
	return s * tan(deg_to_rad(_ramp_angle))


func _begin(angle_deg: float, label: String) -> void:
	_teardown()
	_ramp_angle = angle_deg
	_world = MockWorld.new()
	root.add_child(_world)
	_add_box(_world, Vector3(600.0, 1.0, 600.0), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0)))
	_pc = PlayerController.new()
	root.add_child(_pc)
	_pc.ensure_ready()
	_pc._world_ref = _world
	_pc.global_position = Vector3(0.0, 0.05, 0.0)
	_pc.sprint_mode = ControlSettings.SprintMode.HOLD
	_pc.sprint_held_mobile = false
	_pc.move_input = Vector2.ZERO
	_pc.jumped.connect(_on_jumped)
	_pc.jump_landed.connect(_on_landed)

	_fwd = _pc.camera_manager.get_forward_flat()
	_fwd.y = 0.0
	_fwd = _fwd.normalized() if _fwd.length() > 0.01 else Vector3.FORWARD

	if angle_deg > 0.0:
		var th := deg_to_rad(angle_deg)
		var yaw := atan2(-_fwd.x, -_fwd.z)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, th)
		var d: Vector3 = b * Vector3(0.0, 0.0, -1.0)
		var n: Vector3 = b * Vector3.UP
		_ramp_start = _fwd * 8.0
		var length := 150.0
		_add_box(_world, Vector3(60.0, 1.0, length), Transform3D(b, _ramp_start + d * (length * 0.5) - n * 0.5))

	print("--- %s (%s)" % [label, _input_kind])
	_reset_log()
	await _step(30)
	_reset_log()


func _reset_log() -> void:
	_jumps.clear()
	_lands.clear()
	_violations.clear()
	_off_floor_frames = 0
	_apex_rel = 0.0


func _step(n: int, cb: Callable = Callable()) -> void:
	for i in n:
		_pc.stamina = _pc.max_stamina  # stamina gating is not under test
		if cb.is_valid():
			cb.call(i)
		await physics_frame
		_frame += 1
		_monitor()


func _monitor() -> void:
	var p := _pc.global_position
	var h := p.y - _surface_h(p)
	_apex_rel = maxf(_apex_rel, h)
	if h < -0.12:
		_violations.append("frame %d: penetrated terrain (h=%.3f)" % [_frame, h])
	if not _pc.is_on_floor() and not _pc._jump_airborne:
		_off_floor_frames += 1
		if _off_floor_frames == 9:
			_violations.append("frame %d: floating/off-floor while grounded (h=%.3f)" % [_frame, h])
	else:
		_off_floor_frames = 0


func _on_jumped() -> void:
	if _jumps.size() > _lands.size():
		_violations.append("frame %d: jump started before previous landing was confirmed (double jump)" % _frame)
	if not _jumps.is_empty() and _frame - _jumps[-1] < MIN_CYCLE_FRAMES:
		_violations.append("frame %d: jump only %d frames after previous one" % [_frame, _frame - _jumps[-1]])
	_jumps.append(_frame)


func _on_landed() -> void:
	_lands.append(_frame)


# ---------------------------------------------------------------- input helpers

func _down() -> void:
	if _input_kind == "key":
		Input.action_press("jump")  # Space held
		_pc.trigger_jump()  # main.gd: _unhandled_input(key pressed) -> trigger_jump
	else:
		_pc.trigger_jump()  # HUD jump_pressed
		_pc.set_mobile_jump_held(true)  # HUD jump_held_changed(true)


func _up() -> void:
	if _input_kind == "key":
		Input.action_release("jump")
		var ev := InputEventAction.new()
		ev.action = "jump"
		ev.pressed = false
		_pc._input(ev)
	else:
		_pc.set_mobile_jump_held(false)


func _walk_onto_ramp() -> void:
	_pc.move_input = Vector2(0.0, -1.0)  # forward (uphill)
	var guard := 0
	while guard < 600 and not (_pc.global_position.y > 2.0 and _pc.is_on_floor()):
		await _step(1)
		guard += 1
	await _step(10)
	_reset_log()


func _violations_ok(label: String) -> void:
	_check(_violations.is_empty(), "%s: no violations %s" % [label, "" if _violations.is_empty() else str(_violations.slice(0, 3))])


# ---------------------------------------------------------------- tests

func _t_flat_single() -> void:
	await _begin(0.0, "Jump on flat ground")
	var y0 := _pc.global_position.y
	_check(_pc.is_on_floor(), "standing on floor before jump")
	_apex_rel = 0.0
	_down()
	await _step(120)  # button stays held the whole time
	_check(_jumps.size() == 1, "held press -> exactly 1 jump (got %d)" % _jumps.size())
	_check(_lands.size() == 1, "landing confirmed once (got %d)" % _lands.size())
	_check(_apex_rel - y0 > 1.0, "jump reaches a real height (%.2f m)" % (_apex_rel - y0))
	_check(_pc.is_on_floor() and absf(_pc.global_position.y - _surface_h(_pc.global_position)) < 0.1, "back on the floor, not floating")
	_up()
	await _step(3)
	_down()
	await _step(90)
	_check(_jumps.size() == 2, "after release a new press jumps again (got %d)" % _jumps.size())
	_violations_ok("flat")


func _t_slope_single(angle: float) -> void:
	await _begin(angle, "Jump on %.0f deg slope while walking uphill" % angle)
	await _walk_onto_ramp()
	_apex_rel = 0.0
	_down()
	await _step(150)  # held through takeoff, flight and landing
	_check(_jumps.size() == 1, "held press on slope -> exactly 1 jump (got %d)" % _jumps.size())
	_check(_lands.size() == 1, "landing confirmed once (got %d)" % _lands.size())
	if _jumps.size() == 1 and _lands.size() == 1:
		_check(_lands[0] - _jumps[0] >= 21, "landing not confirmed while still rising (%d frames in air)" % (_lands[0] - _jumps[0]))
	_up()
	await _step(3)
	_down()
	await _step(150)
	_check(_jumps.size() == 2, "release + press jumps again on slope (got %d)" % _jumps.size())
	_up()
	_violations_ok("slope %.0f" % angle)


func _t_hold_spam(angle: float) -> void:
	await _begin(angle, "Hold + hammer jump every frame on %.0f deg slope" % angle)
	await _walk_onto_ramp()
	_down()
	await _step(300, func(_i: int) -> void: _pc.trigger_jump())
	_check(_jumps.size() == 1, "one physical press -> one jump even if trigger_jump() is called every frame (got %d)" % _jumps.size())
	_up()
	_violations_ok("hold spam %.0f" % angle)


func _t_mash(angle: float, sprint: bool) -> void:
	await _begin(angle, "Mash jump (press/release every 3 frames) angle=%.0f sprint=%s" % [angle, str(sprint)])
	if angle > 0.0:
		await _walk_onto_ramp()
	else:
		_pc.move_input = Vector2(0.0, -1.0)
	_pc.sprint_held_mobile = sprint
	_reset_log()
	await _step(360, func(i: int) -> void:
		if i % 6 == 0:
			_up()
		elif i % 6 == 3:
			_down()
	)
	_up()
	_check(_jumps.size() >= 3, "mashing still produces jumps (got %d)" % _jumps.size())
	_check(_jumps.size() <= _lands.size() + 1, "jumps(%d) <= landings(%d)+1" % [_jumps.size(), _lands.size()])
	_check(_jumps.size() <= 360 / MIN_CYCLE_FRAMES + 1, "jump rate bounded (%d jumps in 6 s)" % _jumps.size())
	_violations_ok("mash angle=%.0f sprint=%s" % [angle, str(sprint)])
	_pc.sprint_held_mobile = false


func _t_air_press() -> void:
	await _begin(0.0, "Press jump while still in the air")
	_down()
	await _step(2)
	_up()
	await _step(13)
	_down()  # mid-air press
	_up()
	await _step(2)
	_down()  # another one
	_up()
	var guard := 0
	while _lands.is_empty() and guard < 120:
		await _step(1)
		guard += 1
	await _step(30)
	_check(_jumps.size() == 1, "air presses (made >0.15 s before landing) do not chain a jump (got %d)" % _jumps.size())

	# Limited buffer: a press just before touchdown is honoured exactly once.
	await _begin(0.0, "Press jump ~0.1 s before landing (buffer)")
	_down()
	await _step(2)
	_up()
	var pressed := false
	guard = 0
	while _lands.is_empty() and guard < 120:
		var h := _pc.global_position.y - _surface_h(_pc.global_position)
		if not pressed and _pc.velocity.y < 0.0 and h < 0.3:
			_down()
			_up()
			pressed = true
		await _step(1)
		guard += 1
	await _step(12)
	_check(pressed and _jumps.size() == 2, "buffered press fires one jump right after landing (got %d)" % _jumps.size())
	_up()
	_violations_ok("air press")


func _t_land_then_rejump() -> void:
	await _begin(0.0, "Land, then jump again immediately")
	_down()
	await _step(2)
	_up()
	var guard := 0
	while _lands.is_empty() and guard < 120:
		await _step(1)
		guard += 1
	_check(_lands.size() == 1, "first jump landed")
	_down()
	await _step(3)
	_check(_jumps.size() == 2, "jump available right after landing (got %d)" % _jumps.size())
	_up()
	await _step(90)
	_violations_ok("land+rejump")


func _t_move_and_sprint_jump() -> void:
	await _begin(0.0, "Jump while walking and sprinting")
	for sprint in [false, true]:
		_pc.move_input = Vector2(0.0, -1.0)
		_pc.sprint_held_mobile = sprint
		await _step(20)
		_reset_log()
		var p0 := _pc.global_position
		_down()
		await _step(30)
		var moved := Vector2(_pc.global_position.x - p0.x, _pc.global_position.z - p0.z).length()
		_up()
		await _step(60)
		_check(_jumps.size() == 1 and _lands.size() == 1, "sprint=%s: one jump + one landing (j=%d l=%d)" % [str(sprint), _jumps.size(), _lands.size()])
		_check(moved > 2.5, "sprint=%s: kept moving horizontally during the jump (%.1f m)" % [str(sprint), moved])
		_violations_ok("move jump sprint=%s" % str(sprint))
	_pc.sprint_held_mobile = false


func _t_roll(angle: float, uphill: bool) -> void:
	await _begin(angle, "Dodge roll %s on %.0f deg slope" % ["uphill" if uphill else "downhill", angle])
	await _walk_onto_ramp()
	_pc.move_input = Vector2(0.0, -1.0 if uphill else 1.0)
	await _step(15)
	_reset_log()
	var p0 := _pc.global_position
	_pc._skill3_cd = 0.0
	_pc.trigger_dodge_roll()
	_check(_pc._roll_timer > 0.0, "roll started")
	await _step(5)
	_down()  # jump pressed in the middle of a roll
	_up()
	await _step(35)
	var moved := Vector2(_pc.global_position.x - p0.x, _pc.global_position.z - p0.z).length()
	_check(moved > 1.5, "roll displaced the character (%.1f m)" % moved)
	_check(_jumps.is_empty(), "roll on slope does not trigger/leak a jump (got %d)" % _jumps.size())
	_pc.move_input = Vector2.ZERO
	await _step(20)
	_check(_pc.is_on_floor(), "back on the floor after roll (no floating)")
	_down()
	await _step(120)
	_check(_jumps.size() == 1, "jump works after roll (got %d)" % _jumps.size())
	_up()
	_violations_ok("roll %.0f %s" % [angle, "up" if uphill else "down"])
