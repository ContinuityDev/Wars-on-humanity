class_name CombatPool
extends RefCounted
## Simple pools for projectiles and floating combat text.


var _proj_free: Array = []
var _float_free: Array = []
var _proj_script: Script
var _float_script: Script


func _init() -> void:
	_proj_script = load("res://scripts/battle/projectile.gd") as Script
	_float_script = load("res://scripts/ui/floating_text.gd") as Script


func acquire_projectile(parent: Node) -> Node2D:
	var n: Node2D = null
	while not _proj_free.is_empty():
		n = _proj_free.pop_back()
		if is_instance_valid(n):
			break
		n = null
	if n == null:
		n = _proj_script.new() as Node2D
	if n.get_parent() != parent:
		if n.get_parent():
			n.get_parent().remove_child(n)
		parent.add_child(n)
	n.visible = true
	n.set_process(true)
	return n


func release_projectile(n: Node2D) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.set_process(false)
	n.visible = false
	if n.has_method("reset_pooled"):
		n.call("reset_pooled")
	if _proj_free.size() < 64:
		_proj_free.append(n)
	else:
		n.queue_free()


func acquire_float(parent: Node) -> Node2D:
	var n: Node2D = null
	while not _float_free.is_empty():
		n = _float_free.pop_back()
		if is_instance_valid(n):
			break
		n = null
	if n == null:
		n = _float_script.new() as Node2D
	if n.get_parent() != parent:
		if n.get_parent():
			n.get_parent().remove_child(n)
		parent.add_child(n)
	n.visible = true
	n.set_process(true)
	return n


func release_float(n: Node2D) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.set_process(false)
	n.visible = false
	if n.has_method("reset_pooled"):
		n.call("reset_pooled")
	if _float_free.size() < 48:
		_float_free.append(n)
	else:
		n.queue_free()
