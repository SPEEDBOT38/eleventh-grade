extends RefCounted
## Looks = which sprite folder (+ tint/scale) a Rig draws. `const Looks = preload("res://scripts/art/looks.gd")`.
## look: {"id": dir under assets/chars, "tint": Color, "scale": float, "frame": optional single-frame name}

const Sprites = preload("res://scripts/art/sprites.gd")
const ACCENT_IDS := ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster", "circuit"]  # == Game.COLORS keys
const ALIASES := {"rival_twin_b": {"id": "rival_twin_a", "tint": Color("c9b8ff")}}
const PILOT := "_pilot"


static func known_ids() -> Array:
	var out: Array = []
	for d in DirAccess.get_directories_at("res://assets/chars"):
		out.append(d)
	for a in ALIASES:
		out.append(a)
	return out


## Unknown/not-yet-generated ids fall back to the _pilot character (lightly tinted) so something always draws.
static func get_look(id) -> Dictionary:
	if id is Dictionary:
		var l: Dictionary = id.duplicate()
		for k in ["tint", "scale"]:
			if not l.has(k):
				l[k] = Color.WHITE if k == "tint" else 1.0
		return l
	var sid := str(id)
	var look := {"id": sid, "tint": Color.WHITE, "scale": 1.0}
	if ALIASES.has(sid):
		look.merge(ALIASES[sid], true)
	if not Sprites.has_char(look["id"]) and Sprites.has_char(PILOT):
		look["tint"] = Color.WHITE.lerp(_col_of(sid), 0.35)
		look["id"] = PILOT
	return look


static func _col_of(id: String) -> Color:
	var cols = Engine.get_main_loop().root.get_node_or_null("Game")
	if cols != null and cols.COLORS.has(id):
		return cols.COLORS[id]
	return Color.from_hsv(float(id.hash() % 360) / 360.0, 0.5, 1.0)


static func _pick(prefixes: Array, seed: int) -> String:
	var names: Array = Sprites.frame_names("npc")
	names.sort()
	var pool: Array = []
	for n in names:
		for p in prefixes:
			if str(n).begins_with(p):
				pool.append(n)
				break
	if pool.is_empty():
		return ""
	return pool[absi(seed * 2654435761 % 1000003) % pool.size()]


## kinds: kid junior girl senior prefect teacher parent staff. Single-frame look.
static func npc(seed: int, kind := "kid") -> Dictionary:
	var prefixes: Array = ["kid_a", "kid_b"]
	var sc := 1.0
	match kind:
		"junior": sc = 0.8
		"girl": prefixes = ["kid_b"]
		"senior": prefixes = ["kid_a"]; sc = 1.08
		"prefect": prefixes = ["kid_b"]; sc = 1.04
		"teacher", "staff": prefixes = ["staff_"]; sc = 1.1
		"parent": prefixes = ["parent_"]; sc = 1.15
	var fr := _pick(prefixes, seed)
	if fr == "":  # no npc art yet: tinted pilot stand-in
		return {"id": PILOT if Sprites.has_char(PILOT) else "npc", "tint": Color.from_hsv(fmod(absf(seed) * 0.137, 1.0), 0.45, 1.0), "scale": sc}
	return {"id": "npc", "frame": fr, "tint": Color.WHITE, "scale": sc}


## Nearest of the Game.COLORS accents within tolerance -> character id, else "".
static func for_color(col: Color) -> String:
	var g = Engine.get_main_loop().root.get_node_or_null("Game")
	if g == null:
		return ""
	var best := ""
	var bd := 0.08  # squared RGB distance tolerance
	for id in g.COLORS:
		var c: Color = g.COLORS[id]
		var d := (c.r - col.r) * (c.r - col.r) + (c.g - col.g) * (c.g - col.g) + (c.b - col.b) * (c.b - col.b)
		if d < bd:
			bd = d
			best = id
	return best
