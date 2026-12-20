extends RefCounted
## Catches the nodes a running story adds to the current scene. Game code often spawns bullets, debris and
## effects with get_tree().current_scene.add_child(); in the story browser the current scene is the browser
## itself, so those nodes would draw over its UI, sit outside the story's 2D world and outlive a replay.
## Each new child is moved one frame later (deferred: the tree is busy while it is added) into a
## destination inside the story's viewport, and freed with it. Children the scene already had when
## watching started, and nodes listed as ignored, are never touched.

var _scene: Node
## Instance ids (as keys) of children that are not the story's.
var _known: Dictionary = {}
var _destination: Node
## Instance ids of caught nodes waiting for their deferred move.
var _pending: Array[int] = []


## Starts watching `scene`'s new direct children. Calling it again with the same scene does nothing.
func watch(scene: Node, ignored: Array[Node] = []) -> void:
	if scene == _scene:
		return
	unwatch()
	_scene = scene
	if scene == null:
		return
	for child: Node in scene.get_children():
		_known[child.get_instance_id()] = true
	for node: Node in ignored:
		_known[node.get_instance_id()] = true
	scene.child_entered_tree.connect(_on_child_entered)


func unwatch() -> void:
	if is_instance_valid(_scene) and _scene.child_entered_tree.is_connected(_on_child_entered):
		_scene.child_entered_tree.disconnect(_on_child_entered)
	_scene = null
	_known.clear()


## Where caught nodes go; null stops catching (between runs, or for a story that opts out).
func set_destination(destination: Node) -> void:
	_destination = destination


## Frees caught nodes that are still waiting for their move, at the end of a run. With `detach` they also
## leave the tree now, so the next run never shares a physics step with them.
func release_pending(detach: bool = true) -> void:
	for id: int in _pending:
		var node: Node = instance_from_id(id) as Node
		if node == null or node.get_parent() != _scene:
			continue
		if detach:
			_scene.remove_child(node)
		node.queue_free()
	_pending.clear()


func _on_child_entered(node: Node) -> void:
	var id: int = node.get_instance_id()
	if _destination == null or _known.has(id) or _pending.has(id):
		return
	_pending.append(id)
	_move.call_deferred(id)


func _move(id: int) -> void:
	if not _pending.has(id):
		return
	_pending.erase(id)
	var node: Node = instance_from_id(id) as Node
	if node == null or node.get_parent() != _scene or not is_instance_valid(_destination):
		return
	# A plain-Node destination has no transform, so the node keeps its world position.
	node.reparent(_destination, false)
