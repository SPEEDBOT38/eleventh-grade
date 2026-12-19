extends RefCounted
## The full game flow (STORY V3), Acts 0-5. Game.run_step() reads STEPS[state.step]. Step types: cutscene fight roam corridor canteen select map scene flag unlock.
## select/fight steps may carry "require": [char ids] that must be in the party (select locks them in; fight re-validates).
## SCHOOL MODE: corridor/map/canteen steps are `roam` steps: {"type":"roam","goal":{"room","x","label","service"?},"timer"?,"fear"?,"start"?:{"room","x"}}.
## goal.service "canteen" opens the canteen screen on arrival. fear:true runs the bell/safe-zone set-piece. Any step may carry "act": N.
## roam extras: "why": handwritten line under the objective | "banter": [[who,text]..] small balloons while walking | "crowd": [ids] extra walkers behind the partner (they speak too)
##   | "follow_gap": px the partner trails by | "peace": true = no enemies.
## roam extras (older): "solo": true = Adi alone (no partner, no enemies/quests/shop/insult HUD, quieter music, lights go off behind him; "dusk": true tints the school,
##   "npcs": [{room,x,name,say}] are its only interactables). "party": [a,b] overrides the party for the step (leader = first). unlock steps may also "lock": [rooms].
## Flow rules: first input < 40 s, first punch < 4 min, select only when it means something, two canteen trips (Act 1 arrival, Act 4 pre-PTM).

const VERSION := 3  ## state.v: saves from the previous campaign (no v) are mapped to the start of their act (Game.load_game)

const STEPS := [
	# ---------------- ACT 0  FRIDAY
	{"type": "cutscene", "id": "a0_lastbell", "act": 0},
	{"type": "unlock", "rooms": ["assembly"]},  # the opening walk needs the stair to the assembly ground, only for now
	{"type": "roam", "solo": true, "nocount": true, "dusk": true, "start": {"room": "class_11a", "x": 640},
		"goal": {"room": "assembly", "x": 760, "label": "EVERYONE LEFT. THE GATE IS LOCKED.", "why": "The wall behind the assembly ground is low."},
		"npcs": [
			{"room": "class_11a", "x": 520, "name": "HIS DESK", "kind": "sign", "say": ["ADI WAS HERE. Someone has added: WAS HE?"]},
			{"room": "class_11a", "x": 250, "name": "ATTENDANCE LIST", "kind": "sign", "say": ["Roll 21. It says present. The teacher marked it without looking up."]},
			{"room": "corridor_11", "x": 1250, "name": "WINDOW", "kind": "sign", "say": ["The watchman is locking the gate. He is whistling."]},
		]},
	{"type": "unlock", "lock": ["assembly"]},
	{"type": "cutscene", "id": "a0_rise"},
	{"type": "cutscene", "id": "a0_nights"},
	{"type": "cutscene", "id": "a0_title"},
	{"type": "roam", "solo": true, "nocount": true, "act": 1, "start": {"room": "gate", "x": 80}, "stand": ["rage", "sports"],
		"goal": {"room": "gate", "x": 1200, "label": "MONDAY. DON'T BE LATE.", "why": "Kabir and Ishaan. Two years in my class. They don't know my name."}},
	# ---------------- ACT 1  MONDAY, 6:58 AM
	{"type": "cutscene", "id": "a1_gate", "act": 1},
	{"type": "fight", "fight": "tutorial"},
	{"type": "cutscene", "id": "a1_rules"},
	{"type": "roam", "party": ["sports", "hero"], "crowd": ["rage"], "chase": true, "goal": {"room": "corridor_11", "x": 1800, "label": "GET TO THE LIGHT", "why": "Those are not our parents. Don't let them catch us."}, "start": {"room": "corridor_6a", "x": 60}, "fear": true},
	{"type": "cutscene", "id": "a1_bunty"},
	{"type": "fight", "fight": "act1_bunty"},
	{"type": "cutscene", "id": "a1_absent"},
	{"type": "roam", "peace": true, "start": {"room": "corridor_6a", "x": 450}, "goal": {"room": "corridor_6a", "x": 1900, "label": "KEEP WALKING.", "why": "Kabir has already forgotten him. I haven't."},  # a breath between two long scenes
		"banter": [["hero", "There was a boy called Bunty."], ["rage", "You keep saying that."], ["hero", "He shared your tiffin."], ["rage", "...Why am I carrying two spoons?"], ["hero", "...Then some of him's still there."]]},
	{"type": "cutscene", "id": "a1_prefects"},
	{"type": "fight", "fight": "act1_prefects"},
	{"type": "cutscene", "id": "a1_glow"},
	{"type": "roam", "start": {"room": "corridor_6a", "x": 860}, "goal": {"room": "canteen", "x": 700, "label": "FOLLOW THE SMELL.", "why": "Nobody's eaten since 6:58. It is still 6:58."}, "crowd": ["sports"], "event": "plane",
		"banter": [["sports", "Is the clock broken?"], ["hero", "No. I think it's waiting."], ["rage", "For what?"], ["hero", "For us to finish."]]},
	{"type": "cutscene", "id": "a1_canteen"},
	{"type": "unlock", "rooms": ["cooler"], "chars": ["tycoon", "tech"]},
	{"type": "canteen"},
	{"type": "cutscene", "id": "a1_senior"},
	{"type": "select"},
	{"type": "fight", "fight": "boss_senior_batch"},
	{"type": "cutscene", "id": "a1_ruler"},
	# ---------------- ACT 2  ATTENDANCE
	{"type": "unlock", "rooms": ["chem_lab", "physics_lab"], "act": 2},
	{"type": "cutscene", "id": "a2_register"},
	{"type": "select"},
	{"type": "fight", "fight": "boss_attendance_1"},
	{"type": "cutscene", "id": "a2_desks"},
	{"type": "roam", "party": ["tech", "hero"], "crowd": ["rage"], "goal": {"room": "physics_lab", "x": 1400, "label": "CROSS THE PHYSICS LAB", "why": "A hundred and forty pens just clicked. It's still 6:58, and someone is in there."}, "banter": [["tech", "Two hundred and ninety. It was three fifty-two before the first roll call."], ["hero", "Say names. Not numbers."], ["tech", "...I don't know their names."], ["hero", "Me neither. That's the problem."]], "start": {"room": "corridor_11", "x": 1000}, "timer": 150, "fear": true},
	{"type": "cutscene", "id": "a2_pk"},
	{"type": "fight", "fight": "pen_duel"},
	{"type": "cutscene", "id": "a2_pkjoins"},
	{"type": "unlock", "chars": ["pen"]},
	{"type": "select"},
	{"type": "fight", "fight": "boss_attendance_2"},
	{"type": "roam", "party": ["pen", "rage"], "crowd": ["tech", "tycoon", "hero", "sports"], "event": "lockers", "goal": {"room": "chem_lab", "x": 900, "label": "GO TO THE CHEM LAB.", "why": "When the Eye shut, a wall in the chem lab slid open. Neel saw it on the last camera.", "start": {"room": "corridor_11", "x": 600}},
		"banter": [["pen", "I lent a pen once. It was terrifying."], ["rage", "Is that a joke?"], ["pen", "I have never made a joke."]]},
	{"type": "cutscene", "id": "a2_box"},
	{"type": "unlock", "rooms": ["assembly"]},
	{"type": "roam", "party": ["sports", "hero"], "crowd": ["tycoon", "rage"], "event": "plane", "goal": {"room": "assembly", "x": 1250, "label": "THIRD ROLL CALL. ASSEMBLY GROUND.", "why": "Ishaan went white when he heard it."}, "start": {"room": "chem_lab", "x": 300},
		"banter": [["sports", "I'm fine."], ["hero", "I didn't say anything."], ["sports", "I'm FINE."], ["tycoon", "He hasn't touched his samosa. He's not fine."]]},
	{"type": "cutscene", "id": "a2_whistle"},
	{"type": "select"},
	{"type": "fight", "fight": "boss_attendance_3"},
	{"type": "cutscene", "id": "a2_twoseats"},
	{"type": "unlock", "rooms": ["staff_room", "tanks", "library", "bike_shed", "sports_room", "banyan"]},
	{"type": "roam", "event": "dare", "goal": {"room": "staff_room", "x": 980, "label": "STAFF ROOM. THE EXAM HALL KEY.", "why": "Nobody's talking. The full register is in the exam hall. The key is in the staff room."}, "follow_gap": 120,
		"start": {"room": "assembly", "x": 1250}, "party": ["hero", "rage"], "crowd": ["sports", "tech", "tycoon", "pen"],
		"banter": [["hero", "I can hold six names in my head. Not three hundred. I want that register."],["tycoon", "Anyone hungry?"], ["rage", "No."]]},
	# ---------------- ACT 3  THE EXAM HALL
	{"type": "unlock", "rooms": ["exam_hall"], "chars": ["duster"], "act": 3},
	{"type": "cutscene", "id": "a3_dev"},
	{"type": "select"},
	{"type": "cutscene", "id": "a3_staff"},
	{"type": "fight", "fight": "act3_staff"},
	{"type": "roam", "party": ["duster", "hero"], "crowd": ["pen", "tycoon"], "event": "lockers", "goal": {"room": "exam_hall", "x": 700, "label": "THE EXAM HALL IS OPEN.", "why": "We have the key. The register has every name he's made us forget.", "start": {"room": "staff_room", "x": 900}},
		"banter": [["duster_spirit", "Quiet today. I've heard this quiet before."], ["hero", "When?"], ["duster_spirit", "Nineteen forty-seven. Ask me later."]]},
	{"type": "cutscene", "id": "a3_hall"},
	{"type": "select"},
	{"type": "fight", "fight": "boss_board_results"},
	{"type": "cutscene", "id": "a3_principal"},
	{"type": "fight", "fight": "boss_principal"},
	{"type": "cutscene", "id": "a3_fourtwelve"},
	{"type": "roam", "solo": true, "start": {"room": "exam_hall", "x": 300}, "goal": {"room": "exam_hall", "x": 1000, "label": "THE CCTV MONITOR IS STILL ON.", "why": "The monitor in the corner is still on. Neel won't look at me."}},
	{"type": "cutscene", "id": "a3_footage"},
	{"type": "roam", "solo": true, "start": {"room": "exam_hall", "x": 1000}, "goal": {"room": "class_11a", "x": 640, "label": "GO SIT DOWN.", "why": "They know. I'll be where I always sit."},
		"npcs": [{"room": "class_11a", "x": 520, "name": "HIS DESK", "kind": "sign", "say": ["ADI WAS HERE. Someone has added: HE KNEW."]}]},
	# ---------------- ACT 4  PARENTS' DAY
	{"type": "cutscene", "id": "a4_bench", "act": 4},
	{"type": "select"},
	{"type": "cutscene", "id": "a4_letters"},
	{"type": "roam", "party": ["rage", "hero"], "crowd": ["tycoon"], "event": "dare", "goal": {"room": "canteen", "x": 700, "label": "PARENTS' DAY. BUNTY IS WAITING ON THE GROUND. EAT FIRST.", "service": "canteen", "why": "Everyone's parents are out there. Half of them can't see their own kids."}, "start": {"room": "reception", "x": 1100},
		"banter": [["rage", "What if he comes?"], ["hero", "Your father?"], ["rage", "What if he DOESN'T?"], ["tycoon", "Then you'll sit with my mummy. She has brought chairs. She brought her OWN chairs."]]},
	{"type": "fight", "fight": "ptm_bunty"},
	{"type": "cutscene", "id": "a4_bunty"},
	{"type": "select"},
	{"type": "cutscene", "id": "a4_golu"},
	{"type": "fight", "fight": "ptm_topper"},
	{"type": "cutscene", "id": "a4_topper"},
	{"type": "fight", "fight": "ptm_twins"},
	{"type": "cutscene", "id": "a4_twins"},
	{"type": "cutscene", "id": "a4_kabir"},
	{"type": "roam", "start": {"room": "assembly", "x": 1250}, "party": ["hero", "rage"], "goal": {"room": "tanks", "x": 700, "label": "DEV WALKED OFF. TRY THE ROOF.", "why": "Nobody ever asks where Dev goes."},
		"banter": [["hero", "Dev?"], ["rage", "He won't answer. He never answers."], ["hero", "Then we'll go and stand there till he does."]]},
	{"type": "cutscene", "id": "a4_1947"},
	{"type": "select", "require": ["duster"]},  # a4_1947: DEV's Bankai
	{"type": "fight", "fight": "ptm_seniors", "require": ["duster"]},
	{"type": "cutscene", "id": "a4_chairs"},
	{"type": "unlock", "chars": ["circuit"]},
	{"type": "cutscene", "id": "a4_end"},
	# ---------------- ACT 5  THE LAST QUESTION
	{"type": "unlock", "rooms": ["store_room", "principal_office"], "act": 5},
	{"type": "cutscene", "id": "a5_gate"},
	{"type": "roam", "event": "plane", "goal": {"room": "assembly", "x": 1250, "label": "WALK BACK IN.", "why": "One more person hasn't been let out."}, "start": {"room": "gate", "x": 1100}, "party": ["hero", "rage"], "crowd": ["sports", "tech", "tycoon", "pen", "duster", "circuit"],
		"banter": [["tycoon", "I packed nine lunches."], ["tech", "There are eight of us."], ["tycoon", "I know how many of us there are."]]},
	{"type": "cutscene", "id": "a5_yardstick"},
	{"type": "select", "require": ["hero"]},  # ADI (FULL MARKS) is the story's final-boss fighter
	{"type": "cutscene", "id": "a5_pre"},
	{"type": "fight", "fight": "boss_ashwatthama", "require": ["hero"]},
	{"type": "cutscene", "id": "a5_circle"},
	{"type": "cutscene", "id": "a5_grade"},
	{"type": "cutscene", "id": "a5_tuesday"},
	{"type": "cutscene", "id": "act5_credits"},
	{"type": "cutscene", "id": "act5_post"},
]


## ---- THE COUNT (STORY_V3 6.1). Derived from the campaign step, never saved: value after the cutscene id / fight id completes (412 until then).
const COUNTS := {"a1_absent": 410, "a1_glow": 396, "a1_ruler": 352, "a2_register": 290, "a2_pkjoins": 204, "a2_whistle": 117,
	"a3_staff": 58, "a3_hall": 7, "a3_fourtwelve": 7, "a4_bunty": 9, "a4_topper": 11, "a4_twins": 13, "a4_chairs": 15, "a4_end": 412, "a5_grade": 413}
## Names a won fight sends to ABSENT (result card + PEOPLE I HAVE TO REMEMBER).
const LOST_BY_FIGHT := {"act1_bunty": ["Bunty", "Chintu"], "act1_prefects": ["Topper", "Monitor"], "boss_senior_batch": ["Vikram", "Balwinder"]}
## The remembered-names page: written after `fight` is won, ticked after `tick` (a cutscene id), shown as `real` once called.
const PEOPLE := [
	{"name": "Bunty", "fight": "act1_bunty", "tick": "a4_bunty"}, {"name": "Chintu", "fight": "act1_bunty", "tick": "a4_bunty"},
	{"name": "Topper", "real": "Aarav", "fight": "act1_prefects", "tick": "a4_topper"}, {"name": "Monitor", "real": "Ira", "fight": "act1_prefects", "tick": "a4_topper"},
	{"name": "Vikram", "fight": "boss_senior_batch", "tick": "a4_chairs"}, {"name": "Balwinder", "fight": "boss_senior_batch", "tick": "a4_chairs"},
	{"name": "The twins", "real": "Luv and Kush", "scene": "a2_desks", "tick": "a4_twins"},
]
## (cutscene/fight id, chapter) for the recap + chapter cards
const CHAPTERS := [["FRIDAY", "Who stays behind?"], ["THE ROYALE", "What happens to the ones who lose?"], ["ATTENDANCE", "Who gets the two seats?"],
	["THE EXAM HALL", "What is Adi not telling them?"], ["PARENTS' DAY", "Who still remembers your name?"], ["THE LAST QUESTION", "Is anyone going to ask him?"]]
const RECAP := [
	"", "On Friday a giant cursed never to die climbed out of the assembly ground and told Adi to go home. That night seven students got report cards. Adi's is blank, and he has told nobody who he thinks sent them.",
	"The school is locked at 6:58 and nobody leaves until the exam is over. Lose a fight and you are marked ABSENT: everyone forgets you, except Adi. Now the school takes attendance itself: three roll calls, the classroom, the corridor, the ground. Fail to answer and you are marked. The number on the wall is everyone still remembered. Five of you, and only one pair can pass.",
	"Three roll calls are over and 117 are still remembered. Six of you, and only one pair can pass, so nobody is talking. The full register of names is in the exam hall. The key is in the staff room.",
	"The tape showed that Adi met Ashwatthama on Friday and never told them. The PA was the Principal, and he is gone. Only seven people are still remembered. The others have walked out, and Adi sits on his own.",
	"Everyone is back. Nobody is absent, so nobody has to lose and there is no last pair. Ashwatthama has one question left, and the ground is waiting."]


static func step_key(i: int) -> String:
	var s: Dictionary = STEPS[i]
	return str(s.get("id", s.get("fight", "")))


## Count after steps 0..i have completed.
static func count_through(i: int) -> int:
	var c := 412
	for k in mini(i + 1, STEPS.size()):
		c = int(COUNTS.get(step_key(k), c))
	return c


## True once the step with cutscene/fight id `key` is behind `cur` (the current step index).
static func passed(key: String, cur: int) -> bool:
	for k in mini(cur, STEPS.size()):
		if step_key(k) == key:
			return true
	return false


## First step of act `a` (old-save migration: a save without state.v restarts the act it was in).
static func act_start(a: int) -> int:
	for i in STEPS.size():
		if int(STEPS[i].get("act", -1)) == a:
			return i
	return 0
