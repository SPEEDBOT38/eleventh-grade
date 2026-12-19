extends "res://scripts/fight/hazards/hz_base.gd"
## Walls slide in from the sides (telegraphed), shrinking the arena and crushing whoever is caught.

var needs_full_view := true  ## arena caps camera zoom so edge hazards stay visible
var next := 4.0
var pattern: Array = []  ## [left_width, right_width]
var pt := -1.0
var wl := 0.0
var wr := 0.0
var interval := 7.5
var _wn: Array = [null, null]  ## per side: clip node whose child holds the brick slab (drawn once)
var _sq: Array = [null, null]  ## per side: the "SQUEEZE!" lettering (drawn once)
var _cw := [-1.0, -1.0]
const WARN := 1.2
const IN_T := 0.5
const HOLD := 2.2
const OUT_T := 0.6


func _init() -> void:
	hz_name = "CRUSHING WALL"
	z_index = 5
	if Game.cli.has("dvfast"):
		next = 0.5
		interval = 0.2


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	if pt < 0.0:
		next -= d
		if next <= 0.0:
			next = interval
			var r := randi() % 3
			pattern = [randf_range(90, 150) if r != 1 else 0.0, randf_range(90, 150) if r != 0 else 0.0]
			pt = 0.0
			_make_walls()
			arena.callout("WALLS ARE REARRANGING!", Color("ffb040"), 1.0)
			Sfx.play("bell", -6.0, 0.6)
		return
	var prev := pt
	pt += d
	if prev < WARN and pt >= WARN:
		_free_nodes(_sq)
		arena.shake_screen(8.0)
		Sfx.play("land", -3.0)
	var k := 0.0
	if pt < WARN:
		k = 0.0
	elif pt < WARN + IN_T:
		k = (pt - WARN) / IN_T
	elif pt < WARN + IN_T + HOLD:
		k = 1.0
	else:
		k = 1.0 - (pt - WARN - IN_T - HOLD) / OUT_T
	wl = float(pattern[0]) * clampf(k, 0.0, 1.0)
	wr = float(pattern[1]) * clampf(k, 0.0, 1.0)
	if pt >= WARN + IN_T + HOLD + OUT_T:
		pt = -1.0
		wl = 0.0
		wr = 0.0
		_free_nodes(_wn)
		_free_nodes(_sq)
		return
	_wall_sync()
	var li: float = arena.WALL_L + wl
	var ri: float = arena.WALL_R - wr
	for f in targets(arena):
		if wl > 2.0 and f.position.x - f.body.x / 2.0 < li:
			f.position.x = li + f.body.x / 2.0
			f.vel.x = maxf(f.vel.x, 0.0)
			strike(arena, f, 45.0, li - 30.0, Vector2(120, -150), 0.7, 2, 0.3)
		if wr > 2.0 and f.position.x + f.body.x / 2.0 > ri:
			f.position.x = ri - f.body.x / 2.0
			f.vel.x = minf(f.vel.x, 0.0)
			strike(arena, f, 45.0, ri + 30.0, Vector2(120, -150), 0.7, 2, 0.3)
		if ri - li < 90.0:
			strike(arena, f, 90.0, f.position.x - 1.0, Vector2(0, -300), 1.0, 3, 0.5)


## hazard-tape stripes (yellow / ink) in rect, diagonal
func _tape(r: Rect2, phase := 0.0) -> void:
	var n := int(r.size.y / 14.0) + 2
	for i in n:
		var y := r.position.y + i * 14.0 + fmod(phase, 14.0) - 14.0
		var col := Color("f0b820") if i % 2 == 0 else Ink.INK
		var pts := PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y - 8.0), Vector2(r.end.x, y + 6.0), Vector2(r.position.x, y + 14.0)])
		Ink.poly(self, pts, col, 0.0)
	draw_rect(r, Ink.INK, false, 1.5)


## Brick slab, drawn ONCE per pattern at its full width W on a child of a clip node: the clip node's own picture (a rect of the
## wall's current width) masks it, so sliding a wall in or out only moves / resizes the mask. xw = world x of the left edge for the tones.
func _bricks(c: CanvasItem, wd: float, xw: float, right: bool) -> void:
	c.draw_rect(Rect2(0, -10, wd, 340), Ink.INK)
	c.draw_rect(Rect2(1 if right else 0, -9, wd - 1, 338), Color("8a5a3c"))
	var rows := int(340.0 / 22.0)
	for i in rows:
		var y := -9.0 + i * 22.0
		var off := 17.0 if i % 2 == 1 else 0.0
		var bx := 2.0 - off
		while bx < wd:
			var l := maxf(bx, 2.0)
			var rgt := minf(bx + 34.0, wd - 2.0)
			if rgt - l > 3.0:
				var tone := 0.88 + 0.12 * fmod(sin((xw + bx) * 12.9898 + i * 78.233) * 43758.5453, 1.0)
				c.draw_rect(Rect2(l, y + 1.0, rgt - l - 1.0, 20.0), Color("b0704a") * Color(tone, tone, tone, 1.0))
				c.draw_rect(Rect2(l, y + 1.0, rgt - l - 1.0, 4.0), Color(1, 0.85, 0.7, 0.25))
				c.draw_rect(Rect2(l, y + 17.0, rgt - l - 1.0, 4.0), Color(0.15, 0.05, 0.1, 0.25))
			bx += 34.0


func _make_walls() -> void:
	_cw = [-1.0, -1.0]
	for side in 2:
		var wd := float(pattern[side])
		if wd <= 0.0:
			continue
		var right := side == 1
		var clip := Node2D.new()
		clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		clip.show_behind_parent = true
		clip.position = Vector2(628.0 if right else 12.0, 0)
		clip.draw.connect(func(): clip.draw_rect(Rect2(0, -10, wr if right else wl, 340), Color.WHITE))
		var br := Node2D.new()
		br.draw.connect(func(): _bricks(br, wd, 628.0 - wd if right else 12.0, right))
		clip.add_child(br)
		add_child(clip)
		_wn[side] = clip
		var sq := Node2D.new()
		sq.position = Vector2((628.0 - wd if right else 12.0) + wd * 0.5, 170)
		sq.draw.connect(func(): Ink.letter(sq, Vector2.ZERO, "SQUEEZE!", 18.0, Color("ffd060"), {"outline": 3.0, "align": 1, "rot": -0.08}))
		add_child(sq)
		_sq[side] = sq


func _free_nodes(a: Array) -> void:
	for i in a.size():
		if a[i] != null:
			a[i].queue_free()
			a[i] = null


## the clip rect follows the wall's width (redrawn only when it changes); the right wall also slides
func _wall_sync() -> void:
	for side in 2:
		var n = _wn[side]
		if n == null:
			continue
		var w: float = wr if side == 1 else wl
		if w != _cw[side]:
			_cw[side] = w
			n.queue_redraw()
		if side == 1:
			n.position.x = 628.0 - w


## leading edge: hazard tape + chevrons pointing into the arena (per step: the tape scrolls)
func _edge(x: float, w: float, right: bool) -> void:
	if w < 1.0:
		return
	var ex := x + (-8.0 if right else w - 2.0)
	_tape(Rect2(ex, -10, 10, 340), t * 40.0)
	var dirn := -1.0 if right else 1.0
	for i in 5:
		var cy := 40.0 + i * 62.0
		var cx := (x + w * 0.5) + dirn * 6.0
		var pts := PackedVector2Array([Vector2(cx - dirn * 8.0, cy - 12.0), Vector2(cx + dirn * 6.0, cy), Vector2(cx - dirn * 8.0, cy + 12.0), Vector2(cx - dirn * 14.0, cy)])
		Ink.poly(self, pts, Color("f0b820"), 1.4)


func sig():
	return false if pt < 0.0 else null  # idle: nothing is drawn


func _draw() -> void:
	if pt < 0.0:
		return
	if pt < WARN:
		var a := 0.15 + 0.3 * absf(sin(pt * 12.0))
		for side in 2:
			var wd := float(pattern[side])
			if wd <= 0.0:
				continue
			var right := side == 1
			var x0 := 628.0 - wd if right else 12.0
			draw_rect(Rect2(x0, 0, wd, 330), Color(1, 0.4, 0.1, a * 0.7))
			_tape(Rect2(x0 + (0.0 if right else wd - 8.0), 0, 8, 330), t * 30.0)
			var dirn := -1.0 if right else 1.0
			for i in 3:
				var ph := fmod(t * 1.5 + i * 0.33, 1.0)
				var cx := x0 + wd * 0.5 + dirn * (ph - 0.5) * wd * 0.6
				for j in 3:
					var cy := 90.0 + j * 70.0
					var pts := PackedVector2Array([Vector2(cx - dirn * 7.0, cy - 12.0), Vector2(cx + dirn * 5.0, cy), Vector2(cx - dirn * 7.0, cy + 12.0)])
					Ink.poly(self, pts, Color(1, 0.85, 0.3, 0.8 * (1.0 - absf(ph - 0.5) * 1.6)), 1.2)
	_edge(12.0, wl, false)
	_edge(628.0 - wr, wr, true)
