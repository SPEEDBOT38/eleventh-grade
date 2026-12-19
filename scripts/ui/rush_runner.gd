extends Node
## Chains boss fights for BOSS RUSH. Lives on the scene root so it survives screen swaps.
## RushRunner.start(list) -> plays each fight id in order; any loss or the end returns to the title.

var list: Array = []
var i := 0


static func start(ids: Array, tree: SceneTree) -> void:
	var r = load("res://scripts/ui/rush_runner.gd").new()
	r.list = ids
	tree.root.add_child(r)
	r.next()


func next() -> void:
	if i >= list.size():
		_finish()
		return
	Game.mode = "rush"
	Game.goto(Game.ARENA, {"fight": list[i], "on_done": Callable(self, "_done")})


func _done(won: bool) -> void:
	i += 1
	if won:
		next()
	else:
		_finish()


func _finish() -> void:
	Game.goto(Game.TITLE)
	queue_free()
