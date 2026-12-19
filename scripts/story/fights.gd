extends RefCounted
## Story fight configs (arena schema, see ARCHITECTURE.md). Boss fights live in bosses/boss_fights.gd, mob fights in world/mob_fights.gd.
## ai_level ramps with the act: tutorial 0 -> act1 .3-.4 -> act2 .5 -> act3 .55-.6 -> act4 .62-.74 -> act5 bosses .75-.8.
## music: rival fights battle2, staff / senior bosses boss (arena also picks battle2/boss/ashwatthama by itself when the key is absent).

const FIGHTS := {
	"tutorial": {
		"stage": "classroom", "team1": [
			{"kit": "dummy", "display_name": "DUMMY A", "max_hp": 700.0},
			{"kit": "dummy", "display_name": "DUMMY B", "max_hp": 700.0}],
		"hazards": ["tutorial"], "ai_level": 0.0, "time": 600, "intro": "PRACTICE PAPER: CLASS 11-A", "duo_unlocked": true,
		"win_text": "CLASS DISMISSED!", "lose_text": "SIT DOWN!", "music": "menu",
	},
	"act1_bunty": {
		"stage": "corridor", "team1": [{"kit": "rival_bunty", "rival_dmg": 1.0}, {"kit": "rival_chintu", "rival_dmg": 1.0}], "ai_level": 0.2, "time": 99,
		"intro": "KABIR'S EX-BEST-FRIEND: BUNTY & CHINTU", "win_text": "ROASTED!", "lose_text": "LUNCH BY THE BIN!", "music": "battle2",
	},
	"act1_prefects": {
		"stage": "corridor", "team1": [{"kit": "rival_topper", "rival_dmg": 0.9}, {"kit": "rival_monitor", "rival_dmg": 0.9}], "ai_level": 0.38, "time": 99,
		"intro": "THE LIST: TOPPER & MONITOR", "win_text": "STRUCK OFF THE LIST!", "lose_text": "NOT ON THE LIST!", "music": "battle2",
	},
	"pen_duel": {
		"stage": "physics_lab", "team1": ["pen", "prefect"], "ai_level": 0.68, "time": 99,
		"intro": "PK'S TRIAL: PEN DUEL", "win_text": "STATIONERY SURRENDERS!", "lose_text": "OUT OF INK!", "music": "battle",
	},
	"act3_staff": {
		"stage": "staff_room", "team1": [{"kit": "teacher_maths", "mob_hp": 2.2, "mob_dmg": 3.6}, {"kit": "teacher_pt", "mob_hp": 2.2, "mob_dmg": 3.6}], "ai_level": 0.8, "time": 99, "gaze": true,
		"intro": "STAFF ROOM: MATHS MA'AM & PT SIR", "win_text": "STAFF MEETING ADJOURNED!", "lose_text": "SEE ME AFTER CLASS!", "music": "boss",
	},
	# ---- Act 4: PTM rematches, parents watching (hazard "ptm": shame, Mumma-calls, Tycoon's mom cheers)
	"ptm_bunty": {
		"stage": "assembly", "team1": ["rival_bunty", "rival_chintu"], "ai_level": 0.5, "time": 99, "hazards": ["ptm", "chalk_rain"],
		"intro": "IF I WIN, HE'LL SEE ME.", "win_text": "RESPECT!", "lose_text": "THE PARENTS SIGH!", "music": "battle2",
		"spectators": [
			{"name": "BUNTY'S DAD", "color": Color("c02840"), "mood": "angry", "say": "BETA, TUNE KYA KIYA?"},
			{"name": "MUMMA", "color": Color("d04070"), "mood": "angry", "say": "KABIR!"},
			{"name": "CHINTU'S MOM", "color": Color("4a7ae0"), "mood": "angry", "say": "Hai Ram."},
			{"name": "UNCLE", "color": Color("6a8a4a"), "mood": "angry", "say": "In my time..."},
			{"name": "AUNTY", "color": Color("a0603a"), "mood": "angry", "say": "Shameful."}],
	},
	"ptm_topper": {
		"stage": "assembly", "team1": [{"kit": "rival_topper", "rival_dmg": 1.5}, {"kit": "rival_monitor", "rival_dmg": 1.5}], "ai_level": 0.55, "time": 99, "hazards": ["ptm", "rising_desks"],
		"intro": "PTM REMATCH: THE LIST", "win_text": "RESPECT!", "lose_text": "98 WAS THE PEAK!", "music": "battle2",
		"spectators": [
			{"name": "TOPPER'S DAD", "color": Color("707080"), "mood": "angry", "say": "98 IN 6TH CLASS."},
			{"name": "TOPPER'S MOM", "color": Color("8a7090"), "mood": "angry", "say": "(laminated folder)"},
			{"name": "MUMMA", "color": Color("d04070"), "mood": "angry", "say": "ADI, BETA."},
			{"name": "GOLU'S MOM", "color": Color("ff7ab8"), "mood": "cheer", "say": "PARATHAS!"},
			{"name": "AUNTY", "color": Color("a0603a"), "mood": "angry", "say": "Shocking."}],
	},
	"ptm_twins": {
		"stage": "assembly", "team1": ["rival_twin_a", "rival_twin_b"], "ai_level": 0.6, "time": 99, "hazards": ["ptm", "moving_walls"],
		"intro": "TWO BOYS, ONE NAME CARD.", "win_text": "WHO IS OLDER?", "lose_text": "IT WAS A TIE!", "music": "battle2",
		"spectators": [
			{"name": "TWINS' DAD", "color": Color("5a7a9a"), "mood": "angry", "say": "I WAS IN THE ROOM!"},
			{"name": "TWINS' MOM", "color": Color("9a5a7a"), "mood": "angry", "say": "TWO MINUTES!"},
			{"name": "MUMMA", "color": Color("d04070"), "mood": "angry", "say": "EAT FIRST."},
			{"name": "GOLU'S MOM", "color": Color("ff7ab8"), "mood": "cheer", "say": "GOLU! WIN!"},
			{"name": "UNCLE", "color": Color("6a8a4a"), "mood": "angry", "say": "Hmm."}],
	},
	"ptm_seniors": {
		"stage": "assembly", "team1": [{"kit": "senior_lead", "max_hp": 1650.0, "dmg_bonus": 0.9, "display_name": "VIKRAM"}, {"kit": "senior_muscle", "max_hp": 1650.0, "dmg_bonus": 0.9, "display_name": "BALWINDER"}], "ai_level": 0.68, "time": 99, "hazards": ["ptm", "pt_whistle"],
		"intro": "SIX YEARS. NOBODY CAME.", "win_text": "DISMISSED!", "lose_text": "REPEAT THE GRADE!", "music": "boss",
		"spectators": [
			{"name": "SENIOR'S DAD", "color": Color("5a3a3a"), "mood": "angry", "say": "SIX YEARS?!"},
			{"name": "MUMMA", "color": Color("d04070"), "mood": "angry", "say": "BEHAVE."},
			{"name": "GOLU'S MOM", "color": Color("ff7ab8"), "mood": "cheer", "say": "PARATHAS HOT!"},
			{"name": "AUNTY", "color": Color("a0603a"), "mood": "angry", "say": "Hmph."},
			{"name": "UNCLE", "color": Color("6a8a4a"), "mood": "angry", "say": "Disgraceful."}],
	},
}

## Free-play roster of CPU opponents: [{"id","name","team":[a,b],"stage"?}]
const RIVALS := [
	{"id": "bunty", "name": "BUNTY & CHINTU", "team": ["rival_bunty", "rival_chintu"]},
	{"id": "topper", "name": "TOPPER & MONITOR", "team": ["rival_topper", "rival_monitor"]},
	{"id": "twins", "name": "THE TWINS", "team": ["rival_twin_a", "rival_twin_b"]},
	{"id": "seniors", "name": "SENIOR BATCH", "team": ["senior", "bully"]},
	{"id": "teachers", "name": "MATHS MA'AM & PT SIR", "team": ["teacher_maths", "teacher_pt"], "stage": "staff_room"},
	{"id": "pen_prefect", "name": "PK & PREFECT", "team": ["pen", "prefect"]},
	{"id": "march", "name": "MARCH MINIONS", "team": ["march_minion", "march_minion"], "stage": "assembly"},
	{"id": "kids", "name": "JUNIOR & PAPER PLANE", "team": ["junior", "paper_plane"]},
]

## Everything pickable in free play (kit ids). First 7 = the seven.
const FREE_FIGHTERS := ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster", "circuit",
	"rival_bunty", "rival_chintu", "rival_topper", "rival_monitor", "rival_twin_a", "rival_twin_b",
	"senior", "bully", "prefect", "junior", "teacher_maths", "teacher_pt"]

const FREE_STAGES := ["classroom", "corridor", "chem_lab", "physics_lab", "staff_room", "exam_hall", "assembly", "terrace",
	"canteen", "bike_shed", "library", "store_room", "banyan", "principal_office", "sports_room", "gate"]
