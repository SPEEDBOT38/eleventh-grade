extends RefCounted
## The 21 report-card collectibles. Cards live in Game.state.cards (ids). Viewer is in map_screen.gd.

const LIST := [
	{"id": "topper_6th", "name": "NIKHIL 'RANK 1' VERMA", "power": "PEAKED IN 6TH GRADE",
		"story": "Topped the class in 6th. Has mentioned it every day since. The certificate is laminated and so is his personality.",
		"buff": "+6% damage in the first 10s of every fight."},
	{"id": "blamed", "name": "BUNTY PANDEY", "power": "GETS BLAMED FOR EVERYTHING",
		"story": "Window broke? Bunty. Chalk missing? Bunty. Ashwatthama woke up? Honestly, also Bunty.",
		"buff": "Enemies target your leader first. Partner takes -10% damage."},
	{"id": "proxy", "name": "ROLL NO. 34", "power": "ANSWERS 'PRESENT SIR' FOR 11 PEOPLE",
		"story": "Has a different voice for each of them. Nobody knows his real voice. Nobody knows his real name.",
		"buff": "Assist cooldown -0.5s."},
	{"id": "back_bench", "name": "TANMAY (LAST BENCH)", "power": "INVISIBLE AT THE BACK ROW",
		"story": "Teachers have looked directly at him and moved on. Attendance says 'present' without checking.",
		"buff": "First hit of every fight whiffs on you."},
	{"id": "tiffin", "name": "PRIYA 'TIFFIN' SHAH", "power": "FINISHES YOUR LUNCH BY 10:15",
		"story": "Her own tiffin is gone by the first period. Yours, by the second. Nobody has ever caught her.",
		"buff": "Food items heal +20% more."},
	{"id": "copy_paste", "name": "ARJUN 'CTRL+C'", "power": "COPIES HOMEWORK, INCLUDING THE MISTAKES",
		"story": "Copied the name of the person he copied from. Got caught. Copied the apology as well.",
		"buff": "Duo chemistry gains +1 once per Act."},
	{"id": "monitor", "name": "SHRUTI (CLASS MONITOR)", "power": "WRITES YOUR NAME ON THE BOARD",
		"story": "Power corrupts. Absolute power, plus a duster, corrupts absolutely.",
		"buff": "+5s on the round timer."},
	{"id": "late", "name": "VIKRAM 'LATE-LATIF'", "power": "ALWAYS LATE BY EXACTLY ONE MINUTE",
		"story": "Arrives with the bell. Not before. Not after. Physicists are studying him.",
		"buff": "Tag-in arrives 0.1s faster."},
	{"id": "sleepy", "name": "MEERA 'EYES OPEN'", "power": "SLEEPS WITH EYES OPEN",
		"story": "Teachers say she is the most attentive student. She has not been conscious since 2019.",
		"buff": "Regain 1 HP/sec while standing still."},
	{"id": "gossip", "name": "SIMRAN 'BREAKING NEWS'", "power": "KNOWS EVERYTHING BY 8:05 AM",
		"story": "Knew about the curse before the curse did. Refuses to name sources. Sources: Sharma aunty.",
		"buff": "Mob enemies telegraph attacks 10% earlier."},
	{"id": "pt_escape", "name": "ROHAN 'STOMACH ACHE'", "power": "FAKE STOMACH ACHE (PT ONLY)",
		"story": "Has been 'unwell' every Thursday for six years. Is in perfect health. Has a doctor's note from his uncle.",
		"buff": "Immune to PT whistle paralysis once per fight."},
	{"id": "youtube", "name": "KABEER 'SCIENCE FAIR'", "power": "PROJECT WAS A YOUTUBE VIDEO",
		"story": "Won first prize. The volcano was a real volcano. Nobody asked where he got it.",
		"buff": "Specials deal +4% damage."},
	{"id": "dead_pens", "name": "NEHA (3 PENS, ALL DEAD)", "power": "HOLDS A FULL PEN STAND OF DRY PENS",
		"story": "Borrows a pen. Returns a pen. Neither works. This is how she survives.",
		"buff": "Pen King's field cap +2 (everyone else: nothing, but she cares)."},
	{"id": "ruler", "name": "OM 'BORROWED RULER'", "power": "NEVER RETURNED A RULER",
		"story": "Has 41 rulers from 41 classmates. Measures nothing. Just collects.",
		"buff": "Light attacks have +3 reach."},
	{"id": "pets_pet", "name": "ISHITA (TEACHER'S PET'S PET)", "power": "RANKED BELOW THE TEACHER'S PET",
		"story": "Fetches the pet's water bottle. Is proud of this. Will tell you.",
		"buff": "Assists deal +8% damage."},
	{"id": "absent", "name": "ADITYA 'ABSENT BUT PRESENT'", "power": "PRESENT IN SPIRIT, ABSENT IN BODY",
		"story": "Marked absent 212 days. Marked present on 6 of them, by himself, from home.",
		"buff": "Once per fight, a KO leaves you at 1 HP."},
	{"id": "art_hope", "name": "KIRAN (ART TEACHER'S ONLY HOPE)", "power": "ONE FINE LANDSCAPE, EVERY YEAR",
		"story": "The same landscape. Every year. Art sir cries a little each time. It is a good landscape.",
		"buff": "Gain +4 meter on every successful combo."},
	{"id": "toilet", "name": "DEEPAK 'MAY I GO TOILET'", "power": "PLEASE SIR, TOILET",
		"story": "Asked 'may I go?' at the start of every period since Class 3. Never gone. Just likes asking.",
		"buff": "Escape from grabs 20% faster."},
	{"id": "photo_1923", "name": "UNKNOWN (1923 PHOTO, BACKGROUND)", "power": "STANDS BEHIND ASHWATTHAMA. HAS ALWAYS.",
		"story": "Check the principal's wall. Back row. Someone is smiling nervously at a 3-metre man. It is you. It is also not you.",
		"buff": "Resist Ashwatthama's gaze: tag-lock lasts 2s."},
	{"id": "bell_ringer", "name": "PEON-JI'S NEPHEW", "power": "RINGS THE BELL 4 SECONDS EARLY",
		"story": "Every. Single. Period. The whole school is four seconds ahead of the clock and nobody can explain why.",
		"buff": "Bell timers last 10% longer."},
	{"id": "blank_marks", "name": "YOURS (FULL MARKS)", "power": "BLANK. COME END ME.",
		"story": "Ashwatthama's handwriting. Your name, in a very old script. Underneath, in pencil: 'be gentle.' He was not talking about you.",
		"buff": "Counter-hit damage +10%. (Starting card. Never missable. Mostly.)"},
]


## BADGE PASSIVES (equip up to 3 in the journal). fx keys:
##  arena (via Game.char_bonus): hp dmg (mult) | meter (flat start meter) | meter_gain (mult) | speed (mult)
##  school: coins marks heal_food bell_time first_strike (strike reach) parent_slow (parent speed) (mult) | insult_start (min insult charges)
const FX := {
	"topper_6th": {"fx": {"dmg": 1.06}, "txt": "PEAKED EARLY: +6% DAMAGE."},
	"blamed": {"fx": {"hp": 1.10}, "txt": "TAKES THE BLAME: +10% HP."},
	"proxy": {"fx": {"marks": 1.2}, "txt": "ANSWERS 'PRESENT' FOR YOU: +20% MARKS FROM FIGHTS."},
	"back_bench": {"fx": {"first_strike": 1.5}, "txt": "INVISIBLE: STRIKE REACH x1.5 (EASIER FIRST STRIKES)."},
	"tiffin": {"fx": {"heal_food": 1.5}, "txt": "FOOD HEALS +50% (SHE LEAVES CRUMBS)."},
	"copy_paste": {"fx": {"meter_gain": 1.2}, "txt": "COPIES THE METER: +20% METER GAIN."},
	"monitor": {"fx": {"parent_slow": 0.8}, "txt": "WRITES NAMES: PARENTS WALK 20% SLOWER."},
	"late": {"fx": {"bell_time": 1.15}, "txt": "ALWAYS ONE MINUTE LATE: BELL TIMERS +15%."},
	"sleepy": {"fx": {"hp": 1.05, "heal_food": 1.3}, "txt": "WELL RESTED: +5% HP, FOOD +30%."},
	"gossip": {"fx": {"coins": 1.25}, "txt": "SELLS INFORMATION: +25% COINS."},
	"pt_escape": {"fx": {"parent_slow": 0.9, "speed": 1.03}, "txt": "FAKE STOMACH ACHE: +3% SPEED, PARENTS 10% SLOWER."},
	"youtube": {"fx": {"dmg": 1.05, "meter": 25}, "txt": "A REAL VOLCANO: +5% DAMAGE, START WITH 25 METER."},
	"dead_pens": {"fx": {"meter": 50}, "txt": "FULL PEN STAND: START EVERY FIGHT WITH 50 METER."},
	"ruler": {"fx": {"first_strike": 1.25}, "txt": "41 BORROWED RULERS: STRIKE REACH x1.25."},
	"pets_pet": {"fx": {"insult_start": 3}, "txt": "RANKED BELOW THE PET: ALWAYS START WITH 3 INSULT CHARGES."},
	"absent": {"fx": {"hp": 1.12}, "txt": "PRESENT IN SPIRIT: +12% HP."},
	"art_hope": {"fx": {"meter_gain": 1.3}, "txt": "ONE FINE LANDSCAPE: +30% METER GAIN."},
	"toilet": {"fx": {"speed": 1.06}, "txt": "PLEASE SIR, TOILET: +6% SPEED."},
	"photo_1923": {"fx": {"hp": 1.05, "dmg": 1.05}, "txt": "BEEN HERE SINCE 1923: +5% HP AND +5% DAMAGE."},
	"bell_ringer": {"fx": {"bell_time": 1.1, "meter": 25}, "txt": "RINGS EARLY: BELL TIMERS +10%, START WITH 25 METER."},
	"blank_marks": {"fx": {"dmg": 1.08, "marks": 1.1}, "txt": "BLANK, BUT TRYING: +8% DAMAGE, +10% MARKS."},
}


static func fx(id: String) -> Dictionary:
	return FX.get(id, {}).get("fx", {})


static func effect_text(id: String) -> String:
	return str(FX.get(id, {}).get("txt", ""))


static func info(id: String) -> Dictionary:
	for c in LIST:
		if c["id"] == id:
			return c
	return {}


static func owned(id: String) -> bool:
	return Game.state["cards"].has(id)


## Adds a card; returns true if new.
static func grant(id: String) -> bool:
	if info(id).is_empty() or owned(id):
		return false
	Game.state["cards"].append(id)
	Game.event.emit("card", {"id": id})
	return true
