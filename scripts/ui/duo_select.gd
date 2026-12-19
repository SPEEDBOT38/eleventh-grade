extends Node2D
## Duo select. params: {"roster": [ids]? (default Game.state.roster), "on_done": Callable?}. Sets Game.state.party; then on_done or Game.step_done().

const Art = preload("res://scripts/art/art.gd")
const Portrait = preload("res://scripts/story/portrait.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Comic = preload("res://scripts/ui/comic.gd")
const Rig = preload("res://scripts/art/rig.gd")
const Sprites = preload("res://scripts/art/sprites.gd")

const KITS := {
	"hero": ["Counter fighter. Every hit lights a knuckle.", "100 counter = FULL MARKS. Copies partner's assist."],
	"rage": ["Rushdown bomber. Insults = ammo (max 20).", "Taunt to charge. Palm blasts cost charges."],
	"sports": ["Speed bait. Glucose dash meter.", "Afterimage, phase run. Cramps when empty."],
	"tech": ["Zoner. Junkyard builds. Scout drone.", "Holo-principal freezes the enemy. CCTV super."],
	"tycoon": ["Grappler tank. Food heals & buffs.", "Bribe weak enemies with samosas."],
	"pen": ["Mid-range commander. Pens orbit him.", "Every pen dropped joins his field (max 12)."],
	"duster": ["Execution blade. Long, slow swings.", "Chalk edge, smudge erases buffs. Bankai (Act 4)."],
	"circuit": ["No powers. Infinite loyalty. Tank.", "Just stand behind him."],
}
const DUOS := {
	"rage+sports": "EXPLOSIVE COUNTER-ATTACK", "pen+rage": "PAPERWORK STORM",
}

var params := {}
var roster: Array = []
var cur := 0
var picks: Array = []
var req: Array = []  ## params.require: locked-in story characters
var t := 0.0
var done := false
var rigs := {}
var pick_t := [9.0, 9.0]


func can_pause() -> bool:
	return false


func _ready() -> void:
	roster = params.get("roster", Game.state.get("roster", ["hero", "rage"]))
	if roster.is_empty():
		roster = ["hero", "rage"]
	for p in Game.state.get("party", []):
		if roster.has(p):
			picks.append(p)
	picks = picks.slice(0, 2)
	for r in params.get("require", []):
		if roster.has(r):
			req.append(r)
	if not req.is_empty():
		picks = Game.enforce_require(req, picks)
	Game.event.emit("music", {"id": "menu"})


func _process(d: float) -> void:
	t += d
	for r in rigs.values():
		r.tick(d)
	for i in 2:
		pick_t[i] += d
	if done:
		return
	if Input.is_action_just_pressed("left"):
		cur = (cur + roster.size() - 1) % roster.size()
		_card()
	if Input.is_action_just_pressed("right"):
		cur = (cur + 1) % roster.size()
		_card()
	if Input.is_action_just_pressed("cancel") and picks.size() > req.size() and not req.has(picks[-1]):
		picks.pop_back()
		Sfx.play("cancel")
	if Input.is_action_just_pressed("confirm"):
		var who: String = roster[cur]
		if picks.size() >= 2:  # "READY? J on any fighter = GO" (confirming a picked fighter used to UN-pick it; K undoes)
			_finish()
		elif picks.has(who):
			if req.has(who):
				Sfx.play("block")
			else:
				picks.erase(who)
		else:
			picks.append(who)
			pick_t[picks.size() - 1] = 0.0
			Sfx.play("confirm")
			Sfx.voice("name_" + who, true)
	if Game.cli.has("autoplay") and not Game.cli.has("e2e") and t > 0.4:  # (e2e harness rotates the party itself)
		_finish()
	queue_redraw()


## Cursor moved: tick + the hovered character's name card (announcer).
func _card() -> void:
	Sfx.play("select")
	Sfx.voice("name_" + str(roster[cur]), true)


func _finish() -> void:
	if picks.size() < 2:
		return
	done = true
	Game.state["party"] = picks.duplicate()
	Sfx.play("super")
	if params.has("on_done"):
		params["on_done"].call()
	else:
		Game.step_done()


func _rig(who: String) -> Rig:
	if not rigs.has(who):
		rigs[who] = Rig.new(who)
	return rigs[who]


func _level(who: String) -> int:
	return Game.char_level(who) if Game.has_method("char_level") else 0


func _big(who: String, x: float, facing: int, slot: int, dim: bool) -> void:
	var col := Portrait.color_of(who)
	var k := clampf(pick_t[slot] / 0.35, 0.0, 1.0)
	var r := _rig(who)
	r.pose("win" if (not dim and k < 1.0) else "idle", t if not dim else t + slot)
	var sc := 3.9 + 0.5 * sin(k * PI)
	Ink.speed_lines(self, Vector2(x, 150), 40.0, 150.0, 12, Color(col, 0.0 if dim else 0.35), slot + 1, 3.0)
	r.draw(self, Vector2(x, 252.0), facing, sc, {"tint": Color(0.5, 0.5, 0.6, 0.75) if dim else Color.WHITE})
	if req.has(who):
		Ink.letter(self, Vector2(x, 286), "REQUIRED - COME END ME" if who == "hero" else "REQUIRED", 10, Art.GOLD, {"align": 1, "kind": "label", "outline": 2.0})
	var tag := "A" if slot == 0 else "B"
	Ink.letter(self, Vector2(x - 70 if slot == 0 else x + 70, 80), tag, 40, col, {"skew": 0.2, "outline": 4.0, "align": 1, "shadow": Vector2(3, 3)})
	Ink.letter(self, Vector2(x, 268), Portrait.name_of(who), 18, col if not dim else Color(1, 1, 1, 0.5), {"align": 1, "skew": 0.2, "outline": 3.0})


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex := Sprites.image("res://assets/ui/vs_bg.png")
	if tex != null:
		draw_texture_rect(tex, Rect2(0, 0, 640, 360), false)
		draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.03, 0.12, 0.5))
	else:
		Comic.backdrop(self, t)
	Comic.header(self, "CHOOSE YOUR DUO", "")
	var hw: String = roster[cur]
	# two big fighters: picked ones, or the hovered one previewed in the next empty slot
	var a: String = picks[0] if picks.size() > 0 else (hw if picks.is_empty() else "")
	var b: String = picks[1] if picks.size() > 1 else (hw if picks.size() == 1 else "")
	if a != "":
		_big(a, 118.0, 1, 0, picks.size() < 1)
	if b != "":
		_big(b, 522.0, -1, 1, picks.size() < 2)
	# centre: duo info
	Comic.panel(self, Rect2(214, 64, 212, 142))
	if picks.size() == 2:
		var ca: String = picks[0]
		var cb: String = picks[1]
		var rank := Game.chem(ca, cb)
		Ink.letter(self, Vector2(320, 86), "%s + %s" % [Portrait.name_of(ca), Portrait.name_of(cb)], 18, Color.WHITE, {"align": 1, "skew": 0.2, "outline": 2.0})
		Ink.letter(self, Vector2(320, 104), "CHEMISTRY", 11, Color(1, 1, 1, 0.6), {"align": 1, "kind": "label"})
		Comic.stars(self, Vector2(298, 120), rank)
		var dn: String = DUOS.get(Game.pair_key(ca, cb), "")
		if dn == "":
			dn = "FOOD BUFF + 10s regen" if (ca == "tycoon" or cb == "tycoon") else ("TWIN SUPER (both supers)" if rank >= 2 else "DUO SUPER")
		Ink.letter(self, Vector2(320, 144), "DUO SUPER", 11, Color(1, 1, 1, 0.6), {"align": 1, "kind": "label"})
		Ink.letter(self, Vector2(320, 162), dn, 15, Art.GOLD if rank >= 2 else Color("8a80a0"), {"align": 1, "skew": 0.15, "outline": 2.0 if rank >= 2 else 0.0})
		if rank < 2:
			Ink.letter(self, Vector2(320, 176), "needs chemistry 2", 10, Color("8a80a0"), {"align": 1, "kind": "body"})
		var lv := "LV %d  /  LV %d" % [_level(ca), _level(cb)]
		Ink.letter(self, Vector2(320, 198), "GRADE  " + lv, 11, Color("c8c0e0"), {"align": 1, "kind": "label"})
	else:
		Ink.letter(self, Vector2(320, 120), "PICK %d MORE" % (2 - picks.size()), 24, Color.WHITE, {"align": 1, "skew": 0.2, "outline": 3.0})
		Ink.letter(self, Vector2(320, 144), "J pick   K undo", 12, Color(1, 1, 1, 0.6), {"align": 1, "kind": "label"})
		if a != "" and b == "" and picks.size() == 1:
			pass
	# hovered kit strip
	var kit: Array = KITS.get(hw, ["", ""])
	Comic.panel(self, Rect2(214, 212, 212, 46), Color("1c1430"), Portrait.color_of(hw))
	Ink.letter(self, Vector2(222, 230), "%s - %s" % [Portrait.name_of(hw), Game.TITLES.get(hw, "")], 12, Portrait.color_of(hw), {"kind": "label"})
	var lines := _wrap(kit[0] + " " + kit[1], 196.0)
	for i in mini(2, lines.size()):
		Ink.letter(self, Vector2(222, 241 + i * 10), lines[i], 10, Color.WHITE, {"kind": "body"})
	# roster tiles
	var n := roster.size()
	var step := minf(78.0, 612.0 / maxf(1, n))
	var x0 := 320.0 - step * (n - 1) / 2.0
	for i in n:
		var who: String = roster[i]
		var x := x0 + i * step
		var on := i == cur
		var picked := picks.has(who)
		var col := Portrait.color_of(who)
		var r := Rect2(x - step / 2.0 + 3, 270.0 - (4.0 if on else 0.0), step - 6, 72)
		Comic.panel(self, r, Color(col, 0.35) if picked else Color("241a3a"), Art.GOLD if on else (col if picked else Color("5a4a7a")))
		_rig(who).draw_bust(self, r.get_center() + Vector2(0, -6), 1, 1.0, "", {"rect": Rect2(r.position + Vector2(4, 4), Vector2(r.size.x - 8, 50)), "contain": true})
		Ink.letter(self, Vector2(x, r.end.y - 6), Portrait.name_of(who), 11, Art.GOLD if on else Color.WHITE, {"align": 1, "kind": "label"})
		if picked:
			Ink.letter(self, Vector2(r.end.x - 6, r.position.y + 16), "A" if picks.find(who) == 0 else "B", 16, col, {"align": 2, "outline": 2.5})
	if picks.size() == 2 and int(t * 2) % 2 == 0:
		Ink.letter(self, Vector2(320, 356), "READY?  J on any fighter = GO!", 16, Art.GOLD, {"align": 1, "skew": 0.2, "outline": 3.0})


func _wrap(text: String, w: float) -> Array:
	var f := Ink.font("body")
	var out := []
	var cur := ""
	for word in text.split(" "):
		var tl: String = word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > w:
			out.append(cur)
			cur = word
		else:
			cur = tl
	out.append(cur)
	return out
