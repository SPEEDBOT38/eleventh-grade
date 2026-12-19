extends RefCounted
## World presentation helpers for school mode: painted room panels, sprite characters (cached Rigs), prop sprites, cached halftone.
## `const Paint = preload("res://scripts/world/paint.gd")`. Everything static; caches live in static vars.

const Sprites = preload("res://scripts/art/sprites.gd")
const Rig = preload("res://scripts/art/rig.gd")
const Looks = preload("res://scripts/art/looks.gd")
const Ink = preload("res://scripts/art/ink.gd")

const FLOOR := 320.0
const PS := 2.5          ## player sprite scale (opaque body ~ 27-30% of the 360 screen)
const PW := 840.0         ## logical width of one painted panel
const STRETCH_MIN := 0.8
const STRETCH_MAX := 1.25
const PILLAR := Color("d9a53a")

## room id -> panel sequence (cycled when the room is wider than the list). Width stays as in rooms.gd; panels are
## stretched (0.8x-1.25x) to fit whole, else tiled at natural size with the last one cropped + a code-drawn end pillar.
const PANELS := {
	"gate": ["gate_a", "gate_b"],
	"reception": ["principal_office_a", "corridor_b", "principal_office_b"],
	"canteen": ["canteen_a", "kitchen_a", "canteen_b"],
	"cooler": ["cooler_a", "corridor_b"],
	"corridor_6a": ["corridor_a", "corridor_b", "corridor_a"],
	"corridor_11": ["corridor_11_a", "corridor_11_b", "corridor_11_a"],
	"class_11a": ["classroom_a", "classroom_b"],
	"chem_lab": ["chem_lab_a", "chem_lab_b"],
	"physics_lab": ["physics_lab_a", "physics_lab_b"],
	"staff_room": ["staff_room_a", "staff_room_b"],
	"exam_hall": ["exam_hall_a", "exam_hall_b"],
	"assembly": ["assembly_a", "assembly_b"],
	"tanks": ["terrace_a", "terrace_b"],
	"banyan": ["banyan_a", "banyan_b"],
	"library": ["library_a", "library_b"],
	"store_room": ["store_room_a", "store_room_b"],
	"sports_room": ["sports_room_a", "sports_room_b"],
	"bike_shed": ["bike_shed_a"],
	"principal_office": ["principal_office_a"],
	"roots": ["roots_a"],
}

## painted door centres as a fraction of each panel's width (for snapping interactive doors onto the painting)
const DOORS := {"corridor_a": [0.095], "corridor_b": [0.21], "corridor_11_a": [0.15, 0.47], "corridor_11_b": [0.13, 0.57], "classroom_a": [0.07],
	"chem_lab_a": [0.083], "chem_lab_b": [0.70], "physics_lab_a": [0.12], "staff_room_a": [0.10], "staff_room_b": [0.113], "library_a": [0.16],
	"exam_hall_a": [0.226], "exam_hall_b": [0.905], "principal_office_a": [0.64], "gate_a": [0.92]}

static var _floors := {}
static var _lay := {}
static var _rigs := {}
static var _tiles := {}
static var _pr := {}


# ================================================================ rooms
static func floors() -> Dictionary:
	if _floors.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://assets/rooms/floors.json"))
		_floors = j if j is Dictionary else {"x": 1}
	return _floors


static func stand_of(name: String) -> float:
	return float(floors().get(name + ".png", {}).get("stand", 0.89))


static func panel_tex(name: String) -> Texture2D:
	if name.begins_with("assembly_") and int(Game.state.get("act", 0)) == 0 and FileAccess.file_exists("res://assets/rooms/%s_before.png" % name):
		name = name + "_before"  # Act 0: the glowing cracks before the ground opens (falls back to the normal art until the file exists)
	var ck := "panel:" + name
	if Sprites.has_cached(ck):
		return Sprites.cached(ck)
	var path := "res://assets/rooms/%s.png" % name
	var t: Texture2D = null
	if Sprites.headless():
		t = Sprites.image(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			img.resize(1680, 720, Image.INTERPOLATE_BILINEAR)
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	return Sprites.put(ck, t)


## [{"name","x","w","y","h","crop": 0..1 fraction of the panel shown}], cropped: bool
static func layout(rid: String, W: float) -> Dictionary:
	var key := "%s:%d" % [rid, int(W)]
	if _lay.has(key):
		return _lay[key]
	var names: Array = PANELS.get(rid, PANELS["corridor_6a"])
	var k := maxi(1, int(round(W / PW)))
	var pw := W / k
	var cropped := false
	var n := k
	if pw / PW < STRETCH_MIN or pw / PW > STRETCH_MAX:
		pw = PW
		n = int(ceil(W / PW))
		cropped = n * PW > W + 1.0
	var items: Array = []
	for i in n:
		var nm: String = names[i % names.size()]
		var st := stand_of(nm)
		var sy := maxf(1.0, maxf(FLOOR / (st * 360.0), 40.0 / ((1.0 - st) * 360.0)))
		var h := 360.0 * sy
		var x := i * pw
		var w := pw
		var crop := 1.0
		if x + w > W + 0.5:
			w = W - x
			crop = w / pw
		items.append({"name": nm, "x": x, "w": w, "y": FLOOR - st * h, "h": h, "crop": crop})
	var out := {"items": items, "cropped": cropped}
	_lay[key] = out
	return out


static func door_centres(rid: String, W: float) -> Array:
	var out: Array = []
	for it in layout(rid, W)["items"]:
		for f in DOORS.get(str(it["name"]), []):
			if float(f) <= float(it["crop"]) - 0.04:
				out.append(float(it["x"]) + float(f) * (float(it["w"]) / float(it["crop"])))
	return out


## Greedy: each "door" link takes the nearest unused painted door within 300 px. Keeps "ox" (original x).
static func snap_links(rid: String, W: float, links: Array) -> Array:
	var cs := door_centres(rid, W)
	var used := {}
	var out: Array = []
	for l0 in links:
		var l: Dictionary = l0.duplicate()
		l["ox"] = float(l0["x"])
		if str(l["kind"]) == "door":
			var best := -1
			var bd := 300.0
			for i in cs.size():
				if not used.has(i) and absf(float(cs[i]) - float(l["x"])) < bd:
					bd = absf(float(cs[i]) - float(l["x"]))
					best = i
			if best >= 0:
				used[best] = true
				l["x"] = float(cs[best])
		out.append(l)
	return out


static func draw_room(c: CanvasItem, rid: String, W: float) -> void:
	var lay := layout(rid, W)
	for it in lay["items"]:
		var tex := panel_tex(str(it["name"]))
		if tex == null:
			continue
		var ts: Vector2 = tex.get_size()
		var src := Rect2(0, 0, ts.x * float(it["crop"]), ts.y)
		c.draw_texture_rect_region(tex, Rect2(float(it["x"]), float(it["y"]), float(it["w"]), float(it["h"])), src)
	if lay["cropped"]:
		pillar(c, W - 26.0, 26.0)


## Code-drawn wall pillar strip (hides a seam / ends a cropped room).
static func pillar(c: CanvasItem, x: float, w: float) -> void:
	c.draw_rect(Rect2(x, -4, w, 340), Ink.INK)
	c.draw_rect(Rect2(x + 1.5, -4, w - 3.0, 340), PILLAR)
	c.draw_rect(Rect2(x + w * 0.62, -4, w * 0.38 - 1.5, 340), Ink.shade(PILLAR))
	c.draw_rect(Rect2(x - 3, 318, w + 6, 8), Color("f0e2b0"))
	c.draw_rect(Rect2(x - 3, 318, w + 6, 8), Ink.INK, false, 1.2)


# ================================================================ shadows / props
static func shadow(c: CanvasItem, p: Vector2, w: float, a := 0.32) -> void:
	for i in 3:  # three stacked ovals = soft falloff (textured quads; the 18-point polygons cost ~100 us per character)
		var k := 1.0 - i * 0.28
		Ink.oval(c, p, w * k, w * k * 0.2, Color(0.05, 0.03, 0.12, a * 0.55))


static var lazy := false  ## school._draw_world sets this while it draws (every frame): a prop may appear a frame or two late


static func prop_tex(name: String) -> Texture2D:
	var path := "res://assets/props/%s.png" % name
	if lazy:  # decode on a worker instead of freezing the walk 20-50 ms when a new prop scrolls into view
		Sprites.prefetch(path)  # no-op when cached / already decoding / missing
		if Sprites.pending(path):
			return null
	return Sprites.image(path)


static func prop_size(name: String, h: float) -> Vector2:
	var t := prop_tex(name)
	if t == null:
		return Vector2(h, h)
	var s := t.get_size()
	return Vector2(h * s.x / maxf(s.y, 1.0), h)


## Draw a prop sprite, bottom-centre anchored at (x, yb), `h` tall. o: flip, shadow(true), glow 0..1 (bright outline pulse), mod, rot,
## w (override width), alpha, shx (shadow half-width). Returns the destination Rect2.
static func prop(c: CanvasItem, name: String, x: float, yb: float, h: float, o := {}) -> Rect2:
	var tex := prop_tex(name)
	if tex == null:
		return Rect2(x - 8, yb - h, 16, h)
	var sz := prop_size(name, h)
	var w: float = float(o.get("w", sz.x))
	var fl := -1.0 if o.get("flip", false) else 1.0
	var al: float = float(o.get("alpha", 1.0))
	if o.get("shadow", true):
		shadow(c, Vector2(x, yb), float(o.get("shx", w * 0.5)), 0.32 * al)
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var rot: float = float(o.get("rot", 0.0))
	var cy: float = yb - h * 0.5 if not o.has("cy") else float(o["cy"])
	c.draw_set_transform(Vector2(x, cy), rot, Vector2.ONE)
	var r := Rect2(-w * 0.5 * fl, -h * 0.5, w * fl, h)
	var g: float = float(o.get("glow", 0.0))
	if g > 0.01:
		var gc := Color(40.0, 33.0, 10.0, g * 0.9)
		for d in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.6)]:
			c.draw_texture_rect(tex, Rect2(r.position + d, r.size), false, gc)
	var m: Color = o.get("mod", Color.WHITE)
	m.a *= al
	c.draw_texture_rect(tex, r, false, m)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return Rect2(x - w * 0.5, yb - h, w, h)


## Icon centred at p (HUD icons, pickups mid-air).
static func icon(c: CanvasItem, name: String, p: Vector2, h: float, o := {}) -> void:
	var oo: Dictionary = o.duplicate()
	oo["shadow"] = false
	oo["cy"] = p.y
	prop(c, name, p.x, p.y + h * 0.5, h, oo)


# ================================================================ characters
static func rig(key: String, look) -> Rig:
	if not _rigs.has(key):
		_rigs[key] = Rig.new(look)
	return _rigs[key]


## Draw a character through a cached Rig. look = id String or look Dictionary. pose: idle walk run jump fall crouch hit punch cast block ko talk win.
## sc multiplies PS. opts pass through to Rig.draw (tint, alpha, flash, squash, rot). Returns the Rig anchors.
static func char(c: CanvasItem, key: String, look, pos: Vector2, f: int, pose: String, t: float, sc := 1.0, opts := {}) -> Dictionary:
	var r := rig(key, look)
	var calm_f := ""  # calm walking set (assets/chars/<id>/frames/stand + stroll1..4); falls back to the fight idle/walk when the art is missing
	if pose == "stand" or pose == "stroll":
		if look is String and Sprites.has_frame(look, "stand") and (pose == "stand" or Sprites.has_frame(look, "stroll1")):
			calm_f = "stand" if pose == "stand" else "stroll%d" % (int(opts.get("stroll_f", 0)) % 4 + 1)
		pose = "idle" if pose == "stand" else "walk"
	match pose:
		"punch": r.attack("punch", "active", 0.5)
		"heavy": r.attack("cross", "active", 0.5)
		"special": r.attack("cast", "active", 0.5)
		"wind": r.attack("cast", "startup", 0.9)
		"slam": r.attack("air_slam", "active", 0.5)
		"hit": r.pose("hit_high", t)
		"hide": r.pose("crouch", t)
		_: r.pose(pose, t)
	if calm_f != "":
		r._fname = calm_f
		r._breath = calm_f == "stand"
		r._off = Vector2(0.0, -0.4 if calm_f in ["stroll2", "stroll4"] else 0.0)
		r._rot = 0.0
	var oo: Dictionary = opts.duplicate()
	oo["shadow"] = false
	if opts.has("outline"):
		for d in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.6)]:
			r.draw_silhouette(c, pos + d, f, PS * sc, opts["outline"])
	if not opts.get("noshadow", false):
		shadow(c, pos, 17.0 * sc * PS / 2.15, 0.36)
	return r.draw(c, pos, f, PS * sc, oo)


static func npc_look(name: String, kind: String) -> Dictionary:
	var n := name.to_upper()
	var frame := ""
	for kv in [["SECURITY", "staff_guard"], ["RECEPTION", "staff_reception"], ["PEON", "staff_peon"], ["LIBRARIAN", "staff_librarian"], ["LAB ", "staff_lab"],
		["SWEEP", "staff_sweeper"], ["VENDOR", "staff_vendor"], ["JUNKWALA", "staff_vendor"], ["GOLU", "staff_shopkeeper"], ["SHOP", "staff_shopkeeper"]]:
		if n.contains(kv[0]):
			frame = kv[1]
			break
	for kv in [["LATE KID", "kid_a1"], ["HALL MONITOR", "kid_b3"], ["HUNGRY KID", "kid_a5"]]:
		if n.contains(kv[0]):
			frame = kv[1]
	if frame != "":
		return {"id": "npc", "frame": frame, "tint": Color.WHITE, "scale": 1.1}
	if n.contains("PT SIR"):
		return {"id": "teacher_pt", "tint": Color.WHITE, "scale": 1.0}
	if n.contains("PHYSICS") or n.contains("MATHS") or n.contains("SLEEPING TEACHER"):
		return {"id": "teacher_maths", "tint": Color.WHITE, "scale": 1.0}
	if n.contains("RIVAL"):
		return {"id": "rival_bunty", "tint": Color.WHITE, "scale": 1.0}
	if kind == "teacher":
		return Looks.npc(absi(name.hash()), "teacher")
	var pool: Array = []
	for fnm in Sprites.frame_names("npc"):
		if str(fnm).begins_with("kid_"):
			pool.append(str(fnm))
	pool.sort()
	if pool.is_empty():
		return Looks.npc(absi(name.hash()), "kid")
	return {"id": "npc", "frame": pool[absi(name.hash()) % pool.size()], "tint": Color.WHITE, "scale": 1.0}


static func mob_id(ai: String) -> String:
	return {"patrol": "prefect", "loiter": "bully", "guard": "senior", "junior": "junior"}.get(ai, "bully")


# ================================================================ cached halftone
## Dot tile texture (10x10 px, staggered dots of radius r), drawn tiled. col rgb, alpha from coverage.
static func dot_tile(r: float, col := Color(0.1, 0.0, 0.03)) -> Texture2D:
	var key := "%.1f:%s" % [r, col.to_html()]
	if _tiles.has(key):
		return _tiles[key]
	var n := 12
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var best := 99.0
			for ctr in [Vector2(3, 3), Vector2(9, 9), Vector2(-3, 9), Vector2(15, 9), Vector2(3, -3), Vector2(9, 15), Vector2(3, 15), Vector2(-3, 3)]:
				best = minf(best, Vector2(x + 0.5, y + 0.5).distance_to(ctr))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(r - best + 0.5, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_tiles[key] = t
	return t


## Cached halftone fill: tiled dot texture with radius from density k (0..1). Replaces Ink.halftone for big areas.
static func halftone(c: CanvasItem, rect: Rect2, col: Color, k: float) -> void:
	var t := dot_tile(clampf(k, 0.0, 1.0) * 4.6 + 0.3, Color(col.r, col.g, col.b))
	c.draw_texture_rect(t, rect, true, Color(1, 1, 1, col.a))


## Fear zone: desaturated indigo-black darkness over [x0, x1) with a soft red halftone gradient at the lit boundary x1.
## The darkness is a multiply-ish dark wash (alpha < 1) so props and the painting stay faintly readable; characters get a red rim in wdraw.
static func fear_dark(c: CanvasItem, x0: float, x1: float, t: float) -> void:
	if x1 <= x0:
		return
	var band := 90.0
	var solid_end := x1 - band
	if solid_end > x0:
		c.draw_rect(Rect2(x0, -10, solid_end - x0, 380), Color(0.04, 0.04, 0.12, 0.74))
	for k in 9:  # soft stepped gradient toward the lit edge
		var bx := x1 - band + k * (band / 9.0)
		var bw := band / 9.0 + 0.5
		if bx + bw < x0:
			continue
		if bx < x0:
			bw -= x0 - bx
			bx = x0
		var u := 1.0 - float(k) / 8.0
		c.draw_rect(Rect2(bx, -10, bw, 380), Color(0.04, 0.04, 0.12, 0.74 * u))
		c.draw_texture_rect(dot_tile(0.5 + u * 2.6, Color(0.55, 0.05, 0.1)), Rect2(bx, -10, bw, 380), true, Color(1, 1, 1, 0.22 + 0.3 * (1.0 - u)))
	c.draw_rect(Rect2(x1 - 2, -10, 2, 380), Color(1, 0.25, 0.2, 0.35 + 0.15 * sin(t * 8.0)))


## Paper label strip with ink outline (world labels, toasts). align centre at p.
static func strip(c: CanvasItem, p: Vector2, text: String, size := 8.0, fill := Ink.PAPER, tc := Ink.INK, rot := 0.0, alpha := 1.0) -> void:
	var w := Ink.text_w(text, size, "label") + 12.0
	var h := size + 7.0
	var xf := Transform2D(rot, p)
	var pts := PackedVector2Array([xf * Vector2(-w / 2, -h / 2 + 1), xf * Vector2(w / 2, -h / 2), xf * Vector2(w / 2 - 1, h / 2), xf * Vector2(-w / 2 + 1, h / 2 - 1)])
	Ink.poly(c, pts, fill, 1.4, Color(Ink.INK, alpha))  # a fading strip left an empty black box behind
	Ink.letter(c, p + Vector2(0, size * 0.36).rotated(rot), text, size, tc, {"kind": "label", "align": 1, "rot": rot})


## Animated fx sheet frame (assets/fx/<name>_<1..8>.png) on twos (12 fps). Centered at p, `size` tall.
static func fx(c: CanvasItem, name: String, p: Vector2, size: float, age: float, col := Color.WHITE) -> void:
	var i := clampi(int(age * 12.0), 0, 7) + 1
	var t := Sprites.image("res://assets/fx/%s_%d.png" % [name, i])
	if t == null:
		return
	var s := t.get_size()
	var w := size * s.x / s.y
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.draw_texture_rect(t, Rect2(p.x - w / 2, p.y - size / 2, w, size), false, col)


static func heart(c: CanvasItem, p: Vector2, r: float, col := Color("ff4f8a")) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(p + Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * r / 16.0)
	Ink.poly(c, pts, col, 1.2)


## Contact-sheet thumbnails (one 3200x2192 JPG, 5 columns x 8 rows, files in sorted order): a cheap "painting of the room" for the map etc.
const CONTACT := ["assembly_a", "assembly_b", "banyan_a", "banyan_b", "bike_shed_a", "bike_shed_b", "canteen_a", "canteen_b", "chem_lab_a", "chem_lab_b",
	"classroom_a", "classroom_b", "cooler_a", "corridor_11_a", "corridor_11_b", "corridor_a", "corridor_b", "exam_hall_a", "exam_hall_b", "gate_a",
	"gate_b", "kitchen_a", "library_a", "library_b", "physics_lab_a", "physics_lab_b", "principal_office_a", "principal_office_b", "roots_a", "sports_room_a",
	"sports_room_b", "staff_room_a", "staff_room_b", "stairwell_a", "store_room_a", "store_room_b", "terrace_a", "terrace_b", "vent_a"]


static func thumb(c: CanvasItem, r: Rect2, panel: String, col := Color.WHITE) -> void:
	var tex := Sprites.image("res://assets/rooms/contact_rooms.jpg")
	var i := CONTACT.find(panel)
	if tex == null or i < 0:
		return
	var ts := tex.get_size()
	var cw := ts.x / 5.0
	var ch := ts.y / 8.0
	var src := Rect2((i % 5) * cw + cw * 0.03, (i / 5) * ch + ch * 0.07, cw * 0.94, ch * 0.9)
	if Sprites.headless():
		src = Rect2(0, 0, 1, 1)
	c.draw_texture_rect_region(tex, r, src, col)


static func first_panel(rid: String) -> String:
	return str(PANELS.get(rid, ["corridor_a"])[0])
