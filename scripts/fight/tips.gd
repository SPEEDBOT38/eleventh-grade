extends Node2D
## Small non-blocking move tips for the first story fights (the campaign tutorial is only 6 lessons). One at a time from ~4 s into the fight,
## the player's real key, ticks off the moment the move is performed (or gone after 12 s), never shown again once performed. Never during a
## super / KO / boss notice / other callout; nothing if the fight is already beaten in the save.
const Ink = preload("res://scripts/art/ink.gd")
const GOLD := Color("ffd24a")
const TIPS := {
	"act1_bunty": ["special"],
	"act1_prefects": ["dash", "heavy", "assist"],
	"boss_senior_batch": ["throw", "backbencher"],
	"pen_duel": ["jump", "airattack"],
}
## id -> [title, text, keys (input actions)]
const INFO := {
	"dash": ["DASH", "Double-tap a direction.", ["right", "right"]],
	"special": ["SPECIAL", "Special move. Down or forward changes it.", ["special"]],
	"heavy": ["HEAVY", "Slower, hits harder.", ["heavy"]],
	"assist": ["ASSIST", "Call your partner for one hit.", ["assist"]],
	"throw": ["THROW + TECH", "Forward + HEAVY next to them. Thrown? Tap HEAVY on landing to tech.", ["right", "heavy"]],
	"backbencher": ["BACKBENCHER", "Partner KO'd? Tag anyway: the backbencher rises.", ["tag"]],
	"jump": ["JUMP", "Hold a direction to jump across.", ["up"]],
	"airattack": ["AIR ATTACK", "Press LIGHT while in the air.", ["light"]],
}
const START := 4.0
const LIFE := 12.0
const GAP := 2.5

var arena = null
var list: Array = []
var idx := 0
var fight_t := 0.0
var shown_t := -1.0      # seconds the current tip has been up; < 0 = not up
var done_t := -1.0       # tick animation clock after success
var gap_t := 0.0
var held := false
var _sig := []


static func key_of(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var kc: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			return OS.get_keycode_string(kc).to_upper()
	return action.to_upper()


## Pure completion test (headless-checkable): did this tip's move happen this frame? `a` = active fighter-like, `pr` = pressed dict.
static func performed(id: String, a, pr: Dictionary, arena_data: Dictionary, bb: bool) -> bool:
	match id:
		"dash": return a.state == "dash" or a.state == "airdash"
		"special": return bool(pr.get("special", false))
		"heavy": return bool(pr.get("heavy", false))
		"assist": return bool(pr.get("assist", false))
		"throw": return int(arena_data.get("player_throws", 0)) > 0
		"backbencher": return bb
		"jump": return not a.on_ground
		"airattack": return a.state == "attack" and not a.on_ground
	return false


func _ready() -> void:
	arena = get_parent()
	var key := str(arena.params.get("fight", ""))
	var story: bool = Game.mode == "story" or Game.cli.has("storyfx")
	if not story or not TIPS.has(key):
		set_process(false)
		return
	if not Game.cli.has("storyfx"):
		var C = load("res://scripts/story/campaign.gd")
		if C.passed(key, int(Game.state.get("step", 0))):
			set_process(false)
			return
	var done: Dictionary = Game.state.get("tips_done", {})
	for id in TIPS[key]:
		if not done.has(id):
			list.append(id)
	if list.is_empty():
		set_process(false)
		return
	reparent(arena.hud_layer)
	z_index = 3
	arena.hit_landed.connect(func(att, _d, _dm, mv): if att != null and att.team == 0 and mv.get("throw", false): arena.data["player_throws"] = int(arena.data.get("player_throws", 0)) + 1)


func _blocked() -> bool:
	if arena.phase != "fight" or arena.hitstop > 0.0 or arena.cutin.is_busy() or not arena.callouts.is_empty() or not arena.callout_q.is_empty():
		return true
	for tm in arena.teams:
		for m in tm.members:
			if m.state == "ko":
				return true
	return arena.data.get("super_user") != null and float(arena.data.get("_su_t", 0.0)) > arena.t - 2.0


func _process(d: float) -> void:
	if arena.phase == "fight":
		fight_t += d
	if idx >= list.size():
		_redraw_if_changed()
		return
	var tm = arena.teams[0]
	var a = tm.active[0] if not tm.active.is_empty() else null
	if done_t >= 0.0:
		done_t += d
		if done_t > 0.8:
			done_t = -1.0
			shown_t = -1.0
			idx += 1
			gap_t = GAP
	elif shown_t >= 0.0:
		held = _blocked()
		if true:
			if not held:
				shown_t += d
			var bb: bool = (float(tm.bb_t) > 0.0) if "bb_t" in tm else false
			if a != null and performed(list[idx], a, a.inp.get("pressed", {}), arena.data, bb or (a.has_method("has_buff") and a.has_buff("backbencher"))):
				var done: Dictionary = Game.state.get("tips_done", {})
				done[list[idx]] = true
				Game.state["tips_done"] = done
				done_t = 0.0
				if Game.cli.has("tipdbg"):
					print("TIP done ", list[idx])
			elif shown_t > LIFE:
				shown_t = -1.0
				idx += 1
				gap_t = GAP
				if Game.cli.has("tipdbg"):
					print("TIP timeout")
	else:
		gap_t = maxf(0.0, gap_t - d)
		if fight_t >= (0.5 if Game.cli.has("tipnow") else START) and gap_t <= 0.0 and not _blocked():
			shown_t = 0.0
			if Game.cli.has("tipdbg"):
				print("TIP show ", list[idx], " fight_t=", fight_t)
	_redraw_if_changed()


## redraw only when what _draw shows changes: which tip, up / held / done, the slide-in and fade-out (not every frame)
func _redraw_if_changed() -> void:
	var s := [idx, shown_t >= 0.0, held, done_t >= 0.0, clampf(shown_t / 0.25, 0.0, 1.0), clampf((LIFE - shown_t) / 0.3, 0.0, 1.0)]
	if s != _sig:
		_sig = s
		queue_redraw()


func _cap(p: Vector2, label: String) -> float:
	var w := maxf(14.0, Ink.text_w(label, 9.0, "label") + 8.0)
	var r := Rect2(p.x, p.y - 7.0, w, 14.0)
	Ink.poly(self, Ink._rrect_pts(Rect2(r.position + Vector2(0, 1.5), r.size), 3.0), Color("a07a20"), 1.0)
	Ink.poly(self, Ink._rrect_pts(r, 3.0), Color("ffe08a"), 1.0)
	Ink.letter(self, Vector2(p.x + w * 0.5, p.y + 3.0), label, 9.0, Ink.INK, {"kind": "label", "align": 1})
	return w + 3.0


func _draw() -> void:
	if idx >= list.size() or shown_t < 0.0 or held:
		return
	var info: Array = INFO[list[idx]]
	var slide := 1.0 - pow(1.0 - clampf(shown_t / 0.25, 0.0, 1.0), 3.0)
	var w := 300.0
	var x0 := 320.0 - w * 0.5
	var y := lerpf(-60.0, 80.0, slide)  # top of the screen, under the dare tag: never over the fighters' feet
	var out := clampf((LIFE - shown_t) / 0.3, 0.0, 1.0) if done_t < 0.0 else 1.0
	var lines: Array = []
	var line := ""
	for wd in str(info[1]).split(" "):  # explanation wraps in the space left of the key caps
		var t2: String = wd if line == "" else line + " " + wd
		if line != "" and Ink.text_w(t2, 10, "body") > 196.0:
			lines.append(line)
			line = wd
		else:
			line = t2
	lines.append(line)
	var h := 30.0 + lines.size() * 12.0
	var pts := PackedVector2Array([Vector2(x0 + 6, y), Vector2(x0 + w + 6, y), Vector2(x0 + w - 6, y + h), Vector2(x0 - 6, y + h)])
	Ink.panel(self, pts, Color("fbf3dc", out), 2.0, 1.5, Color("2b2350", out))
	Ink.poly(self, PackedVector2Array([Vector2(x0 - 2, y - 6), Vector2(x0 + 44, y - 6), Vector2(x0 + 38, y + 5), Vector2(x0 - 5, y + 5)]), Color("e0302a"), 1.0)
	Ink.letter(self, Vector2(x0 + 2, y + 2), "TIP", 8.0, Color.WHITE, {"kind": "label"})
	Ink.letter(self, Vector2(x0 + 14, y + 19), info[0], 14.0, Color("e0302a"), {"outline": 1.5, "skew": 0.15, "kind": "display"})
	for i in lines.size():
		Ink.letter(self, Vector2(x0 + 14, y + 32 + i * 12.0), str(lines[i]), 10.0, Ink.INK, {"kind": "body"})
	var labels: Array = []
	for ac in info[2]:
		labels.append(key_of(str(ac)))
	var tw := 0.0
	for l in labels:
		tw += maxf(14.0, Ink.text_w(str(l), 9.0, "label") + 8.0) + 3.0
	var kx := x0 + w - 12.0 - tw
	for l in labels:
		kx += _cap(Vector2(kx, y + 22.0), str(l))
	if done_t >= 0.0:  # tick
		var c := Vector2(x0 + w - 4.0, y + 4.0)
		Ink.stroke(self, [c + Vector2(-8, 0), c + Vector2(-3, 6), c + Vector2(9, -9)], 4.0, 2.5, Color("2fa84a"))
