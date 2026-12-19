extends RefCounted
## HOMEWORK: side quests as DATA + a static state API over Game.state.quests = {id: {"step": n, "done": bool, "got": [ti...], "t": secs?}}.
## The runtime (markers, interaction, timers) is quest_rt.gd, owned by school.gd. All positions are room-space x (rooms.gd widths).
## Step types: talk (NPC targets; {"giver":true} = the quest giver) | fetch (pickups) | skill (spots needing a leader's field skill)
##   | fight (visible enemy group, arena fight id) | pen (pen-fight challengers). Step extras: guards [{room,x,range?}] (spotted = busted
##   back to `from` x, no fight), time (secs to finish the step, else it resets one step back), carrier (leader that must be at the target).
## A target may carry "choice": [{label, give?, flag?, line}] (opens a 2-way choice after its lines).
## Rewards: give specs ("coins:N" "junk:N" "card:id" "item:id" "flag:x" "marks:N" "chem:a,b") handled by school.gd apply_give.

const Layout = preload("res://scripts/world/layout.gd")

const SKILL_VERB := {"hero": "MEASURE (HOLD L)", "rage": "OUTBURST (L, COSTS 1 INSULT)", "sports": "SPRINT PAST (HOLD L)", "tech": "DRONE (L)",
	"tycoon": "BRIBE (L, COSTS 1 FOOD)", "pen": "FLICK / LOCKPICK (L)", "duster": "ERASE (HOLD L)"}
const HOLD_SKILLS := ["hero", "sports", "duster"]

const LIST := [
	{"id": "proxy", "name": "PROXY, PLEASE", "act": 1,
		"giver": {"room": "class_11a", "x": 420, "name": "ROLL NO. 34", "kind": "kid", "c": "8a8ab0"},
		"blurb": "Roll No. 34 has three absent clients. You have a normal, forgettable voice. This is, legally, a talent.",
		"start": ["Psst. You. You have a voice. A normal, forgettable, ATTENDANCE-FRIENDLY voice.", "Three clients are absent today: Pintu, Bhavya, and Roll 27 (nobody knows who).", "Stand at their spots and say 'PRESENT, SIR.' Different voice each time. I will be on the back bench. Not there. Never there."],
		"steps": [
			{"type": "talk", "text": "ANSWER 'PRESENT SIR' FOR 3 ABSENT KIDS", "targets": [
				{"room": "canteen", "x": 250, "name": "PINTU'S LUNCH SPOT", "kind": "desk", "lines": ["ROLL 12. PINTU. (silence)", "You: 'PRESENT, SIR.' It comes out nasal. Pintu is, in fact, extremely nasal. Nobody blinks.", "(The canteen aunty has seen this film before. She says nothing. She also charges you for a samosa you did not eat.)"]},
				{"room": "corridor_6a", "x": 1300, "name": "BHAVYA'S BAG (NO BHAVYA)", "kind": "desk", "lines": ["ROLL 19. BHAVYA. Her bag is here. Her water bottle is here. Bhavya is, spiritually, in Goa.", "You, in a high voice: 'PRESENT MA'AM!' A passing teacher nods, deeply moved by the attendance.", "(Your voice cracked halfway. It sounded authentic.)"]},
				{"room": "corridor_11", "x": 1000, "name": "ROLL 27 (NOBODY)", "kind": "desk", "lines": ["ROLL 27. Nobody knows his name. Nobody knows his face. He has 100% attendance.", "You, in a deep voice you invented just now: 'YES SIR.' The register glows slightly.", "(Roll 27 is a ghost. A well-adjusted ghost. He has never been late.)"]}]},
			{"type": "talk", "text": "REPORT BACK TO ROLL NO. 34 (CLASS 11-A)", "targets": [
				{"giver": true, "lines": ["Three presents. Three! You are a natural. A criminal, but a natural.", "Take this. And if anyone asks, you were never in this class. (You never are.)"]}]}],
		"reward": ["coins:20", "marks:20", "chem:hero,rage"], "done": ["Roll call is a team sport. Thank you for your service."]},

	{"id": "lost_found", "name": "LOST & FOUND", "act": 1,
		"giver": {"room": "reception", "x": 420, "name": "LOST & FOUND CLERK", "kind": "teacher"},
		"blurb": "A box of four orphaned items and a clerk who has given up on humanity. Return them to their owners.",
		"start": ["Four items. Four owners. Zero names. Welcome to Lost and Found.", "A sandal, a geometry box, a tiffin lid, a compass. Each is crying inside. I can tell.", "Find them lying around school, then find whoever owns them. They are probably standing nearby, looking sad."],
		"steps": [
			{"type": "fetch", "text": "FIND THE 4 LOST ITEMS (GATE, 6-A CORRIDOR, CANTEEN, CLASS 11-A)", "targets": [
				{"room": "gate", "x": 1000, "label": "ONE SANDAL", "lines": ["ONE SANDAL. Right foot. Size 'door'. You know whose."]},
				{"room": "corridor_6a", "x": 800, "label": "GEOMETRY BOX", "lines": ["GEOMETRY BOX. Missing: compass, protractor, will to live."]},
				{"room": "canteen", "x": 600, "label": "TIFFIN LID", "lines": ["A TIFFIN LID. No tiffin. A story with no ending."]},
				{"room": "class_11a", "x": 500, "label": "BLUE COMPASS", "lines": ["A COMPASS. It points to whoever lost it. (That is not how compasses work. It is how guilt works.)"]}]},
			{"type": "talk", "text": "RETURN THE 4 ITEMS TO THEIR OWNERS", "targets": [
				{"room": "corridor_6a", "x": 1600, "name": "SANDAL GUY (HOPPING)", "kind": "kid", "c": "d0a060", "lines": ["MY SANDAL! I have been hopping since Tuesday. My left leg is now a professional athlete.", "Thank you. Do not tell Sports Quota. He will offer me a trial."]},
				{"room": "gate", "x": 720, "name": "GEOMETRY GIRL", "kind": "kid", "c": "e08ab0", "lines": ["MY BOX! Everyone thinks it is just a box. It is a LIFESTYLE.", "I was going to use that protractor to measure my disappointment. Thank you."]},
				{"room": "class_11a", "x": 880, "name": "LID-LESS KID", "kind": "kid", "c": "a0c0a0", "lines": ["THE LID! My lid! My mother said, 'beta, do not lose the lid.'", "I lost the lid. I have lost the will. But now the lid is here. Is this what peace feels like?"]},
				{"room": "reception", "x": 800, "name": "COMPASS KID", "kind": "kid", "c": "6a9ad0", "lines": ["Oh! My compass! I was lost without it. Geographically. Emotionally. Both.", "Which way is the exit? ...No, not that way. That is the principal."]}]},
			{"type": "talk", "text": "TELL THE CLERK THE BOX IS EMPTY", "targets": [
				{"giver": true, "lines": ["The box is empty. The box has not been empty since 1998. I feel... lighter.", "Take something from the unclaimed shelf. It is ALL unclaimed. Take what you want."]}]}],
		"reward": ["junk:6", "coins:15", "marks:25", "card:pets_pet"], "done": ["The box is empty. The clerk is crying. Quietly. Into a lunchbox."]},

	{"id": "tiffin", "name": "WHO ATE MY TIFFIN", "act": 1,
		"giver": {"room": "corridor_6a", "x": 520, "name": "WEEPING KID", "kind": "kid", "c": "e0d060"},
		"blurb": "A tiffin has vanished. Three suspects. One crime scene. A very small amount of evidence (crumbs).",
		"start": ["My TIFFIN. Aloo paratha, pickle, the little sweet, GONE. I opened the box and there was a SMILE inside. Just a smile.", "There are three suspects. A topper's PA, a back-bencher, and the canteen aunty's nephew. Interrogate them. Be nice. They are children.", "Then find the crumb trail. I know a detective who uses a ruler. Maybe that is you."],
		"steps": [
			{"type": "talk", "text": "QUESTION THE 3 SUSPECTS", "targets": [
				{"room": "class_11a", "x": 700, "name": "SUSPECT: TOPPER'S PA", "kind": "kid", "c": "b0b0d0", "lines": ["I was in the LIBRARY. Alone. With a book. Check the library. (It is closed.)", "A paratha? I do not eat parathas. I eat deadlines.", "(His breath smells strongly of pickle. He is either guilty or Punjabi.)"]},
				{"room": "corridor_11", "x": 1400, "name": "SUSPECT: BACK-BENCHER", "kind": "kid", "c": "6a6a8a", "lines": ["I was asleep. In the bench. In the back. With my eyes open.", "I did not eat a tiffin. I ate a LIE. Ha. That is a joke.", "(He winks. It takes six seconds. Nobody is impressed.)"]},
				{"room": "canteen", "x": 380, "name": "SUSPECT: AUNTY'S NEPHEW", "kind": "kid", "c": "d08a5a", "lines": ["Me? I am in charge of SAMOSA QUALITY CONTROL. I do not need to steal. I am allowed to taste.", "Check the 6-A corridor. There was a crumb trail leading... leading to your friend there.", "(He points. He is not helping. He is also not lying. This is dangerous.)"]}]},
			{"type": "skill", "skill": "hero", "text": "MEASURE THE CRUMB TRAIL (ADI: HOLD L IN THE 6-A CORRIDOR)", "targets": [
				{"room": "corridor_6a", "x": 1700, "y": 270, "name": "CRUMB TRAIL", "label": "CRUMBS", "lines": ["ADI measures. The crumbs are shaped like a thumbprint. A SMALL one. Very small.", "And they lead, in a perfectly straight line, back to...", "...the WEEPING KID's own desk."]}]},
			{"type": "talk", "text": "ACCUSE... THE WEEPING KID", "targets": [
				{"giver": true, "lines": ["...", "OK. I ate it. At 10:14. I was hungry. I forgot. The smile in the box was MINE.", "Please do not tell anyone. Here, take this paratha. It is not mine either. I think. Eat it."]}]}],
		"reward": ["coins:10", "item:paratha", "marks:30", "card:tiffin"], "done": ["Case closed. The culprit was the victim. The paratha was never found. (It was eaten.)"]},

	{"id": "love_letter", "name": "LOVE LETTER LOGISTICS", "act": 1,
		"giver": {"room": "class_11a", "x": 1050, "name": "SENIOR 'ROMEO'", "kind": "kid", "c": "d04a4a"},
		"blurb": "A senior wants a letter delivered to a girl in 11-B. Two prefects patrol the corridor. Crouch. Hide. Be a letter.",
		"start": ["Bro. Bro, listen. I have written a letter. It rhymes. Mostly.", "It has to reach a girl in Class 11-B. She is in the first-floor corridor. Two prefects patrol it. They check bags. They check FEELINGS.", "Crouch (DOWN) to shrink their vision. Hide behind pillars (DOWN again). If they spot you, you go back to the door. I cannot afford to lose another letter."],
		"steps": [
			{"type": "talk", "text": "DELIVER THE LETTER TO THE GIRL IN THE FIRST-FLOOR CORRIDOR (UNSEEN)", "from": 330,
				"guards": [{"room": "corridor_11", "x": 700, "range": 150}, {"room": "corridor_11", "x": 1400, "range": 150}],
				"targets": [{"room": "corridor_11", "x": 1700, "name": "GIRL FROM 11-B", "kind": "kid", "c": "e08ab0", "lines": ["A letter? For me? From... oh. HIM.", "It rhymes 'heart' with 'start'. And 'love' with 'glove'. There is a hand-drawn glove. It is sweating.", "Tell him: yes. But also tell him: spell-check exists. (It is ADORABLE, though. Tell him that last.)"]}]},
			{"type": "talk", "text": "TELL ROMEO THE NEWS (CLASS 11-A)", "targets": [
				{"giver": true, "lines": ["She said YES? She said... what about the glove?", "'Adorable.' ADORABLE. I am going to frame this. I am going to frame the word. Thank you, friend. Here: lunch money. It is from my heart. And my mother."]}]}],
		"reward": ["coins:15", "marks:30", "chem:hero,tech"], "done": ["Romeo is writing a sequel. It rhymes 'class' with 'class'. Please help."]},

	{"id": "cctv", "name": "CCTV BLIND SPOTS", "act": 1, "needs": ["tech"],
		"giver": {"room": "reception", "x": 700, "name": "CCTV UNCLE", "kind": "teacher"},
		"blurb": "The school's four cameras all point at one pillar. Neel's drone can tag them. For science. And for the pillar.",
		"start": ["Four cameras in this school. Four. All pointing at the same pillar. I have no idea why. The pillar is very photogenic.", "Fly a drone up to each and tag it. NEEL, with L. Reception, 6-A corridor, canteen, first floor. Do not tell the principal.", "I am just a CCTV uncle. I only watch. I do not know. I am asleep."],
		"steps": [
			{"type": "skill", "skill": "tech", "text": "TAG 4 CAMERAS WITH NEEL'S DRONE (L): RECEPTION, 6-A, CANTEEN, 1ST FLOOR", "targets": [
				{"room": "reception", "x": 450, "y": 80, "name": "CAMERA 1", "label": "CAM 1", "lines": ["TAGGED. CAMERA 1 now streams the pillar. In HD. The pillar blushes."]},
				{"room": "corridor_6a", "x": 1700, "y": 80, "name": "CAMERA 2", "label": "CAM 2", "lines": ["TAGGED. CAMERA 2 now shows a loop of a very still peon. It is the only footage the school has ever approved."]},
				{"room": "canteen", "x": 600, "y": 80, "name": "CAMERA 3", "label": "CAM 3", "lines": ["TAGGED. CAMERA 3 sees only samosas now. It will not stop looking. That is not a bug."]},
				{"room": "corridor_11", "x": 900, "y": 80, "name": "CAMERA 4", "label": "CAM 4", "lines": ["TAGGED. CAMERA 4 reports: 'ALL CLEAR.' It has not moved since 2007. It is not wrong."]}]},
			{"type": "talk", "text": "REPORT TO THE CCTV UNCLE (RECEPTION)", "targets": [
				{"giver": true, "lines": ["Four cameras tagged? I did not see anything. I was watching the pillar.", "Here: some junk from the camera closet. It is yours. I never saw you. You were never here."]}]}],
		"reward": ["junk:10", "coins:15", "marks:30", "card:youtube"], "done": ["The cameras now watch only snacks. The school is, technically, safer."]},

	{"id": "samosa", "name": "THE SAMOSA SUPPLY CHAIN", "act": 2, "needs": ["tycoon"],
		"giver": {"room": "canteen", "x": 560, "name": "KITCHEN AUNTY", "kind": "teacher"},
		"blurb": "A hot tray of samosas must reach the staff room before it gets cold. Only Golu can carry a tray of samosas without eating them. (Mostly.)",
		"start": ["BETA! The staff room has ordered 12 samosas. Twelve. They are HAVING A MEETING. (They are having tea.)", "The tray is in the kitchen. Take it to the staff table before it goes cold. 90 seconds. After that it is just fried regret.", "Only GOLU carries it. Anyone else eats on the way. I know children."],
		"steps": [
			{"type": "fetch", "text": "GRAB THE HOT TRAY FROM THE KITCHEN COUNTER", "targets": [
				{"room": "canteen", "x": 900, "label": "HOT TRAY", "lines": ["HOT TRAY. 12 SAMOSAS. 1 SMELL. THE SMELL IS DOING MOST OF THE DAMAGE."]}]},
			{"type": "talk", "text": "DELIVER IT TO THE STAFF TABLE IN 90s (GOLU CARRIES; DO NOT EAT)", "time": 90, "carrier": "tycoon", "targets": [
				{"room": "staff_room", "x": 420, "name": "HUNGRY TEACHERS", "kind": "teacher", "lines": ["Twelve samosas? We ordered... twelve. We have received... twelve. Hm.", "Maths Ma'am, count them. Maths Ma'am has counted them. Eleven point five. She has eaten half one while counting.", "The tray is warm. The tray is WARM. This is the best day of our careers."]}]},
			{"type": "talk", "text": "COLLECT YOUR PAYMENT FROM THE KITCHEN AUNTY", "targets": [
				{"giver": true, "lines": ["They said 'warm'? WARM?! I am telling EVERYONE. I am telling the vegetable man.", "Here: tip, and one for you. Eat it slowly. You earned the slow."]}]}],
		"reward": ["coins:30", "marks:30", "item:samosa", "chem:tycoon,sports"], "done": ["The samosa chain holds. The supply is strong. The vegetable man is crying."]},

	{"id": "whistle", "name": "PT SIR'S WHISTLE", "act": 2, "needs": ["sports"],
		"giver": {"room": "assembly", "x": 520, "name": "PT SIR (PANICKING)", "kind": "teacher"},
		"blurb": "The PT whistle has been stolen. There is a trail of clues, a sprint, and a gang of juniors with unexplained confidence.",
		"start": ["MY WHISTLE. My WHISTLE is gone. 23 years. Now silence. I did not know silence could be so... LOUD.", "A trail! A chocolate wrapper, a chewed lanyard, spit. Follow the clues. Then CATCH THE THIEF. ISHAAN, you run. LINE MEIN, line mein.", "Bring it back and I will let you skip PT. (I will not. But I will say it.)"],
		"steps": [
			{"type": "fetch", "text": "FOLLOW THE CLUES: SPORTS ROOM, 6-A CORRIDOR, BIKE SHED", "targets": [
				{"room": "sports_room", "x": 900, "label": "CHEWED LANYARD", "lines": ["A CHEWED LANYARD. The teeth marks are small. And proud."]},
				{"room": "corridor_6a", "x": 2000, "label": "FOIL WRAPPER", "lines": ["A CHOCOLATE WRAPPER. Dairy Milk. PT Sir's secret stash. This is an inside job. A CHOCOLATE job."]},
				{"room": "bike_shed", "x": 300, "label": "SPIT TRAIL", "lines": ["A trail of... whistle-spit. It leads to the shed. The shed is full of juniors. Oh no."]}]},
			{"type": "skill", "skill": "sports", "text": "SPRINT AFTER THE THIEF (ISHAAN: HOLD L AND RUN PAST THE DUST CLOUD IN 6-A)", "targets": [
				{"room": "corridor_6a", "x": 2100, "name": "THIEF'S DUST CLOUD", "label": "DUST CLOUD", "lines": ["ISHAAN BLURS. The thief's dust cloud settles. A tiny voice: 'NOT FAIR. HE IS A STATE-LEVEL ATHLETE.'", "The thief fled to the bike shed. Let's go."]}]},
			{"type": "fight", "text": "BEAT THE WHISTLE GANG IN THE BIKE SHED", "targets": [
				{"room": "bike_shed", "x": 500, "fight": "q_whistle", "ai": "loiter", "n": 3, "name": "WHISTLE GANG"}]},
			{"type": "talk", "text": "RETURN THE WHISTLE TO PT SIR (ASSEMBLY GROUND)", "targets": [
				{"giver": true, "lines": ["MY WHISTLE! My little baby! *TWEEEET* Oh. OH. That is the sound of FREEDOM.", "Everyone, LINE MEIN! ...Nobody is here. The echo is lining up for me. Beautiful.", "As promised: you may skip PT. (This is a lie.) (Take the juice.)"]}]}],
		"reward": ["coins:30", "marks:35", "item:juice", "card:pt_escape"], "done": ["TWEEEEET. Somewhere a kid develops a stomach ache. All is well."]},

	{"id": "chalk", "name": "CHALK SHORTAGE", "act": 2, "needs": ["duster"],
		"giver": {"room": "class_11a", "x": 110, "name": "CLASS MONITOR SHRUTI", "kind": "kid", "c": "a0c0a0"},
		"blurb": "The school has no chalk. There is, however, graffiti on every wall. Dev will erase 5 pieces, and find who has been hoarding all the chalk.",
		"start": ["We have NO CHALK. The board is blank. The teachers are trembling. A teacher without chalk is just a person who talks.", "But someone is writing graffiti EVERYWHERE. Which means someone has chalk. Dev, erase five of them. Class 11-A, the corridors.", "Then find the hoarder. I suspect Chemistry. They hoard everything. Chalk, goggles, my peace of mind."],
		"steps": [
			{"type": "skill", "skill": "duster", "text": "ERASE 5 GRAFFITI (DEV: HOLD L): 11-A x2, 6-A, 1ST FLOOR x2", "targets": [
				{"room": "class_11a", "x": 760, "y": 210, "name": "GRAFFITI", "label": "GRAFFITI", "lines": ["ERASED: 'BUNTY WAS HERE (2019).' The duster whispers: 'He has been here since 2019. Poor guy.'"]},
				{"room": "class_11a", "x": 1160, "y": 210, "name": "GRAFFITI", "label": "GRAFFITI", "lines": ["ERASED: 'MATHS MA\'AM = AALOO.' Underneath: 'AALOO IS A GOOD VEGETABLE. APOLOGIES TO AALOO.'"]},
				{"room": "corridor_6a", "x": 400, "y": 210, "name": "GRAFFITI", "label": "GRAFFITI", "lines": ["ERASED: 'RAHUL + ???' Someone loved this once. The duster, quietly, leaves a heart. Then erases it. Professional."]},
				{"room": "corridor_11", "x": 1200, "y": 210, "name": "GRAFFITI", "label": "GRAFFITI", "lines": ["ERASED: 'FREE PERIODS NOW.' The wall looks happier. The students, less."]},
				{"room": "corridor_11", "x": 2250, "y": 210, "name": "GRAFFITI", "label": "GRAFFITI", "lines": ["ERASED: 'THE DUSTER IS SUS.' The Duster Spirit: 'I resent this. I also kind of respect it.'"]}]},
			{"type": "talk", "text": "FIND THE CHALK HOARDER (LAB BOY IN THE PHYSICS LAB)", "targets": [
				{"room": "physics_lab", "x": 1250, "name": "LAB BOY 'CHALK BARON'", "kind": "kid", "c": "6a9ac0", "lines": ["Chalk? What chalk? I have no chalk. I have 4,000 pieces of chalk. These are for... physics.", "Force diagrams. Wave patterns. A model of my inner turmoil. It needs chalk. A LOT of chalk.", "...OK fine. Take it. Take the whole box. I will draw my turmoil in pencil. Like a normal person."]}]},
			{"type": "talk", "text": "DELIVER THE CHALK TO SHRUTI (CLASS 11-A)", "targets": [
				{"giver": true, "lines": ["CHALK! Real chalk! The board will have words again! I will write NAMES. I will write the names of EVERYONE.", "...I apologise. The power got to me. Take this."]}]}],
		"reward": ["coins:20", "marks:35", "junk:5", "card:monitor"], "done": ["The board is full of words. The words are your name. It is a warning."]},

	{"id": "prefect_tea", "name": "THE PREFECT'S TEA BREAK", "act": 2, "needs": ["tycoon"],
		"giver": {"room": "gate", "x": 640, "name": "JUNIOR PRATEEK", "kind": "kid", "c": "a0c0e0"},
		"blurb": "A junior's cricket ball was confiscated by a prefect who loves samosas. Golu can fix this with food and diplomacy.",
		"start": ["Bhaiyya! A prefect took my cricket ball. For 'safety'. It has been 3 weeks. I think he is playing with it.", "He is next to the 6-A corridor pillar, always watching the samosa smell. GOLU can BRIBE him (L, uses a food item).", "The ball is in the Reception drawer under 'CONFISCATED, NEVER RETURNED.' Please. I miss it."],
		"steps": [
			{"type": "skill", "skill": "tycoon", "text": "BRIBE THE PREFECT IN THE 6-A CORRIDOR (GOLU: L, USES 1 FOOD)", "targets": [
				{"room": "corridor_6a", "x": 1000, "name": "PREFECT AT HIS POST", "label": "PREFECT", "lines": ["The prefect takes the food. He eats with the solemnity of a monk. 'I was never here,' he whispers.", "He steps aside. Reception, drawer. Go."]}]},
			{"type": "fetch", "text": "GET THE CONFISCATED BALL FROM THE RECEPTION DRAWER", "targets": [
				{"room": "reception", "x": 1175, "label": "CONFISCATED BOX", "lines": ["CONFISCATED BOX: a cricket ball, three rubber bands, 1998's 'FUN' (in a bag, sealed). You take the ball."]}]},
			{"type": "talk", "text": "RETURN THE BALL TO PRATEEK (MAIN GATE)", "targets": [
				{"giver": true, "lines": ["MY BALL! Bhaiyya, you are a LEGEND. A SAINT. A man of the people.", "I will name my first bat after you. It will be a small bat. It will have your name. Maybe."]}]}],
		"reward": ["coins:15", "marks:30", "junk:4", "chem:tycoon,hero"], "done": ["A cricket ball, a small bat, and eternal hero worship. A fair price for a samosa."]},

	{"id": "bell_rope", "name": "THE BELL ROPE", "act": 2, "needs": ["rage"],
		"giver": {"room": "corridor_11", "x": 2250, "name": "PEON-JI", "kind": "teacher"},
		"blurb": "The bell-tower hatch is jammed shut. The bell rope hangs inside. Kabir can blast the hatch. What happens next is a question of conscience.",
		"start": ["Beta, the bell. It will not stop. I have a rope, a ladder, a hatch... a JAMMED hatch. Twenty years, I pulled this rope.", "Blast it open. KABIR, with L, on the roof by the water tanks. (It costs one insult charge. Get roasted first if you are empty.)", "Then... the rope. I do not know what to do with it. It is a MORAL question. You decide."],
		"steps": [
			{"type": "skill", "skill": "rage", "text": "BLAST THE BELL-TOWER HATCH ON THE WATER TANKS ROOF (KABIR: L)", "targets": [
				{"room": "tanks", "x": 1380, "y": 270, "name": "BELL-TOWER HATCH", "label": "HATCH", "lines": ["KABIR HOWLS. THE HATCH IS GONE. SO IS HIS VOICE FOR 4 SECONDS.", "Inside: a rope. A very old rope. It hums."]}]},
			{"type": "talk", "text": "DECIDE WHAT TO DO WITH THE BELL ROPE (TANKS ROOF)", "targets": [
				{"room": "tanks", "x": 1500, "name": "THE BELL ROPE", "kind": "sign", "lines": ["The rope hangs. Frayed at the top. Warm at the bottom, like it was just held.", "Twenty years of 'periods'. Twenty years of 'bell sir'. Twenty years of... a very loud morning.", "KABIR looks at you. 'CUT IT,' he says. He is not joking. He is also not wrong."],
					"choice": [
						{"label": "CUT THE ROPE", "give": "coins:40", "flag": "bell_cut", "line": "SNIP. A long silence. Then, from the PA: 'it is a recording.' It was never the rope. The bell is silent now. The school feels... suspicious."},
						{"label": "LEAVE IT", "give": "card:bell_ringer", "flag": "bell_kept", "line": "You tie a small knot. 'Noted.' The bell goes on. Somewhere a kid loses a minute of sleep, and finds his purpose."}]}]},
			{"type": "talk", "text": "TELL PEON-JI (FIRST-FLOOR CORRIDOR)", "targets": [
				{"giver": true, "lines": ["You... decided. Good. Whatever you did, I did not see.", "Twenty years, beta. I pulled that rope. Now somebody else will. Maybe nobody. Maybe the bell is just a bell.", "Take this. For the knees."]}]}],
		"reward": ["coins:10", "marks:40"], "done": ["The bell is what the bell is. Peon-ji has started painting the hatch. A new beginning."]},

	{"id": "library_fee", "name": "LIBRARY LATE FEE: 9 YEARS", "act": 2,
		"giver": {"room": "library", "x": 330, "name": "OVERDUE SENIOR", "kind": "kid", "c": "9a7a5a"},
		"blurb": "A senior owes 9 years of library fines (Rs. 1 per day). The ledger is on the librarian's desk. She is awake. She is always awake.",
		"start": ["I borrowed one book. 'Physics for the Impatient.' In Class 8. It is Class 12 now. The fine is... I cannot say the number.", "It is in the LEDGER. At the far end of the library. The librarian patrols. She has heard everything. She hears your thoughts.", "Sneak (crouch with DOWN, hide) and take the ledger. Bring it back within a minute before she notices. Please. My mother will find out."],
		"steps": [
			{"type": "fetch", "text": "SNEAK PAST THE LIBRARIAN AND TAKE THE LEDGER", "from": 80,
				"guards": [{"room": "library", "x": 520, "range": 160}, {"room": "library", "x": 950, "range": 200}],
				"targets": [{"room": "library", "x": 1180, "label": "OVERDUE LEDGER", "lines": ["THE LEDGER. 'ROHAN S. — 9 YRS, 14 DAYS. FINE: RS. 3,296.' It has a coffee stain shaped like a frown."]}]},
			{"type": "talk", "text": "BRING THE LEDGER BACK TO THE SENIOR IN 60s", "time": 60, "targets": [
				{"giver": true, "lines": ["The LEDGER! You are a hero. A thief, but a hero.", "I will return the book. I will pay the fine. I will wipe my name off the... oh. It says 'CARRY FORWARD TO NEXT YEAR.'", "...I will take your word for it. Here. For your trouble. And your silence."]}]}],
		"reward": ["coins:25", "marks:30", "junk:5", "card:sleepy"], "done": ["The fine is still due. But the senior has stopped sweating. Progress."]},

	{"id": "photo", "name": "THE 1923 PHOTO", "act": 2, "needs": ["hero"],
		"giver": {"room": "reception", "x": 900, "name": "HISTORY SIR", "kind": "teacher"},
		"blurb": "The photo of 1923 hides a tall man who is not aging. Adi's MEASURE can follow the thread: reception, library, banyan, store room.",
		"start": ["There is a photo on the wall. 1923. A very tall man in the back row, smiling. He is smiling in EVERY batch photo. Since 1923.", "Adi, you have the eye for it. MEASURE the wall. Then follow where it points: library shelf, banyan trunk, store-room runes.", "I am a history teacher. I am afraid of history. Find the truth and tell me nothing."],
		"steps": [
			{"type": "skill", "skill": "hero", "text": "MEASURE THE PHOTO WALL (ADI: HOLD L) IN RECEPTION", "targets": [
				{"room": "reception", "x": 700, "y": 200, "name": "PHOTO WALL (BACK ROW)", "label": "PHOTO", "lines": ["ADI MEASURES. Behind the photo frame: pencil, almost invisible: 'THE LIBRARY. THE THIRD SHELF. VOL. 0.'", "Whoever wrote this had very neat handwriting. It is also, somehow, angry."]}]},
			{"type": "skill", "skill": "hero", "text": "MEASURE THE 3RD SHELF (ADI) IN THE LIBRARY", "targets": [
				{"room": "library", "x": 700, "y": 200, "name": "THE THIRD SHELF", "label": "SHELF", "lines": ["A SPINE, SMUDGED: 'ATTENDANCE, 1923. ONE STUDENT, NOT STRUCK OFF.'", "Inside, a margin note: 'HE ONLY WROTE TO ONE TREE. SEE THE BANYAN.'"]}]},
			{"type": "skill", "skill": "hero", "text": "MEASURE THE CARVED NAMES (ADI) AT THE BANYAN", "targets": [
				{"room": "banyan", "x": 400, "y": 210, "name": "CARVED NAMES", "label": "CARVINGS", "lines": ["Among 3000 years of 'FAIL', a small clean word: 'ASHU'. Underneath: 'THE LAST ROOM IS UNDER THE KITCHEN. THE BOLT IS NOT RUSTED.'", "'ASHU' has been underlined three times. By someone who wanted to be remembered."]}]},
			{"type": "skill", "skill": "hero", "text": "MEASURE THE RUNE WALL (ADI) IN THE UNDERGROUND STORE ROOM", "targets": [
				{"room": "store_room", "x": 900, "y": 220, "name": "RUNE WALL", "label": "RUNES", "lines": ["ADI MEASURES THE RUNES. THEY ARE NOT RUNES. THEY ARE A TIME-TABLE.", "'MONDAY: ASSEMBLY. TUESDAY: ASSEMBLY. ...MONDAY: FINAL EXAM. FOR 3000 YEARS.'", "At the bottom, in pencil: 'A.' He was not a monster. He was a student who never got his results."]}]}],
		"auto_done": true, "reward": ["card:photo_1923", "coins:40", "marks:60", "chem:hero,duster"], "done": ["History Sir has taken three days off. 'Medically.' He is better now."]},

	{"id": "pen_league", "name": "PEN FIGHT LEAGUE", "act": 1,
		"giver": {"room": "class_11a", "x": 340, "name": "PEN CAPTAIN", "kind": "kid", "c": "9a5cff"},
		"blurb": "Five ranked pen-fighters around school. Beat them all. The desk is wood. The rules are ancient. The pens are not.",
		"start": ["Aye, newbie. You want a name in this school? Win the PEN FIGHT LEAGUE.", "Five ranked fighters, around the school. Flick your pen. Knock theirs off the desk. First to 2 rounds.", "Unlock better pens as you win: Reynolds (heavy), Gel (fast), and the 4-colour pen (don't ask what it did to Sharma). Good luck."],
		"steps": [
			{"type": "pen", "text": "BEAT THE 5 RANKED PEN FIGHTERS (RANK 5 TO RANK 1)", "targets": [
				{"room": "canteen", "x": 250, "name": "RANK 5: DESK-DRUMMER DEEPAK", "kind": "kid", "c": "d08a5a", "opp": "deepak", "lines": ["You? Pen fight? Ha. Sit.", "I have been drumming this desk since Class 6. The desk knows me. The desk is on MY side."]},
				{"room": "corridor_6a", "x": 1750, "name": "RANK 4: SHARMA'S SON", "kind": "kid", "c": "d04a4a", "opp": "sharma", "lines": ["My father is a doctor. My mother is a doctor. My PEN is an engineer.", "I will destroy you. Gently. With a gel pen."]},
				{"room": "corridor_11", "x": 2300, "name": "RANK 3: ANKIT 'REYNOLDS'", "kind": "kid", "c": "4a6ab0", "opp": "ankit", "lines": ["I use ONE pen. A Reynolds. It is heavy. It is blue. It is my identity.", "I never flick first. I flick LAST. Come on. I will wait."]},
				{"room": "reception", "x": 500, "name": "RANK 2: SENIOR NIB NAIR", "kind": "kid", "c": "6a3a8a", "opp": "nair", "lines": ["A newcomer. How sweet. Sit down. Let me show you a REAL pen fight.", "*bumps the desk with his knee* Oops. Earthquake. Very common in this building."]},
				{"room": "gate", "x": 170, "name": "RANK 1: THE FOUR-COLOUR KID", "kind": "kid", "c": "e0302a", "opp": "kapoor", "lines": ["You made it to the gate. Nobody makes it to the gate.", "I have a FOUR-COLOUR pen. It has four tips. Each tip is a different mistake. I am the final boss of this hallway."]}]},
			{"type": "talk", "text": "REPORT TO THE PEN CAPTAIN (CLASS 11-A)", "targets": [
				{"giver": true, "lines": ["All five?! The Four-Colour Kid, too?! He has not lost since Class 9.", "You are officially a Ranked Pen-Fighter. Here is your license. It is a sticky note. Do not lose it. It is also the trophy."]}]}],
		"reward": ["coins:50", "marks:60", "card:dead_pens", "chem:pen,duster"], "done": ["You are now ranked in the PEN FIGHT LEAGUE. Please tell no one. Everyone knows."]},

	{"id": "pen_champion", "name": "THE 2019 RIVAL", "act": 2, "flag": "pen_respect",
		"giver": {"room": "class_11a", "x": 1130, "name": "PK'S OLD DESK", "kind": "desk"},
		"blurb": "PK's old desk is covered in a rivalry from 2019. The rival is still out there, in the physics lab. Pen to pen.",
		"start": ["PK's old desk. Carved: 'PK vs ???? - 2019. 14-14.' Underneath: 'ONE MORE. -PK'", "The rival never finished. They say he waits in the physics lab for a challenger. With a four-colour pen. And a grudge."],
		"steps": [
			{"type": "pen", "text": "BEAT THE 2019 CHAMPION IN THE PHYSICS LAB", "targets": [
				{"room": "physics_lab", "x": 420, "name": "THE 2019 CHAMPION", "kind": "kid", "c": "202030", "opp": "pendragon", "lines": ["...You hold the same pen. The same grip. Does PK still... flick left?", "14-14. For six years. I did not forget. I did not move on. I am a patient man. Sit."]}]},
			{"type": "talk", "text": "TELL THE OLD DESK THE SCORE (CLASS 11-A)", "targets": [
				{"giver": true, "lines": ["You carve '15-14' under PK's line. The desk glows, just a little. Then it stops.", "The old rival's note, on the underside: 'GOOD GAME. TELL HIM: THE REMATCH WAS NEVER ABOUT WINNING.'"]}]}],
		"reward": ["coins:60", "marks:80", "card:toilet", "chem:pen,hero"], "done": ["15-14. PK has not been told. PK knows."]},

	{"id": "answer_key", "name": "THE ANSWER KEY", "act": 2, "needs": ["pen"],
		"giver": {"room": "corridor_11", "x": 600, "name": "SMUG TOPPER", "kind": "kid", "c": "b0b0d0"},
		"blurb": "A topper claims the key to the exam answer key hangs on a hook in the staff room. PK will flick it down. Then there is a locked almirah.",
		"start": ["I am NOT cheating. I am 'verifying my answers against the official source, in advance.'", "The almirah key hangs in the staff room, on a hook, just out of reach. PK, FLICK it down (L). Then pick the almirah lock in this corridor.", "I would do it myself but I am BUSY. Studying. Obviously. (Please hurry. The exam is Monday.)"],
		"steps": [
			{"type": "skill", "skill": "pen", "text": "FLICK THE KEY OFF ITS HOOK IN THE STAFF ROOM (PK: L)", "targets": [
				{"room": "staff_room", "x": 300, "y": 110, "name": "KEY ON A HOOK", "label": "KEY", "lines": ["THWIP. PK's pen clips the hook. The key drops into his hand. He does not look surprised. He looks smug.", "'I did not throw a pen. I submitted an answer.'"]}]},
			{"type": "skill", "skill": "pen", "text": "PICK THE ALMIRAH LOCK (PK: L) IN THE FIRST-FLOOR CORRIDOR", "targets": [
				{"room": "corridor_11", "x": 2200, "name": "LOCKED ALMIRAH", "label": "ALMIRAH", "lines": ["CLICK. The almirah opens. Inside: a stack of papers marked 'DO NOT READ' (the answer key), 14 chocolates, and a note from Maths Ma'am: 'Not cheating if you are caught.'"]}]},
			{"type": "talk", "text": "HAND THE KEY TO THE SMUG TOPPER (FIRST-FLOOR CORRIDOR)", "targets": [
				{"giver": true, "lines": ["I... I did not need this. I knew the answers. Obviously.", "...Q7 is 'B'? Are you sure? I put 'C'. OK. Thank you. Here. Never tell anyone I said this: I was scared."]}]}],
		"reward": ["coins:25", "marks:40", "junk:5", "card:topper_6th"], "done": ["The topper passes. Unfortunately. The school is now 4% more dishonest. Worth it."]},
]


# ================================================================ lookup / state
static func get_q(id: String) -> Dictionary:
	for q in LIST:
		if q["id"] == id:
			return q
	return {}


static func st(id: String) -> Dictionary:
	var qs: Dictionary = Game.state["quests"]
	if not qs.has(id):
		qs[id] = {"step": 0, "done": false, "got": [], "on": false}
	return qs[id]


static func started(id: String) -> bool:
	return bool(Game.state["quests"].get(id, {}).get("on", false))


static func is_done(id: String) -> bool:
	return bool(Game.state["quests"].get(id, {}).get("done", false))


static func step_of(id: String) -> int:
	return int(Game.state["quests"].get(id, {}).get("step", 0))


static func cur_step(id: String) -> Dictionary:
	var q := get_q(id)
	var i := step_of(id)
	if q.is_empty() or i >= q["steps"].size():
		return {}
	return q["steps"][i]


## Rooms any part of the quest touches.
static func rooms_of(q: Dictionary) -> Array:
	var out: Array = [q["giver"]["room"]]
	for s in q["steps"]:
		for t in s["targets"]:
			if t.has("room") and not out.has(t["room"]):
				out.append(t["room"])
	return out


## Characters whose field skill the quest needs (also q.needs).
static func chars_of(q: Dictionary) -> Array:
	var out: Array = q.get("needs", []).duplicate()
	for s in q["steps"]:
		if s["type"] == "skill" and not out.has(s["skill"]):
			out.append(s["skill"])
		if s.has("carrier") and not out.has(s["carrier"]):
			out.append(s["carrier"])
	return out


## "locked" (not offered yet) | "available" | "active" | "done"
static func status(id: String) -> String:
	if is_done(id):
		return "done"
	if started(id):
		return "active"
	var q := get_q(id)
	if q.is_empty() or int(Game.state.get("act", 0)) < int(q.get("act", 0)) and not Game.cli.has("allrooms"):
		return "locked"
	if q.has("flag") and not Game.flag(str(q["flag"])):
		return "locked"
	for r in rooms_of(q):
		if not Layout.room_open(str(r)):
			return "locked"
	for ch in chars_of(q):
		if not Game.state["roster"].has(ch):
			return "locked"
	return "available"


static func start(id: String) -> void:
	var s := st(id)
	s["on"] = true
	s["step"] = 0
	s["got"] = []
	_arm_timer(id)
	Game.event.emit("quest", {"id": id, "what": "start"})


static func _arm_timer(id: String) -> void:
	var step := cur_step(id)
	var s := st(id)
	if step.has("time"):
		s["t"] = float(step["time"])
	else:
		s.erase("t")


static func active_ids() -> Array:
	var out: Array = []
	for q in LIST:
		if started(q["id"]) and not is_done(q["id"]):
			out.append(q["id"])
	return out


## Target dicts of the current step with their index and done flag: [{"ti", "done", ...target}].
static func targets(id: String) -> Array:
	var step := cur_step(id)
	var q := get_q(id)
	var out: Array = []
	if step.is_empty():
		return out
	var got: Array = st(id).get("got", [])
	for ti in step["targets"].size():
		var t: Dictionary = step["targets"][ti].duplicate()
		if t.get("giver", false):
			t["room"] = q["giver"]["room"]
			t["x"] = q["giver"]["x"]
			t["name"] = q["giver"]["name"]
		t["ti"] = ti
		t["done"] = got.has(ti)
		out.append(t)
	return out


## Rooms with an unfinished target of an active quest -> count (map markers).
static func active_rooms() -> Dictionary:
	var out := {}
	for id in active_ids():
		for t in targets(id):
			if not t["done"]:
				out[t["room"]] = int(out.get(t["room"], 0)) + 1
	return out


static func step_progress(id: String) -> String:
	var ts := targets(id)
	var n := 0
	for t in ts:
		if t["done"]:
			n += 1
	return "%d/%d" % [n, ts.size()]


# ================================================================ progress
## Marks one target of the current step done. Returns a toast string ("" if nothing happened).
static func target_done(id: String, ti: int) -> String:
	if not started(id) or is_done(id):
		return ""
	var s := st(id)
	var got: Array = s["got"]
	if got.has(ti):
		return ""
	got.append(ti)
	var step := cur_step(id)
	if got.size() < step["targets"].size():
		return "HOMEWORK: %s  %d/%d" % [get_q(id)["name"], got.size(), step["targets"].size()]
	s["step"] = int(s["step"]) + 1
	s["got"] = []
	var q := get_q(id)
	if int(s["step"]) >= q["steps"].size():
		return complete(id)
	_arm_timer(id)
	Game.event.emit("quest", {"id": id, "what": "step"})
	return "STEP DONE: %s" % q["name"]


static func complete(id: String) -> String:
	var q := get_q(id)
	var s := st(id)
	s["done"] = true
	s["on"] = true
	s.erase("t")
	var SchoolS = load("res://scripts/world/school.gd")
	var parts: Array = []
	for r in q["reward"]:
		var m: String = SchoolS.apply_give(str(r))
		if m != "":
			parts.append(m)
	Game.event.emit("quest", {"id": id, "what": "done"})
	if Game.state.get("tracked", "") == id:
		Game.state["tracked"] = ""
	return "HOMEWORK DONE: %s!  %s" % [q["name"], "  ".join(parts)]


## Step timer ran out: back one step (re-take the order).
static func fail_timer(id: String) -> void:
	var s := st(id)
	s["step"] = maxi(0, int(s["step"]) - 1)
	s["got"] = []
	_arm_timer(id)


static func status_count(kind: String) -> int:
	var n := 0
	for q in LIST:
		if status(q["id"]) == kind:
			n += 1
	return n


## Count of finished quests / total.
static func done_count() -> int:
	var n := 0
	for q in LIST:
		if is_done(q["id"]):
			n += 1
	return n


## Where is the thing to do next? (room id of the first unfinished target, "" if none)
static func next_room(id: String) -> String:
	for t in targets(id):
		if not t["done"]:
			return str(t["room"])
	return ""
