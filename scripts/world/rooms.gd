extends RefCounted
## Room data for the side-scrolling engine (corridor.gd).
## Keys: name, width, looks (Stages ids tiled across the width), start, lockers [[x, loot]], npcs, mobs, doors,
## exit {x,label}, cards [{x,id}], pickups, platforms [Rect2], hides [x], queue, timer (default bell secs), tip.
## loot: "junk" | "coins" | "food" | "card:<id>"  npc.act: talk|save|shop|duel|gauntlet|secret|cooler  npc.kind: kid|teacher|shop|desk|sign|shelf
## npc.give: "coins:N" | "junk:N" | "card:id" | "item:id" | "flag:name" (once). npc.roast: extra line when KABIR leads (+1 insult charge).

const ROOMS := {
	"gate": {
		"name": "MAIN GATE", "width": 1500, "looks": ["gate", "corridor"], "start": 80, "tip": "Walk right. Smash lockers with J. UP/J near things to interact.",
		"lockers": [[420, "junk"], [700, "coins"], [980, "card:back_bench"]],
		"npcs": [
			{"x": 300, "name": "SECURITY UNCLE", "wander": 80, "kind": "teacher", "say": ["ID CARD?", "...you ARE the ID card. Go in.", "Don't touch the shoe rack. That is not MY rule. That is the rack's rule."]},
			{"x": 560, "name": "LATE KID", "wander": 80, "kind": "kid", "c": "6a9ad0", "say": ["I'm not late. The BELL is early.", "The bell has not stopped since yesterday. I am not even sorry."], "roast": "Also you look like a burnt samosa."},
			{"x": 860, "name": "SHOE RACK", "kind": "sign", "say": ["A rack of ordinary shoes. And one pair of sandals. Each sandal is the size of a door.", "A sticky note: 'BACK BY MONDAY. - A.'"]},
		],
		"mobs": [{"x": 1150, "id": "m1", "fight": "mob_gate"}],
		"exit": {"x": 1440, "label": "INTO THE SCHOOL"},
		"doors": [{"x": 1250, "to": "reception", "label": "RECEPTION"}],
	},
	"reception": {
		"name": "RECEPTION", "width": 1300, "looks": ["principal_office", "corridor"], "start": 80, "tip": "The principal's door is locked. For now.",
		"lockers": [[380, "junk"], [900, "card:pets_pet"]],
		"npcs": [
			{"x": 250, "name": "RECEPTIONIST", "kind": "teacher", "say": ["Do you have an appointment?", "No? Nobody does. Take a number. We are on number 4.", "(The number display reads: 4. It has read 4 since 1998.)"]},
			{"x": 620, "name": "PHOTO WALL", "kind": "sign", "act": "secret", "secret": "photo", "say": ["PRINCIPALS OF THE SCHOOL, 1923 - NOW.", "Wait. Back row, 1923. A very tall man. War paint. Peacock feather. Wearing a school tie.", "He is the only one smiling. He is also not aging between photos. Hm."], "give": "card:photo_1923"},
		],
		"mobs": [{"x": 1000, "id": "m1", "fight": "mob_reception"}],
		"doors": [{"x": 1100, "to": "principal_office", "label": "PRINCIPAL'S OFFICE", "act": 5, "locked_say": "LOCKED. THE DOOR IS WARM. COME BACK IN ACT 5."}],
		"exit": {"x": 1250, "label": "UPSTAIRS"},
	},
	"canteen": {
		"name": "CANTEEN HALL", "width": 1100, "looks": ["canteen"], "start": 80, "tip": "Smash the sealed dabbas. Talk to Golu.",
		"lockers": [[300, "food"], [520, "food"], [900, "card:copy_paste"]],
		"npcs": [
			{"x": 700, "name": "GOLU'S COUNTER", "kind": "shop", "act": "canteen", "say": ["Welcome to the Canteen Tycoon's counter."]},
			{"x": 450, "name": "HUNGRY KID", "wander": 80, "kind": "kid", "c": "d08a5a", "say": ["I have eaten 4 samosas. I am still hungry. Is that an emotion?", "Money is fake. Samosa is real."]},
		],
		"pickups": [{"x": 150, "id": "tiff", "flag": "tiffin_card", "label": "CARD", "card": "tiffin"}],
		"mobs": [{"x": 820, "id": "m1", "fight": "mob_canteen"}],
		"exit": {"x": 1040, "label": "BACK TO THE HALLS"},
	},
	"cooler": {
		"name": "WATER COOLER", "width": 1100, "looks": ["corridor"], "start": 80, "tip": "A queue. Wait your turn. (Cutting is a crime.)",
		"lockers": [[260, "coins"], [440, "junk"]],
		"queue": {"x": 620, "cooler": 900, "n": 4},
		"npcs": [{"x": 180, "name": "THIRSTY KID", "kind": "kid", "c": "50a0c0", "say": ["I have been in this queue since the second period.", "The cooler only dispenses at the speed of democracy."]}],
		"cards": [{"x": 1010, "id": "toilet"}],
		"exit": {"x": 1060, "label": "BACK"},
	},
	"corridor_6a": {
		"name": "6-A TO 8-D CORRIDOR", "width": 2600, "looks": ["corridor", "classroom", "corridor"], "start": 70, "timer": 45,
		"tip": "Mobs ahead. Hide behind pillars (DOWN) when the bell runs out.",
		"lockers": [[430, "junk"], [560, "coins"], [840, "card:proxy"], [1300, "food"], [1720, "junk"], [2160, "card:gossip"]],
		"npcs": [
			{"x": 380, "name": "NOTICE BOARD", "kind": "sign", "say": ["NOTICE: Bell is not to be rung.", "NOTICE: The bell is, at present, ringing.", "NOTICE: Whoever put 'fight club' on the board, your handwriting is also on the attendance sheet."]},
			{"x": 1100, "name": "HALL MONITOR KID", "wander": 80, "kind": "kid", "c": "e0d060", "say": ["Walk on the left. Wait, whose left?", "I've been standing here since morning. Nobody gave me orders. I am simply loyal."], "roast": "You walk like a kid who runs from PT."},
			{"x": 1900, "name": "PEON-JI", "wander": 80, "kind": "teacher", "say": ["Fast, fast! Bell is ringing!", "Don't ask me why it won't stop. I have asked. The bell does not answer."]},
		],
		"cards": [{"x": 1480, "id": "late"}],
		"mobs": [{"x": 700, "id": "m1", "fight": "mob_6a_1"}, {"x": 1500, "id": "m2", "fight": "mob_6a_2"}, {"x": 2200, "id": "m3", "fight": "mob_6a_3"}],
		"doors": [{"x": 1000, "to": "class_11a", "label": "CLASS 11-A"}, {"x": 1750, "to": "chem_lab", "label": "CHEM LAB"}],
		"hides": [330, 620, 960, 1240, 1600, 1950, 2300],
		"exit": {"x": 2540, "label": "NEXT: ARENA DOOR"},
	},
	"corridor_11": {
		"name": "FIRST FLOOR CORRIDOR (CLASS 11)", "width": 2500, "looks": ["corridor", "classroom", "corridor"], "start": 70, "timer": 45,
		"tip": "Doors to everything. STAIR A is down-left, STAIR B is up-right. TAUNT key = MAP.",
		"lockers": [[200, "coins"], [900, "food"], [1700, "junk"]],
		"npcs": [
			{"x": 380, "name": "TOPPERS' NOTICE", "kind": "sign", "say": ["RANK LIST: 1. SOMEONE WHO IS NOT YOU. 2. SOMEONE WHO IS NOT YOU. 3. ...", "YOUR NAME IS THERE. IN PENCIL. UNDER 'ALSO ATTENDED'."]},
		],
		"cards": [],
		"mobs": [{"x": 800, "id": "m1", "fight": "mob_class"}],
		"hides": [450, 800, 1250, 1650, 2050, 2300],
	},
	"class_11a": {
		"name": "CLASS 11-A (HOME BASE)", "width": 1200, "looks": ["classroom"], "start": 100, "tip": "Your desk = save point.",
		"lockers": [[300, "junk"], [520, "card:topper_6th"], [900, "card:monitor"]],
		"npcs": [
			{"x": 640, "name": "YOUR DESK", "kind": "desk", "act": "save", "say": ["SAVED. YOUR DESK REMEMBERS."], "give": "card:blank_marks"},
			{"x": 220, "name": "CLASS REPRESENTATIVE", "kind": "kid", "c": "a0c0a0", "say": ["Attendance is down. Not your fault. Entirely your fault.", "Someone wrote 'DO NOT FIGHT IN CORRIDOR' on the board again. Someone else rewrote it. We are in a loop."]},
			{"x": 960, "name": "BLACKBOARD", "kind": "sign", "say": ["It reads: DO NOT FIGHT IN CORRIDOR.", "Under it, in smaller writing: (corridor: noted. classroom: ???)"]},
		],
		"exit": {"x": 1150, "label": "BACK TO THE CORRIDOR"},
	},
	"chem_lab": {
		"name": "CHEMISTRY LAB", "width": 1700, "looks": ["chem_lab"], "start": 80, "tip": "Acid puddles hurt. Jump them.",
		"lockers": [[300, "junk"], [680, "junk"], [1300, "coins"]],
		"npcs": [
			{"x": 500, "name": "LAB ASSISTANT", "wander": 80, "kind": "teacher", "say": ["Goggles ON. Goggles are ON, you. Put them ON.", "Every year I tell them: do NOT mix random things. Every year someone mixes random things."]},
			{"x": 1100, "name": "TECH'S WORKBENCH", "kind": "sign", "say": ["NEEL's half-built drone. A soldering iron, a samosa wrapper, a note: 'DO NOT TOUCH. (touch it and I'll know.)'"]},
		],
		"hazards": [{"x": 880, "w": 70}, {"x": 1450, "w": 80}],
		"cards": [{"x": 1580, "id": "youtube"}],
		"mobs": [{"x": 1000, "id": "m1", "fight": "mob_chem"}],
		"exit": {"x": 1650, "label": "BACK"},
	},
	"physics_lab": {
		"name": "PHYSICS LAB", "width": 1700, "looks": ["physics_lab"], "start": 80, "tip": "Pendulums swing. Time your run.",
		"lockers": [[300, "junk"], [900, "card:dead_pens"], [1350, "coins"]],
		"npcs": [{"x": 600, "name": "PHYSICS SIR", "kind": "teacher", "say": ["Every action has an equal and opposite reaction.", "That is why you should not hit people. Yes, I know you will anyway. I'm being supportive."]}],
		"pendulums": [{"x": 800}, {"x": 1100}],
		"mobs": [{"x": 1200, "id": "m1", "fight": "mob_physics"}],
		"exit": {"x": 1650, "label": "BACK"},
	},
	"staff_room": {
		"name": "STAFF ROOM", "width": 1100, "looks": ["staff_room"], "start": 80, "tip": "Talk to the teachers' table. Three waves. Good luck.",
		"lockers": [[350, "junk"], [760, "food"]],
		"npcs": [
			{"x": 560, "name": "STAFF TABLE", "kind": "desk", "act": "gauntlet", "gauntlet": ["staff_wave1", "staff_wave2", "staff_wave3"], "reward": "card:blamed", "say": ["It is tea-time. The staff are not amused."]},
			{"x": 200, "name": "SLEEPING TEACHER", "kind": "teacher", "say": ["Zzz... marks are... confidential...", "(He is talking in his sleep. The marks are 31. They are always 31.)"]},
		],
		"exit": {"x": 1050, "label": "BACK"},
	},
	"exam_hall": {
		"name": "EXAM HALL", "width": 1400, "looks": ["exam_hall"], "start": 80, "tip": "Silence. Everyone is gone. Even the invigilators.",
		"lockers": [[320, "junk"], [880, "coins"]],
		"npcs": [
			{"x": 580, "name": "A LONE ANSWER SHEET", "kind": "sign", "say": ["Q1. State and prove everything. (10 marks)", "Q2. Why? (1 mark)", "Q3. Describe the curse in your own words. (Do not use your own words.)"]},
		],
		"cards": [{"x": 1250, "id": "absent"}],
		"mobs": [{"x": 900, "id": "m1", "fight": "mob_exam"}],
		"exit": {"x": 1350, "label": "BACK"},
	},
	"assembly": {
		"name": "ASSEMBLY GROUND", "width": 1500, "looks": ["assembly"], "start": 80, "tip": "The crack is bigger than before.",
		"lockers": [[420, "junk"], [1000, "card:pt_escape"]],
		"npcs": [
			{"x": 300, "name": "PT SIR", "kind": "teacher", "say": ["LINE MEIN! LINE MEIN!", "Today's PT: survive. Same as every day, but more literal.", "(He blows his whistle. Somewhere, a kid develops a stomach ache.)"], "roast": "Kabir. Your rage is unsupervised cardio."},
			{"x": 1150, "name": "THE CRACK", "kind": "sign", "say": ["The ground is split from the flagpole to the stage. From below: very slow snoring."]},
		],
		"mobs": [{"x": 750, "id": "m1", "fight": "mob_assembly"}],
		"exit": {"x": 1440, "label": "BACK"},
	},
	"tanks": {
		"name": "WATER TANKS & BADMINTON NETS", "width": 1900, "looks": ["terrace"], "start": 80, "tip": "Platforms! Jump up the tanks. Coins on top.",
		"platforms": [Rect2(280, 270, 110, 8), Rect2(450, 225, 110, 8), Rect2(630, 180, 110, 8), Rect2(840, 225, 120, 8), Rect2(1040, 270, 120, 8), Rect2(1260, 215, 100, 8), Rect2(1440, 165, 130, 8)],
		"lockers": [[200, "junk"], [1700, "coins"]],
		"pickups": [{"x": 500, "y": 215, "id": "c1", "flag": "tk1", "label": "COIN", "coins": 3}, {"x": 690, "y": 170, "id": "c2", "flag": "tk2", "label": "COIN", "coins": 5},
			{"x": 1490, "y": 155, "id": "c3", "flag": "tk3", "label": "CARD", "card": "ruler"}],
		"mobs": [{"x": 1200, "id": "m1", "fight": "mob_tanks"}],
		"exit": {"x": 1840, "label": "TO THE BANYAN"},
	},
	"banyan": {
		"name": "THE BANYAN TREE", "width": 1300, "looks": ["banyan"], "start": 80, "tip": "3000 years of carved names. Mind the sleeping spot.",
		"lockers": [[300, "junk"]],
		"npcs": [
			{"x": 520, "name": "CARVED NAMES", "kind": "sign", "say": ["'ASHU + ???' - 1923. Underlined three times.", "'DRONA SIR WAS HERE' - older than the tree's name.", "'FAIL' - carved 4,000 times. Different handwriting each time. The same sadness."]},
			{"x": 900, "name": "THE SLEEPING SPOT", "kind": "sign", "say": ["A thin mat. A ghee lamp. A faint divine glow.", "Someone sleeps here. Someone very old. Someone VERY tall.", "The mat is warm. Mind your voice."]},
		],
		"cards": [{"x": 1140, "id": "art_hope"}],
		"mobs": [{"x": 750, "id": "m1", "fight": "mob_banyan"}],
		"exit": {"x": 1250, "label": "BACK"},
	},
	"library": {
		"name": "LIBRARY (BACK SHELF)", "width": 1400, "looks": ["library"], "start": 80, "hides": [300, 780, 1250], "tip": "Something is wrong with the back shelf.",
		"lockers": [[320, "junk"], [880, "card:sleepy"]],
		"npcs": [
			{"x": 220, "name": "LIBRARIAN", "kind": "teacher", "say": ["SHHH.", "SHHHHHH. (That's all she says. It is all she has ever said.)"]},
			{"x": 1000, "name": "THE BACK SHELF", "kind": "shelf", "act": "secret", "secret": "shelf", "say": ["The shelf slides. A hidden alcove, dust, one old register.", "'ATTENDANCE, 1923. ONE STUDENT, NOT STRUCK OFF. NAME: A. (RETURNS AFTER 3000 YEARS FOR EXAMS.)'", "He did not fail. He just never got his results."]},
		],
		"mobs": [{"x": 650, "id": "m1", "fight": "mob_library"}],
		"exit": {"x": 1350, "label": "BACK"},
	},
	"store_room": {
		"name": "UNDERGROUND STORE ROOM", "width": 1400, "looks": ["store_room"], "start": 80, "tip": "Where the curse began.",
		"lockers": [[300, "junk"], [900, "junk"]],
		"npcs": [
			{"x": 620, "name": "ANCIENT TRUNK", "kind": "sign", "say": ["Inside: 7 report cards, pencil shavings, a god's rage.", "The first card in the pile has your name. It is blank."]},
			{"x": 1150, "name": "RUNE WALL", "kind": "sign", "say": ["The runes pulse in time with the bell.", "Translated: 'FINAL EXAM. MONDAY. DO NOT BE ABSENT.'", "It is signed. In pencil."]},
		],
		"cards": [{"x": 1280, "id": "bell_ringer"}],
		"mobs": [{"x": 800, "id": "m1", "fight": "mob_store"}],
		"exit": {"x": 1350, "label": "BACK"},
	},
	"sports_room": {
		"name": "SPORTS ROOM", "width": 1200, "looks": ["sports_room"], "start": 80, "tip": "Grab the sports gear. Flags set for later.",
		"lockers": [[300, "coins"], [850, "food"]],
		"npcs": [{"x": 200, "name": "PT SIR'S CLIPBOARD", "kind": "sign", "say": ["LIST OF BOYS WHO MAY SKIP PT: (blank)", "LIST OF BOYS WHO WILL NOT: (everyone)"]}],
		"pickups": [
			{"x": 450, "id": "hockey", "flag": "weapon_hockey", "label": "HOCKEY STICK", "say": "HOCKEY STICK EQUIPPED. IT HAS A DENT FROM 2011."},
			{"x": 620, "id": "javelin", "flag": "weapon_javelin", "label": "JAVELIN", "say": "JAVELIN GRABBED. IT HAS NEVER BEEN THROWN LEGALLY."},
			{"x": 790, "id": "bat", "flag": "weapon_bat", "label": "CRICKET BAT", "say": "CRICKET BAT. WILLOW. LOUD."},
		],
		"mobs": [{"x": 1000, "id": "m1", "fight": "mob_sports"}],
		"exit": {"x": 1150, "label": "BACK"},
	},
	"bike_shed": {
		"name": "BIKE SHED", "width": 1000, "looks": ["bike_shed"], "start": 80, "tip": "A secret duel. 1v1. No tag.",
		"lockers": [[280, "junk"], [700, "coins"]],
		"npcs": [
			{"x": 500, "name": "A RIVAL", "kind": "kid", "c": "d04a4a", "act": "duel", "say": ["You found the shed. Nobody finds the shed.", "One v one. No tags. No partners. No mercy."]},
		],
		"exit": {"x": 950, "label": "BACK"},
	},
	"roots": {
		"name": "THE ROOTS (SECRET PASSAGE)", "width": 1000, "looks": ["roots_a"], "start": 80, "tip": "The back shelf led under the banyan. Teal light ahead.",
		"lockers": [],
		"npcs": [
			{"x": 400, "name": "CARVED NAMES (UNDERGROUND)", "kind": "sign", "say": ["The names continue down here. Older. Smaller. Pressed into the roots by someone sitting very still.", "The last one is unfinished: 'A'."]},
			{"x": 760, "name": "CLAY LAMPS", "kind": "sign", "say": ["Oil lamps, freshly lit. Nobody is here. Somebody is always here."]},
		],
		"exit": {"x": 950, "label": "UP TO THE BANYAN"},
	},
	"principal_office": {
		"name": "PRINCIPAL'S OFFICE", "width": 1000, "looks": ["principal_office"], "start": 80, "tip": "He moved. The chair is still spinning.",
		"lockers": [[300, "junk"]],
		"npcs": [
			{"x": 500, "name": "PRINCIPAL'S DESK", "kind": "desk", "say": ["A nameplate: PRINCIPAL. Under it: a pencil tally. Thirty-one years of it. The last line stops at 411.", "The moustache on the portrait is exactly the shape of his signature."]},
		],
		"exit": {"x": 950, "label": "BACK"},
	},
}

const FALLBACK := "corridor_6a"


static func get_room(id: String) -> Dictionary:
	return ROOMS.get(id, ROOMS[FALLBACK])


static func has_room(id: String) -> bool:
	return ROOMS.has(id)
