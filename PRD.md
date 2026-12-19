ELEVENTH GRADE — MASTER PRD v3.0 (THE ONLY DOCUMENT)
Engine: Godot 4.3+ | PC | 640x360 pixel-art, integer-scaled. Side-scrolling school brawler + MvC-style 2v2 tag arena fights.

== 1 OVERVIEW
1.1 The most useless grade of everyone's life, as a game. Last exam day, an immortal god wakes under an Indian school, stamps 7
cursed report cards, and forces the students into a battle royale of 2v2 tag duos — you play the powerless kid whose blank card hides the ending.
1.2 PILLARS
- FUNNY FIRST: Indian school comedy — canteen economics, PT whistle trauma, PTM dread, gossip chains, meme references (renamed in-game).
- COOL SECOND: shonen spectacle — explosions, speed phasing, bankai duster, glowing knuckles, screen-crack finishers.
- TAG IS EVERYTHING: every fight is 2v2 MvC-style. Swap, assists, combo extensions, duos with story chemistry. No solo fights.
- SCHOOL IS THE WEAPON: every power is a school mechanic weaponized.
- THE BELL IS THE TIMER: shrinking safe zone; outside it is the fear zone ("parents are coming") — cinematic instakill.
1.3 River City Girls walk rhythm + MvC3 fight juice + Roll No 21 humor. Tone: school comedy that accidentally becomes a mythological epic.
1.4 A demi-god "failing" for 5000 years builds the one student who can grade him. The backbencher wins by showing up.

== 2 STRUCTURE
2.1 River City Girls model — side-scrolling corridors + locked MvC arena stages. Corridors: walk-right, mob fights, smashable lockers
(items). Arena doors lock for duo fights.
2.2 LOOP: Corridor walk → mob encounter (10-20s) → arena door → TAG FIGHT vs rival duo → reward (map unlock / cutscene / assist /
collectible) → canteen interlude (heal, shop, chemistry talk-scenes) → next corridor.
2.3 FAIL: Duo KO = Detention Room (retry + training dummy + combo practice). Fear-zone catch = scripted cutscene death, restart at room
edge. Shame damage (Act 4+) lowers max HP until you win a fight.
2.4 SAFE ZONE: bell rings continuously; every N minutes the in-session region shrinks (corridors go dark/red). Timed objective per act:
reach the arena before the bell ends. Parents walk fear zones as invulnerable one-shot entities forcing stealth detours.

== 3 FIGHT SYSTEM
3.1 2v2. Each member own HP + shared duo meter. SWAP on demand (~1s, incoming partner enters attacking); ASSIST once per combo, 8s
cooldown; combo scaling -10%/hit past 5, cap 9. Air: jump attacks, 3-hit air chain, one air-special per jump. One super per character
+ one duo super (unlocked by chemistry). Controls: light/heavy/special/tag/assist/super — 6 buttons.
3.2 DEFENSE: block (hold back), push-block (guard+attack), tag-out escape (costs duo meter). No parry.
INVIGILATOR GAZE (Act 3 on): eye icon locks tag for 5s; counter: kill it with an assist or bait the enemy.
3.3 JUICE: hit sparks (3 tiers), damage-scaled shake, hit-stop 4-9f, tag-in callout text, bell clang on round start, chalk-dust wall
slams, red PT whistle screen edge during paralysis. Every KO: freeze-frame + report-card stamp "ABSENT".
3.4 DUO CHEMISTRY: 21 pairs, rank 0-3, raised by story scenes (canteen interludes). Unlocks duo super, combo extensions, passive buffs.
- Rage + Sports "EXPLOSIVE COUNTER-ATTACK": Sports baits into Rage's stored blasts. Scenes: morning detentions.
- Rage + Pen King "PAPERWORK STORM": pen shrapnel ignites. Unlock: they lose a fight and gain respect.
- Tycoon + anyone: food buff (10s regen + damage).
- Protagonist + anyone: copies partner's assist at 60% damage (universal partner, never zero chemistry).

== 4 THE SEVEN
4.1 RAGE ISSUES (KABIR) — rushdown bombardier, ref Bakugo. INSULT TANK: every taunt/insult received (enemies, NPCs, cutscenes) = 1
charge, max 20. Charges are ammo. Normals: fast jabs; lunging palm blasts (1 charge each). Specials: LAST WORD (medium blast, scales
with charges spent); FATHER'S DAY (invincible uppercut blast, 3 charges); STORED SEMESTER (super, 10 charges): full-screen multi-blast
storm, screen blacks between blasts. Assist: one big offscreen blast. Weakest in Act 1 (he BEGS enemies to roast him; taunt button
exists for him). By Act 4 (parents watching) he's a god. Art: orange, singed blazer, knuckle sparks, vein-flick idle.
4.2 SPORTS QUOTA (ISHAAN) — mobility bait / stun-locker, ref The Flash. GLUCOSE dash meter; empty = half-speed "cramps". Canteen refills
(free if Tycoon in duo); water coolers on arena edges. Normals: chain dashes, sliding tackle. Specials: AFTERIMAGE (decoy draws
auto-targeting 3s); PHASE RUN (passes through anything, damages on exit); LAP OF FIRE (super: 3 arena laps dropping speed-walls that
charge HIS duo's meter faster). Assist: dash-through knockdown. Art: yellow, house-captain badge, torn PT shoes, motion ghosts.
4.3 TECH KID (NEEL) — zoner/strategist, ref Iron Man. JUNKYARD: specials built from lab junk (corridor pickups; shared shop currency).
Specials: SCOUT DRONE (reveals arena, marks weak points: +10% duo dmg); HOLO PRINCIPAL (giant hologram, enemies freeze in assembly pose
2s); CCTV STACK (super: 3 orbiting auto-fire drones; reveals gaze positions). Assist: single drone shot. Act 3 reveal: forehead weakness
from HIS drone marks; Act 5: runs the final phase remotely from the CCTV room. Art: cyan, glasses, junk backpack antenna, RC-car drone.
4.4 CANTEEN TYCOON (GOLU) — grappler/support tank. LUNCH BOX: builds items (samosa, juice, paratha). Eat = self-heal; FEED partner =
buff. BRIBE: throw food — enemy under 30% HP may stop and eat, stunned 2s ("respect for food"). Normals: slow, huge damage,
belly-bounce armor on heavies. Specials: DABBA SWING (lunchbox flail, wall-splat); SAMOSA TOSS (arcing, lands as pickup); THE CANTEEN
IS CLOSED (super: trampling belly charge ending in mid-suplex snack). Assist: slides a thali across the floor for the partner. Owns
the shop economy; his mom packs double by accident; Act 4 his mom CHEERS. Art: pink, oversized sweater, dented dabba.
4.5 PEN FIGHT KING (PK) — mid-range army commander, ref Magneto. PEN CONTROL: every pen dropped in the arena joins his field (max 12).
Normals: pen-flick jabs, ruler-block stances. Specials: PEN RISE (field orbits him: shield + chip); FIGHT-PEN DASH (rides a pen like a
rocket, consumes one); STATIONERY EXAM (super: 5-second meteor shower of pens, geometry boxes, one stapler). Assist: 3-pen volley.
Act 2 flashback: the legendary pen fight of 2019. Act 3's empty exam hall nerfs him (Tech's drone parts count as pickups).
Art: violet, cricketer-taped fingers, pen holsters.
4.6 THE DUSTER (DEV) — execution blade, ref Zangetsu. THE SPIRIT: a living duster that talks (only wielder hears; lazy-senior-dev
voice; it IS the tutorial). Transforms duster → greatsword → broom-spear. Argues mid-fight. Normals: heavy 2-hit swings, long reach,
slow recovery. Specials: CHALK EDGE (chalk-line slash projectiles, 3 directions); SMUDGE (low slide that erases enemy buffs/
special-ready); BANKAI: DETENTION (super, unlocked Act 4: 10s form, +50% reach, every hit erases enemy meter, only attack that cuts an
immortal). Assist: cross-slash. Act 4 peak: it belonged to a teacher who fought Ashwatthama in 1947 and lost. Art: grey-gold, taped
handle, one eye drawn on the duster head.
4.7 PROTAGONIST — FULL MARKS (ADI). FULL MARKS COUNTER: every landed hit lights his knuckles and raises a visible counter. At 100 he
calls FULL MARKS: one punch carrying ALL stored damage — screen cracks radially, time stops, a gold report-card debt stamp slams down.
Any CLEAN hit taken resets the counter to 0. IOU passive: every 25 stored = next special free, +1 tier. Normals: honest boxing — jab,
cross, hook, uppercut, slide-step. Specials: RULER REACH (steel ruler flick-poke, mid-range, marks enemy); MEASURE TWICE (guard-counter;
perfect timing = +30); RE-EVALUATION (super: replays last 6 landed hits as one phantom combo, no reset); FULL MARKS (100-counter
hidden super). Assist: 2-hit burst rush (+5 counter). Weapon arc: fists → steel ruler (Act 1) → folding ruler (Act 3) → DRONA'S
1-METRE YARDSTICK (Act 5, from Ashwatthama: "he measured me once. see if you grade better."). Blank card reads "COME END ME" —
Ashwatthama wrote it. Art: white-grey uniform + animated gold knuckles. Universal partner (copies any assist at 60%).

== 5 ASHWATTHAMA
Son of guru Drona; master archer; killed sleeping children in grief-rage. Cursed by Krishna: immortal, forehead wound never heals.
Owned the Syamantaka gem in his forehead until torn out. Fired BRAHMASHIRSHA. Guru-drishti: sees every fighter's weakness.
Every power he grants is something HE lost — he's building his own ending. The blank card says COME END ME.
FINAL FIGHT: Phase 1 THE TEACHER'S PET: counters every move you've used before (watches recordings of your Acts). Phase 2 POWER
VACUUM: revokes one power per duo member (strongest first); the principal's detention flame burns through one revocation. Phase 3
THE SCHOOL IS HIS BODY: blackboard hands, corridor mouths, the bell tolls damage. Interlude: protagonist's counter hits 100 WITHOUT
landing a hit — reading 5000 years of debt. FULL MARKS lands. Grading cutscene: "PASSED — BARELY", wound closes, he kneels.
Post-credits: pencil draws a new card — "12th Grade. See you." Visual: 3m tall, war-paint, peacock-feather divine glow, forehead wound
brightens per phase, school-uniform shreds over armor (attended once, 1923 — photo hides in the principal's wall).

== 6 STORY
ACT 0 THE LAST BELL: emptying school; assembly ground cracks; Ashwatthama wakes after 1000 exams of stress; magic pencil draws 7 cards.
Night vignettes: each kid reads their card at home. Protagonist's is blank: "even my report card gave up on me." Every card ends:
"Final exam: Monday. Do not be absent."
ACT 1 THE ROYALE BEGINS (tutorial): bell won't stop; cards can't burn/tear/flush. Rival duo ambush; PA announces the rules. First
rivals: Rage's ex-best-friend duo. Tutorial boss: SENIOR BATCH. Rage discovers insult-charges by being roasted; Sports outruns the fear
zone; protagonist sees his knuckles glow first time. Deliverables: movement/combo tutorial (classroom), tag tutorial, duo-select, 2 rival fights.
ACT 2 BOSS ATTENDANCE (3 stages): the school itself fights. Stage 1 CLASSROOM: rising desks, chalk projectiles, "stand when speaking"
rule = forced stand-strike meta. Stage 2 CORRIDOR: rearranging walls, CCTV eye lasers. Stage 3 ASSEMBLY GROUND: PT-whistle paralysis
waves, march-minion waves. Victory: floor 1 + terrace unlock; Tech finds first drone parts. Spotlight TECH.
ACT 3 BOSS BOARD RESULTS (exam hall): answer-sheet golems grade you mid-fight (red-pen debuffs); invigilator gaze locks tags; clock-hand
scythes. Twist: the PRINCIPAL (detention flame, moustache like a signature) fighting possession for weeks — clears the hall, lends his
flame for one phase, collapses. Tech's CCTV reveal: the forehead weakness. First ally down. Spotlight TECH + DUSTER.
ACT 4 THE PTM ARC (comedy peak, no boss): Ashwatthama mails the cards to the parents. Fights have spectators: shame damage (taunts lower
max HP until next win), Mumma-calls (heals your duo, then lectures — stuns YOUR team 2s), rival rematches before watching parents (win =
respect cutscene). Tycoon's mom cheers. Duster bankai + 1947 backstory. 4 canteen interludes. Spotlight TYCOON + DUSTER + RAGE.
ACT 5 FINAL BOSS ASHWATTHAMA: the school empties; the 7 walk back IN. Yardstick handover. 3-phase fight. The grading. Post-credits tease. NG+.
SIDE CONTENT (opens Act 2): Canteen (heal, shop, samosa vendor "free extra with every fight win"); Library back shelf sliding-bookshelf
passage → lore; Bike shed secret 1v1 duel arena; Sports room weapon pickups (hockey sticks, javelins); Banyan tree (terrace) lore room —
3000 years of carved names; Underground store room — curse origin (final act); 21 report-card collectibles (the topper who peaked in
6th grade; the kid whose power is "gets blamed for everything").
CAMEOS (renamed): "Munna Bhai"-style hugger heals you mid-boss and stuns the boss (embrace beats violence); Circuit: unlockable partner,
no powers, infinite loyalty (tank); shopkeeper sidekick sells junk that's secretly the best gear; "Bhai log" event: two superstar cameos
interfere mid-fight, escalating slap. Lines: "pehli fursat mein niklo" lose screen; freeze-frame win pose; "thoda sa pyaar hua hai"
low-HP music; Shaktimaan-homage super callout "andhera kayam rahe!".

== 7 MAP (side-scroller)
GROUND: 1 MAIN GATE (start; Ashwatthama's shoe rack) 2 RECEPTION + PRINCIPAL'S OFFICE (locked till Act 5) 3 CANTEEN 4 WATER COOLER
(stamina refill; the queue is a hazard) 5 CLASS 6-A–8-D CORRIDOR (tutorial mobs)
FIRST FLOOR: 6 CLASS 11-A (home base; save point = your desk) 7 CHEM LAB (Tech workshop; acid hazards; Boss 1 Stage 1) 8 PHYSICS LAB
(pendulum traps, magnets — Pen buff) 9 STAFF ROOM (mini-boss gauntlet: timed teacher waves) 10 EXAM HALL (Board Results)
TERRACE: 11 ASSEMBLY GROUND (Boss 1 Stage 3; final arena) 12 WATER TANKS + BADMINTON NETS (platforming) 13 THE BANYAN TREE (lore)
HIDDEN: 14 LIBRARY BACK SHELF 15 UNDERGROUND STORE ROOM 16 SPORTS ROOM 17 BIKE SHED. Boss keys open staff room, labs, terrace shortcuts.

== 8 ART
Chunky 2D pixel art, bold dark outlines, flat fills. Palette: mustard walls, cream trim, green boards, brown desks, terracotta floors.
Accents per character (see 4). Big heads 1:3, school-slouch idle, squash-stretch on hits, chalk-dust wall splats, stamp KOs.
Set dressing: blackboards ("DO NOT FIGHT IN CORRIDOR" keeps being rewritten), registers, cooler queue, principal's photo wall (1923
Ashwatthama photo hidden), PT banner, red "PARENTS ARE COMING" banner in fear zones.

== 9 AUDIO
1970s Bombay film score: school brass band, strings, tabla; assembly-ground march for menu. Bell clang = round start; continuous bell = safe-zone timer, annoying ON
PURPOSE — muting it is a shop upgrade. Fear zone: distant parental-footstep drone. Tag-in callouts; personal themes at chemistry rank 3.

== 10 ENGAGEMENT
Each of the 7 owns a SYSTEM: Rage taunts, Sports fear zone, Tech map/CCTV, Tycoon economy, Pen arena litter, Duster buff-erasure,
Protagonist counter/mastery. 21 duo chemistries (NG+), 21 collectible cards (lore + minor passives), shop (bell-mute, cosmetic stamps,
arena props), post-game Boss Rush + Free Play (any duo vs any rival duo, local).
