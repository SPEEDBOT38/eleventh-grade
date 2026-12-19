extends RefCounted
const InkD = preload("res://scripts/art/ink.gd")
## Big dialogue portraits drawn in code. Portrait.draw(canvas, who, x, feet_y, scale, t, mood).
## Also used by duo_select / title. `who` = char id or story speaker id.

const Art = preload("res://scripts/art/art.gd")

const LOOKS := {
	"hero": {"shirt": Color("dcdcd4"), "pants": Color("585c6a"), "hair": Color("2a2428"), "hair_style": "side", "fist": Art.GOLD},
	"rage": {"shirt": Color("e8dcc0"), "hair": Color("c0501a"), "hair_style": "spiky", "blazer": Color("5a2a1a"), "fist": Color("ffb060")},
	"sports": {"shirt": Color("f0e070"), "hair": Color("231a1a"), "badge": Color("ff4040"), "fist": Color("c68a5a")},
	"tech": {"shirt": Color("e8f0f0"), "hair": Color("2a2a3a"), "glasses": true, "hair_style": "side"},
	"tycoon": {"shirt": Color("ff9ac8"), "hair": Color("231a1a"), "wide": 1.35, "pants": Color("5a4a6a")},
	"pen": {"shirt": Color("e0d8f0"), "hair": Color("3a2a5a"), "hair_style": "side", "fist": Color("e8e0c0"), "glasses": true},
	"duster": {"shirt": Color("d8d0b8"), "hair": Color("8a8470"), "pants": Color("5a5648"), "hair_style": "flat"},
	"circuit": {"shirt": Color("7a9a6a"), "hair": Color("4a5a4a"), "hair_style": "bald", "wide": 1.3, "skin": Color("a8b898")},
	"bunty": {"shirt": Color("3a2a2a"), "hair": Color("231a1a"), "hair_style": "spiky", "blazer": Color("c02840")},
	"chintu": {"shirt": Color("c8d8f0"), "hair": Color("231a1a"), "wide": 1.25, "blazer": Color("2a4a9a")},
	"topper": {"shirt": Color("ffffff"), "hair": Color("1a1a1a"), "hair_style": "side", "glasses": true, "pants": Color("2a2a3a")},
	"monitor": {"shirt": Color("e8e8d0"), "hair": Color("231a1a"), "badge": Color("40a0ff"), "blazer": Color("2a6a3a")},
	"munna": {"shirt": Color("5a8ad0"), "hair": Color("231a1a"), "hair_style": "spiky", "wide": 1.2},
	"principal": {"shirt": Color("f0f0e8"), "hair": Color("c8c8c8"), "hair_style": "bald", "blazer": Color("4a4a58"), "pants": Color("2a2a30")},
	"mumma": {"shirt": Color("a02850"), "hair": Color("1a1214"), "hair_style": "side", "pants": Color("a02850")},
	"tycoon_mom": {"shirt": Color("ff7ab8"), "hair": Color("1a1214"), "hair_style": "side", "wide": 1.3, "pants": Color("ff7ab8")},
	"parent": {"shirt": Color("8a8aa0"), "hair": Color("3a3a3a"), "hair_style": "flat"},
	"bully": {"shirt": Color("3a3a48"), "hair": Color("1a1a1a"), "wide": 1.4, "blazer": Color("5a1a1a"), "hair_style": "bald"},
	"teacher_maths": {"shirt": Color("e0d8c0"), "hair": Color("b0b0b0"), "glasses": true, "hair_style": "side", "pants": Color("3a2a2a")},
	"teacher_pt": {"shirt": Color("d04030"), "hair": Color("231a1a"), "wide": 1.2, "pants": Color("2a2a2a")},
	"senior_lead": {"shirt": Color("e8e0d0"), "hair": Color("1a1a1a"), "hair_style": "spiky", "blazer": Color("5a1a1a"), "badge": Color("c0a040")},
	"senior_muscle": {"shirt": Color("3a3a48"), "hair": Color("1a1a1a"), "wide": 1.4, "blazer": Color("5a1a1a"), "hair_style": "bald"},
	"rival_twin_a": {"shirt": Color("e8d0f0"), "hair": Color("231a1a"), "hair_style": "spiky", "badge": Color("ff80c0")},
	"rival_twin_b": {"shirt": Color("d0e8f0"), "hair": Color("231a1a"), "hair_style": "side", "badge": Color("80c0ff")},
}

const NAME_OF := {
	"ashwatthama": "ASHWATTHAMA", "principal": "PRINCIPAL", "pa": "P.A. SYSTEM", "duster_spirit": "THE DUSTER",
	"mumma": "MUMMA", "tycoon_mom": "GOLU'S MOM", "bunty": "BUNTY", "chintu": "CHINTU", "topper": "TOPPER", "monitor": "MONITOR",
	"munna": "HUG-BHAI", "bully": "SENIOR", "teacher_maths": "MATHS MA'AM", "teacher_pt": "PT SIR", "rival_twin_a": "TWIN A", "rival_twin_b": "TWIN B", "narrator": "", "parent": "PARENT", "circuit": "CIRCUIT",
	"senior_lead": "VIKRAM", "senior_muscle": "BULLDOZER",  ## becomes BALWINDER once he says so (Game.state.names, set by the cutscene player)
}
const PLATE := {
	"ashwatthama": Color("ff8a2a"), "principal": Color("a0a0b8"), "pa": Color("c0c0c0"), "duster_spirit": Color("c8a860"),
	"mumma": Color("d04070"), "tycoon_mom": Color("ff7ab8"), "bunty": Color("ff3355"), "chintu": Color("4a7ae0"),
	"topper": Color("e0e0e0"), "monitor": Color("40c080"), "senior_lead": Color("c04040"), "senior_muscle": Color("8a5a3a"), "munna": Color("5a8ad0"), "narrator": Color("999999"), "parent": Color("8a8aa0"),
}


static func name_of(who: String) -> String:
	if Game.NAMES.has(who):
		return Game.NAMES[who]
	var ov: Dictionary = Game.state.get("names", {})
	if ov.has(who):
		return str(ov[who])
	return NAME_OF.get(who, who.replace("rival_", "").replace("_", " ").to_upper())


## Map any fighter kit id to a portrait look key.
static func look_key(kit: String) -> String:
	if LOOKS.has(kit) or kit in ["ashwatthama", "pa", "duster_spirit", "narrator"]:
		return kit
	var m := {"rival_bunty": "bunty", "rival_chintu": "chintu", "rival_topper": "topper", "rival_monitor": "monitor", "senior": "bully",
		"prefect": "monitor", "junior": "parent", "march_minion": "parent", "paper_plane": "parent", "dummy": "parent"}
	return m.get(kit, "parent")


static func color_of(who: String) -> Color:
	if Game.COLORS.has(who):
		return Game.COLORS[who]
	return PLATE.get(who, Color("aaaaaa"))


## Draw a speaker. feet_y = baseline (the text box hides the legs). mood: "" angry shock pain sad happy.
static func draw(c: CanvasItem, who: String, x: float, feet_y: float, s: float, t: float, mood := "", face := 1, dim := false) -> void:
	if dim:
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not Game.CHARS.has(who):
		who = look_key(who)
	match who:
		"ashwatthama":
			ash(c, x, 1.0, t)
		"pa":
			pa(c, x, t)
		"duster_spirit":
			duster(c, x, s, t, mood)
		"narrator":
			pass
		_:
			var look: Dictionary = LOOKS.get(who, LOOKS["parent"])
			var pose := "idle"
			var dy := 0.0
			match mood:
				"angry", "shock", "shout", "happy":
					pose = "attack"
				"pain":
					pose = "hit"
				"sad":
					dy = 5.0 * s / 4.5
			if mood == "angry" or mood == "shout":
				dy -= absf(sin(t * 18.0)) * 2.0
			var accent: Color = color_of(who)
			var o: Dictionary = look.duplicate()
			if who == "principal":
				s *= 1.05
			var a: Dictionary = Art.kid(c, Vector2(x, feet_y + dy), accent, face, pose, t, s, o)
			var h: Rect2 = a["head"]
			match who:
				"principal":
					c.draw_rect(Rect2(h.position.x + h.size.x * 0.12, h.position.y + h.size.y * 0.62, h.size.x * 0.76, h.size.y * 0.14), Art.OUTLINE)
					c.draw_rect(Rect2(h.position.x - 2, h.position.y + h.size.y * 0.1, h.size.x * 0.12, h.size.y * 0.4), Color("c8c8c8"))
					c.draw_rect(Rect2(h.end.x - h.size.x * 0.1, h.position.y + h.size.y * 0.1, h.size.x * 0.12, h.size.y * 0.4), Color("c8c8c8"))
				"mumma", "tycoon_mom":
					c.draw_rect(Rect2(h.position.x - h.size.x * 0.12, h.position.y, h.size.x * 0.16, h.size.y * 1.3), look["hair"])
					c.draw_rect(Rect2(h.end.x - h.size.x * 0.04, h.position.y, h.size.x * 0.16, h.size.y * 1.3), look["hair"])
					InkD.dot(c, h.position + Vector2(h.size.x * 0.5, h.size.y * 0.3), h.size.x * 0.05, Art.RED)
				"munna":
					var tr: Rect2 = a["torso"]
					Art.box(c, tr.position.x - 24 * s / 4.5, tr.position.y, 24 * s / 4.5, 8 * s / 4.5, look["shirt"])
					Art.box(c, tr.end.x, tr.position.y, 24 * s / 4.5, 8 * s / 4.5, look["shirt"])
				"duster":
					c.draw_rect(Rect2(h.position.x, h.position.y - 2, h.size.x, h.size.y * 0.22), Color("e8e8e0"))  # chalk-dusted hair
				"hero":
					var fx: Vector2 = a["fist"]
					InkD.dot(c, fx, 6.0 * s / 4.5 * (1.0 + 0.2 * sin(t * 9.0)), Color(1, 0.85, 0.3, 0.5))


static func duster(c: CanvasItem, x: float, s: float, t: float, mood: String) -> void:
	var k := s / 4.5
	var cy := 215.0 + sin(t * 2.0) * 4.0
	c.draw_set_transform(Vector2(x, cy), -0.12 + 0.05 * sin(t * 1.5), Vector2.ONE)
	Art.box(c, -60 * k, -34 * k, 120 * k, 68 * k, Color("c8a860"))   # wooden back
	Art.box(c, -60 * k, 8 * k, 120 * k, 26 * k, Color("6a6a64"))      # felt
	for i in 6:
		c.draw_rect(Rect2((-56 + i * 20) * k, 12 * k, 4 * k, 18 * k), Color("8a8a84"))
	Art.box(c, 30 * k, -6 * k, 70 * k, 14 * k, Color("e8e0c8"))       # taped handle
	for i in 3:
		c.draw_rect(Rect2((44 + i * 16) * k, -6 * k, 4 * k, 14 * k), Color("a89868"))
	# the eye
	var ex := -22.0 * k
	InkD.dot(c, Vector2(ex, -12 * k), 15 * k, Art.OUTLINE)
	InkD.dot(c, Vector2(ex, -12 * k), 13 * k, Color.WHITE)
	var look := Vector2(sin(t * 0.9) * 4.0, 1.5) * k
	if mood == "shock":
		look = Vector2.ZERO
	InkD.dot(c, Vector2(ex, -12 * k) + look, 6 * k, Art.OUTLINE)
	c.draw_rect(Rect2(ex - 14 * k, -28 * k, 28 * k, (6.0 if mood != "angry" else 9.0) * k), Art.OUTLINE)  # heavy lazy lid
	c.draw_set_transform(Vector2.ZERO)
	# chalk dust puffs
	for i in 4:
		var u := fmod(t * 0.5 + i * 0.25, 1.0)
		InkD.dot(c, Vector2(x - 50 + i * 30, cy + 40 - u * 60), 3.0 * (1.0 - u) + 1.0, Color(1, 1, 1, 0.6 * (1.0 - u)))


static func pa(c: CanvasItem, x: float, t: float) -> void:
	c.draw_rect(Rect2(x - 8, 120, 16, 70), Art.OUTLINE)
	c.draw_rect(Rect2(x - 6, 122, 12, 66), Color("707070"))
	var pts := PackedVector2Array([Vector2(x + 6, 150), Vector2(x + 70, 100), Vector2(x + 70, 200), Vector2(x + 6, 180)])
	c.draw_colored_polygon(pts, Color("c0c0c0"))
	c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Art.OUTLINE, 3.0)
	for i in 3:
		var u := fmod(t * 1.2 + i * 0.33, 1.0)
		c.draw_arc(Vector2(x + 70, 150), 10 + u * 50, -0.9, 0.9, 12, Color(1, 1, 0.6, 1.0 - u), 3.0)


## Ashwatthama bust. s ~ 1.0 fills the screen: 3m god, war paint, glowing forehead wound, peacock glow.
static func ash(c: CanvasItem, x: float, s: float, t: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var cy := 150.0
	var u := s * 0.85
	var o := Vector2(x, cy)
	# peacock halo
	for i in 19:
		var a := PI + float(i) / 18.0 * PI
		var d := Vector2.from_angle(a)
		var ln := (118.0 + 22.0 * sin(i * 1.7 + t * 1.3)) * u
		var p0 := o + d * 60.0 * u
		var p1 := o + d * ln
		var col: Color = [Color("20c0a0"), Color("2a9a4a"), Color("2a60d0")][i % 3]
		c.draw_line(p0, p1, Color(col, 0.55 + 0.25 * pulse), 7.0 * u)
		InkD.dot(c, p1, 8.0 * u, Art.OUTLINE)
		InkD.dot(c, p1, 6.5 * u, Color("ffd24a"))
		InkD.dot(c, p1, 3.5 * u, Color("2a60d0"))
	InkD.dot(c, o, (90.0 + 30.0 * pulse) * u, Color(1, 0.7, 0.2, 0.10 + 0.08 * pulse))
	# torso / armor
	var ty := cy + 52.0 * u
	c.draw_rect(Rect2(x - 150 * u, ty - 2, 300 * u, 400), Art.OUTLINE)
	c.draw_rect(Rect2(x - 148 * u, ty, 296 * u, 400), Color("6a3e28"))
	# shredded uniform (white shirt remnants + tie)
	for i in 4:
		var px := x - 60 * u + i * 34 * u
		c.draw_colored_polygon(PackedVector2Array([Vector2(px, ty + 4), Vector2(px + 20 * u, ty + 4), Vector2(px + 10 * u + sin(t * 2.0 + i) * 3.0, ty + 70 * u)]), Color("e8e4d8"))
	c.draw_rect(Rect2(x - 4 * u, ty + 6, 8 * u, 60 * u), Color("b02020"))
	# gold armor pauldrons
	for sgn in [-1, 1]:
		var sx: float = x + sgn * 92.0 * u
		InkD.dot(c, Vector2(sx, ty + 10 * u), 34.0 * u, Art.OUTLINE)
		InkD.dot(c, Vector2(sx, ty + 10 * u), 31.0 * u, Color("d4a030"))
		c.draw_arc(Vector2(sx, ty + 10 * u), 22.0 * u, 0, TAU, 16, Color("fff0a0"), 2.0)
	# neck + head
	c.draw_rect(Rect2(x - 22 * u, cy + 30 * u, 44 * u, 30 * u), Color("5a3220"))
	c.draw_rect(Rect2(x - 52 * u, cy - 62 * u, 104 * u, 108 * u).grow(2), Art.OUTLINE)
	c.draw_rect(Rect2(x - 52 * u, cy - 62 * u, 104 * u, 108 * u), Color("7a4a30"))
	# hair: dark mass + topknot
	c.draw_rect(Rect2(x - 56 * u, cy - 76 * u, 112 * u, 36 * u), Color("140e10"))
	c.draw_rect(Rect2(x - 56 * u, cy - 76 * u, 14 * u, 90 * u), Color("140e10"))
	c.draw_rect(Rect2(x + 42 * u, cy - 76 * u, 14 * u, 90 * u), Color("140e10"))
	InkD.dot(c, Vector2(x, cy - 90 * u), 16 * u, Color("140e10"))
	# war paint: stripes
	for sgn in [-1, 1]:
		for i in 3:
			c.draw_rect(Rect2(x + sgn * (26 + i * 8) * u - 2 * u, cy + 8 * u, 4 * u, 28 * u), Color("f0f0e8"))
	c.draw_rect(Rect2(x - 52 * u, cy - 10 * u, 104 * u, 8 * u), Color("c02828"))
	# eyes (white glow)
	for sgn in [-1, 1]:
		c.draw_rect(Rect2(x + sgn * 24 * u - 11 * u, cy - 24 * u, 22 * u, 8 * u), Art.OUTLINE)
		c.draw_rect(Rect2(x + sgn * 24 * u - 9 * u, cy - 23 * u, 18 * u, 5 * u), Color(1, 1, 0.85, 0.85 + 0.15 * pulse))
	c.draw_rect(Rect2(x - 20 * u, cy + 30 * u, 40 * u, 5 * u), Art.OUTLINE)  # stern mouth
	# FOREHEAD WOUND
	InkD.dot(c, Vector2(x, cy - 44 * u), (16.0 + 8.0 * pulse) * u, Color(1, 0.75, 0.25, 0.30))
	c.draw_colored_polygon(PackedVector2Array([Vector2(x, cy - 62 * u), Vector2(x + 7 * u, cy - 44 * u), Vector2(x, cy - 24 * u), Vector2(x - 7 * u, cy - 44 * u)]), Color(1.0, 0.45 + 0.4 * pulse, 0.1))
	c.draw_line(Vector2(x, cy - 24 * u), Vector2(x, cy - 4 * u + sin(t * 2.0) * 2.0), Color("c02020"), 2.0)


## Simple name plate.
static func plate(c: CanvasItem, who: String, pos: Vector2) -> void:
	var n := name_of(who)
	if n == "":
		return
	var w := Art.text_width(n, 8) + 16
	Art.box(c, pos.x, pos.y, w, 13, color_of(who))
	Art.text(c, Vector2(pos.x + 8, pos.y + 10), n, 8, Art.OUTLINE, 0, 0)
