extends Node
## dev: --scene=res://scripts/fight/dares_test.gd (headless ok). Every dare must be completable AND must stay open when its event never happens;
## tips must complete on the move and not otherwise; crowd head counts follow PRESENT.
const Dares = preload("res://scripts/fight/dares.gd")
const Tips = preload("res://scripts/fight/tips.gd")
const Crowd = preload("res://scripts/fight/crowd.gd")

class F:
	extends RefCounted
	var id := "hero"
	var team := 0
	var state := "idle"
	var on_ground := true
	var hp := 100.0
	var is_minion := false
	var launcher := false
	func is_launcher(_mv) -> bool:
		return launcher

class T:
	extends RefCounted
	var combo := 0
	var active: Array = []
	var members: Array = []

class A:
	extends Node
	signal hit_landed(a, d, dmg, mv)
	signal fighter_ko(f)
	var params := {}
	var stats := {"max_combo": 0}
	var data := {}
	var teams: Array = [T.new(), T.new()]
	var phase := "fight"
	var winner := -1
	func callout(_t, _c = null, _s = 0.0) -> void: pass

var fails := 0


func ck(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1


func mk(key: String):
	var a := A.new()
	a.params = {"fight": key}
	var p0 := F.new()
	var p1 := F.new()
	p1.id = "hero2"
	a.teams[0].active = [p0]
	a.teams[0].members = [p0, p1]
	var e := F.new()
	e.team = 1
	a.teams[1].members = [e]
	a.teams[1].active = [e]
	var d = Dares.new()
	d.arena = a
	d._setup(key)
	return [d, a, p0, p1, e]


func _ready() -> void:
	Game.mode = "story"
	var sv := Game.state.duplicate(true)
	for key in Dares.DARES:
		var r = mk(key)
		var d = r[0]; var a = r[1]; var p0 = r[2]; var p1 = r[3]; var e = r[4]
		d.tick(0.016, 0)
		ck(key + " stays open with no event", not d.done)
		match d.kind:
			"bin":
				e.id = "rival_bunty"
				d.on_hit(p0, e, 75.0, {"prop": "dustbin"})
			"tag_combo":
				a.teams[0].combo = 3
				d.tick(0.016, 0)
				a.teams[0].active = [p1]
				d.tick(0.016, 0)
			"launch":
				e.id = "senior_muscle"
				p0.launcher = true
				d.on_hit(p0, e, 40.0, {})
			"combo":
				a.stats["max_combo"] = d.need
				d.on_hit(p0, e, 10.0, {})
			"block_streak":
				for i in 4:
					d.tick(0.016, i + 1)
				d.on_hit(e, p0, 30.0, {})  # a real hit breaks the streak
				ck(key + " streak broken by a hit", not d.done and d.n == 0)
				for i in 5:
					d.tick(0.016, 10 + i)
			"super_hit":
				d.on_hit(p0, e, 90.0, {"super": true})
			"air_hits":
				p0.on_ground = false
				for i in 5:
					d.on_hit(p0, e, 10.0, {})
			"same_ko":
				var e2 := F.new()
				e2.team = 1
				d.on_hit(p0, e, 10.0, {}); d.on_hit(p0, e2, 10.0, {})
				d.on_ko(e); d.on_ko(e2)
			"last_ko_rage":
				p0.id = "rage"
				d.on_hit(p0, e, 10.0, {})
				e.hp = 0.0; e.state = "ko"
				d.on_ko(e)
			"twin_ko":
				var e2 := F.new()
				e2.team = 1
				d.on_ko(e)
				d.on_ko(e2)
			"no_knockdown":
				a.phase = "end"; a.winner = 0
				d.tick(0.016, 0)
		ck(key + " can complete", d.done)
	# can fail / stays open
	var r2 = mk("ptm_seniors")
	r2[2].state = "knockdown"
	r2[0].tick(0.016, 0)
	r2[1].phase = "end"; r2[1].winner = 0
	r2[0].tick(0.016, 0)
	ck("ptm_seniors fails after a knockdown", r2[0].failed and not r2[0].done)
	var r3 = mk("ptm_twins")
	r3[0].on_ko(r3[4])
	var e3 := F.new(); e3.team = 1
	r3[0]._kos.append([null, Time.get_ticks_msec() / 1000.0 + 9.0])  # 9 s later: too slow
	ck("ptm_twins too slow stays open", not r3[0].done)
	# tips: complete on the move, not otherwise
	var f := F.new()
	for id in Tips.INFO:
		ck("tip " + id + " idle = not done", not Tips.performed(id, f, {}, {}, false))
	f.state = "dash"; ck("tip dash done", Tips.performed("dash", f, {}, {}, false))
	ck("tip special done", Tips.performed("special", f, {"special": true}, {}, false))
	ck("tip heavy done", Tips.performed("heavy", f, {"heavy": true}, {}, false))
	ck("tip assist done", Tips.performed("assist", f, {"assist": true}, {}, false))
	ck("tip throw done", Tips.performed("throw", f, {}, {"player_throws": 1}, false))
	ck("tip backbencher done", Tips.performed("backbencher", f, {}, {}, true))
	f.on_ground = false; ck("tip jump done", Tips.performed("jump", f, {}, {}, false))
	f.state = "attack"; ck("tip airattack done", Tips.performed("airattack", f, {}, {}, false))
	# crowd follows PRESENT
	ck("crowd act1 = 9", Crowd.head_count("act1_bunty", 412) == 9)
	ck("crowd attendance_3 = 3", Crowd.head_count("boss_attendance_3", 204) == 3)
	ck("crowd act3 = 0", Crowd.head_count("act3_staff", 58) == 0)
	ck("crowd ptm = parents", Crowd.head_count("ptm_bunty", 10) == 6)
	Game.state = sv
	print("DARES_TEST fails=", fails)
	get_tree().quit(1 if fails > 0 else 0)
