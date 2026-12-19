extends RefCounted
## 21 pairs x 3 ranks = 63 chemistry talk-scenes (canteen interludes). Scene ids: chem_<a>_<b>_<rank> with a<b alphabetical.
## Each scene ends with {"chem": [a, b, rank]}. Cutscene player resolves them via Chem.scene(id).
## Rank 3 = personal theme moment.  Locked: rage+sports r1 = morning detentions, rage+pen r1 needs flag "pen_respect".

const RANK_ACT := [1, 3, 4]  ## minimum campaign act for rank 1/2/3
const BGS := ["canteen", "terrace", "banyan"]

# [title, [ [who, line], ... ]] x 3 per pair
const PAIRS := {
	"duster+hero": [
		["CHALK AND CARD", [["duster_spirit", "The blank kid. He's quiet. I like quiet. He never touches the board."], ["duster", "..."], ["hero", "Is it talking about me?"], ["duster", "(nods)"]]],
		["WIPE THE SLATE", [["hero", "Dev, do you ever feel like erased and rewritten?"], ["duster", "Every day."], ["duster_spirit", "He means he's a monitor. It's a joke. We've been practising."], ["hero", "That was a joke?"]]],
		["BOARD AND BENCH", [["duster_spirit", "He's saying the back bench is the only place you can see the whole class."], ["hero", "That's why I sit there."], ["duster", "Same."], ["duster_spirit", "They are two idiots who understand each other. I'm deeply moved. I'm also a duster."]]],
	],
	"duster+pen": [
		["WRITTEN AND ERASED", [["pen", "A duster and a pen walk into a classroom. One of us is leaving."], ["duster_spirit", "Please. I've erased better writers than you."], ["pen", "He CAN hear him?", "shock"], ["duster", "(nods slowly)"]]],
		["PERMANENT MARKER", [["pen", "Do not wipe my wall of pens."], ["duster_spirit", "I wipe what I want."], ["duster", "..."], ["pen", "Dev says you may wipe the left half. Fine. A treaty."]]],
		["THE LAST WORD", [["pen", "We are rivals by trade. But I will say this: no pen has ever outlived a duster."], ["duster_spirit", "And no duster has ever written a love letter."], ["pen", "...You make an excellent point."], ["duster", "(smiles, small, genuine)"]]],
	],
	"duster+rage": [
		["HOT HEAD, COLD BOARD", [["rage", "Why does your duster stare at me?"], ["duster_spirit", "Because he explodes at nothing. It's very restful."], ["duster", "..."], ["rage", "I hate it when he laughs silently."]]],
		["SMUDGE AND BLAST", [["rage", "What if I blow up and you smudge the explosion?"], ["duster_spirit", "That's... actually how fire safety works."], ["rage", "SO YOU'RE A FIRE EXTINGUISHER?"], ["duster", "(nods)"]]],
		["AFTER THE FIRE", [["rage", "You never get mad, Dev."], ["duster_spirit", "He gets mad. He just does it in chalk."], ["rage", "...I'd like to see that."], ["duster", "Give it time."]]],
	],
	"duster+sports": [
		["REACH AND RUN", [["sports", "Can you lend me the duster? To hit a ball."], ["duster_spirit", "I am NOT a bat."], ["sports", "I think it said no."], ["duster", "(nods)"]]],
		["CROSS SLASH", [["sports", "If I dash through and you slash across, we get an X."], ["duster_spirit", "X marks the spot."], ["sports", "And the spot is the teacher."], ["duster", "(a grin)"]]],
		["PHYSICAL EDUCATION", [["sports", "Dev, I'll teach you to run."], ["duster_spirit", "He doesn't run. He glides. With purpose."], ["sports", "That's called a walk."], ["duster", "...Walk. Purposeful."]]],
	],
	"duster+tech": [
		["SPIRIT IN THE MACHINE", [["tech", "I need to study the talking duster. For science."], ["duster_spirit", "I'm not a USB drive."], ["tech", "It speaks! Can I ask a question?"], ["duster", "...No."]]],
		["DEBUG", [["tech", "I ran the duster through every scan. No chip. No transmitter. No battery."], ["duster_spirit", "I run on spite."], ["tech", "That's renewable."], ["duster", "(nods)"]]],
		["1947", [["tech", "I found old CCTV logs. A man with a duster, drawing a circle of chalk."], ["duster_spirit", "...I'll tell you that one myself."], ["tech", "Then I'll restore the footage. For when you're ready."], ["duster", "...Thank you."]]],
	],
	"duster+tycoon": [
		["CHALK-FREE LUNCH", [["tycoon", "Dev. Eat. You're a skeleton."], ["duster", "..."], ["duster_spirit", "He says he doesn't eat chalk."], ["tycoon", "Good. That's a start."]]],
		["TIFFIN DIPLOMACY", [["tycoon", "I'll pack you a tiffin. Everyone needs a tiffin."], ["duster_spirit", "I don't have a stomach."], ["tycoon", "Not you. HIM."], ["duster", "(quiet) ...Thank you."]]],
		["SIT WITH ME", [["tycoon", "Sit with me at lunch. Every day."], ["duster", "..."], ["duster_spirit", "He says yes. He says it with his whole body."], ["tycoon", "I can see that. Look at those shoulders."]]],
	],
	"hero+pen": [
		["RULER AND PEN", [["pen", "You carry a steel ruler. Do you also keep pens?"], ["hero", "One. It's out of ink."], ["pen", "That's not a pen. That's a memory."], ["hero", "That's what I told the teacher."]]],
		["MEASURE TWICE, WRITE ONCE", [["pen", "A true writer measures twice and writes once."], ["hero", "A true student never writes at all."], ["pen", "Then we are opposites. Let us become allies."], ["hero", "Fine. But I'm not touching your wall."]]],
		["THE BACKBENCH PROTOCOL", [["pen", "I will give you the best pen I own."], ["hero", "The Reynolds?"], ["pen", "That one is not mine to give."], ["hero", "No. I'll keep the broken one. It reminds me who I am."]]],
	],
	"hero+rage": [
		["THE QUIET AND THE LOUD", [["rage", "WHY DON'T YOU EVER SHOUT?"], ["hero", "I don't have enough to say."], ["rage", "THAT'S A TERRIBLE REASON."], ["hero", "It's the only one I have."]]],
		["FIRST FRIEND", [["rage", "Adi. Why did you stand next to me in the fight?"], ["hero", "You were burning. Someone had to stand in the smoke."], ["rage", "...That's the nicest thing I've ever heard from a backbencher."], ["hero", "I'm a very low bar."]]],
		["STORED FEELINGS", [["rage", "I'm storing everything. Every insult. For a day I need it."], ["hero", "And what do you do with them?"], ["rage", "I spend them on you. When you need it."], ["hero", "Then I'll try to need it less."]]],
	],
	"hero+sports": [
		["SLOW AND FAST", [["sports", "Adi, why are you walking? There's a bell."], ["hero", "I walk because I like to arrive."], ["sports", "I arrive. I just also... run."], ["hero", "That's why you're tired."]]],
		["THE DASH-THROUGH", [["sports", "If I dash through and you hit the opening..."], ["hero", "We'd call it teamwork."], ["sports", "We'd call it Wednesday."], ["hero", "I don't have enough Wednesdays."]]],
		["THE LAST LAP", [["sports", "I've never beaten the school record. Not once."], ["hero", "You beat it every morning. Nobody counts."], ["sports", "...Count with me."], ["hero", "One."]]],
	],
	"hero+tech": [
		["MEASURING THE GLOW", [["tech", "Hold still. I'm measuring your knuckles."], ["hero", "They tickle."], ["tech", "It's 11 percent more energy than the sun at noon."], ["hero", "That's a lot for a backbencher."]]],
		["THE COUNTER", [["tech", "I built a counter. It tracks your hits live. It goes up to 100."], ["hero", "What happens at 100?"], ["tech", "I'd like to find out. Scientifically."], ["hero", "That's what everyone says."]]],
		["DEBUGGING ADI", [["tech", "I ran your card through every tool. It's not blank."], ["hero", "It looks blank."], ["tech", "It's written in a font nobody can see. I'll find it. I swear."], ["hero", "Thanks, Neel."]]],
	],
	"hero+tycoon": [
		["FREE SAMOSA", [["tycoon", "Eat. You look like a man with no marks."], ["hero", "I have no marks."], ["tycoon", "Good. A man with no marks can eat without guilt."], ["hero", "That's the best thing anyone has said all week."]]],
		["THE TIFFIN DEAL", [["tycoon", "I'll feed you, you feed the enemy to the floor. Deal?"], ["hero", "Deal."], ["tycoon", "That's how my father ran the canteen. Feed. Punch. Repeat."], ["hero", "It's a good system."]]],
		["EMPTY SEAT", [["tycoon", "Adi, I saved you a seat. At lunch. Every day."], ["hero", "Every day?"], ["tycoon", "Since the day we met. You always said later."], ["hero", "I'm here now."]]],
	],
	"pen+rage": [
		["PAPERWORK", [["pen", "Your anger is poorly filed. Allow me to organise it."], ["rage", "You CAN'T FILE ME."], ["pen", "I have filed worse."], ["rage", "...Okay. Slowly."]]],
		["PAPERWORK STORM", [["rage", "What if I light your pens?"], ["pen", "They would become shrapnel. Ignited shrapnel."], ["rage", "That's called PAPERWORK STORM."], ["pen", "I'll note it. In a very small notebook."]]],
		["INK AND ASH", [["pen", "A pen is a small controlled explosion. Ink on paper."], ["rage", "And me?"], ["pen", "You are an uncontrolled one. I would not change that."], ["rage", "...Thanks. I think."]]],
	],
	"pen+sports": [
		["LIGHT AND LIGHTER", [["sports", "I keep losing my pens."], ["pen", "You're dropping them while running."], ["sports", "Is that a crime?"], ["pen", "It is a donation. I accept."]]],
		["RELAY", [["pen", "I throw a pen. You carry it. We deliver it to the enemy's eye."], ["sports", "That's the worst plan I've ever heard."], ["pen", "I know. I love it."], ["sports", "Me too."]]],
		["GOLDEN PEN", [["pen", "I have a gold pen. It's for the one who finishes first."], ["sports", "I'm always first."], ["pen", "Then it's yours. Don't lose it."], ["sports", "I'll hold it like a baton."]]],
	],
	"pen+tech": [
		["STATIONERY AND SILICON", [["tech", "Your pens are low-tech."], ["pen", "Your drone is a toaster."], ["tech", "It's a LIGHT toaster."], ["pen", "It's a good toaster. I respect it."]]],
		["SMART PEN", [["tech", "What if I put a camera in your pen?"], ["pen", "It would be a pen with a camera."], ["tech", "A SMART pen."], ["pen", "...Mine would be sentient."]]],
		["THE ARMY OF THINGS", [["pen", "I command pens. You command drones."], ["tech", "Together we command... things."], ["pen", "THINGS. It is the best name for an army."], ["tech", "It's very vague."]]],
	],
	"pen+tycoon": [
		["PEN AND PARATHA", [["tycoon", "Do you eat, PK?"], ["pen", "I write. It sustains me."], ["tycoon", "That's not food."], ["pen", "It is, if you do it right."]]],
		["MENU WRITING", [["pen", "I will write your menu in the finest calligraphy."], ["tycoon", "It's a samosa menu."], ["pen", "The finest samosa menu in the history of samosas."], ["tycoon", "...That's the best deal I've heard."]]],
		["THE SPECIAL OF THE DAY", [["tycoon", "I'll cook. You write the specials on the board."], ["pen", "A partnership of art and appetite."], ["tycoon", "Appetite is art."], ["pen", "I'll note that."]]],
	],
	"rage+sports": [
		["MORNING DETENTION", [["rage", "Why are we both in detention at six AM?"], ["sports", "Because on Monday you exploded and I ran. We both left a mark."], ["rage", "I left a CRATER."], ["sports", "I left a speed bump."]]],
		["MORNING DETENTION II", [["sports", "You're late."], ["rage", "I'm NEVER late. I'm timed differently."], ["sports", "Then run with me. Slow enough that you don't blow up."], ["rage", "That's the dumbest idea. Fine."]]],
		["EXPLOSIVE COUNTER-ATTACK", [["sports", "If I bait them, you blast them."], ["rage", "I like it when you're bait."], ["sports", "I'm FAST bait."], ["rage", "You're the best bait I've ever used."]]],
	],
	"rage+tech": [
		["SHORT FUSE, LONG CODE", [["tech", "Kabir. Your outbursts have a pattern."], ["rage", "NO THEY DON'T."], ["tech", "Every ninety seconds."], ["rage", "...That's very specific."]]],
		["INSULT LOGGING", [["tech", "I built a counter for your insult tank."], ["rage", "I don't need a counter."], ["tech", "It's already at fourteen."], ["rage", "FOURTEEN?! Show me."]]],
		["OVERCLOCKED", [["rage", "Neel. Can you make me explode on a schedule?"], ["tech", "That's called a timer."], ["rage", "I like timers."], ["tech", "Then you'll love me."]]],
	],
	"rage+tycoon": [
		["COMFORT FOOD", [["tycoon", "Kabir, you look angry."], ["rage", "I'M ALWAYS ANGRY."], ["tycoon", "Eat this. It's called a laddoo."], ["rage", "...It's good. HOW DARE YOU."]]],
		["HOT AND HEAVY", [["tycoon", "You're the fire. I'm the oven."], ["rage", "That's a TERRIBLE metaphor."], ["tycoon", "Not for a samosa."], ["rage", "...Okay. It's not terrible."]]],
		["SPICE LEVEL", [["rage", "What's the spiciest thing you serve?"], ["tycoon", "My mother's pickle."], ["rage", "I'LL TRY IT."], ["tycoon", "No. You'll explode."]]],
	],
	"sports+tech": [
		["SPEED AND SENSORS", [["tech", "I've tracked your speed. Forty kilometres an hour."], ["sports", "That's slow. I'm tired today."], ["tech", "That's faster than my bicycle."], ["sports", "I'll slow down for the bicycle."]]],
		["THE LAP SENSOR", [["tech", "I put a sensor on the track. It logs every lap."], ["sports", "I hate it."], ["tech", "You've done 412 laps this week."], ["sports", "...That's a lot of laps."]]],
		["FIELD DAY", [["tech", "Ishaan, I built you a stopwatch."], ["sports", "I don't need one. I've got a heartbeat."], ["tech", "Then I built you a heartbeat."], ["sports", "...That's the nicest thing a machine has ever done."]]],
	],
	"sports+tycoon": [
		["GLUCOSE", [["sports", "I'm starving. I haven't eaten in two hours."], ["tycoon", "Two HOURS? You're a skeleton."], ["sports", "I'm FAST."], ["tycoon", "You're a fast skeleton. Eat."]]],
		["FREE REFILL", [["tycoon", "Refill's free for you. Always."], ["sports", "Why?"], ["tycoon", "Because you run. And I feed. And together we're a restaurant."], ["sports", "I love it."]]],
		["THE FEAST AFTER", [["sports", "If we win, I'll race you to the canteen."], ["tycoon", "I'll be there first."], ["sports", "You're slow."], ["tycoon", "I own the door."]]],
	],
	"tech+tycoon": [
		["SOLDERING AND SAMOSAS", [["tech", "I need a flux for soldering."], ["tycoon", "I have oil."], ["tech", "That's not flux."], ["tycoon", "It's all flux if you believe."]]],
		["JUNK-FOOD ECONOMY", [["tycoon", "I'll buy your junk. At fair price."], ["tech", "A samosa for a motor?"], ["tycoon", "Two samosas."], ["tech", "That's the best deal of my life."]]],
		["THE SHOP", [["tycoon", "Let's open a shop. Parts and food."], ["tech", "Hardware and hot snacks."], ["tycoon", "I'll call it NEEL & GOLU."], ["tech", "No, no. GOLU & NEEL."], ["tycoon", "We'll flip a samosa."]]],
	],
}


static func pair_ids() -> Array:
	var out := []
	for k in PAIRS:
		out.append(String(k).split("+"))
	return out


static func scene_id(a: String, b: String, rank: int) -> String:
	var p := [a, b]
	p.sort()
	return "chem_%s_%s_%d" % [p[0], p[1], rank]


static func all_ids() -> Array:
	var out := []
	for k in PAIRS:
		var ab: PackedStringArray = String(k).split("+")
		for r in range(1, 4):
			out.append(scene_id(ab[0], ab[1], r))
	return out


## Build the step list for a chem scene id; [] if unknown.
static func scene(id: String) -> Array:
	if not id.begins_with("chem_"):
		return []
	for k in PAIRS:
		var ab: PackedStringArray = String(k).split("+")
		for r in range(1, 4):
			if scene_id(ab[0], ab[1], r) == id:
				var ent: Array = PAIRS[k][r - 1]
				var steps: Array = [{"bg": BGS[r - 1]}, {"music": "warm"}]
				for ln in ent[1]:
					var who: String = ln[0]
					steps.append([who, ln[1]] if ln.size() < 3 else [who, ln[1], ln[2]])
				steps.append({"chem": [ab[0], ab[1], r]})
				return steps
	return []


## Prerequisites beyond the act number. Returns {"act": int, "flag": String?}.
static func prereq(a: String, b: String, rank: int) -> Dictionary:
	var d := {"act": RANK_ACT[rank - 1]}
	var key: String = Game.pair_key(a, b)
	if key == "pen+rage" and rank == 1:
		d["flag"] = "pen_respect"
	if key == "rage+sports" and rank == 1:
		d["act"] = 1
	return d


## Next-rank scenes ready to watch: [{"id","a","b","rank","title"}].
static func available() -> Array:
	var out := []
	var roster: Array = Game.state.get("roster", [])
	var act: int = int(Game.state.get("act", 0))
	for k in PAIRS:
		var ab: PackedStringArray = String(k).split("+")
		if not (roster.has(ab[0]) and roster.has(ab[1])):
			continue
		var cur: int = int(Game.state["chem"].get(Game.pair_key(ab[0], ab[1]), 0))
		var rank := cur + 1
		if rank > 3:
			continue
		var pr: Dictionary = prereq(ab[0], ab[1], rank)
		if act < int(pr["act"]):
			continue
		if pr.has("flag") and not Game.flag(pr["flag"]):
			continue
		out.append({"id": scene_id(ab[0], ab[1], rank), "a": ab[0], "b": ab[1], "rank": rank,
			"title": "%s + %s: %s" % [Game.NAMES[ab[0]], Game.NAMES[ab[1]], PAIRS[k][rank - 1][0]]})
	return out
