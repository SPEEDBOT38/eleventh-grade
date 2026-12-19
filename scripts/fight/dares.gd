extends Node2D
## DARES (docs/FUN_PASS.md B): one optional dare per story fight. Text on the VS card (arena.data["dare_text"]), a small tick under the timer,
## stamped DONE the moment it happens. Reward: 2x coins (arena._send_result -> reward()), every 3rd dare Game.state["dare_rerolls"] += 1.
## Logic is duck-typed (fighter.id/team/state/on_ground/is_launcher) so scripts/fight/dares_test.gd can drive it with stubs.
const Ink = preload("res://scripts/art/ink.gd")
const GOLD := Color("ffd24a")

## key -> [text, kind, n]. Replacements for dares that cannot be detected reliably: attendance_1/3, board_results, ptm_bunty, ptm_seniors.
const DARES := {
	"act1_bunty": ["Hit Bunty with the dustbin.", "bin", 1],
	"act1_prefects": ["Tag in during a combo.", "tag_combo", 1],
	"boss_senior_batch": ["Launch Bulldozer.", "launch", 1],
	"boss_attendance_1": ["Land a 6-hit combo.", "combo", 6],
	"pen_duel": ["Block 5 in a row.", "block_streak", 5],
	"boss_attendance_2": ["Land a super on him.", "super_hit", 1],
	"boss_attendance_3": ["Hit him from the air 5 times.", "air_hits", 5],
	"act3_staff": ["KO both with the same fighter.", "same_ko", 2],
	"boss_board_results": ["Land a 9-hit combo.", "combo", 9],
	"ptm_bunty": ["Land the last KO with Kabir.", "last_ko_rage", 1],
	"ptm_topper": ["Beat 98: land a 9-hit combo.", "combo", 9],
	"ptm_twins": ["KO them within 5 seconds of each other.", "twin_ko", 5],
	"ptm_seniors": ["Win without being knocked down.", "no_knockdown", 1],
}

var arena = null
var key := ""
var kind := ""
var need := 1
var text := ""
var done := false
var failed := false
var n := 0
var _last_att := {}      # def -> last attacker
var _kos: Array = []     # [att, time]
var _prev_active = null
var _prev_combo := 0
var _blocks := 0
var _done_t := -1.0
var t := 0.0


func _ready() -> void:
	arena = get_parent()
	key = str(arena.params.get("fight", ""))
	if not (Game.mode == "story" or Game.cli.has("storyfx")) or not DARES.has(key):
		set_physics_process(false)
		return
	_setup(key)
	arena.data["dare_text"] = text
	arena.hit_landed.connect(on_hit)
	arena.fighter_ko.connect(on_ko)
	var d := Node2D.new()  # separate canvas item on the HUD layer for the tick (this node stays logic-only)
	arena.hud_layer.add_child(d)
	d.draw.connect(func(): _draw_tick(d))
	set_meta("canvas", d)


func _setup(k: String) -> void:
	key = k
	text = DARES[k][0]
	kind = DARES[k][1]
	need = int(DARES[k][2])


# ---------------------------------------------------------------- detection
func _finish() -> void:
	if done or failed:
		return
	done = true
	_done_t = 0.0
	if arena != null:
		Game.state["dares_done"] = int(Game.state.get("dares_done", 0)) + 1
		if int(Game.state["dares_done"]) % 3 == 0:
			Game.state["dare_rerolls"] = int(Game.state.get("dare_rerolls", 0)) + 1
		arena.callout("DARE DONE!", GOLD, 1.2)
		Sfx.play("coin")


func on_hit(att, def, dmg: float, mv: Dictionary) -> void:
	if done or failed or att == null or def == null:
		return
	if att.team == 0 and def.team == 1:
		_last_att[def] = att
	match kind:
		"bin":
			if att.team == 0 and str(def.id) == "rival_bunty" and str(mv.get("prop", "")) == "dustbin":
				_finish()
		"launch":
			if att.team == 0 and str(def.id) == "senior_muscle" and att.is_launcher(mv):
				_finish()
		"super_hit":
			if att.team == 0 and bool(mv.get("super", false)) and def.team == 1:
				_finish()
		"air_hits":
			if att.team == 0 and def.team == 1 and not att.on_ground and dmg > 0.0:
				n += 1
				if n >= need:
					_finish()
		"block_streak":
			if def.team == 0 and dmg > 0.0:
				n = 0  # a real hit on us breaks the streak
	_check_combo()


func on_ko(def) -> void:
	if done or failed or def == null:
		return
	var att = _last_att.get(def)
	match kind:
		"same_ko":
			if def.team == 1 and att != null:
				_kos.append([att, Time.get_ticks_msec() / 1000.0])
				if _kos.size() >= 2 and _kos[0][0] == _kos[1][0]:
					_finish()
		"twin_ko":
			if def.team == 1:
				_kos.append([att, Time.get_ticks_msec() / 1000.0])
				if _kos.size() >= 2 and _kos[1][1] - _kos[0][1] <= float(need):
					_finish()
		"last_ko_rage":
			if def.team == 1 and att != null and str(att.id) == "rage" and _enemies_down():
				_finish()


func _enemies_down() -> bool:
	for m in arena.teams[1].members:
		if not m.is_minion and m.hp > 0.0 and m.state != "ko":
			return false
	return true


func _check_combo() -> void:
	if kind == "combo" and int(arena.stats.get("max_combo", 0)) >= need:
		_finish()


func tick(d: float, blocks_total: int) -> void:
	if done or failed:
		return
	var tm = arena.teams[0]
	var act = tm.active[0] if not tm.active.is_empty() else null
	match kind:
		"tag_combo":
			if _prev_active != null and act != null and act != _prev_active and _prev_combo >= 2:
				_finish()
			_prev_combo = tm.combo
			_prev_active = act
		"block_streak":
			if blocks_total > _blocks:
				n += blocks_total - _blocks
				if n >= need:
					_finish()
			_blocks = blocks_total
		"no_knockdown":
			for m in tm.members:
				if m.state == "knockdown":
					failed = true
			if arena.phase == "end" and int(arena.winner) == 0 and not failed:
				_finish()


var _tick_key := []


func _physics_process(d: float) -> void:
	if arena == null:
		return
	t += d
	tick(d, int(arena.data.get("cnt_pblock", 0)))
	if _done_t >= 0.0:
		_done_t += d
	var c = get_meta("canvas", null)
	if c != null:  # the tick only changes with these
		var boss := false
		for m in arena.teams[1].members:
			boss = boss or m.is_boss
		var key := [arena.hud.visible, arena.phase, arena.hud._banners.is_empty(), done, failed, boss]
		if key != _tick_key:
			_tick_key = key
			c.queue_redraw()


## Called by the arena when it builds the result award: doubles coins for a completed dare.
func reward(award: Dictionary) -> Dictionary:
	if done and not award.is_empty():
		award["coins"] = int(award.get("coins", 0)) * 2
		award["dare"] = text
	return award


func _draw_tick(c: Node2D) -> void:
	if not (arena.hud.visible) or text == "" or arena.phase != "fight" or not arena.hud._banners.is_empty():
		return  # only after PERIOD / FIGHT! have cleared
	var boss := false
	for m in arena.teams[1].members:
		if m.is_boss:
			boss = true
	var y := 66.0 + (32.0 if boss else 0.0)
	var w := Ink.text_w("DARE: " + text.to_upper(), 9, "label") + 18.0
	var col := Color("5be37d") if done else (Color("ff6a5a") if failed else Color("fff1c9"))
	var r := Rect2(320.0 - w * 0.5, y - 9.0, w, 13.0)
	Ink.poly(c, Ink._rrect_pts(r, 2.0, 1), Color(Ink.INK, 0.72), 1.0)
	Ink.letter(c, Vector2(320, y), "DARE: " + text.to_upper(), 9, col, {"kind": "label", "align": 1, "outline": 0.0})
	if done:
		Ink.letter(c, Vector2(r.end.x + 22.0, y + 4.0), "DONE", 12, GOLD, {"kind": "display", "align": 1, "rot": -0.12, "outline": 2.5})
		Ink.stroke(c, [Vector2(r.position.x - 12, y - 1), Vector2(r.position.x - 8, y + 3), Vector2(r.position.x - 1, y - 6)], 2.5, 1.5, Color("5be37d"))
