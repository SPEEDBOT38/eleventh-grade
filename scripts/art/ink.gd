extends RefCounted
## Comic-ink primitive library. `const Ink = preload("res://scripts/art/ink.gd")`. All static; draw on any CanvasItem `c`.
## Every polygon goes through _fill(), which refuses degenerate / self-intersecting input silently (no engine errors).
## Colours with alpha < 1 may show overlap seams in stroke()/capsule() (they are built from several shapes).
## draw_set_transform state: Ink never READS the caller's transform (Godot has no getter). letter() resets it to
## `opts.base` (a Transform2D, default IDENTITY) when done; pass base if you drew inside your own transform.

const INK := Color("17121f")
const PAPER := Color("f6efdc")
const FONT_FILES := {
	"display": "res://assets/fonts/Bangers-Regular.ttf",
	"label": "res://assets/fonts/Anton-Regular.ttf",
	"body": "res://assets/fonts/PatrickHand-Regular.ttf",
	"hindi": "res://assets/fonts/RozhaOne-Regular.ttf",
}
static var _fonts := {}


## MSDF glyphs cost ~2 ms each on first use. Main thread only (FontFile is not thread-safe): drip them in a little per frame, or in
## bigger slices behind the fight opening card, which waits for warm_step() to return true.
static func warm_step(budget_ms := 1.0) -> bool:
	var t0 := Time.get_ticks_usec()
	while _warm_i < _warm.size() and (Time.get_ticks_usec() - t0) < budget_ms * 1000.0:
		var e: Array = _warm[_warm_i]
		_warm_i += 1
		if e[1] is String:  # whole shaped string: Devanagari conjunct / matra glyphs are glyph ids, not codepoints
			var ts := TextServerManager.get_primary_interface()
			var sid := ts.create_shaped_text()
			ts.shaped_text_add_string(sid, e[1], e[0].get_rids(), 28, {}, "hi")
			ts.shaped_text_shape(sid)
			for gl in ts.shaped_text_get_glyphs(sid):
				e[0].render_glyph(0, Vector2i(28, 0), int(gl["index"]))
			ts.free_rid(sid)
		else:
			e[0].render_range(0, Vector2i(28, 0), e[1], e[1])
	return _warm_i >= _warm.size()


static var _warm: Array = []   # [FontFile, codepoint | string]; main thread only (FontFile is not thread-safe)
static var _warm_i := 0
static var _warm_hooked := false


## Called once from the Post autoload at boot: start rasterising every comic font's glyphs before any screen draws text
## (that first-draw glyph generation was the ~130 ms hitch 2.5-5 s after launch).
static func boot_warm() -> void:
	for k in ["display", "label", "body", "hindi"]:
		font(k)


static var _fl_last := 0
static func _frame_log() -> void:  # dev: --perf logs every frame > 30 ms with the engine clock
	var n := Time.get_ticks_usec()
	if _fl_last > 0 and n - _fl_last > 30000:
		print("HITCH %.0f ms at t=%d ms" % [(n - _fl_last) / 1000.0, Time.get_ticks_msec()])
	_fl_last = n


static func _queue_warm(ff: FontFile, kind: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if "--perf" in OS.get_cmdline_user_args() and not Engine.get_main_loop().process_frame.is_connected(_frame_log):
		Engine.get_main_loop().process_frame.connect(_frame_log)
	var cps: Array = range(65, 91) + range(48, 58) + range(32, 48) + range(58, 65) + range(91, 127) + range(0x2013, 0x2027)  # caps + digits first
	if kind == "hindi":
		cps = ["ढिशूम!", "धड़ाम!", "ॐ", "पूरे नंबर, पूरा जोश", "गुस्सा आया तो जल गया सिलेबस"]  # every Hindi string drawn by fight code
	for cp in cps:
		_warm.append([ff, cp])
	if not _warm_hooked:
		_warm_hooked = true
		Engine.get_main_loop().process_frame.connect(func(): warm_step(10.0 if Engine.get_frames_drawn() < 90 else 1.2))  # boot: bigger slices before the first screen; then drips in behind whatever screen is up


# ------------------------------------------------------------------ fonts
## kind: "display" (Bangers) | "label" (Anton) | "body" (Patrick Hand) | "hindi" (Rozha One). Cached; falls back to ThemeDB.
## Loaded from raw bytes via FileAccess so it works without editor import (headless, fresh checkout).
static func font(kind := "display") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var f: Font = null
	var path: String = FONT_FILES.get(kind, "")
	if path != "":
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() > 0:
			var ff := FontFile.new()
			ff.data = bytes
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff.hinting = TextServer.HINTING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			ff.generate_mipmaps = true
			# MSDF: glyphs are rasterised once per font (not per size x outline), so a new text size / outline / string never hitches mid-fight.
			ff.multichannel_signed_distance_field = true
			ff.msdf_pixel_range = 8
			ff.msdf_size = 28
			_queue_warm(ff, kind)
			f = ff
		elif ResourceLoader.exists(path):
			f = load(path) as Font
	if f == null:
		f = ThemeDB.fallback_font
	_fonts[kind] = f
	return f


static func text_w(text: String, size: float, kind := "display") -> float:
	return font(kind).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size))).x


# ------------------------------------------------------------------ helpers
static func _r(seed: float, i: float) -> float:   # deterministic 0..1
	return fposmod(sin(seed * 12.9898 + i * 78.233) * 43758.5453, 1.0)


static func _area(pts: PackedVector2Array) -> float:
	var a := 0.0
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


## Safe filled polygon: skips degenerate input, falls back to convex hull if triangulation fails.
static var _NOUV := PackedVector2Array()
static var _dot_tex: CanvasTexture = null


## Filled circle as ONE textured quad (~0.4 us; the engine's polygon circle costs ~45 us and a GPU buffer each). Smooth edge.
static func dot(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	if r <= 0.0:
		return
	if r > 60.0:  # ponytail: the 256 px disc would go soft above this; big circles are rare, keep the polygon
		c.draw_circle(p, r, col)
		return
	if _dot_tex == null:
		var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		for y in 256:
			for x in 256:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(124.5 - Vector2(x - 127.5, y - 127.5).length(), 0.0, 1.0)))
		img.generate_mipmaps()
		_dot_tex = CanvasTexture.new()
		_dot_tex.diffuse_texture = ImageTexture.create_from_image(img)
		_dot_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var k := r * (128.0 / 124.0)
	c.draw_texture_rect(_dot_tex, Rect2(p.x - k, p.y - k, k * 2.0, k * 2.0), false, col)


## Filled axis-aligned ellipse as one textured quad (ground shadows, glows). Same disc texture as dot().
static func oval(c: CanvasItem, p: Vector2, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	if _dot_tex == null:
		dot(c, p, 0.001, Color(0, 0, 0, 0))  # builds the texture
	var kx := rx * (128.0 / 124.0)
	var ky := ry * (128.0 / 124.0)
	c.draw_texture_rect(_dot_tex, Rect2(p.x - kx, p.y - ky, kx * 2.0, ky * 2.0), false, col)


## Safe filled polygon. Triangles and convex quads go out as primitives (~0.7 us); anything else is triangulated ONCE and sent as a
## triangle array (draw_colored_polygon would triangulate it a second time). Skips degenerate input, falls back to the convex hull.
static func _fill(c: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	if n <= 4:
		var a := pts[0]
		var b := pts[1]
		var d := pts[2]
		var e := pts[3] if n == 4 else a
		if not is_finite(a.x + a.y + b.x + b.y + d.x + d.y + e.x + e.y):
			return
		if n == 3:
			c.draw_primitive(pts, PackedColorArray([col]), _NOUV)
			return
		var c1 := (b - a).cross(d - b)
		var c2 := (d - b).cross(e - d)
		var c3 := (e - d).cross(a - e)
		var c4 := (a - e).cross(b - a)
		if (c1 >= 0.0 and c2 >= 0.0 and c3 >= 0.0 and c4 >= 0.0) or (c1 <= 0.0 and c2 <= 0.0 and c3 <= 0.0 and c4 <= 0.0):
			c.draw_primitive(pts, PackedColorArray([col]), _NOUV)
			return
	if absf(_area(pts)) < 0.02:
		return
	for p in pts:
		if not (is_finite(p.x) and is_finite(p.y)):
			return
	var idx := Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		pts = Geometry2D.convex_hull(pts)
		idx = Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			return
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, pts, PackedColorArray([col]))


## Closed ink outline. Small shapes: one line per edge + a round dot per corner (~1 us each). Big ones: one plain polyline.
## Edges are smoothed by the project's 4x MSAA, not by the (10x dearer) feathered polyline.
static func _outline(c: CanvasItem, pts: PackedVector2Array, w: float, col: Color) -> void:
	var n := pts.size()
	if n < 2 or w <= 0.0:
		return
	if n > 8:
		var l := pts.duplicate()
		l.append(pts[0])
		c.draw_polyline(l, col, w, false)
		return
	var prev := pts[n - 1]
	for p in pts:
		c.draw_line(prev, p, col, w)
		dot(c, p, w * 0.5, col)
		prev = p


static func _as_pts(v) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in v:
		out.append(p)
	return out


static func _ellipse_pts(ctr: Vector2, rx: float, ry: float, n: int, rot := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(ctr + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return out


# ------------------------------------------------------------------ shapes
## Filled polygon with ink outline of width w (px outside the shape) drawn behind.
static func poly(c: CanvasItem, pts, fill: Color, w := 1.0, ink := INK) -> void:
	var p := _as_pts(pts)
	if p.size() < 3:
		return
	if w > 0.0:
		_outline(c, p, w * 2.0, ink)
	_fill(c, p, fill)


static var _paint = null
static var _fan_idx := {}  # point count -> triangle-fan indices (centre is the extra last point)


## Outlined fill for a shape that is star-convex about `ctr` (blob, star, burst): fixed fan indices, no triangulation.
static func _fan(c: CanvasItem, ctr: Vector2, pts: PackedVector2Array, fill: Color, w := 1.0, ink := INK) -> void:
	var n := pts.size()
	if n < 3 or not is_finite(ctr.x + ctr.y + pts[0].x + pts[0].y + pts[n - 1].x + pts[n - 1].y):
		return
	if w > 0.0:
		_outline(c, pts, w * 2.0, ink)
	if not _fan_idx.has(n):
		var ix := PackedInt32Array()
		for i in n:
			ix.append_array([n, i, (i + 1) % n])
		_fan_idx[n] = ix
	var p2 := pts.duplicate()
	p2.append(ctr)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _fan_idx[n], p2, PackedColorArray([fill]))


static func _seg(c: CanvasItem, a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001 or not is_finite(l):
		return
	var n := Vector2(-d.y, d.x) * (0.5 / l)
	c.draw_primitive(PackedVector2Array([a + n * wa, b + n * wb, b - n * wb, a - n * wa]), PackedColorArray([col]), _NOUV)


## Tapered brush line: width w0 at the first point easing to w1 at the last; round-ish ends and joints.
static func stroke(c: CanvasItem, pts, w0: float, w1: float, col := INK) -> void:
	var p := _as_pts(pts)
	if p.size() < 2:
		return
	var total := 0.0
	for i in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	var acc := 0.0
	var wprev := w0
	dot(c, p[0], w0 * 0.5, col)
	for i in p.size() - 1:
		acc += p[i].distance_to(p[i + 1])
		var wn: float = lerpf(w0, w1, acc / total) if total > 0.0 else w1
		_seg(c, p[i], p[i + 1], wprev, wn, col)
		dot(c, p[i + 1], wn * 0.5, col)
		wprev = wn


static func _cap(c: CanvasItem, a: Vector2, b: Vector2, ra: float, rb: float, col: Color) -> void:
	dot(c, a, ra, col)
	dot(c, b, rb, col)
	_seg(c, a, b, ra * 2.0, rb * 2.0, col)


## Tapered limb between a and b with radii ra, rb; ink outline (width w) behind the fill.
static func capsule(c: CanvasItem, a: Vector2, b: Vector2, ra: float, rb: float, fill: Color, w := 1.0, ink := INK) -> void:
	if w > 0.0:
		_cap(c, a, b, ra + w, rb + w, ink)
	_cap(c, a, b, ra, rb, fill)


static func blob_pts(center: Vector2, rx: float, ry: float, seed := 0, wobble := 0.08, n := 22) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := float(seed) + 1.7
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + wobble * (sin(a * 2.0 + s * 3.1) * 0.6 + sin(a * 3.0 + s * 1.3) * 0.4)
		out.append(center + Vector2(cos(a) * rx * k, sin(a) * ry * k))
	return out


## Wobbly hand-drawn ellipse.
static func blob(c: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color, w := 1.0, wobble_seed := 0, wobble := 0.08) -> void:
	_fan(c, center, blob_pts(center, rx, ry, wobble_seed, wobble), fill, w)


static func star_pts(p: Vector2, r_in: float, r_out: float, n: int, rot := 0.0, jitter := 0.0, seed := 0, squash := Vector2.ONE) -> PackedVector2Array:
	var out := PackedVector2Array()
	n = maxi(n, 3)
	for i in n * 2:
		var a := rot + PI * i / n
		var r := r_out if i % 2 == 0 else r_in
		if jitter > 0.0:
			r *= 1.0 + (_r(seed, i) - 0.5) * 2.0 * jitter
		out.append(p + Vector2(cos(a) * r * squash.x, sin(a) * r * squash.y))
	return out


## Jagged comic starburst; alternating r_out / r_in, n spikes. jitter 0..1 randomises radii by seed.
static func burst(c: CanvasItem, p: Vector2, r_in: float, r_out: float, n: int, fill: Color, w := 2.0, rot := 0.0, jitter := 0.0, seed := 0) -> void:
	_fan(c, p, star_pts(p, r_in, r_out, n, rot, minf(jitter, 0.45), seed), fill, w)


## Plain 5-point (or n) star with ink outline.
static func star(c: CanvasItem, p: Vector2, r: float, col: Color, w := 1.0, n := 5, rot := -PI / 2.0) -> void:
	_fan(c, p, star_pts(p, r * 0.42, r, n, rot), col, w)


## Ring (circle outline) with ink backing.
static func ring(c: CanvasItem, p: Vector2, r: float, w: float, col: Color, ink_w := 1.0) -> void:
	if ink_w > 0.0:
		c.draw_arc(p, r, 0.0, TAU, 40, INK, w + ink_w * 2.0, false)
	c.draw_arc(p, r, 0.0, TAU, 40, col, w, false)


## Radial wedge speed lines around center from ~r0 to ~r1 (point toward centre, wide at the outer end).
static func speed_lines(c: CanvasItem, center: Vector2, r0: float, r1: float, n: int, col: Color, seed := 0, w := 2.0) -> void:
	for i in n:
		var a := TAU * (i + _r(seed, i * 3.0) * 0.8) / n
		var d := Vector2.from_angle(a)
		var s := lerpf(r0, r1, _r(seed, i * 3.0 + 1.0) * 0.5)
		var e := lerpf(s + (r1 - r0) * 0.25, r1, 0.4 + _r(seed, i * 3.0 + 2.0) * 0.6)
		var n2 := d.orthogonal() * w * (0.6 + _r(seed, i + 40.0))
		_fill(c, PackedVector2Array([center + d * s, center + d * e + n2, center + d * e - n2]), col)


## Crescent smear / swoosh band between radii r0 (inner mid) and r1 (outer), angles a0..a1 (radians). Tapers to points.
static func smear_pts(center: Vector2, r0: float, r1: float, a0: float, a1: float, steps := 14) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		out.append(center + Vector2.from_angle(lerpf(a0, a1, t)) * r1)
	for i in range(steps - 1, 0, -1):
		var t := float(i) / steps
		out.append(center + Vector2.from_angle(lerpf(a0, a1, t)) * (r1 - (r1 - r0) * sin(PI * t)))
	return out


static func smear(c: CanvasItem, center: Vector2, r0: float, r1: float, a0: float, a1: float, fill: Color, w := 0.0) -> void:
	poly(c, smear_pts(center, r0, r1, a0, a1), fill, w)


# ------------------------------------------------------------------ halftone & gradients
static var _dot_cache := {}   # key -> {"m": ArrayMesh, "t": msec last used}


static func _dots(c: CanvasItem, bounds: Rect2, poly_pts, col: Color, cell: float, k0: float, k1: float, vertical: bool) -> void:
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or maxf(k0, k1) <= 0.0:
		return
	# Quantise so slowly animated callers hit the cache; the mesh is built from the quantised values.
	var sz := Vector2(roundf(bounds.size.x), roundf(bounds.size.y))
	if sz.x < 1.0 or sz.y < 1.0:
		return
	k0 = roundf(k0 / 0.02) * 0.02
	k1 = roundf(k1 / 0.02) * 0.02
	var rel: PackedVector2Array = PackedVector2Array()
	if poly_pts != null:
		for q in poly_pts:
			rel.append((q - bounds.position).round())
	var key := "%d,%d,%.2f,%.2f,%.2f,%s,%d" % [sz.x, sz.y, cell, k0, k1, vertical, hash(rel)]
	var now := Time.get_ticks_msec()
	var e = _dot_cache.get(key)
	if e == null:
		e = {"m": _dots_mesh(Rect2(Vector2.ZERO, sz), rel if poly_pts != null else null, cell, k0, k1, vertical), "t": now}
		_dot_cache[key] = e
		if _dot_cache.size() > 128:
			_dot_evict(now)
	e["t"] = now
	if e["m"] != null:
		c.draw_mesh(e["m"], null, Transform2D(0.0, bounds.position), col)


static func _dot_evict(now: int) -> void:
	var ks: Array = _dot_cache.keys()
	ks.sort_custom(func(a, b): return _dot_cache[a]["t"] < _dot_cache[b]["t"])
	var over := _dot_cache.size() - 128
	for k in ks:
		if over <= 0 or now - int(_dot_cache[k]["t"]) < 2500:  # a freed mesh vanishes from canvas items still using it
			break
		_dot_cache.erase(k)
		over -= 1


static func _dots_mesh(bounds: Rect2, poly_pts, cell: float, k0: float, k1: float, vertical: bool) -> ArrayMesh:
	cell = maxf(cell, 2.0)
	var est := bounds.size.x * bounds.size.y / (cell * cell)
	if est > 7000.0:
		cell *= sqrt(est / 7000.0)
	var ang := deg_to_rad(30.0)
	var ux := Vector2.from_angle(ang) * cell
	var uy := Vector2.from_angle(ang + PI / 2.0) * cell
	var ctr := bounds.get_center()
	var reach := int(ceil(bounds.size.length() / cell * 0.5)) + 1
	var use_poly: bool = poly_pts != null
	var verts := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in range(-reach, reach + 1):
		for i in range(-reach, reach + 1):
			var p := ctr + ux * i + uy * j
			if not bounds.has_point(p):
				continue
			if use_poly and not Geometry2D.is_point_in_polygon(p, poly_pts):
				continue
			var t: float = (p.y - bounds.position.y) / bounds.size.y if vertical else (p.x - bounds.position.x) / bounds.size.x
			var k := clampf(lerpf(k0, k1, t), 0.0, 1.0)
			var r := cell * sqrt(k / PI) * 1.05
			var edge := minf(minf(p.x - bounds.position.x, bounds.end.x - p.x), minf(p.y - bounds.position.y, bounds.end.y - p.y))
			r = minf(r, edge + 0.25)
			if r < 0.35:
				continue
			var n := 8 if r < 5.0 else 12
			var b := verts.size()
			for q in n:
				verts.append(p + Vector2.from_angle(TAU * q / n) * r)
			for q in range(1, n - 1):
				idx.append(b)
				idx.append(b + q)
				idx.append(b + q + 1)
	if verts.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Halftone dot field. area = Rect2 or polygon (Array/PackedVector2Array). k 0..1 = ink coverage. Grid rotated 30 degrees.
static func halftone(c: CanvasItem, area, col: Color, cell := 6.0, k := 0.5) -> void:
	if area is Rect2:
		_dots(c, area, null, col, cell, k, k, true)
	else:
		var p := _as_pts(area)
		if p.size() < 3:
			return
		var mn := p[0]
		var mx := p[0]
		for q in p:
			mn = mn.min(q)
			mx = mx.max(q)
		_dots(c, Rect2(mn, mx - mn), p, col, cell, k, k, true)


## Halftone whose density ramps k0 -> k1 across the rect (top->bottom if vertical, else left->right).
static func halftone_grad(c: CanvasItem, rect: Rect2, col: Color, cell := 6.0, k0 := 0.0, k1 := 0.8, vertical := true) -> void:
	_dots(c, rect, null, col, cell, k0, k1, vertical)


static func gradient_rect(c: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	c.draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


## Per-vertex colours (cols padded/repeated if shorter than pts).
static func gradient_poly(c: CanvasItem, pts, cols) -> void:
	var p := _as_pts(pts)
	if p.size() < 3 or absf(_area(p)) < 0.02 or cols.size() == 0 or Geometry2D.triangulate_polygon(p).is_empty():
		return
	var cc := PackedColorArray()
	for i in p.size():
		cc.append(cols[mini(i, cols.size() - 1)])
	c.draw_polygon(p, cc)


# ------------------------------------------------------------------ lettering
## Comic lettering. pos = baseline anchor. opts: kind ("display"), skew (shear, ~0.2 italic), rot (radians), outline (px, INK),
## outline_col, shadow (Vector2 offset, hard drop shadow), shadow_col, align 0 left/1 centre/2 right, scale, base (Transform2D).
## Sets the draw transform to base * (pos, rot, skew, scale) while drawing, then restores `base` (default identity).
static func letter(c: CanvasItem, pos: Vector2, text: String, size: float, fill: Color, opts := {}) -> void:
	var kind: String = opts.get("kind", "display")
	var skew: float = opts.get("skew", 0.0)
	var rot: float = opts.get("rot", 0.0)
	var ol: float = opts.get("outline", 0.0)
	var olc: Color = opts.get("outline_col", INK)
	var sh: Vector2 = opts.get("shadow", Vector2.ZERO)
	var shc: Color = opts.get("shadow_col", INK)
	var align: int = opts.get("align", 0)
	var sc: float = opts.get("scale", 1.0)
	var base: Transform2D = opts.get("base", Transform2D.IDENTITY)
	var f := font(kind)
	var fs := int(round(size))
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := 0.0
	if align == 1:
		x = -w * 0.5
	elif align == 2:
		x = -w
	var xf := Transform2D(Vector2.from_angle(rot) * sc, Vector2.from_angle(rot + PI / 2.0) * sc, pos)
	xf.y += xf.x * -skew   # shear: x offset proportional to height above baseline
	c.draw_set_transform_matrix(base * xf)
	var o := Vector2(x, 0)
	if sh != Vector2.ZERO:
		if ol > 0.0:
			c.draw_string_outline(f, o + sh, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(ceil(ol)), shc)
		c.draw_string(f, o + sh, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, shc)
	if ol > 0.0:
		c.draw_string_outline(f, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(ceil(ol)), olc)
	c.draw_string(f, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fill)
	c.draw_set_transform_matrix(base)


# ------------------------------------------------------------------ balloons & panels
static func _rrect_pts(r: Rect2, rad: float, per := 5) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var out := PackedVector2Array()
	var corners := [[r.end.x - rad, r.position.y + rad, -PI / 2.0], [r.end.x - rad, r.end.y - rad, 0.0],
		[r.position.x + rad, r.end.y - rad, PI / 2.0], [r.position.x + rad, r.position.y + rad, PI]]
	for cn in corners:
		for i in per + 1:
			var a: float = cn[2] + (PI / 2.0) * i / per
			out.append(Vector2(cn[0], cn[1]) + Vector2.from_angle(a) * rad)
	return out


## Balloon in rect with a tail to tail_to (INF/NAN-free; pass Vector2.INF for no tail). kind: "speech" | "shout" | "thought".
static func balloon(c: CanvasItem, rect: Rect2, tail_to: Vector2, fill := Color.WHITE, kind := "speech", w := 1.5) -> void:
	var ctr := rect.get_center()
	var has_tail := tail_to.is_finite()
	match kind:
		"shout":
			var n := 12
			var pts := PackedVector2Array()
			var rx := rect.size.x * 0.5
			var ry := rect.size.y * 0.5
			for i in n * 2:
				var a := PI * i / n
				var k := 1.12 if i % 2 == 0 else 0.84
				pts.append(ctr + Vector2(cos(a) * rx * k, sin(a) * ry * k))
			if has_tail:
				_tail(c, rect, tail_to, fill, w, pts)
			poly(c, pts, fill, w)
			if has_tail:
				_tail_fill(rect, tail_to, c, fill)
		"thought":
			var rx := rect.size.x * 0.5
			var ry := rect.size.y * 0.5
			var cl := []
			for i in 9:
				var a := TAU * i / 9.0
				cl.append([ctr + Vector2(cos(a) * rx * 0.82, sin(a) * ry * 0.78), minf(rx, ry) * 0.42])
			for cc in cl:
				dot(c, cc[0], cc[1] + w, INK)
			dot(c, ctr, 1.0, INK)
			var el := _ellipse_pts(ctr, rx * 0.84, ry * 0.8, 24)
			_outline(c, el, w * 2.0, INK)
			var trail := []
			if has_tail:
				for i in 3:
					var t := (i + 1.0) / 4.0
					trail.append([ctr.lerp(tail_to, 0.55 + 0.45 * t), lerpf(5.0, 2.0, t)])
				for tr in trail:
					dot(c, tr[0], tr[1] + w, INK)
			for cc in cl:
				dot(c, cc[0], cc[1], fill)
			_fill(c, el, fill)
			for tr in trail:
				dot(c, tr[0], tr[1], fill)
		_:
			var pts := _rrect_pts(rect, minf(rect.size.y * 0.45, 12.0))
			if has_tail:
				_tail(c, rect, tail_to, fill, w, null)
			poly(c, pts, fill, w)
			if has_tail:
				_tail_fill(rect, tail_to, c, fill)


## Speech bubble sized from the wrapped text with equal space above and below it. Metrics measured, not guessed: Patrick Hand at 9 px has
## cap height ~0.72 em and descenders ~0.26 em, so the visible block is 6.5 px above to 2.3 px below each baseline. Anchored by its BOTTOM centre
## (cx, bottom); x clamped to [lo, hi]; tail points at (tail_x, bottom + 8). Returns the rect. `kind` as Ink.balloon.
static func speech(c: CanvasItem, cx: float, bottom: float, text: String, alpha := 1.0, lo := 6.0, hi := 634.0, tail_x := INF, kind := "speech", max_w := 190.0, min_top := -1.0e9) -> Rect2:
	var fs := 9
	var f := font("body")
	var lines: Array = []
	var line := ""
	for wd in text.split(" "):
		var t2: String = wd if line == "" else line + " " + wd
		if line != "" and f.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			lines.append(line)
			line = wd
		else:
			line = t2
	lines.append(line)
	if lines.size() > 3:
		lines = lines.slice(0, 3)
	var w := 24.0
	for ln in lines:
		w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0)
	var lh := 11.0
	var h := (lines.size() - 1) * lh + 6.5 + 2.3 + 10.0
	var x := clampf(cx - w * 0.5, lo, maxf(lo, hi - w))
	var r := Rect2(x, bottom - h, w, h)
	if r.position.y < min_top:  # no room above the head (fighter in the air / under the HUD): drop to the limit and sit beside the head
		var dir := 1.0 if cx < 320.0 else -1.0
		r = Rect2(clampf(cx + dir * (w * 0.5 + 24.0) - w * 0.5, lo, maxf(lo, hi - w)), min_top, w, h)
	balloon(c, r, Vector2(clampf(tail_x if tail_x != INF else cx, r.position.x + 10.0, r.end.x - 10.0), bottom + 8.0), Color("fff6d6") * Color(1, 1, 1, alpha), kind, 1.2)
	for i in lines.size():
		var tw: float = f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2(r.position.x + (w - tw) * 0.5, r.position.y + 5.0 + 6.5 + i * lh), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.09, 0.07, 0.12, alpha))
	return r


static func _tail_tri(rect: Rect2, to: Vector2) -> PackedVector2Array:
	var ctr := rect.get_center()
	var d := to - ctr
	if d.length() < 1.0:
		return PackedVector2Array()
	var dir := d.normalized()
	var base := ctr + Vector2(dir.x * rect.size.x * 0.28, dir.y * rect.size.y * 0.3)
	var nrm := dir.orthogonal()
	var hw := minf(8.0, minf(rect.size.x, rect.size.y) * 0.22)
	return PackedVector2Array([base + nrm * hw, to, base - nrm * hw])


static func _tail(c: CanvasItem, rect: Rect2, to: Vector2, fill: Color, w: float, _x) -> void:
	var t := _tail_tri(rect, to)
	if t.size() == 3:
		_outline(c, t, w * 2.0, INK)


static func _tail_fill(rect: Rect2, to: Vector2, c: CanvasItem, fill: Color) -> void:
	_fill(c, _tail_tri(rect, to), fill)


## Comic panel: polygon fill + thick ink border (w px outside edge) + optional white gutter outside the border.
static func panel(c: CanvasItem, pts, fill: Color, w := 3.0, gutter := 0.0, gutter_col := Color.WHITE) -> void:
	var p := _as_pts(pts)
	if p.size() < 3:
		return
	if gutter > 0.0:
		_outline(c, p, (w + gutter) * 2.0, gutter_col)
	poly(c, p, fill, w)


# ------------------------------------------------------------------ colour
## Cel-shadow colour: darkened and pushed toward the shadow tint (pass Rig.light.shadow).
static func shade(col: Color, amt := 0.28, tint := Color("2b2350")) -> Color:
	var d := col.darkened(amt)
	var o := d.lerp(tint, clampf(amt * 0.9, 0.0, 1.0))
	o.a = col.a
	return o


# ------------------------------------------------------------------ fx
## Inked dust cloud. k = 0..1 life (grows, then fades after ~0.6).
static func puff(c: CanvasItem, p: Vector2, r: float, k: float, col := Color("ece3cc")) -> void:
	k = clampf(k, 0.0, 1.0)
	var a := 1.0 - smoothstep(0.55, 1.0, k)
	if a <= 0.01:
		return
	var rr := r * (0.5 + 0.7 * (1.0 - pow(1.0 - k, 2.0)))
	var n := 3 + int(r) % 3
	var cs := []
	for i in n:
		var ang := TAU * i / n + r * 0.7
		var off := Vector2.from_angle(ang) * rr * 0.55 * (0.8 + 0.4 * _r(r, i))
		cs.append([p + off + Vector2(0, -rr * 0.25 * k), rr * (0.5 + 0.25 * _r(r, i + 9.0))])
	cs.append([p + Vector2(0, -rr * 0.2 * k), rr * 0.62])
	var ink := Color(INK, a)
	for q in cs:
		dot(c, q[0], q[1] + 1.2, ink)
	for q in cs:
		dot(c, q[0], q[1], Color(col, a))
	var sh := Color(shade(col, 0.2), a)
	c.draw_arc(p + Vector2(0, -rr * 0.2 * k), rr * 0.5, 0.2, 2.6, 10, sh, maxf(1.0, rr * 0.18), false)


## Zigzag lightning from a to b with ink outline. w = core width.
static func bolt(c: CanvasItem, a: Vector2, b: Vector2, col: Color, seed := 0, w := 4.0, segs := 7) -> void:
	var d := b - a
	var nrm := d.orthogonal().normalized()
	var pts := PackedVector2Array([a])
	var len := d.length()
	for i in range(1, segs):
		var t := float(i) / segs
		var off := (_r(seed, i) - 0.5) * 2.0 * minf(len * 0.18, 14.0)
		pts.append(a + d * t + nrm * off)
	pts.append(b)
	c.draw_polyline(pts, INK, w + 3.0, false)
	c.draw_polyline(pts, col, w, false)
	c.draw_polyline(pts, Color(1, 1, 1, 0.8), maxf(1.0, w * 0.35), false)


## Kirby-krackle: n black dots with coloured cores scattered in a disc of radius r.
static func krackle(c: CanvasItem, p: Vector2, r: float, n: int, col: Color, seed := 0) -> void:
	for i in n:
		var a := _r(seed, i * 2.0) * TAU
		var d := sqrt(_r(seed, i * 2.0 + 1.0)) * r
		var q := p + Vector2.from_angle(a) * d
		var s := lerpf(1.2, r * 0.16 + 1.5, _r(seed, i + 77.0))
		dot(c, q, s + 1.0, INK)
		dot(c, q, s, col)
		if s > 3.0:
			dot(c, q + Vector2(-s * 0.25, -s * 0.25), s * 0.4, Color(1, 1, 1, 0.5))


## Report-card rubber stamp (new fonts). k 0..1 slam progress (starts oversized, settles at ~0.25).
static func stamp(c: CanvasItem, p: Vector2, text: String, k: float, col := Color("e0302a"), size := 16) -> void:
	var sc := 1.0 + 2.0 * maxf(0.0, 1.0 - k * 4.0)
	var w := text_w(text, size, "display") + 14.0
	var h := size + 10.0
	var r := Rect2(-w / 2.0, -h / 2.0, w, h)
	var a := clampf(k * 8.0, 0.0, 1.0)
	var cc := Color(col, a)
	var xf := Transform2D(-0.15, p).scaled_local(Vector2(sc, sc))
	c.draw_set_transform_matrix(xf)
	c.draw_rect(r, Color(col, 0.15 * a))
	c.draw_rect(r, cc, false, 2.5, true)
	c.draw_rect(r.grow(-3.0), cc, false, 1.0, true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	letter(c, p, text, size, cc, {"kind": "display", "rot": -0.15, "scale": sc, "align": 1})


## HUD ruler bar. frac = current fill 0..1, trail = lagging damage ghost (>= frac), flip mirrors (fills from the right).
## Slanted ends, ink border, tick marks every 10%.
static func bar_ruler(c: CanvasItem, rect: Rect2, frac: float, trail: float, col: Color, flip := false) -> void:
	frac = clampf(frac, 0.0, 1.0)
	trail = clampf(maxf(trail, frac), 0.0, 1.0)
	var sl := rect.size.y * 0.5
	var s := -sl if flip else sl
	var bx := rect.position.x + (sl if flip else 0.0)
	var bw := rect.size.x - sl
	var top := rect.position.y
	var bot := rect.end.y
	# span f0..f1 (fractions along the fill direction) as a parallelogram; flip measures from the right edge
	var span := func(f0: float, f1: float) -> PackedVector2Array:
		var a := f0
		var b := f1
		if flip:
			a = 1.0 - f1
			b = 1.0 - f0
		var l := bx + bw * a
		var r := bx + bw * b
		return PackedVector2Array([Vector2(l + s, top), Vector2(r + s, top), Vector2(r, bot), Vector2(l, bot)])
	poly(c, span.call(0.0, 1.0), Color("241c33"), 1.6)
	if trail > frac:
		_fill(c, span.call(frac, trail), PAPER)
	if frac > 0.0:
		_fill(c, span.call(0.0, frac), col)
		var q: PackedVector2Array = span.call(0.0, frac)
		var hk := 0.3
		_fill(c, PackedVector2Array([q[0], q[1], q[1].lerp(q[2], hk), q[0].lerp(q[3], hk)]), Color(1, 1, 1, 0.28))
	for i in range(1, 10):
		var q: PackedVector2Array = span.call(i / 10.0, i / 10.0)
		c.draw_line(q[3], q[3].lerp(q[0], 0.5 if i == 5 else 0.28), Color(INK, 0.75), 1.0)
	_outline(c, span.call(0.0, 1.0), 1.4, INK)


## Cached halftone for big areas (tiled dot texture, built once per density). Use instead of `halftone` anywhere that draws every frame.
static func halftone_fast(c: CanvasItem, rect: Rect2, col: Color, k := 0.5) -> void:
	if _paint == null:
		_paint = load("res://scripts/world/paint.gd")  # load() per call cost ~200 us
	_paint.halftone(c, rect, col, k)

