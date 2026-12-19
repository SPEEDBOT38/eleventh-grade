extends Node2D
## THE CLASS IS WATCHING (docs/FUN_PASS.md C): students along the back wall of story fights, drawn behind the fighters, dimmed, ONE draw per sprite.
## How many follows PRESENT (Game.story_count()): crowded in Act 1, two or three by attendance_3, nobody in Act 3, parents + returned
## students in Act 4. Ashwatthama: nobody until phase 3, then the other friends walk in. They jump on launchers / 8+ combos / supers / KOs,
## wince when our side is hit hard, and go still when our active fighter is nearly beaten.
const Sprites = preload("res://scripts/art/sprites.gd")
const Looks = preload("res://scripts/art/looks.gd")
const Ink = preload("res://scripts/art/ink.gd")
const FRIENDS := ["pen", "duster", "circuit", "tycoon", "sports", "tech"]

var arena = null
var spec: Array = []     # [{x, y, tex, ax, ay, w, h, s, flip, ph}]
var cheer := 0.0
var wince := 0.0
var _t := 0.0
var _friends_in := 0.0
var _friend_specs: Array = []
var _super_seen = null
var _key := ""


## How many stand there for a given PRESENT count / fight key (static: the headless check uses it).
static func head_count(key: String, count: int) -> int:
	if key.begins_with("ptm_"):
		return 6
	if key == "boss_ashwatthama" or key == "test_ash_weak" or key == "tutorial":
		return 0
	if count >= 396:
		return 9
	if count >= 352:
		return 8
	if count >= 290:
		return 6
	if count >= 204:
		return 3
	if count >= 100:
		return 2
	return 0  # Act 3: the silence is the point


func _ready() -> void:
	arena = get_parent()
	_key = str(arena.params.get("fight", ""))
	if not (Game.mode == "story" or Game.cli.has("storyfx")) or Sprites.headless():
		set_process(false)
		return
	var n := head_count(_key, int(Game.story_count()) if Game.has_method("story_count") else 0)
	if Game.cli.has("crowdn") and _key != "tutorial":
		n = int(Game.cli["crowdn"])
	var is_ash := _key == "boss_ashwatthama"
	if n <= 0 and not is_ash:
		set_process(false)
		return
	z_index = -9
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	modulate = Color(0.5, 0.48, 0.58)  # dimmed: fighters must read first
	reparent(arena.world)  # between the stage (z -10) and the fighters (z 0)
	if arena._skip_ui():
		Sprites.preload_char("npc")
	elif not arena.load_ids.has("npc"):
		arena.load_ids.append("npc")  # decoded behind the opening card with the fighters
	var kind := "parent" if _key.begins_with("ptm_") else "kid"
	var place := _place(str(arena.stage))
	var fy: float = place.x
	var xr := Vector2(place.y, place.z)
	for i in n:
		var look: Dictionary = Looks.npc(i * 7 + 3, kind if not (kind == "kid" and i % 4 == 3) else "junior")
		spec.append(_make(look, xr.x + (xr.y - xr.x) * (i + 0.5) / n + (i % 3 - 1) * 7.0, fy + (i % 2) * 5.0, i))
	if is_ash:
		var party: Array = arena.teams[0].members.map(func(m): return str(m.id))
		var k := 0
		for id in FRIENDS:
			if id in party or k >= 5 or not Sprites.has_char(id):
				continue
			var fr: Dictionary = Sprites.frame(id, "idle")
			if not fr.is_empty():
				_friend_specs.append(_make_from(fr, xr.x + (xr.y - xr.x) * (k + 0.5) / 5.0, fy + (k % 2) * 5.0, k, 74.0))
				k += 1
	arena.hit_landed.connect(_on_hit)
	arena.fighter_ko.connect(func(_f): cheer = 1.6)


## (feet y, x from, x to) for a stage, from assets/stages/floors.json (wall_floor / stand / clear_* as fractions of the painting) and the way
## stages.gd places the painting (PAINT_MARGIN 1.06, default floor fraction 0.89 sits on y=320). Feet land on the floor just below where the wall
## meets it, and only inside the stage's clear x range (not on the bench, not in front of the assembly stage).
func _place(stage_id: String) -> Vector3:
	var d := {"wall_floor": 0.8, "stand": 0.87, "clear_left": 0.0, "clear_right": 1.0}
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://assets/stages/floors.json"))
	if j is Dictionary and j.has(stage_id + ".png"):
		d = j[stage_id + ".png"]
	var h := 360.0 * 1.06
	var top := 320.0 - 0.89 * h
	var f := float(d["wall_floor"]) + 0.4 * (float(d["stand"]) - float(d["wall_floor"]))
	var x0 := 320.0 - 320.0 * 1.06
	var xa := clampf(x0 + float(d["clear_left"]) * 640.0 * 1.06 + 18.0, 24.0, 600.0)
	var xb := clampf(x0 + float(d["clear_right"]) * 640.0 * 1.06 - 18.0, xa + 60.0, 616.0)
	return Vector3(top + f * h, xa, xb)


func _make(look: Dictionary, x: float, y: float, i: int) -> Dictionary:
	var fr: Dictionary = Sprites.frame(str(look.get("id", "npc")), str(look.get("frame", "idle")))
	return _make_from(fr, x, y, i, 68.0 * float(look.get("scale", 1.0)))


func _make_from(fr: Dictionary, x: float, y: float, i: int, height: float) -> Dictionary:
	if fr.is_empty() or fr.get("tex") == null:
		return {}
	var rc: Rect2i = fr["rect"]
	var s := height / maxf(1.0, float(rc.size.y))
	return {"x": x, "y": y, "tex": fr["tex"], "ax": float(fr["ax"]), "ay": float(fr["ay"]), "w": float(fr["w"]), "h": float(fr["h"]), "s": s, "flip": i % 2 == 0, "ph": i * 1.7}


func _on_hit(att, def, dmg: float, mv: Dictionary) -> void:
	if att == null or def == null:
		return
	if att.team == 0 and (att.is_launcher(mv) or arena.teams[0].combo >= 8):
		cheer = maxf(cheer, 1.0)
	if def.team == 0 and dmg >= 70.0:
		wince = 0.5


func _process(d: float) -> void:
	_t += d
	cheer = maxf(0.0, cheer - d)
	wince = maxf(0.0, wince - d)
	var su = arena.data.get("super_user")
	if su != _super_seen:
		_super_seen = su
		if su != null:
			cheer = 2.0
	if _key == "boss_ashwatthama" and not arena.teams[1].members.is_empty() and int(arena.teams[1].members[0].get("phase_n")) >= 3:
		_friends_in = minf(1.0, _friends_in + d * 0.5)


func _physics_process(_d: float) -> void:  # dimmed background kids bobbing slowly: 30 redraws a second (was every screen frame = the top draw cost in a fight)
	if Engine.get_physics_frames() % 2 == 0:
		queue_redraw()


func _draw() -> void:
	var low := false
	var tm = arena.teams[0]
	if not tm.active.is_empty():
		low = tm.active[0].hp < tm.active[0].max_hp * 0.25
	var amp := 0.0 if low else 1.0
	for q in spec:
		if not q.is_empty():
			_one(q, amp, 1.0)
	if _friends_in > 0.0:
		for q in _friend_specs:
			_one(q, amp, _friends_in)


func _one(q: Dictionary, amp: float, a: float) -> void:
	var s: float = q["s"]
	var jump := 0.0
	if cheer > 0.0:
		jump = absf(sin(_t * 9.0 + q["ph"])) * 9.0 * minf(1.0, cheer) * amp
	else:
		jump = (0.5 + 0.5 * sin(_t * 1.6 + q["ph"])) * 1.5 * amp  # idle sway
	var lean := wince * 5.0 * (1.0 if q["flip"] else -1.0)
	Ink.oval(self, Vector2(q["x"], q["y"] + 1.0), 15.0 * s, 3.2, Color(0.05, 0.03, 0.1, 0.3 * a))  # soft shadow on the floor
	draw_texture_rect(q["tex"], Rect2(q["x"] - q["ax"] * s + lean, q["y"] - q["ay"] * s - jump, q["w"] * s, q["h"] * s), false, Color(1, 1, 1, a))
