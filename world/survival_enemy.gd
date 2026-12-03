class_name SurvivalEnemy
extends CharacterBody3D

signal defeated(enemy: SurvivalEnemy, drop_pos: Vector3)

const GRAVITY := 22.0

enum State { INACTIVE, AWAKENING, ACTIVE, DYING }

var active: bool = false
var state: State = State.INACTIVE
var hp: float = 55.0
var max_hp: float = 55.0
var move_speed: float = 3.7
var attack_damage: float = 12.0

var _world_ref: Node = null
var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _col_shape: CollisionShape3D = null
var _attack_cd: float = 0.0
var _state_timer: float = 0.0
var _flinch_timer: float = 0.0
var _flash_timer: float = 0.0
var _meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D = null
var _current_anim: String = ""


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	visible = false
	set_physics_process(false)

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.7
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.85, 0.0)
	_col_shape.disabled = true
	add_child(_col_shape)

	_flash_mat = Combat.get_flash_material()


func _ensure_model() -> void:
	if _model_root != null:
		return
	var packed := load("res://assets/enemies/Skeleton_Minion.glb") as PackedScene
	if packed == null:
		return
	_model_root = packed.instantiate() as Node3D
	add_child(_model_root)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "SurvEnemyAnim"
	_model_root.add_child(_anim_player)
	_anim_player.root_node = NodePath("..")
	var lib := load("res://assets/anim_generated/Skeleton_Minion.res") as AnimationLibrary
	if lib != null:
		_anim_player.add_animation_library("", lib.duplicate(true))
		for an: StringName in _anim_player.get_animation_list():
			var s := String(an)
			var a := _anim_player.get_animation(an)
			if a != null:
				a.loop_mode = Animation.LOOP_LINEAR if s in ["Skeletons_Idle", "Skeletons_Walking", "Running_A"] else Animation.LOOP_NONE

	_collect_meshes(_model_root, _meshes)


func spawn_at(world_node: Node, pos: Vector3) -> void:
	_world_ref = world_node
	_ensure_model()
	max_hp = 55.0
	hp = max_hp
	_attack_cd = 0.8
	_flinch_timer = 0.0
	_flash_timer = 0.0
	global_position = pos
	velocity = Vector3.ZERO
	active = true
	state = State.AWAKENING
	_state_timer = 0.85
	visible = true
	_col_shape.disabled = false
	set_physics_process(true)
	_clear_flash()
	_play_anim("Skeletons_Awaken_Floor", true)


func deactivate() -> void:
	active = false
	state = State.INACTIVE
	visible = false
	_col_shape.set_deferred("disabled", true)
	set_physics_process(false)


func take_damage(amount: float, push_vel: Vector3) -> void:
	if not active or state == State.DYING:
		return
	hp -= amount
	velocity.x += push_vel.x
	velocity.z += push_vel.z
	_flash_timer = 0.12
	_flinch_timer = 0.24
	for m in _meshes:
		m.material_override = _flash_mat
	AudioManager.play_sfx("hit", -5.0, 0.12)
	if hp <= 0.0:
		AudioManager.play_sfx("enemy_die", -5.0, 0.10)
		state = State.DYING
		_state_timer = 0.85
		_col_shape.set_deferred("disabled", true)
		_play_anim("Skeletons_Death", true)
		defeated.emit(self, global_position)
	else:
		_play_anim("Hit_A", true)


func _physics_process(delta: float) -> void:
	if not active or _world_ref == null:
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_clear_flash()

	if state == State.AWAKENING:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.ACTIVE
		return

	if state == State.DYING:
		_state_timer -= delta
		if _state_timer <= 0.0:
			deactivate()
		return

	var player: Node3D = _world_ref.player
	if player == null:
		return

	var to_p := player.global_position - global_position
	var flat_dist := Vector2(to_p.x, to_p.z).length()

	if flat_dist > 56.0:
		deactivate()
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_flinch_timer = maxf(0.0, _flinch_timer - delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.2

	if _flinch_timer <= 0.0 and flat_dist < 22.0 and flat_dist > 1.8:
		var dir := Vector3(to_p.x, 0.0, to_p.z).normalized()
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 8.0))
		var spd := move_speed * (1.28 if flat_dist > 7.5 else 1.0)
		velocity.x = lerpf(velocity.x, dir.x * spd, minf(1.0, delta * 6.0))
		velocity.z = lerpf(velocity.z, dir.z * spd, minf(1.0, delta * 6.0))
		_play_anim("Running_A" if flat_dist > 7.5 else "Skeletons_Walking")
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 8.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 8.0))
		if _flinch_timer <= 0.0:
			_play_anim("Skeletons_Idle")

	move_and_slide()

	if _flinch_timer <= 0.0 and flat_dist <= 2.15 and absf(to_p.y) < 2.2 and _attack_cd <= 0.0:
		_attack_cd = 1.45
		_play_anim("Melee_1H_Attack_Chop", true)
		if player.has_method("take_damage"):
			player.take_damage(attack_damage)


func _clear_flash() -> void:
	for m in _meshes:
		m.material_override = null


func _play_anim(anim_name: String, force: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if not force and _current_anim == anim_name and _anim_player.is_playing():
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, 0.12)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
