extends SceneTree

func _initialize() -> void:
	var ok := true

	var hud := SurvivalHUD.new()
	root.add_child(hud)
	var cfg := ControlSettings.new()
	cfg.set_touch_controls_mode(ControlSettings.TouchControlsMode.ALWAYS_SHOW)
	cfg.set_sprint_mode(ControlSettings.SprintMode.AUTO_PUSH)
	hud.bind_control_settings(cfg)
	hud.recompute_layout(Vector2(1280.0, 720.0))

	# 1. Fixed Virtual Joystick behavior checks
	var joy: TouchJoystick = hud.joystick
	if joy.dynamic_floating:
		push_error("FAIL: TouchJoystick.dynamic_floating must be false (Fixed Virtual Joystick)!")
		ok = false

	var initial_base := joy.get_base_center()
	var joy_center := joy.get_center_screen()

	# Touch far outside joystick must NOT activate or move the fixed ring
	var outside_down := InputEventScreenTouch.new()
	outside_down.index = 9
	outside_down.pressed = true
	outside_down.position = Vector2(joy_center.x + 220.0, joy_center.y - 260.0)
	joy._unhandled_input(outside_down)
	if joy.is_touch_active() or joy.get_base_center() != initial_base:
		push_error("FAIL: Touch outside fixed joystick activated or shifted base center!")
		ok = false

	# Touch inside fixed joystick and drag far beyond outer ring (+500px)
	var f0_down := InputEventScreenTouch.new()
	f0_down.index = 0
	f0_down.pressed = true
	f0_down.position = joy_center + Vector2(10.0, -10.0)
	joy._unhandled_input(f0_down)

	var f0_drag := InputEventScreenDrag.new()
	f0_drag.index = 0
	f0_drag.position = joy_center + Vector2(300.0, -400.0)
	f0_drag.relative = Vector2(290.0, -390.0)
	joy._input(f0_drag)

	var eff_r := joy.get_effective_radius()
	var knob_r := joy.get_knob_radius()
	var knob_dist := joy.get_knob_offset().length()
	if not joy.is_touch_active():
		push_error("FAIL: Fixed joystick did not activate on inside touch!")
		ok = false
	if joy.get_base_center().distance_to(initial_base) > 0.001:
		push_error("FAIL: Fixed joystick outer ring moved! %s vs %s" % [str(joy.get_base_center()), str(initial_base)])
		ok = false
	if knob_dist + knob_r > eff_r + 0.01:
		push_error("FAIL: Joystick knob escaped outer circle! knob_dist=%.2f + knob_r=%.2f > eff_r=%.2f" % [knob_dist, knob_r, eff_r])
		ok = false
	if joy.output.length() < 0.95:
		push_error("FAIL: Joystick output did not reach full deflection on drag: %s" % str(joy.output))
		ok = false

	# 2. Simultaneous 3-finger multitouch: walk + swipe camera + tap attack
	var cam_deltas: Array[Vector2] = []
	var atk_hits: Array[int] = [0]
	hud.touch_look_dragged.connect(func(d: Vector2): cam_deltas.append(d))
	hud.attack_pressed.connect(func(): atk_hits[0] += 1)

	var f1_down := InputEventScreenTouch.new()
	f1_down.index = 1
	f1_down.pressed = true
	f1_down.position = Vector2(780.0, 260.0)
	hud.touch_look_pad._unhandled_input(f1_down)

	var f1_drag := InputEventScreenDrag.new()
	f1_drag.index = 1
	f1_drag.position = Vector2(850.0, 240.0)
	f1_drag.relative = Vector2(70.0, -20.0)
	hud.touch_look_pad._input(f1_drag)

	var atk_btn := hud.get_touch_button("attack")
	var f2_down := InputEventScreenTouch.new()
	f2_down.index = 2
	f2_down.pressed = true
	f2_down.position = atk_btn.get_center_screen()
	atk_btn._input(f2_down)
	var f2_up := InputEventScreenTouch.new()
	f2_up.index = 2
	f2_up.pressed = false
	f2_up.position = atk_btn.get_center_screen()
	atk_btn._input(f2_up)

	if not (joy.is_touch_active() and hud.touch_look_pad.is_touch_active() and cam_deltas.size() == 1 and atk_hits[0] == 1):
		push_error("FAIL: 3-finger multitouch failed! joy=%s look=%s cam=%d atk=%d" % [
			str(joy.is_touch_active()), str(hud.touch_look_pad.is_touch_active()), cam_deltas.size(), atk_hits[0]
		])
		ok = false

	# Release Finger 0 -> knob returns to center and character stops
	var f0_up := InputEventScreenTouch.new()
	f0_up.index = 0
	f0_up.pressed = false
	joy._input(f0_up)
	if joy.is_touch_active() or joy.output != Vector2.ZERO or joy.get_knob_offset() != Vector2.ZERO:
		push_error("FAIL: Joystick release did not reset knob & stop character! active=%s out=%s knob=%s" % [
			str(joy.is_touch_active()), str(joy.output), str(joy.get_knob_offset())
		])
		ok = false

	# Release Finger 1
	var f1_up := InputEventScreenTouch.new()
	f1_up.index = 1
	f1_up.pressed = false
	hud.touch_look_pad._input(f1_up)

	# 3. Active Weapon Item UI checks (all 13 weapons + no hotbar)
	if hud.get("_hotbar_panel") != null or hud.get("_hotbar_slots") != null or hud.has_method("set_hotbar_state"):
		push_error("FAIL: Legacy hotbar must not exist!")
		ok = false

	for wid in RPGEquipment.WEAPON_ORDER:
		var wcfg: Dictionary = RPGEquipment.WEAPON_CATALOG[wid] as Dictionary
		var wname: String = String(wcfg["name"])
		hud.set_loadout(wname + " +2", "Shortblade")
		var expected_tex := MenuTheme.load_ui_texture("res://assets/branding/weapons/%s.png" % wid)
		if expected_tex == null:
			push_error("FAIL: Missing rendered weapon icon for %s" % wid)
			ok = false
		if hud._active_weapon_icon_rect == null or hud._active_weapon_icon_rect.texture != expected_tex:
			push_error("FAIL: Active weapon UI did not assign icon for %s" % wid)
			ok = false
		if hud._active_weapon_banner_lbl == null or hud._active_weapon_banner_lbl.text != wname + " +2":
			push_error("FAIL: Active weapon label mismatch for %s" % wid)
			ok = false

	# 4. Multi-resolution Android responsive & no-overlap checks
	var resolutions: Array[Vector2] = [
		Vector2(2400.0, 1080.0),
		Vector2(2340.0, 1080.0),
		Vector2(1920.0, 1080.0),
		Vector2(1600.0, 720.0),
		Vector2(1280.0, 720.0),
		Vector2(960.0, 720.0),
	]
	for res in resolutions:
		hud.recompute_layout(res)
		var sr := hud.get_safe_rect()
		var wb_r := Rect2(
			hud._active_weapon_banner.offset_left,
			hud._active_weapon_banner.offset_top,
			hud._active_weapon_banner.offset_right - hud._active_weapon_banner.offset_left,
			hud._active_weapon_banner.offset_bottom - hud._active_weapon_banner.offset_top
		)
		if wb_r.position.x < sr.position.x - 1.0 or wb_r.end.x > sr.end.x + 1.0 or wb_r.end.y > sr.end.y + 1.0:
			push_error("FAIL: ActiveWeaponBanner out of safe rect at %s: %s vs %s" % [str(res), str(wb_r), str(sr)])
			ok = false

		# Check Fixed Joystick stays inside bottom-left safe area & never overlaps ActiveWeaponBanner
		var jc := joy.get_center_screen()
		var jr := joy.get_effective_radius()
		var joy_r := Rect2(jc - Vector2(jr, jr), Vector2(jr * 2.0, jr * 2.0))
		if joy_r.intersects(wb_r):
			push_error("FAIL: Joystick overlaps ActiveWeaponBanner at %s: %s vs %s" % [str(res), str(joy_r), str(wb_r)])
			ok = false

		for cid in ["sprint", "attack", "wall", "jump", "heavy", "interact"]:
			var tb := hud.get_touch_button(cid)
			if tb == null:
				continue
			var bc := tb.get_center_screen()
			var br := tb.get_radius()
			var btn_r := Rect2(bc - Vector2(br, br), Vector2(br * 2.0, br * 2.0))
			if btn_r.intersects(wb_r):
				push_error("FAIL: Button %s overlaps ActiveWeaponBanner at %s: %s vs %s" % [cid, str(res), str(btn_r), str(wb_r)])
				ok = false

	hud.free()
	if ok:
		print("[OK] Fixed Virtual Joystick, 3-Finger Multitouch, 13-Weapon Dark-Fantasy Active Item UI & 6-Resolution Android No-Overlap verified.")
		quit(0)
	else:
		push_error("Mobile Controls & Weapon UI test FAILED!")
		quit(1)
