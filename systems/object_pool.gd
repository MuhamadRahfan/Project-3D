class_name ObjectPool
extends RefCounted

var _factory: Callable
var _available: Array = []
var _max_size: int = 64
var _total_created: int = 0


func _init(factory: Callable, max_size: int = 64) -> void:
	_factory = factory
	_max_size = maxi(1, max_size)


func prewarm(count: int) -> void:
	var target := mini(count, _max_size)
	while _available.size() < target:
		var obj: Variant = _factory.call()
		if obj != null:
			_available.append(obj)
			_total_created += 1


func acquire() -> Variant:
	if not _available.is_empty():
		return _available.pop_back()
	_total_created += 1
	return _factory.call()


func release(obj: Variant) -> void:
	if obj == null:
		return
	if _available.size() < _max_size:
		_available.append(obj)
	elif obj is Node:
		(obj as Node).queue_free()


func clear() -> void:
	for obj in _available:
		if obj is Node:
			(obj as Node).queue_free()
	_available.clear()


func get_available_count() -> int:
	return _available.size()


func get_total_created() -> int:
	return _total_created
