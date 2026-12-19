extends Node2D
## Title screen: logo, main menu, FREE PLAY (local duo vs duo), BOSS RUSH, OPTIONS, CONTROLS. Keyboard/gamepad (up/down/left/right/confirm/cancel).

const Art = preload("res://scripts/art/art.gd")
const Portrait = preload("res://scripts/story/portrait.gd")
const Fights = preload("res://scripts/story/fights.gd")
const Stages = preload("res://scripts/art/stages.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Comic = preload("res://scripts/ui/comic.gd")
const Rig = preload("res://scripts/art/rig.gd")
const KEY := "res://assets/ui/title_key.png"
const RushRunner = preload("res://scripts/ui/rush_runner.gd")
const Cuts = preload("res://scripts/story/cutscenes.gd")
const Camp = preload("res://scripts/story/campaign.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const BOSS_FIGHTS := "res://scripts/fight/bosses/boss_fights.gd"

var params := {}
var t := 0.0
var mode := "menu"  ## menu | options | controls | free | confirm | recap
var sel := 0
var items: Array = []
var msg := ""
var msg_t := 0.0
var fp := {"row": 0, "p": ["hero", "rage"], "e": ["rival_bunty", "rival_chintu"], "stage": 0}
var opt_sel := 0
var preset := 0
var sel_t := 0.0
var last_sel := -1
var rigs := {}


func can_pause() -> bool:
	return false


func _ready() -> void:
	if Game.cli.has("musictest"):  # debug: time every song render
		for id in Music.SONGS:
			var t0 := Time.get_ticks_msec()
			Music._render(Music.SONGS[id])
			print("MUSIC ", id, " ", Time.get_ticks_msec() - t0, "ms")
	Game.event.emit("music", {"id": "menu"})
	_build()
	Sfx.prewarm.call_deferred()
	mode = Game.cli.get("tmode", "menu")  # debug: --tmode=free|options|controls


func _build() -> void:
	items = [["NEW GAME", "new"]]
	if Game.has_save():
		items.append(["CONTINUE", "continue"])
	items.append_array([["FREE PLAY", "free"], ["BOSS RUSH", "rush"]])
	if Game.has_save():
		items.append(["MAP", "map"])
	items.append_array([["OPTIONS", "options"], ["CONTROLS", "controls"], ["QUIT", "quit"]])
	sel = clampi(sel, 0, items.size() - 1)


func _process(d: float) -> void:
	t += d
	sel_t += d * 3.5
	if sel != last_sel:
		last_sel = sel
		sel_t = 0.0
	for r in rigs.values():
		r.tick(d)
	msg_t = maxf(0.0, msg_t - d)
	var up := Input.is_action_just_pressed("up")
	var dn := Input.is_action_just_pressed("down")
	var lf := Input.is_action_just_pressed("left")
	var rt := Input.is_action_just_pressed("right")
	var ok := Input.is_action_just_pressed("confirm")
	var back := Input.is_action_just_pressed("cancel")
	match mode:
		"menu":
			if up:
				sel = (sel + items.size() - 1) % items.size()
				Sfx.play("select")
			if dn:
				sel = (sel + 1) % items.size()
				Sfx.play("select")
			if ok:
				Sfx.play("confirm")
				_activate(items[sel][1])
		"confirm":
			if ok:
				Game.new_game()
			elif back:
				Sfx.play("cancel")
				mode = "menu"
		"recap":
			if ok:
				Sfx.play("confirm")
				Game.run_step()
			elif back:
				Sfx.play("cancel")
				mode = "menu"
		"controls":
			if ok or back:
				Sfx.play("cancel" if back else "confirm")
				mode = "menu"
		"options":
			_options(up, dn, lf, rt, ok, back)
		"free":
			_free(up, dn, lf, rt, ok, back)
	queue_redraw()


func _activate(id: String) -> void:
	match id:
		"new":
			if Game.has_save():
				mode = "confirm"
			else:
				Game.new_game()
		"continue":
			Game.mode = "story"
			mode = "recap"  # PREVIOUSLY ON MONDAY: one page, then the game
		"free":
			mode = "free"
		"rush":
			_rush()
		"map":
			Game.mode = "story"
			Game.goto(Game.MAP, {"type": "map", "free": true, "on_done": Callable(Game, "goto").bind(Game.TITLE)})
		"options":
			mode = "options"
			opt_sel = 0
		"controls":
			mode = "controls"
		"quit":
			get_tree().quit()


# ---------------------------------------------------------------- boss rush
func _rush() -> void:
	var rush: Array = []
	if ResourceLoader.exists(BOSS_FIGHTS):
		rush = load(BOSS_FIGHTS).get_script_constant_map().get("RUSH", [])
	if rush.is_empty():
		msg = "BOSS RUSH: bosses not installed yet"
		msg_t = 2.5
		return
	Game.mode = "rush"
	var all := Game.CHARS.duplicate()
	Game.goto(Game.SELECT, {"roster": all, "on_done": Callable(RushRunner, "start").bind(rush, get_tree())})


# ---------------------------------------------------------------- options
func _opts() -> Array:
	var o := [["MUSIC VOLUME", "music"], ["SFX VOLUME", "sfx"], ["VOICE VOLUME", "voice"], ["DIFFICULTY", "difficulty"]]
	if Game.has_upgrade("bell_mute"):
		o.append(["BELL MUTE", "bell_mute"])
	o.append(["BACK", "back"])
	return o


func _options(up: bool, dn: bool, lf: bool, rt: bool, ok: bool, back: bool) -> void:
	var o := _opts()
	if up:
		opt_sel = (opt_sel + o.size() - 1) % o.size()
		Sfx.play("select")
	if dn:
		opt_sel = (opt_sel + 1) % o.size()
		Sfx.play("select")
	var key: String = o[opt_sel][1]
	var st: Dictionary = Game.state["settings"]
	if key in ["music", "sfx", "voice"] and (lf or rt):
		st[key] = clampf(snappedf(float(st.get(key, 0.8 if key == "music" else 1.0)) + (0.1 if rt else -0.1), 0.1), 0.0, 1.0)
		Sfx.play("select")
		Music.refresh_volume()
		if key == "voice":
			Sfx.voice("ann_fight", true)
	elif key == "difficulty" and (lf or rt or ok):
		Game.set_difficulty(Game.DIFFS[posmod(Game.DIFFS.find(Game.difficulty_label()) + (-1 if lf else 1), Game.DIFFS.size())])
		Sfx.play("select")
	elif key == "bell_mute" and (lf or rt or ok):
		st["bell_mute"] = not bool(st.get("bell_mute", true))
		Sfx.play("select")
	elif key == "back" and ok or back:
		Sfx.play("cancel" if back else "confirm")
		Game.save_game()
		mode = "menu"


# ---------------------------------------------------------------- free play
func _free(up: bool, dn: bool, lf: bool, rt: bool, ok: bool, back: bool) -> void:
	if back:
		mode = "menu"
		return
	var row: int = fp["row"]
	if up:
		fp["row"] = (row + 5) % 6
	if dn:
		fp["row"] = (row + 1) % 6
	row = fp["row"]
	var pool: Array = Fights.FREE_FIGHTERS
	var d := int(rt) - int(lf)
	if d != 0 and row < 4:
		var arr: Array = fp["p"] if row < 2 else fp["e"]
		var k: int = row % 2
		arr[k] = pool[posmod(pool.find(arr[k]) + d, pool.size())]
		Sfx.play("select")
	elif d != 0 and row == 4:
		fp["stage"] = posmod(int(fp["stage"]) + d, Fights.FREE_STAGES.size())
		Sfx.play("select")
	if Input.is_action_just_pressed("special") and row in [2, 3]:
		preset = (preset + 1) % Fights.RIVALS.size()
		fp["e"] = Fights.RIVALS[preset]["team"].duplicate()
		if Fights.RIVALS[preset].has("stage"):
			fp["stage"] = maxi(0, Fights.FREE_STAGES.find(Fights.RIVALS[preset]["stage"]))
		Sfx.play("confirm")
	if ok and (row == 5 or row == 4):
		Game.mode = "free"
		var cfg := {"team0": fp["p"].duplicate(), "team1": fp["e"].duplicate(), "stage": Fights.FREE_STAGES[fp["stage"]],
			"ai_level": 0.55, "duo_unlocked": true, "music": "battle"}
		Game.goto(Game.ARENA, {"config": cfg, "on_done": func(_won): Game.goto(Game.TITLE)})


# ================================================================ drawing
func _rig(who: String) -> Rig:
	if not rigs.has(who):
		rigs[who] = Rig.new(who)
	return rigs[who]


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	match mode:
		"menu", "confirm":
			_cover()
			_logo()
			_menu()
		"recap":
			_recap()
		"options":
			Comic.backdrop(self, t)
			Comic.header(self, "OPTIONS", "turn it up. or down. we do not judge.")
			_options_draw()
		"controls":
			Comic.backdrop(self, t, Color("2fd6e8"))
			Comic.header(self, "CONTROLS", "the syllabus", Color("2fd6e8"))
			_controls_draw()
		"free":
			Comic.backdrop(self, t, Color("ff7a1a"))
			Comic.header(self, "FREE PLAY", "duo vs duo, anyone vs anyone", Color("ff7a1a"))
			_free_draw()
	if msg_t > 0.0:
		Ink.letter(self, Vector2(320, 346), msg, 16, Art.GOLD, {"align": 1, "outline": 3.0, "kind": "display"})


## PREVIOUSLY ON MONDAY (STORY_V3 6.5): last story panel, chapter, the count, what you are doing and why, and where the story stands.
func _recap() -> void:
	var st := int(Game.state["step"])
	var act := clampi(int(Game.state.get("act", 0)), 0, 5)
	# last panel shown before this step
	var panel := ""
	for i in range(mini(st, Camp.STEPS.size()) - 1, -1, -1):
		var sd: Dictionary = Camp.STEPS[i]
		if str(sd.get("type", "")) == "cutscene":
			for raw in Cuts.SCENES.get(str(sd["id"]), []):
				if raw is Dictionary and raw.has("panel") and FileAccess.file_exists("res://assets/story/%s.png" % raw["panel"]):
					panel = str(raw["panel"])
			if panel != "":
				break
	# the objective we are about to take on
	var goal := {}
	for i in range(st, Camp.STEPS.size()):
		if str(Camp.STEPS[i].get("type", "")) == "roam":
			goal = Camp.STEPS[i]["goal"]
			break
		if str(Camp.STEPS[i].get("type", "")) == "fight" and i > st:
			break
	draw_rect(Rect2(0, 0, 640, 360), Color("14101c"))
	Ink.halftone(self, Rect2(0, 0, 640, 360), Color("2a2238"), 8.0, 0.4)
	Ink.letter(self, Vector2(24, 34), "PREVIOUSLY ON MONDAY", 22, Art.GOLD, {"skew": 0.2, "outline": 3.0, "shadow": Vector2(2, 2), "shadow_col": Art.RED})
	var pr := Rect2(24, 48, 300, 169)
	Ink.panel(self, PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y + 3), pr.end, Vector2(pr.position.x + 3, pr.end.y)]), Ink.INK, 3.0, 3.0, Ink.PAPER)
	var tex: Texture2D = Sprites.image("res://assets/story/%s.png" % panel) if panel != "" else null
	if tex != null:
		draw_texture_rect(tex, Rect2(pr.position + Vector2(3, 3), pr.size - Vector2(6, 6)), false)
	var ch: Array = Camp.CHAPTERS[act]
	Ink.letter(self, Vector2(344, 62), "ACT %d" % act, 12, Art.CREAM, {"kind": "label"})
	Ink.letter(self, Vector2(344, 96), ch[0], 32 if ch[0].length() < 12 else 24, Art.GOLD, {"skew": 0.2, "outline": 4.0, "shadow": Vector2(3, 3), "shadow_col": Art.RED})
	Ink.letter(self, Vector2(344, 118), ch[1], 12, Color(1, 1, 1, 0.8), {"kind": "body", "skew": 0.12})
	# PRESENT chip
	var cr := Rect2(344, 132, 110, 34)
	Ink.poly(self, [cr.position + Vector2(0, 1), Vector2(cr.end.x, cr.position.y), cr.end - Vector2(1, 0), Vector2(cr.position.x, cr.end.y)], Color("f1e7c6"), 2.0)
	draw_rect(Rect2(cr.position, Vector2(cr.size.x, 10)), Art.RED)
	Ink.letter(self, cr.position + Vector2(6, 8.5), "PRESENT", 9, Art.CREAM, {"kind": "label"})
	Ink.letter(self, cr.position + Vector2(cr.size.x - 6, 31), "%d" % Game.story_count(), 20, Color("1c2a6a"), {"align": 2, "skew": 0.15})
	# the objective, pinned, with its handwritten why
	if not goal.is_empty():
		var r := Rect2(344, 176, 272, 46)
		Ink.poly(self, [r.position + Vector2(0, 1), Vector2(r.end.x, r.position.y), r.end - Vector2(1, 0), Vector2(r.position.x, r.end.y)], Color("f1e7c6"), 2.0)
		Ink.letter(self, r.position + Vector2(10, 16), str(goal.get("label", "")), 10, Ink.INK, {"kind": "label"})
		var wl: Array = _wrap_t(str(goal.get("why", "")), 252.0, 10)
		for i in mini(2, wl.size()):
			Ink.letter(self, r.position + Vector2(10, 29 + i * 11), str(wl[i]), 10, Color("1c2a6a"), {"kind": "body", "skew": 0.16})
	# where the story stands
	var recap: String = Camp.RECAP[act]
	var lines: Array = _wrap_t(recap, 560.0, 13)
	Ink.letter(self, Vector2(40, 252), "SO FAR", 11, Art.RED, {"kind": "label"})
	for i in lines.size():
		Ink.letter(self, Vector2(40, 270 + i * 18), str(lines[i]), 13, Color("f1e7c6"), {"kind": "body", "skew": 0.08})
	Ink.letter(self, Vector2(632, 350), "J  CONTINUE      K  BACK", 10, Color(1, 1, 1, 0.55 + 0.35 * sin(t * 4.0)), {"kind": "label", "align": 2, "outline": 2.0})


func _wrap_t(text: String, w: float, fs: int) -> Array:
	var f := Ink.font("body")
	var lines := []
	var cur := ""
	for word in text.split(" "):
		var tl: String = word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			lines.append(cur)
			cur = word
		else:
			cur = tl
	lines.append(cur)
	return lines


func _cover() -> void:
	var drawn := Comic.key_art(self, KEY, 1.03 + 0.01 * sin(t * 0.5), Vector2(sin(t * 0.4) * 4.0, 0))
	if not drawn:
		Comic.backdrop(self, t, Art.GOLD, Color("e08a3a"), Color("5a2a3a"))
		for i in 7:
			var who: String = Game.CHARS[i]
			var r := _rig(who)
			r.pose("idle", t + i * 0.3)
			r.draw(self, Vector2(250.0 + i * 52.0, 340.0 - absf(3 - i) * 5.0), 1, 2.7)
	# darken the left so the menu reads
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.25))
	for i in 14:
		var x := fmod(i * 97.0 + t * (6.0 + i % 4), 660.0) - 10.0
		var y := fmod(i * 53.0 + t * 9.0, 340.0)
		Ink.dot(self, Vector2(x, y), 1.2, Color(1, 1, 1, 0.3))


func _logo() -> void:
	var bob := sin(t * 1.5) * 1.5
	var k := clampf(t / 0.45, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var o := Vector2(-(1.0 - e) * 300.0, bob)
	Ink.letter(self, Vector2(18, 62) + o, "ELEVENTH", 62, Color("fff3c0"), {"skew": 0.22, "outline": 7.0, "shadow": Vector2(5, 5), "shadow_col": Art.RED, "rot": -0.05})
	Ink.letter(self, Vector2(34, 118) + o, "GRADE", 62, Art.GOLD, {"skew": 0.22, "outline": 7.0, "shadow": Vector2(5, 5), "shadow_col": Art.RED, "rot": -0.05})
	Ink.letter(self, Vector2(26, 138) + o, "the most useless grade of your life", 12, Color.WHITE, {"kind": "body", "outline": 2.0})
	var sk := clampf((t - 0.7) / 0.35, 0.0, 1.0)
	if sk > 0.0:
		Ink.stamp(self, Vector2(250, 112), "PASS / FAIL", sk, Art.RED, 16)


func _menu() -> void:
	var y0 := 156.0
	var step := minf(24.0, 190.0 / maxf(1.0, items.size()))
	for i in items.size():
		var on := i == sel
		Comic.strip(self, Vector2(18, y0 + i * step), 150.0, items[i][0], on, minf(sel_t, 1.0), Art.GOLD, step - 3.0)
	if mode == "confirm":
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.6))
		Comic.panel(self, Rect2(120, 120, 400, 110))
		Ink.letter(self, Vector2(320, 158), "START OVER?", 30, Art.GOLD, {"align": 1, "skew": 0.2, "outline": 3.0})
		Ink.letter(self, Vector2(320, 184), "Your saved progress will be overwritten.", 13, Color.WHITE, {"align": 1, "kind": "body"})
		Ink.letter(self, Vector2(320, 214), "J = yes      K = no", 16, Art.GOLD, {"align": 1, "kind": "label"})
	Ink.letter(self, Vector2(632, 354), "J/Enter select    WASD/Arrows move", 10, Color(1, 1, 1, 0.75), {"align": 2, "kind": "label", "outline": 2.0})


func _options_draw() -> void:
	Comic.panel(self, Rect2(120, 80, 400, 250))
	var o := _opts()
	var st: Dictionary = Game.state["settings"]
	for i in o.size():
		var y := 120.0 + i * 38.0
		var on := i == opt_sel
		var col := Art.GOLD if on else Color("e8e0d0")
		if on:
			Ink.poly(self, [Vector2(130, y - 22), Vector2(150, y - 22), Vector2(140, y + 6), Vector2(130, y + 6)], Art.RED, 1.5)
		Ink.letter(self, Vector2(160, y), o[i][0], 22, col, {"skew": 0.15, "outline": 2.0 if on else 0.0})
		var key: String = o[i][1]
		if key in ["music", "sfx", "voice"]:
			var v: float = float(st.get(key, 0.8 if key == "music" else 1.0))
			Ink.bar_ruler(self, Rect2(330, y - 16, 150, 14), v, v, col)
			Ink.letter(self, Vector2(504, y - 2), "%d" % int(v * 100), 13, col, {"align": 2, "kind": "label"})
		elif key == "difficulty":
			Ink.letter(self, Vector2(500, y), "<  %s  >" % Game.difficulty_label().to_upper(), 18, col, {"align": 2})
		elif key == "bell_mute":
			Ink.letter(self, Vector2(500, y), "ON" if st.get("bell_mute", true) else "OFF", 20, col, {"align": 2})
	if not Game.has_upgrade("bell_mute"):
		Ink.letter(self, Vector2(320, 348), "(bell mute: buy it in the canteen shop)", 12, Color(1, 1, 1, 0.6), {"align": 1, "kind": "body"})


const CTRL_A := [["MOVE / JUMP / CROUCH", "WASD / Arrows (W or Space jump, S crouch)"], ["LIGHT", "J or Z  -  mash for AUTO-COMBO"], ["HEAVY", "K or X"],
	["SPECIAL", "L or C  (down / forward change it)"], ["TAG partner", "U or Q"], ["ASSIST", "I or E  (8s cooldown)"],
	["SUPER", "O or V  (100 meter)"], ["DUO SUPER", "hold I + O  (200 meter, chemistry 2+)"], ["TAUNT", "P or T  -  near stage objects = interact"],
	["PAUSE / PAD", "Esc  -  pad: X light, Y heavy, B special, LB tag, RB assist"]]
const CTRL_B := [["DASH", "double-tap fwd. Back = BACKDASH. Air-dash once per jump"], ["CROUCH-BLOCK", "down + back stops lows (high + mid also)"],
	["THROW", "fwd / back + Heavy up close. Heavy fast = tech it"], ["AUTO-COMBO", "mash Light: chain, launcher, air follow-up"],
	["FOLLOW-UP", "tap UP after a launcher to jump-chase"], ["PASS THE CHALK", "Tag during your super = DHC partner super"],
	["BACKBENCHER MODE", "Tag with partner KO'd: 9s rage + regen, once"], ["PUSH-BLOCK", "guard + attack (25 meter)"],
	["TAG-OUT ESCAPE", "U while in hitstun (100 meter)"], ["GUARD BREAK", "wrong block height = hit. Read high / low"]]


func _controls_draw() -> void:
	Comic.panel(self, Rect2(14, 62, 304, 284))
	Comic.panel(self, Rect2(326, 62, 304, 284), Color("1c2a3c"), Color("2fd6e8"))
	Ink.letter(self, Vector2(26, 80), "THE BASICS", 18, Art.GOLD, {"skew": 0.2})
	Ink.letter(self, Vector2(338, 80), "NEW MECHANICS", 18, Color("2fd6e8"), {"skew": 0.2})
	for i in CTRL_A.size():
		var y := 98.0 + i * 24.5
		Ink.letter(self, Vector2(26, y + 8), CTRL_A[i][0], 13, Art.GOLD, {"skew": 0.15})
		Ink.letter(self, Vector2(26, y + 20), CTRL_A[i][1], 10.5, Color.WHITE, {"kind": "body"})
	for i in CTRL_B.size():
		var y := 98.0 + i * 24.5
		Ink.letter(self, Vector2(338, y + 8), CTRL_B[i][0], 13, Color("2fd6e8"), {"skew": 0.15})
		Ink.letter(self, Vector2(338, y + 20), CTRL_B[i][1], 10.5, Color.WHITE, {"kind": "body"})
	Ink.letter(self, Vector2(320, 356), "J / K = back", 12, Color(1, 1, 1, 0.7), {"align": 1, "kind": "label"})


func _free_draw() -> void:
	var row: int = fp["row"]
	var slots := [["p", 0, 90.0], ["p", 1, 200.0], ["e", 0, 440.0], ["e", 1, 550.0]]
	for i in 4:
		var sl: Array = slots[i]
		var who: String = fp[sl[0]][sl[1]]
		var x: float = sl[2]
		var on := row == i
		Comic.panel(self, Rect2(x - 50, 64, 100, 190), Color("241a3a") if not on else Color("3a2a5a"), Art.GOLD if on else Color("5a4a7a"))
		var r := _rig(who)
		r.pose("idle", t + i)
		r.draw(self, Vector2(x, 228.0), 1 if i < 2 else -1, 2.6)
		Ink.letter(self, Vector2(x, 246), Portrait.name_of(who), 13, Art.GOLD if on else Color.WHITE, {"align": 1, "skew": 0.15, "outline": 2.0})
		if on:
			Ink.letter(self, Vector2(x - 44, 160), "<", 22, Art.GOLD, {"outline": 2.0})
			Ink.letter(self, Vector2(x + 44, 160), ">", 22, Art.GOLD, {"align": 2, "outline": 2.0})
	Ink.burst(self, Vector2(320, 150), 22.0, 40.0, 12, Art.RED, 2.5)
	Ink.letter(self, Vector2(320, 160), "VS", 38, Color.WHITE, {"align": 1, "skew": 0.2, "outline": 4.0})
	Ink.letter(self, Vector2(145, 60), "YOUR DUO", 12, Color.WHITE, {"align": 1, "kind": "label"})
	Ink.letter(self, Vector2(495, 60), "CPU DUO   [special] preset", 12, Color.WHITE, {"align": 1, "kind": "label"})
	var st: String = Fights.FREE_STAGES[fp["stage"]]
	Comic.strip(self, Vector2(180, 268), 270.0, "<  STAGE: %s  >" % st.to_upper().replace("_", " "), row == 4, 1.0, Art.GOLD, 24.0)
	Comic.strip(self, Vector2(230, 298), 170.0, "START", row == 5, 1.0, Art.RED, 28.0)
	Ink.letter(self, Vector2(320, 354), "up/down row   left/right change   K back", 11, Color(1, 1, 1, 0.7), {"align": 1, "kind": "label"})
