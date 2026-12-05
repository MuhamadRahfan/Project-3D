class_name RPGNPC
extends Node3D

var npc_id: String = "elder_rowan"
var display_name: String = "Elder Rowan"
var role_title: String = "Sanctuary Elder"
var accent_color: Color = Color(0.98, 0.86, 0.34)
var interact_radius: float = 3.8

var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _marker_mesh: MeshInstance3D = null
var _marker_mat: StandardMaterial3D = null
var _name_label: Label3D = null
var _bob_phase: float = 0.0
var _current_marker: String = ""


func setup_npc(p_id: String, p_name: String, p_role: String, model_path: String, anim_path: String, weapon_path: String, p_accent: Color) -> void:
	npc_id = p_id
	display_name = p_name
	role_title = p_role
	accent_color = p_accent

	if ResourceLoader.exists(model_path):
		var sc := load(model_path) as PackedScene
		if sc != null:
			_model_root = sc.instantiate() as Node3D
			add_child(_model_root)
			const _CVH := preload("res://systems/character_visual_helper.gd")
			var skel := _find_skeleton(_model_root)
			if skel != null and model_path.contains("/ubc/"):
				_CVH.apply_medieval_ubc_appearance(_model_root, skel, npc_id)
			_anim_player = AnimationPlayer.new()
			_model_root.add_child(_anim_player)
			_anim_player.root_node = NodePath("..")
			if ResourceLoader.exists(anim_path):
				var lib := load(anim_path) as AnimationLibrary
				if lib != null:
					_anim_player.add_animation_library("", lib.duplicate(false))
					_CVH.apply_loop_modes(_anim_player)
					var idle_clip := "Idle_Loop" if _anim_player.has_animation("Idle_Loop") else ("Idle_A" if _anim_player.has_animation("Idle_A") else "")
					if idle_clip != "":
						_anim_player.play(idle_clip)
			if weapon_path != "" and ResourceLoader.exists(weapon_path) and skel != null:
				var hand := _CVH.create_hand_attachment(skel, true)
				var wsc := load(weapon_path) as PackedScene
				if hand != null and wsc != null:
					hand.add_child(wsc.instantiate())

	# Subtle glowing ground halo
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 0.86
	tm.rings = 20
	tm.ring_segments = 6
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.50)
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.06, 0.0)
	add_child(ring)

	# Floating 3D nameplate + quest indicator
	_name_label = Label3D.new()
	_name_label.text = "%s\n[%s]" % [display_name, role_title]
	_name_label.font_size = 28
	_name_label.pixel_size = 0.008
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.modulate = Color(0.98, 0.96, 0.84)
	_name_label.outline_modulate = Color(0.04, 0.06, 0.06, 0.92)
	_name_label.outline_size = 8
	_name_label.position = Vector3(0.0, 2.38, 0.0)
	add_child(_name_label)

	# Floating quest crystal beacon above nameplate
	_marker_mesh = MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.28, 0.44, 0.28)
	_marker_mesh.mesh = pm
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.albedo_color = Color(1.0, 0.86, 0.24)
	_marker_mesh.material_override = _marker_mat
	_marker_mesh.position = Vector3(0.0, 2.95, 0.0)
	_marker_mesh.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	_marker_mesh.visible = false
	add_child(_marker_mesh)


func set_quest_marker(marker: String) -> void:
	_current_marker = marker
	if _marker_mesh != null:
		_marker_mesh.visible = (marker != "")
	if _marker_mat != null:
		if marker == "?":
			_marker_mat.albedo_color = Color(0.32, 0.96, 0.56)
		else:
			_marker_mat.albedo_color = Color(1.0, 0.86, 0.24)
	if _name_label != null:
		var prefix := ("[%s] " % marker) if marker != "" else ""
		_name_label.text = "%s%s\n%s • [E / USE]" % [prefix, display_name, role_title]


func _process(delta: float) -> void:
	_bob_phase += delta * 2.6
	if _marker_mesh != null and _marker_mesh.visible:
		_marker_mesh.position.y = 2.95 + sin(_bob_phase) * 0.14
		_marker_mesh.rotation.y += delta * 2.0


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
