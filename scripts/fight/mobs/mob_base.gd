extends "res://scripts/fight/fighter.gd"
## Shared helpers for mobs + rivals (NOT a kit id). Mobs get no super. Sprite rig draws everything; kits only add FX.
const Ink = preload("res://scripts/art/ink.gd")

var bub_text := ""
var bub_t := 0.0
var bub_kind := "speech"
var intro_line := ""  ## said once at the fight start
var win_line := ""  ## said once when this mob's team wins
var hurt_lines: Array = []  ## 25% chance on a clean hit taken
var _said_win := false
var _said_intro := false
var mob_hp := 1.5  ## encounter-balance knobs for is_mob fodder (applied once)
var mob_dmg := 1.6
var _mob_tuned := false


func pop(text: String, col := Color.WHITE) -> void:
	if arena:
		arena.fx.text_tag(position + Vector2(0, -78.0 * unit), text, col)


func say(text: String, secs := 1.8, kind := "speech") -> void:
	if arena != null:  # one bubble on screen at a time: a second speaker waits for the first to finish (no overlapping bubbles)
		var busy: float = float(arena.data.get("bub_until", 0.0))
		if busy > arena.t and arena.data.get("bub_owner") != self:
			return
		arena.data["bub_until"] = arena.t + secs
		arena.data["bub_owner"] = self
	bub_text = text
	bub_t = secs
	bub_kind = kind


## Attack telegraph: "!" over the head so a group fight stays readable.
func tele(col := Color("ffd24a")) -> void:
	if arena:
		arena.fx.text_tag(position + Vector2(0, -84.0 * unit), "!!", col)


func _damp(d: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 800.0 * d)


func super_move():
	return null


func char_process(d: float) -> void:
	if is_mob and not _mob_tuned:
		_mob_tuned = true
		max_hp *= mob_hp
		hp = max_hp
		dmg_bonus *= mob_dmg
	bub_t = maxf(0.0, bub_t - d)
	if arena:
		if arena.phase == "intro" and not _said_intro and intro_line != "" and not arena.data.get("intro_spoken", false):
			_said_intro = true
			arena.data["intro_spoken"] = true  # only the first enemy speaks at the start
			say(intro_line, 2.2)
		elif arena.phase == "end" and not _said_win and win_line != "" and team == arena.winner and state != "ko":
			_said_win = true
			say(win_line, 3.0, "shout")
	if Game.cli.has("force") and team == 1 and state in ["idle", "walk"] and on_ground:
		_force(str(Game.cli["force"]))
	mob_process(d)


## dev: --force=<MOVE NAME> makes this (team 1) mob spam one move for screenshots.
func _force(nm: String) -> void:
	for b in ["light", "heavy", "special"]:
		for dr in ["n", "d"]:
			var mv = choose_move(b, dr, false)
			if mv != null and str(mv.get("name", "")) == nm:
				var es: Array = arena.enemies_of(self)
				if not es.is_empty():
					facing = 1 if es[0].position.x > position.x else -1
				start_move(mv)
				return


func mob_process(_d: float) -> void: pass


func on_hit_taken(_a, _d: float, _m: Dictionary) -> void:
	if not hurt_lines.is_empty() and bub_t <= 0.0 and randf() < 0.25:
		say(str(hurt_lines.pick_random()), 1.1, "shout")


## Straight/arc projectile. o may carry "sprite" (assets/props name) and "size".
func bolt(off: Vector2, v: Vector2, dmg: float, o := {}) -> Node2D:
	var d := {"offset": off, "vel": v, "dmg": dmg, "kb": Vector2(130, -50), "hitstun": 0.3, "life": 1.6}
	d.merge(o, true)
	return shoot(d)


func draw_extra() -> void:
	if arena == null or state == "ko":
		return
	if Game.cli.has("hitboxes") and state == "attack" and move != null and move.get("hitbox", Rect2()).size != Vector2.ZERO:
		var hb: Rect2 = move["hitbox"]
		if facing < 0:
			hb = Rect2(-hb.end.x, hb.position.y, hb.size.x, hb.size.y)
		draw_rect(hb, Color(1, 0.2, 0.2, 0.35 if move_active() else 0.12))
		draw_rect(hb, Color(1, 0.2, 0.2, 0.9), false, 1.0)


## Speech bubble on its own layer: Ink.speech is expensive, so it is redrawn only when its picture changes (text, fade, head height,
## or the screen edge clamping it). Far from the screen edges the placement does not depend on camera or position at all.
var _bub: Node2D = null
var _bub_key := []
var _bub_text := ""  ## text whose size _bub_sz is
var _bub_sz := Vector2.ZERO


func _extra_layers() -> void:
	if _bub == null:
		_bub = Node2D.new()
		_bub.name = "Bubble"
		add_child(_bub)
		_bub.draw.connect(_draw_bub)
	var key := []
	if bub_t > 0.0 and arena != null and state != "ko" and state != "bench":
		var top: float = snappedf((rig_anchors.get("top", Vector2(0, -80)) as Vector2).y, 2.0)  # the head bobs ~1 px: snap so the bubble is not redrawn for that
		var lim: Vector3 = arena.screen_limits()
		var lo := (lim.x - position.x) / unit
		var hi := (lim.y - position.x) / unit
		var mt := (lim.z - position.y) / unit
		if _bub_text == bub_text and lo <= -_bub_sz.x * 0.5 and hi >= _bub_sz.x * 0.5 and top - 18.0 - _bub_sz.y >= mt:  # size known from the last draw: touches no edge
			lo = -1000.0
			hi = 1000.0
			mt = -1.0e9
		key = [bub_text, bub_kind, clampf(bub_t / 0.25, 0.0, 1.0), top, unit, lo, hi, mt]
	if key != _bub_key:
		_bub_key = key
		_bub.queue_redraw()


func _draw_bub() -> void:
	if _bub_key.is_empty():
		return
	_bub.draw_set_transform(Vector2.ZERO, 0.0, Vector2(unit, unit))
	var r := Ink.speech(_bub, 0.0, float(_bub_key[3]) - 18.0, bub_text, float(_bub_key[2]), float(_bub_key[5]), float(_bub_key[6]), 0.0, bub_kind, 190.0, float(_bub_key[7]))
	_bub_text = bub_text
	_bub_sz = r.size
	_bub.draw_set_transform(Vector2.ZERO)
