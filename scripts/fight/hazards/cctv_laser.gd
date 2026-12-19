extends "res://scripts/fight/hazards/hz_base.gd"
## Ceiling camera with a telegraphed sweeping laser. auto = fires on its own; bosses set auto=false, move src, and call begin().

var needs_full_view := true  ## arena caps camera zoom so edge hazards stay visible
var src := Vector2(580, 24)
var auto := true
var next := 3.0
var a0 := 0.0
var a1 := 0.0
var warn := 1.2
var dur := 1.1
var st := -1.0  ## time since begin(); -1 = idle
var fy := 320.0
var _hit_fx := 0.0
var _bang: Node2D
var _b1: Node2D
var _b2: Node2D


func _init() -> void:
	hz_name = "CCTV LASER"
	z_index = 6
	if Game.cli.has("dvfast"):
		next = 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func begin(from_a: float, to_a: float, warn_s := 1.2, dur_s := 1.1) -> void:
	a0 = from_a
	a1 = to_a
	warn = warn_s
	dur = dur_s
	st = 0.0


func cur_angle() -> float:
	if st < warn:
		return a0
	return lerpf(a0, a1, clampf((st - warn) / dur, 0.0, 1.0))


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	fy = arena.FLOOR_Y
	if auto and st < 0.0:
		next -= d
		if next <= 0.0:
			next = randf_range(4.0, 6.0) if not Game.cli.has("dvfast") else 0.2
			var tx := target_x(arena)
			var base := (Vector2(tx, 300.0) - src).angle()
			var s := 1.0 if randf() < 0.5 else -1.0
			begin(base - 0.7 * s, base + 0.7 * s)
			arena.callout("CCTV! SMILE!", Color("ff6060"), 0.8)
	if st >= 0.0:
		st += d
		if st >= warn and st < warn + dur:
			var dir := Vector2.from_angle(cur_angle())
			_hit_fx -= d
			if _hit_fx <= 0.0:
				_hit_fx = 0.12
				var e := _end(dir)
				arena.fx.hit(e, 1, Color("ff5030"), {"dir": 1 if dir.x >= 0 else -1})
				arena.shake_screen(2.0)
			for f in targets(arena):
				var c: Vector2 = f.position + Vector2(0, -f.body.y * 0.5)
				var rel := c - src
				var along := rel.dot(dir)
				if along > 0.0 and absf(rel.cross(dir)) < 12.0 + f.body.x * 0.3:
					strike(arena, f, 55.0, c.x - dir.x * 40.0, Vector2(140, -160), 0.5, 2, 0.3)
		if st >= warn + dur:
			st = -1.0


## where the ray ends: the floor when it points down, else far away
func _end(dir: Vector2) -> Vector2:
	if dir.y > 0.05:
		var tf := (fy - src.y) / dir.y
		return src + dir * minf(tf, 900.0)
	return src + dir * 900.0


## The "!" and the two end bursts are outlined shapes: drawn once on child nodes that only move / spin / fade.
func _ready() -> void:
	_bang = _mk(func(): Ink.letter(_bang, Vector2.ZERO, "!", 22.0, Color(1, 0.3, 0.25), {"outline": 3.0, "align": 1}))
	_b1 = _mk(func(): Ink.burst(_b1, Vector2.ZERO, 7.0, 18.0, 9, Color(1, 0.7, 0.5), 1.5, 0.0))
	_b2 = _mk(func(): Ink.burst(_b2, Vector2.ZERO, 6.0, 20.0, 9, Color(1, 0.8, 0.3), 1.5, 0.0))


func _mk(fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.visible = false
	n.draw.connect(fn)
	add_child(n)
	return n


func _physics_process(d: float) -> void:
	super(d)
	var wrn := st >= 0.0 and st < warn
	var fire := st >= warn and st < warn + dur
	var jump := _bang.visible != wrn or _b1.visible != fire  # just shown: don't glide in from where it was last
	_bang.visible = wrn
	_b1.visible = fire
	_b2.visible = fire
	if wrn:
		var dir := Vector2.from_angle(cur_angle())
		_bang.position = _end(dir).lerp(src, 0.25) + Vector2(0, -8)
		_bang.modulate.a = minf(1.0, 0.55 + 0.5 * absf(sin(st * 18.0)))
		if jump:
			_bang.reset_physics_interpolation()
	elif fire:
		_b1.position = src
		_b1.rotation = t * 8.0
		_b2.position = _end(Vector2.from_angle(cur_angle()))
		_b2.rotation = -t * 5.0
		_b2.scale = Vector2.ONE * (1.0 + sin(t * 40.0) * 0.2)
		if jump:
			_b1.reset_physics_interpolation()
			_b2.reset_physics_interpolation()


func sig():
	if st >= 0.0:
		return null  # the beam moves / flickers every step
	return [auto, src, int(t * 3.0) % 2]  # idle: just the camera and its blinking lens


func _draw() -> void:
	var s := src
	if auto:
		draw_line(Vector2(s.x, 0), Vector2(s.x, s.y - 6), Color(Ink.INK), 7.0)
		draw_line(Vector2(s.x, 0), Vector2(s.x, s.y - 6), Color("4a4a58"), 4.0)
		img("res://assets/props/cctv.png", Rect2(s.x - 38, s.y - 30, 62, 50))
		var on := int(t * 3.0) % 2 == 0
		Ink.dot(self, s + Vector2(-26, 4), 3.0, Color("ff2020") if on else Color("701010"))
	if st < 0.0:
		return
	var dir := Vector2.from_angle(cur_angle())
	var e := _end(dir)
	if st < warn:
		var k := st / warn
		var a := 0.35 + 0.5 * absf(sin(st * 18.0))
		# danger wedge between start and end of the sweep
		var pa := _end(Vector2.from_angle(a0))
		var pb := _end(Vector2.from_angle(a1))
		Ink.poly(self, PackedVector2Array([s, pa, pb]), Color(1, 0.3, 0.15, 0.05 + 0.08 * k), 0.0)
		draw_line(s, pb, Color(1, 0.6, 0.2, 0.35), 1.5)
		# dashed aim line with a swelling glow at the lens
		var n := int((e - s).length() / 18.0)
		for i in n:
			var p0 := s.lerp(e, float(i) / n)
			var p1 := s.lerp(e, (i + 0.55) / n)
			draw_line(p0, p1, Color(Ink.INK, 0.6), 3.5)
			draw_line(p0, p1, Color(1, 0.2, 0.2, a), 1.8)
		Ink.dot(self, s, 6.0 + 10.0 * k, Color(1, 0.25, 0.2, 0.25 + 0.3 * k))
		Ink.dot(self, s, 3.0 + 4.0 * k, Color(1, 0.9, 0.8, 0.9))
	elif st < warn + dur:
		var w := 5.0 + sin(t * 60.0) * 1.6
		draw_line(s, e, Color(1, 0.2, 0.15, 0.22), w * 3.4)
		draw_line(s, e, Color(Ink.INK, 0.9), w * 1.9)
		draw_line(s, e, Color(1, 0.3, 0.25), w * 1.45)
		draw_line(s, e, Color(1, 0.96, 0.9), w * 0.5)
