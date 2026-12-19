extends "res://scripts/fight/hazards/hz_base.gd"
## World-space draw queue for bosses/stage objects: floor telegraphs, banners, status marks. Not a damaging hazard.
## add(life, fn, over) -> fn(canvas, k 0..1, age_seconds). Two layers: under the fighters (z -2) and over (z 58).
## Use MarksHz.get_node_for(arena, over).

var over := false
var items: Array = []


static func for_arena(arena, above := false):
	var key := "_marks_over" if above else "_marks_under"
	if arena.data.has(key) and is_instance_valid(arena.data[key]):
		return arena.data[key]
	var m = load("res://scripts/fight/hazards/boss_marks.gd").new()
	m.over = above
	m.z_index = 58 if above else -2
	arena.add_hazard(m)
	arena.data[key] = m
	return m


## Screen-space layer (640x360 HUD coordinates, unaffected by the arena camera zoom): banners and big cards.
static func screen(arena):
	if arena.data.has("_marks_screen") and is_instance_valid(arena.data["_marks_screen"]):
		return arena.data["_marks_screen"]
	var cl := CanvasLayer.new()
	cl.layer = 58
	arena.add_child(cl)
	var m = load("res://scripts/fight/hazards/boss_marks.gd").new()
	m.over = true
	cl.add_child(m)
	arena.hazards.append(m)
	arena.data["_marks_screen"] = m
	return m


func add(life: float, fn: Callable) -> void:
	items.append({"life": life, "age": 0.0, "fn": fn})


func update(arena, d: float) -> void:
	if arena.phase == "end":
		items.clear()
	for e in items:
		e["age"] += d
	items = items.filter(func(e): return e["age"] < e["life"])


func sig():
	return null if not items.is_empty() else false  # marks animate by age: every step while any is up


func _draw() -> void:
	for e in items:
		e["fn"].call(self, clampf(e["age"] / e["life"], 0.0, 1.0), e["age"])
