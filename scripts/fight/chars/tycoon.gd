extends "res://scripts/fight/fighter.gd"
## GOLU — CANTEEN TYCOON. Grappler/support tank. Lunch box items, belly-bounce armor, food buffs, best throw in the game.
## sports.gd checks for a teammate with id "tycoon" to refill glucose (feeds_sports).

const Ink = preload("res://scripts/art/ink.gd")
const ITEM_HEAL := {"samosa": 110.0, "juice": 70.0, "paratha": 150.0}
const ITEM_COL := {"samosa": Color("d98a2b"), "juice": Color("ffd84a"), "paratha": Color("e8c27a")}
const FOOD_BUFF := {"regen": 15.0, "dmg": 1.2}
const MAX_ITEMS := 3

var feeds_sports := true
var items: Array = []
var item_t := 0.0
var eat_t := 0.0
var perk_said := false
var voiced := ""


class Pickup extends Node2D:
	## edible samosa lying on the floor: any ally walking over it heals
	const Sprites = preload("res://scripts/art/sprites.gd")
	var team := 0
	var x := 0.0
	var fy := 314.0
	var life := 9.0
	var heal_amt := 90.0

	func update(arena, d: float) -> void:
		life -= d
		fy = arena.FLOOR_Y
		if life <= 0.0:
			queue_free()
			return
		for f in arena.field():
			if f.team == team and f.state in ["idle", "walk", "crouch", "jump", "attack", "run", "dash"] and absf(f.position.x - x) < 22.0 \
					and absf(f.position.y - arena.FLOOR_Y) < 34.0:
				f.heal(heal_amt)
				arena.add_fx({"type": "text", "pos": f.position + Vector2(0, -80), "text": "+%d NOM" % int(heal_amt), "col": Color("80ff90"), "life": 0.9, "size": 8})
				Sfx.play("coin", -6.0)
				queue_free()
				return

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if life < 2.5 and int(life * 8.0) % 2 == 0:
			return
		var tex := Sprites.image("res://assets/props/samosa.png")
		if tex == null:
			return
		if texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var h := 20.0
		var w := h * tex.get_size().x / tex.get_size().y
		var y := fy - h + sin(life * 6.0) * 1.5
		Ink.dot(self, Vector2(x, fy), 9.0, Color(0, 0, 0, 0.18))
		draw_texture_rect(tex, Rect2(x - w * 0.5, y, w, h), false)


class FeedWatch extends Node2D:
	## FEED on a benched partner: the buff starts the moment they tag in.
	var pend: Array = []

	func update(arena, _d: float) -> void:
		for p in pend.duplicate():
			var f = p["f"]
			if not is_instance_valid(f) or f.hp <= 0.0:
				pend.erase(p)
			elif f.state not in ["bench", "leaving", "ko"]:
				f.add_buff("food", 10.0, {"regen": 15.0, "dmg": 1.2})
				arena.callout("KHAANA KHAA KE AAYA!", p["col"], 0.9)
				arena.add_fx({"type": "text", "pos": f.position + Vector2(0, -80), "text": "FOOD BUFF", "col": Color("ffb870"), "life": 1.0, "size": 8})
				pend.erase(p)


func _init() -> void:
	id = "tycoon"
	display_name = "GOLU"
	color = Color("f06a9c")
	max_hp = 1250.0
	hp = max_hp
	walk_speed = 72.0
	jump_vel = -300.0
	body = Vector2(38, 52)
	ai_range = 50.0


func setup_arena(a) -> void:
	items.append("samosa")
	if not a.data.has("feed_watch"):
		var fw := FeedWatch.new()
		a.data["feed_watch"] = fw
		a.add_hazard(fw)


func _heal_mult() -> float:
	return Game.badge_mult("heal_food") if Game.has_method("badge_mult") else 1.0


func _lvl8() -> bool:
	return Game.has_method("char_level") and Game.char_level(id) >= 8


func _damp(d: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 700.0 * d)


func char_process(d: float) -> void:
	_dbg_shots()
	eat_t = maxf(0.0, eat_t - d)
	item_t += d
	var every := 4.0 if _lvl8() else 6.0  # perk SECOND HELPING: the dabba refills faster
	if item_t >= every:
		item_t = 0.0
		if items.size() < MAX_ITEMS:
			items.append(["samosa", "juice", "paratha"].pick_random())
			arena.add_fx({"type": "text", "pos": position + Vector2(0, -84), "text": "DABBA REFILL", "col": color, "life": 0.8, "size": 8})
			if _lvl8() and not perk_said:
				perk_said = true
				arena.callout("SECOND HELPING: DABBA REFILLS FASTER", color, 1.4)
	if arena.phase == "intro" and voiced == "":
		voiced = "intro"
		arena.callout("GOLU: PEHLE LUNCH, PHIR FIGHT!", color, 1.2)
	elif arena.phase == "end" and voiced != "end" and team == arena.winner:
		voiced = "end"
		arena.callout("GOLU: CANTEEN MEIN PARTY!", color, 1.4)


func hud_text() -> String:
	var s := "DABBA %d/%d" % [items.size(), MAX_ITEMS]
	for it in items:
		s += " " + String(it).substr(0, 1).to_upper()
	return s


func on_insulted(_by) -> void:
	if randf() < 0.3:
		arena.add_fx({"type": "text", "pos": position + Vector2(0, -84), "text": "NOM NOM...", "col": Color("ffb870"), "life": 0.8, "size": 8})


# ---------------------------------------------------------------- moves
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("DABBA JUMP-IN", 0.07, 0.12, 0.17, 42, Rect2(8, -47, 22, 16), Vector2(100, 120), 0.3, 1,
					{"guard": "high", "frames": {"strike": "air_light"}, "anim": "air_punch"})
			if dir == "d":
				return mk("SANDAL SWEEP", 0.1, 0.07, 0.22, 50, Rect2(8, -16, 32, 14), Vector2(90, -50), 0.3, 1,
					{"pose": "low", "knockdown": true, "guard": "low", "frames": {"wind": "crouch", "strike": "sweep"}, "anim": "sweep"})
			if dir == "b":
				return mk("SANDAL KICK", 0.09, 0.05, 0.2, 40, Rect2(10, -30, 28, 16), Vector2(110, 0), 0.3, 1,
					{"frames": {"strike": "low"}, "anim": "kick"})
			if dir == "f":
				return mk("DABBA TAP 2", 0.08, 0.05, 0.17, 44, Rect2(8, -44, 22, 18), Vector2(130, 0), 0.3, 1,
					{"frames": {"strike": "jab2"}, "anim": "punch"})
			return mk("DABBA TAP", 0.08, 0.05, 0.17, 40, Rect2(10, -35, 22, 18), Vector2(110, 0), 0.3, 1, {"frames": {"strike": "jab"}, "anim": "punch"})
		"heavy":
			if air:
				return mk("BELLY SPLASH", 0.14, 0.14, 0.25, 100, Rect2(-8, -38, 36, 32), Vector2(120, 260), 0.5, 2,
					{"pose": "low", "frames": {"strike": "air_heavy"}, "anim": "air_slam"})
			if dir == "u":
				return mk("BELLY BUMP LAUNCH", 0.17, 0.08, 0.38, 88, Rect2(2, -56, 34, 44), Vector2(40, -430), 0.6, 2,
					{"pose": "high", "armor": 1, "launch": true, "frames": {"wind": "crouch", "strike": "launcher"}, "anim": "uppercut"})
			if dir == "d":
				return mk("BELLY SLAM", 0.26, 0.12, 0.42, 110, Rect2(-28, -28, 68, 28), Vector2(180, -120), 0.5, 2,
					{"armor": 1, "knockdown": true, "frames": {"wind": "win", "strike": "tagin"}, "anim": "swing",
					"on_active_start": func(): arena.dust(position, 8); arena.shake_screen(4.0)})
			if dir == "f":
				return mk("BELLY BOUNCE", 0.2, 0.1, 0.34, 100, Rect2(0, -48, 42, 44), Vector2(300, -120), 0.5, 2,
					{"armor": 1, "lunge": Vector2(130, 0), "on_update": _damp, "frames": {"wind": "heavy_wind", "strike": "launcher"}, "anim": "cross",
					"callout": "BELLY BOUNCE!"})
			return mk("DABBA SWING", 0.2, 0.08, 0.33, 90, Rect2(4, -46, 52, 34), Vector2(260, -100), 0.5, 2,
				{"armor": 1, "wallsplat": true, "frames": {"wind": "heavy_wind", "strike": "heavy"}, "anim": "swing"})
		"special":
			match dir:
				"d":
					return _eat_move()
				"u":
					return _feed_move()
				"f":
					return mk("THALI SLIDE", 0.25, 0.1, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"frames": {"wind": "crouch", "strike": "sp4"}, "callout": "THALI AAYI!", "on_active_start": _thali})
				_:
					return mk("SAMOSA TOSS", 0.2, 0.1, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"anim": "cast", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": _throw_samosa})
		"taunt":
			return mk("TAUNT", 0.1, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func():
				arena.callout(["GOLU: EK SAMOSA DE DE!", "GOLU: BHOOK LAGI HAI...", "GOLU: TIFFIN KHALI KAR DOON?"].pick_random(), color, 0.9)
				for e in arena.enemies_of(self):
					e.on_insulted(self)})
	return null


func auto_combo() -> Array:
	return [
		{"btn": "light", "dir": "n"},
		{"btn": "light", "dir": "f"},
		{"btn": "heavy", "dir": "u", "launch": true},
		{"btn": "light", "dir": "n", "air": true, "jc": true},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n", "air": true, "extra": {"bounce": true}},
	]


## The best throw in the game: bear hug -> belly-to-belly suplex.
func throw_move(back: bool):
	return mk("BELLY-TO-BELLY SUPLEX", 0.1, 0.06, 0.5, 170, Rect2(-2, -46, 42, 44), Vector2(160, -260), 0.7, 3,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "pose": "high",
		"frames": {"wind": "grab", "strike": "toss"}, "callout": "BEAR HUG!",
		"on_active_start": func(): arena.shake_screen(6.0); arena.dust(position + Vector2(facing * 20, 0), 6)})


func _pop_item() -> String:
	return String(items.pop_front()) if not items.is_empty() else ""


func _empty() -> Dictionary:
	return mk("EMPTY DABBA", 0.2, 0.0, 0.5, 0, Rect2(), Vector2.ZERO, 0, 0, {"anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp2_wind"}, "callout": "DABBA KHAALI HAI!"})


func _eat_move() -> Dictionary:
	if items.is_empty():
		return _empty()
	return mk("EAT", 0.15, 0.1, 0.5, 0, Rect2(), Vector2.ZERO, 0, 0, {"armor": 1, "anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp2"}, "on_start": func():
		var it := _pop_item()
		var amt: float = float(ITEM_HEAL.get(it, 80.0)) * _heal_mult()
		heal(amt)
		eat_t = 0.7
		arena.add_fx({"type": "text", "pos": position + Vector2(0, -84), "text": "NOM +%d" % int(amt), "col": Color("80ff90"), "life": 0.9, "size": 8})
		Sfx.play("coin", -6.0)})


func _feed_move() -> Dictionary:
	if items.is_empty():
		return _empty()
	return mk("FEED", 0.2, 0.1, 0.45, 0, Rect2(), Vector2.ZERO, 0, 0, {"anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp3"}, "on_start": func():
		_pop_item()
		var p = partner()
		if p == null:
			p = self
		arena.callout("KHAA LE, BHAI!", color, 0.9)
		var from := position + Vector2(facing * 16.0, -44.0)  # tiffin_box lobbed to the partner
		var to: Vector2 = p.position + Vector2(0, -50.0)
		arena.add_fx({"life": 0.55, "pos": from, "draw": func(c, _e, k):
			var tx: Texture2D = Sprites.image("res://assets/props/tiffin_box.png")
			if tx == null:
				return
			var q := from.lerp(to, k) + Vector2(0, -sin(k * PI) * 26.0)
			c.draw_set_transform(q, k * 9.0, Vector2.ONE)
			c.draw_texture_rect(tx, Rect2(Vector2(-4.5, -9), Vector2(9, 18)), false, Color(1, 1, 1, 1.0 - maxf(0.0, k - 0.8) * 5.0))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)})
		if p.state in ["bench", "leaving"]:
			arena.data["feed_watch"].pend.append({"f": p, "col": color})
			arena.add_fx({"type": "text", "pos": position + Vector2(0, -84), "text": "TIFFIN PACKED", "col": Color("ffb870"), "life": 1.0, "size": 8})
		else:
			p.add_buff("food", 10.0, FOOD_BUFF)
			arena.add_fx({"type": "text", "pos": p.position + Vector2(0, -80), "text": "FOOD BUFF", "col": Color("ffb870"), "life": 1.0, "size": 8})})


func _throw_samosa() -> void:
	shoot({"offset": Vector2(28, -40), "vel": Vector2(250, -280), "gravity": 900.0, "size": Vector2(14, 14), "dmg": 65.0, "sprite": "samosa_spin",
		"kb": Vector2(120, -100), "hitstun": 0.35, "life": 2.5, "shape": "none",
		"on_hit": Callable(self, "_bribe"), "on_expire": Callable(self, "_samosa_land")})


func _bribe(p, target, _dmg) -> void:
	if target.hp > 0.0 and target.hp < target.max_hp * 0.3 and not target.is_boss:
		p.set_meta("eaten", true)
		target.freeze(2.0)
		arena.callout("RESPECT FOR FOOD", Color("ffb870"), 1.4)
		var tex = Sprites.image("res://assets/props/samosa.png")
		arena.add_fx({"life": 2.0, "pos": target.position, "draw": func(c, _e, k):
			if not is_instance_valid(target):
				return
			var q: Vector2 = target.position + Vector2(8.0 * target.facing, -50.0 + sin(k * 60.0) * 2.0)
			if tex != null:
				var s: float = 18.0 * (1.0 - k * 0.7)
				c.draw_texture_rect(tex, Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s)), false)
			Art.text(c, target.position + Vector2(0, -90), "NOM NOM" if int(k * 8.0) % 2 == 0 else "nom nom", 8, Color("ffd890"), 1)
			for i in 2:
				var hp_: Vector2 = target.position + Vector2(-14 + i * 28, -70 - k * 30.0 - i * 6.0)
				var ht: Texture2D = Sprites.image("res://assets/props/heart.png")
				if ht != null:
					c.draw_texture_rect(ht, Rect2(hp_ - Vector2(4, 4), Vector2(8, 8)), false, Color(1, 1, 1, 1.0 - k * 0.6))})


func _samosa_land(p) -> void:
	if p.has_meta("eaten") or arena == null:
		return
	var pk := Pickup.new()
	pk.team = team
	pk.x = p.position.x
	pk.fy = arena.FLOOR_Y
	arena.add_hazard(pk)


# ---------------------------------------------------------------- super: THE CANTEEN IS CLOSED
func super_move():
	return mk("THE CANTEEN IS CLOSED", 0.5, 1.9, 0.2, 30, Rect2(-4, -48, 48, 48), Vector2(50, -40), 0.4, 3,
		{"multi": 6, "multi_gap": 0.25, "armor": 99, "pose": "mid", "tagline": "Canteen band! Ab sirf Golu khayega!",
		"anim": "cross", "frames": {"wind": "super_wind", "strike": "super"},
		"on_active_start": func(): arena.shake_screen(5.0); vel.x = 330.0 * facing,
		"on_update": _canteen_update})


func _canteen_update(d: float) -> void:
	if move_t < float(move.get("startup", 0.5)):
		return
	var ph: int = move.get("_ph", 0)
	if ph == 0:
		vel.x = 330.0 * facing
		if int(move_t * 20.0) != int((move_t - d) * 20.0):
			arena.dust(position + Vector2(-facing * 14, 0), 2)
		var e = enemy()
		var close: bool = e != null and absf(e.position.x - position.x) < 54.0 and e.state != "ko"
		var wall: bool = position.x <= arena.WALL_L + 34.0 or position.x >= arena.WALL_R - 34.0
		var t_in := move_t - float(move.get("startup", 0.5))
		if (close and t_in > 0.3) or t_in > 1.7 or wall:
			move["_ph"] = 1
			move["_t1"] = move_t
			move["hitbox"] = Rect2()
			move["active"] = (move_t - float(move.get("startup", 0.5))) + 1.4
			vel.x = 0.0
			if close and e != null:
				vel.y = -280.0
				on_ground = false
				arena.apply_hit(self, e, mk("SUPLEX SNACK", 0, 0, 0, 200, Rect2(), Vector2(200, -380), 0.9, 3,
					{"knockdown": true, "hard": true, "super": true}), e.position + Vector2(0, -30), self)
				arena.shake_screen(14.0)
				arena.fx.word(position + Vector2(facing * 20, -60), "DHAMAAKA!", Color("ffb870"), 34)
				arena.cam_punch(position + Vector2(0, -40), 1.5, 0.4)
			move["frames"] = {"wind": "super_wind", "strike": "toss"}
	elif ph == 1:
		if move_t - float(move.get("_t1", 0.0)) > 0.45 and on_ground:
			move["_ph"] = 2
			move["frames"] = {"wind": "super_wind", "strike": "super2"}
			eat_t = 1.0
			heal(120.0 * _heal_mult())
			arena.callout("SNACK TIME!", color, 1.0)
			arena.stamp("MMM", position + Vector2(0, -80), Color("ffb870"), 1.0, 14)


# ---------------------------------------------------------------- assist / tag
func assist(_dir: String):
	return mk("THALI SLIDE", 0.25, 0.1, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0,
		{"anim": "cast", "frames": {"wind": "crouch", "strike": "sp4"}, "on_active_start": _thali})


func _thali() -> void:
	shoot({"offset": Vector2(26, -8), "vel": Vector2(200, 0), "size": Vector2(26, 10), "dmg": 45.0, "kb": Vector2(120, -60), "extra": {"guard": "low"},
		"hitstun": 0.3, "life": 3.0, "shape": "none", "draw_fn": Callable(self, "_draw_thali"), "process_fn": Callable(self, "_thali_proc")})


func _draw_thali(p) -> void:
	var tex = Sprites.image("res://assets/props/thali.png")
	if tex == null:
		return
	if p.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts: Vector2 = tex.get_size()
	var w := 30.0
	p.draw_texture_rect(tex, Rect2(-w * 0.5, -w * ts.y / ts.x * 0.5, w, w * ts.y / ts.x), false)


func _thali_proc(p, _d: float) -> void:
	if int(p.t * 30.0) % 3 == 0:
		arena.dust(p.position + Vector2(0, 2), 1)
	var pt = partner()
	if pt and pt.state != "bench" and pt.hp > 0.0 and absf(p.position.x - pt.position.x) < 24.0:
		pt.add_buff("food", 8.0, FOOD_BUFF)
		pt.heal(40.0)
		arena.callout("THALI SERVED!", color, 0.9)
		arena.spark(pt.position + Vector2(0, -30), 1, Color("ffb870"))
		p.kill()


func tag_in_move():
	return mk("BELLY DROP ENTRANCE", 0.0, 0.15, 0.3, 90, Rect2(-14, -46, 60, 46), Vector2(220, -160), 0.5, 2,
		{"armor": 1, "frames": {"wind": "tagin", "strike": "tagin"}, "callout": "GOLU AAGAYA!"})


# ---------------------------------------------------------------- AI
func ai_moves() -> Array:
	var hurt := func(f): return f.hp < f.max_hp * 0.65 and not f.items.is_empty()
	var mate := func(f):
		var p = f.partner()
		return not f.items.is_empty() and p != null and p.hp > 0.0 and not p.has_buff("food")
	return [
		{"btn": "light", "dir": "n"}, {"btn": "light", "dir": "f"}, {"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n"}, {"btn": "heavy", "dir": "f", "tag": ["heavy", "mobility"]},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]}, {"btn": "heavy", "dir": "d", "w": 0.6},
		{"btn": "heavy", "dir": "n", "air": true},
		{"btn": "special", "dir": "n", "tag": "zone", "w": 1.0},
		{"btn": "special", "dir": "f", "tag": "zone", "w": 1.0},
		{"btn": "special", "dir": "d", "tag": "zone", "w": 3.0, "need": hurt, "min": 0.0, "max": 400.0, "cd": 6.0},
		{"btn": "special", "dir": "u", "tag": "zone", "w": 3.0, "need": mate, "min": 0.0, "max": 400.0, "cd": 8.0},
	]


## dev: --force=btn:dir[,btn:dir...] makes the CPU cycle those inputs (3 s each; super gets free meter) for screenshot passes
func ai_think(_ai, _a):
	var e = enemy()
	if not Game.cli.has("force") or e == null:
		return null
	e.hp = e.max_hp  # dev: punching bag never dies
	var list := str(Game.cli["force"]).split(",")
	var sp := str(list[int(arena.t / 3.0) % list.size()]).split(":")
	var dm := {"f": "right" if facing > 0 else "left", "b": "left" if facing > 0 else "right", "d": "down", "u": "up"}
	var held := {}
	var pressed := {}
	if sp[0] == "super":
		arena.teams[team].meter = 300.0
	if sp[0] in ["light", "heavy"] and absf(e.position.x - position.x) > 48.0:
		held["right" if e.position.x > position.x else "left"] = true
	else:
		if sp.size() > 1 and dm.has(sp[1]):
			held[dm[sp[1]]] = true
		pressed[sp[0]] = true
	return {"held": held, "pressed": pressed}

## dev: --kitshots saves a screenshot at the wind/strike of every move (use with --force=btn:dir,btn:dir,...)
var _caps := {}


func _dbg_shots() -> void:
	if not Game.cli.has("kitshots") or state != "attack" or move == null:
		return
	var nm := str(move.get("name", "?")).replace(" ", "_")
	var su: float = move.get("startup", 0.1)
	var times := [su * 0.8, su + 0.04]
	if move.get("super", false):
		times += [su + 0.7, su + 1.4, su + 2.1, su + 3.0, su + 4.0, su + 5.2]
	for i in times.size():
		var k := "%s_%d" % [nm, i]
		if move_t >= times[i] and not _caps.has(k):
			_caps[k] = true
			var im: Image = arena.get_viewport().get_texture().get_image()
			im.save_png(ProjectSettings.globalize_path("res://shots/kit_%s_%s.png" % [id, k]))
			break


# ---------------------------------------------------------------- art
func _icon(name: String, c: Vector2, h: float) -> void:
	var tex = Sprites.image("res://assets/props/%s.png" % name)
	if tex == null:
		return
	if texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var w: float = h * tex.get_size().x / tex.get_size().y
	draw_texture_rect(tex, Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), false)


func draw_extra() -> void:
	if state == "ko" or state == "bench":
		return
	var top: float = rig_anchors.get("top", Vector2(0, -60)).y if rig_anchors.has("top") else -60.0
	# lunch box: food prop icons floating beside the head, bobbing
	for i in items.size():
		var ip := Vector2((i - (items.size() - 1) * 0.5) * 15.0, top - 10.0 + sin(anim_t * 3.0 + i) * 1.5)
		Ink.dot(self, ip, 8.0, Color(0.1, 0.07, 0.12, 0.55))
		_icon(String(items[i]), ip, 13.0)
	if eat_t > 0.0 and rig_anchors.has("mouth"):
		var m: Vector2 = rig_anchors["mouth"]
		for i in 3:
			Ink.star(self, m + Vector2(facing * (6 + i * 5), -8.0 - i * 5.0 - (0.7 - minf(eat_t, 0.7)) * 12.0), 2.5, Color("ff8fb4"), 1.0, 5)
	if state == "attack" and move != null and str(move.get("name", "")) == "THE CANTEEN IS CLOSED" and move.get("_ph", 0) == 0 and move_t > 0.5:
		for i in 6:
			var y := -8.0 - i * 8.0
			var lx := -facing * (30.0 + fmod(anim_t * 400.0 + i * 37.0, 40.0))
			draw_line(Vector2(lx, y), Vector2(lx - facing * 26.0, y), Color(1, 0.85, 0.6, 0.7), 2.0)
	if Game.cli.has("hitboxes") and move != null:
		var r: Rect2 = move.get("hitbox", Rect2())
		if r.size != Vector2.ZERO:
			if facing < 0:
				r.position.x = -r.position.x - r.size.x
			draw_rect(r, Color(1, 0, 0, 0.35))
			draw_rect(r, Color.RED, false, 1.0)
