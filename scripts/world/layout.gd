extends RefCounted
## SCHOOL MODE world graph + per-room additions (platforms, gates, pits, benches, enemy AI). Rooms' base content lives in rooms.gd.
## CONN: [roomA, xA, roomB, xB, kind, labelA, labelB, opts]  -> two-way links. kind: door | stair | hatch | secret | gate.
## opts: act (min act), gate (flag id that must be set), say (locked text).
## Gates (EXTRA[room].gates): {id, type, x, y?, skill, reward, ...}. Types: measure outburst timed pit drone bribe weak cupboard flick lock erase.

const ALWAYS := ["roots", "gate", "reception", "corridor_6a", "corridor_11", "canteen", "class_11a"]
const SKILLS := {"measure": "hero", "outburst": "rage", "sprint": "sports", "drone": "tech", "bribe": "tycoon", "belly": "tycoon", "flick": "pen", "erase": "duster"}
const SKILL_NAMES := {"hero": "MEASURE", "rage": "OUTBURST", "sports": "SPRINT", "tech": "DRONE", "tycoon": "BRIBE / BELLY", "pen": "FLICK", "duster": "ERASE"}

const CONN := [
	["gate", 1420, "reception", 60, "door", "RECEPTION", "MAIN GATE", {}],
	["reception", 1250, "corridor_6a", 40, "door", "6-A CORRIDOR", "RECEPTION", {}],
	["reception", 1100, "principal_office", 60, "door", "PRINCIPAL'S OFFICE", "RECEPTION", {"act": 5, "say": "LOCKED. THE DOOR IS WARM. COME BACK IN ACT 5."}],
	["corridor_6a", 640, "cooler", 60, "door", "WATER COOLER", "CORRIDOR", {"say": "THE COOLER QUEUE IS CLOSED. (NOBODY KNOWS WHY. THE QUEUE KNOWS.)"}],
	["corridor_6a", 1220, "canteen", 60, "door", "CANTEEN", "CORRIDOR", {}],
	["corridor_6a", 1850, "sports_room", 60, "door", "SPORTS ROOM", "CORRIDOR", {"say": "THE SPORTS ROOM IS LOCKED. PT SIR HAS THE KEY. PT SIR HAS A WHISTLE FOR EVERYTHING."}],
	["corridor_6a", 2260, "bike_shed", 60, "door", "BACK DOOR: BIKE SHED", "CORRIDOR", {"say": "THE BACK DOOR IS CHAINED. A SENIOR SITS ON THE CHAIN. HE IS NOT A KEY."}],
	["corridor_6a", 2540, "corridor_11", 60, "stair", "STAIR A: UP", "STAIR A: DOWN", {}],
	["corridor_11", 300, "class_11a", 60, "door", "CLASS 11-A", "CORRIDOR", {}],
	["corridor_11", 700, "chem_lab", 60, "door", "CHEM LAB", "CORRIDOR", {"say": "CHEM LAB: LOCKED. 'GOGGLES REQUIRED.' (YOU HAVE NEVER OWNED GOGGLES.)"}],
	["corridor_11", 1100, "physics_lab", 60, "door", "PHYSICS LAB", "CORRIDOR", {"say": "PHYSICS LAB: LOCKED. EVERY ACTION HAS AN EQUAL AND OPPOSITE LOCK."}],
	["corridor_11", 1500, "staff_room", 60, "door", "STAFF ROOM", "CORRIDOR", {"say": "STAFF ROOM: LOCKED FROM INSIDE. (THEY ARE HAVING TEA. THEY WILL NOT BE DISTURBED.)"}],
	["corridor_11", 1850, "library", 60, "door", "LIBRARY", "CORRIDOR", {"say": "LIBRARY: CLOSED. SHHH. (THE DOOR ITSELF SAID IT.)"}],
	["corridor_11", 2150, "exam_hall", 60, "door", "EXAM HALL", "CORRIDOR", {"say": "EXAM HALL: SEALED. 'SILENCE. EXAM IN PROGRESS.' (SINCE 1923.)"}],
	["corridor_11", 2420, "assembly", 60, "stair", "STAIR B: UP TO THE TERRACE", "STAIR B: DOWN", {"say": "THE TERRACE DOOR IS BOLTED FROM OUTSIDE. SOMEONE HAS TO WIN SOMETHING FIRST."}],
	["assembly", 1440, "tanks", 60, "door", "WATER TANKS", "ASSEMBLY GROUND", {"say": "THE TANK LADDER IS GREASED. THE SCHOOL DOES NOT WANT YOU UP THERE YET."}],
	["tanks", 1840, "banyan", 60, "door", "THE BANYAN", "WATER TANKS", {"say": "A ROPE BARRIER: 'SACRED. DO NOT ENTER.' THE BARRIER IS MADE OF TENDERNESS."}],
	["canteen", 1000, "store_room", 60, "hatch", "KITCHEN HATCH (DOWN)", "LADDER UP", {"gate": "g_hatch", "say": "A FLOOR HATCH IN THE KITCHEN. IT IS BOLTED, RUSTED AND VERY SMUG."}],
	["library", 1000, "roots", 60, "secret", "SLIDING SHELF PASSAGE", "SHELF: BACK TO LIBRARY", {"gate": "g_shelf", "hidden": true}],
	["roots", 920, "banyan", 330, "stair", "UP TO THE BANYAN", "DOWN: THE ROOTS", {}],
]

## map nodes (x,y in 640x360 map space) per room; floor rows
const MAP_POS := {
	"assembly": Vector2(180, 58), "tanks": Vector2(320, 58), "banyan": Vector2(460, 58), "roots": Vector2(540, 70),
	"class_11a": Vector2(70, 118), "chem_lab": Vector2(150, 118), "physics_lab": Vector2(230, 118), "corridor_11": Vector2(330, 118),
	"staff_room": Vector2(420, 118), "library": Vector2(500, 118), "exam_hall": Vector2(580, 118),
	"gate": Vector2(70, 178), "reception": Vector2(160, 178), "corridor_6a": Vector2(260, 178), "canteen": Vector2(370, 178),
	"cooler": Vector2(260, 238), "sports_room": Vector2(350, 238), "bike_shed": Vector2(440, 238), "principal_office": Vector2(160, 238),
	"store_room": Vector2(370, 280),
}
const STAIRWELLS := {"gate": 80, "corridor_6a": 2480, "corridor_11": 120, "assembly": 100}  ## fast-travel spots (x)

const ENEMY_AI := {
	"mob_gate": "junior", "mob_reception": "patrol", "mob_6a_1": "loiter", "mob_6a_2": "patrol", "mob_6a_3": "guard",
	"mob_canteen": "loiter", "mob_class": "patrol", "mob_chem": "patrol", "mob_physics": "loiter", "mob_exam": "patrol",
	"mob_assembly": "guard", "mob_tanks": "loiter", "mob_library": "patrol", "mob_sports": "loiter", "mob_store": "guard", "mob_banyan": "guard",
}

## Per-room additions. plats: Rect2 one-way ledges. lockers: replaces rooms.gd lockers. mobs: replaces. npcs_add: appended.
const EXTRA := {
	"gate": {"plats": [Rect2(140, 268, 110, 7), Rect2(1000, 250, 120, 7), Rect2(1250, 268, 90, 7)],
		"gates": [{"id": "gt_shoe", "type": "measure", "x": 860, "y": 270, "reward": "junk:4", "text": ["CHALK OUTLINE VISION: a message scratched under the shoe rack.", "'IF YOU CAN READ THIS, YOU ARE MEASURING. GOOD. - A.'", "(NEEL's old stash is wedged underneath: +4 JUNK.)"]}]},
	"reception": {"plats": [Rect2(300, 262, 110, 7), Rect2(800, 258, 110, 7), Rect2(480, 232, 90, 7)],
		"gates": [{"id": "gr_stash", "type": "measure", "x": 520, "y": 216, "reward": "coins:12", "text": ["A faint chalk outline on the wall, shaped like a coin bag.", "'DUSTBIN COINS. TRUST ME. - A.' (There is no dustbin. There are 12 coins.)"]}],
		"npcs_add": [{"x": 1000, "name": "VISITOR BENCH", "kind": "bench", "act": "save", "say": ["SAVED. THE BENCH HAS HOSTED PARENTS FOR 30 YEARS. IT HAS SEEN THINGS."]}]},
	"corridor_6a": {"plats": [Rect2(300, 262, 100, 7), Rect2(900, 262, 110, 7), Rect2(1390, 250, 110, 7), Rect2(1980, 262, 100, 7)],
		"npcs_add": [{"x": 1450, "name": "CORRIDOR BENCH", "kind": "bench", "act": "save", "say": ["SAVED. THE BENCH REMEMBERS EVERY KID WHO WAITED OUTSIDE THE PRINCIPAL'S ROOM."]}]},
	"canteen": {"plats": [Rect2(200, 268, 110, 7), Rect2(560, 262, 110, 7), Rect2(760, 236, 90, 7)],
		"gates": [{"id": "g_hatch", "type": "weak", "x": 1000, "w": 70, "reward": "", "label": "KITCHEN HATCH", "unlock_room": "store_room",
			"text": ["THUD. THE RUSTED HATCH CAVES IN. GOLU DID NOT LET GO OF HIS SAMOSA THROUGHOUT.", "A LADDER DOWN. THE SMELL OF OLD CURSE AND OLDER OIL."]}],
		"npcs_add": [{"x": 940, "name": "KITCHEN BENCH", "kind": "bench", "act": "save", "say": ["SAVED. THE KITCHEN AUNTY LOOKS AT YOU. SHE KNOWS YOU TOOK TWO SAMOSAS."]}]},
	"cooler": {"plats": [Rect2(300, 262, 100, 7), Rect2(760, 250, 110, 7)],
		"gates": [{"id": "gc_lock", "type": "lock", "x": 190, "reward": "coins:9", "label": "TEACHER'S WATER LOCKER", "text": ["INSIDE: A WATER BOTTLE WITH 'DO NOT DRINK' IN 3 HANDWRITINGS.", "AND 9 COINS. THE COINS ARE LABELLED 'EMERGENCY SAMOSA FUND'."]}]},
	"sports_room": {"plats": [Rect2(360, 262, 100, 7), Rect2(700, 258, 120, 7)],
		"gates": [{"id": "gs_wall", "type": "outburst", "x": 1080, "reward": "coins:20", "label": "CRACKED WALL", "text": ["BOOM. BEHIND THE WALL: PT SIR'S SECRET CHOCOLATE STASH.", "+20 COINS (HE SELLS THEM TO JUNIORS AT A MARKUP)."]}]},
	"bike_shed": {"plats": [Rect2(250, 268, 120, 7), Rect2(560, 262, 90, 7)], "lockers": [[200, "junk"], [380, "coins"]],
		"gates": [{"id": "gb_pit", "type": "pit", "x": 700, "w": 220, "reward": "coins:25", "rx": 950, "label": "BIKE-CHAIN GAP", "text": ["YOU CLEAR THE GAP LIKE A SCOOTER OFF A SPEED BREAKER.", "A STASH OF BUS FARE: +25 COINS. THE BUS NEVER CAME."]}]},
	"corridor_11": {"plats": [Rect2(250, 260, 110, 7), Rect2(980, 258, 110, 7), Rect2(1400, 250, 110, 7), Rect2(1650, 260, 110, 7), Rect2(2000, 258, 100, 7)],
		"lockers": [[200, "coins"], [900, "food"], [1700, "junk"]],
		"mobs": [{"x": 800, "id": "m1", "fight": "mob_class"}, {"x": 2000, "id": "m2", "fight": "mob_6a_3"}],
		"gates": [
			{"id": "g11_cctv", "type": "drone", "x": 1310, "y": 78, "reward": "junk:8", "label": "CCTV CAMERA", "kind": "cctv", "text": ["NEEL'S DRONE HACKS THE CAMERA. THE FEED NOW SHOWS A LOOP OF A VERY STILL PEON.", "BEHIND THE CEILING PANEL: +8 JUNK."]},
			{"id": "g11_lock", "type": "lock", "x": 1560, "reward": "coins:12", "label": "STAFF LOCKER", "text": ["CLICK. THE STAFF LOCKER OPENS. INSIDE: BISCUIT CRUMBS AND 12 COINS.", "THE COINS HAVE BITE MARKS."]}],
		"npcs_add": [{"x": 500, "name": "CORRIDOR BENCH", "kind": "bench", "act": "save", "say": ["SAVED. THE FIRST-FLOOR BENCH IS WARMER. IT IS NEAR THE STAFF ROOM. THE WARMTH IS SUSPICIOUS."]},
			{"x": 1300, "name": "JUNKWALA", "kind": "shop", "act": "shop", "say": ["JUNK."]},
			{"x": 850, "name": "ROLL-NUMBER BOARD", "kind": "sign", "say": ["ROLL NO. 21 IS CIRCLED IN RED PEN. ON THE SIDE: 'DOES THIS KID EVEN EXIST?'", "(HE EXISTS. HE IS JUST QUIET.)"]}]},
	"class_11a": {"plats": [Rect2(380, 268, 100, 7), Rect2(740, 268, 90, 7), Rect2(1060, 250, 100, 7)],
		"gates": [
			{"id": "g_crack", "type": "measure", "x": 820, "y": 220, "reward": "junk:3", "text": ["A HAIRLINE CRACK, HIDDEN BEHIND THE NOTICE BOARD, GLOWS IN CHALK.", "INSIDE: A FOLDED NOTE FROM 1923: 'THE BOARD IS ALWAYS GREENER ON THE OTHER SIDE.' +3 JUNK."]},
			{"id": "g_board", "type": "erase", "x": 960, "y": 200, "reward": "coins:6", "label": "BLACKBOARD", "solid": false, "text": ["THE DUSTER WIPES. UNDER THE LINE 'DO NOT FIGHT IN CORRIDOR', OLDER CHALK APPEARS:", "'DO NOT BE LATE FOR YOUR OWN EXAM. - D.' (DRONA. THE HANDWRITING IS ELEGANT AND ANGRY.) +6 COINS in the dust."]}]},
	"chem_lab": {"plats": [Rect2(240, 266, 100, 7), Rect2(560, 262, 110, 7), Rect2(780, 244, 100, 7), Rect2(1020, 262, 110, 7), Rect2(1330, 258, 100, 7)],
		"gates": [
			{"id": "gl_switch", "type": "drone", "x": 1180, "y": 90, "reward": "junk:10", "label": "VENT SWITCH", "kind": "switch", "text": ["THE DRONE BUMPS THE SWITCH. A CEILING VENT DROPS A BAG OF JUNK.", "+10 JUNK. NEEL CALLS IT 'SALVAGE'."]},
			{"id": "gl_cup", "type": "cupboard", "x": 1370, "reward": "coins:10", "label": "STORAGE CUPBOARD", "text": ["GOLU SHOULDERS THE CUPBOARD. IT FALLS OVER WITH THE DIGNITY OF A TEACHER.", "A COIN JAR BEHIND IT: +10 COINS."]}]},
	"physics_lab": {"plats": [Rect2(240, 266, 100, 7), Rect2(480, 258, 100, 7), Rect2(1000, 262, 110, 7), Rect2(1270, 258, 100, 7)],
		"gates": [{"id": "gp_shutter", "type": "outburst", "x": 1480, "reward": "junk:6", "label": "JAMMED SHUTTER", "text": ["KABIR YELLS AT THE SHUTTER UNTIL IT GIVES UP.", "BEHIND IT: GRAVITY DEPARTMENT'S SECRET STASH. +6 JUNK AND A NOTE: 'IT IS JUST A THEORY'."]}]},
	"staff_room": {"plats": [Rect2(120, 268, 100, 7), Rect2(430, 262, 100, 7), Rect2(820, 250, 100, 7)],
		"gates": [
			{"id": "gt_floor", "type": "weak", "x": 700, "w": 60, "reward": "coins:14", "label": "WEAK FLOORBOARDS", "text": ["GOLU LANDS LIKE A FRIDGE. THE FLOOR GIVES. FACULTY CASH TIN: +14 COINS.", "(THE TIN SAYS 'TEACHERS DAY GIFT FUND'. IT IS BEING ADOPTED.)"]},
			{"id": "gt_cctv", "type": "drone", "x": 900, "y": 70, "reward": "item:samosa", "label": "CCTV CAMERA", "kind": "cctv", "text": ["HACKED. THE STAFF ROOM FEED NOW SHOWS TEACHERS 'WORKING'.", "THE BISCUIT TIN OPENS: ONE SAMOSA (SPECIAL TEACHERS' EDITION)."]}]},
	"exam_hall": {"plats": [Rect2(300, 262, 110, 7), Rect2(560, 252, 100, 7), Rect2(800, 262, 110, 7)],
		"mobs": [{"x": 560, "id": "m1", "fight": "mob_exam"}],
		"gates": [{"id": "ge_shutter", "type": "timed", "x": 1050, "plate": 240, "t": 2.6, "reward": "coins:15", "label": "EXAM SHUTTER", "text": ["YOU HIT THE SHUTTER A SECOND BEFORE IT SLAMS. THE BELL RINGS. NO ONE CLAPS.", "BEYOND IT: THE REPORT CARD 'ABSENT BUT PRESENT' AND +15 COINS IN AN ENVELOPE."]}]},
	"library": {"plats": [Rect2(260, 262, 110, 7), Rect2(560, 250, 100, 7), Rect2(1180, 262, 110, 7)],
		"gates": [{"id": "g_shelf", "type": "measure", "x": 1000, "y": 200, "reward": "", "label": "SLIDING SHELF", "text": ["CHALK VISION: A FINGER-SIZED SMUDGE ON ONE SPINE. 'DRONACHARYA: A BIOGRAPHY (VOL. 0)'.", "YOU PULL IT. THE BACK SHELF SLIDES. A PASSAGE, SMELLING OF ROOTS."]}]},
	"store_room": {"plats": [Rect2(200, 264, 100, 7), Rect2(420, 244, 100, 7), Rect2(980, 262, 100, 7)],
		"gates": [{"id": "gst_seal", "type": "erase", "x": 1020, "y": 220, "reward": "coins:18", "label": "CHALK SEAL", "solid": true, "text": ["THE DUSTER WIPES THE SEAL AWAY. THE RUNES SIGH.", "BEHIND IT: A DRAWER OF UNCLAIMED LOST-AND-FOUND. +18 COINS."]}]},
	"assembly": {"plats": [Rect2(520, 268, 110, 7), Rect2(900, 258, 100, 7), Rect2(1180, 250, 120, 7)],
		"gates": [{"id": "ga_erase", "type": "erase", "x": 1260, "y": 214, "reward": "junk:5", "label": "CHALK MARK", "solid": false, "text": ["THE DUSTER WIPES THE FLAGPOLE'S CHALK WARNING.", "UNDER IT, OLDER: 'EVERY MORNING HE STOOD HERE IN THE LAST ROW. THEN HE STOPPED.' +5 JUNK."]}],
		"npcs_add": [{"x": 150, "name": "TERRACE BENCH", "kind": "bench", "act": "save", "say": ["SAVED. FROM HERE YOU CAN SEE THE WHOLE SCHOOL. IT LOOKS SMALLER. LIKE A QUESTION PAPER AFTER THE EXAM."]}]},
	"tanks": {"plats": [],
		"gates": [
			{"id": "gk_pit", "type": "pit", "x": 780, "w": 210, "reward": "coins:8", "rx": 1010, "label": "TANK-TOP GAP", "text": ["A CLEAN SPRINT ACROSS THE GAP. THE BADMINTON NETS CLAP IN THE WIND.", "+8 COINS FROM A SHUTTLECOCK TIN."]},
			{"id": "gk_flick", "type": "flick", "x": 1620, "y": 110, "reward": "coins:15", "label": "FAR SWITCH", "text": ["THWIP. THE PEN HITS THE SWITCH. A TANK LID POPS: +15 COINS.", "(PK: 'I DID NOT THROW A PEN. I SUBMITTED AN ANSWER.')"]}]},
	"banyan": {"plats": [Rect2(180, 268, 110, 7), Rect2(600, 250, 110, 7), Rect2(850, 262, 90, 7)],
		"gates": [
			{"id": "gy_guard", "type": "bribe", "x": 1050, "reward": "coins:10", "label": "BANYAN WARDEN", "text": ["THE PREFECT EATS THE SAMOSA WITH THE SOLEMNITY OF A MONK AND STEPS ASIDE.", "'I WAS NEVER HERE.' (HE IS IN THE SHOT. HE IS EATING.)"]},
			{"id": "gy_seal", "type": "erase", "x": 720, "y": 214, "reward": "junk:6", "label": "CHALK RING", "solid": false, "text": ["THE DUSTER SMUDGES THE CHALK RING AROUND THE SLEEPING MAT.", "A WORN SLATE UNDER THE MAT: 'DRONA TAUGHT HERE. STUDENTS: ONE. HE WAS LATE FOR ALL OF IT.' +6 JUNK."]}]},
	"principal_office": {"plats": [Rect2(300, 262, 110, 7), Rect2(700, 254, 100, 7)]},
}


# ================================================================ graph helpers
## The kit ids a roaming mob shows: the first (up to 3) members of its fight's team1, in order, so the corridor mob is who you fight.
static func mob_ids(cfg: Dictionary) -> Array:
	var out: Array = []
	for m in cfg.get("team1", []):
		out.append(str(m if m is String else m.get("kit", "junior")))
		if out.size() >= 3:
			break
	return out


static func room_extra(id: String) -> Dictionary:
	return EXTRA.get(id, {})


static func links_of(room: String) -> Array:
	var out: Array = []
	for c in CONN:
		if c[0] == room:
			out.append({"x": float(c[1]), "to": c[2], "tx": float(c[3]), "kind": c[4], "label": c[5], "opts": c[7], "from": room})
		if c[2] == room:
			out.append({"x": float(c[3]), "to": c[0], "tx": float(c[1]), "kind": c[4], "label": c[6], "opts": c[7], "from": room})
	return out


static func room_open(id: String) -> bool:
	return ALWAYS.has(id) or Game.state["rooms"].has(id) or Game.cli.has("allrooms") or Game.cli.has("room")


## Whether a link can currently be walked through (room unlocked, act, gate flag).
static func link_ok(l: Dictionary) -> bool:
	var o: Dictionary = l["opts"]
	if o.has("act") and int(Game.state.get("act", 0)) < int(o["act"]) and not Game.cli.has("allrooms"):
		return false
	if o.has("gate") and not Game.flag(str(o["gate"])):
		return false
	return room_open(str(l["to"]))


## BFS: returns the link to take from `from` to eventually reach `to` ({} if same room / no path).
static func next_link(from: String, to: String) -> Dictionary:
	if from == to:
		return {}
	var prev := {from: null}
	var q: Array = [from]
	while not q.is_empty():
		var r: String = q.pop_front()
		for l in links_of(r):
			if not link_ok(l) or prev.has(l["to"]):
				continue
			prev[l["to"]] = {"room": r, "link": l}
			if l["to"] == to:
				var cur: String = to
				while prev[cur]["room"] != from:
					cur = prev[cur]["room"]
				return prev[cur]["link"]
			q.append(l["to"])
	return {}


static func path_exists(from: String, to: String) -> bool:
	return from == to or not next_link(from, to).is_empty()


## First link in `room` that leads to `to` (any state) - used by the map.
static func neighbors(room: String) -> Array:
	var out: Array = []
	for l in links_of(room):
		out.append(l["to"])
	return out
