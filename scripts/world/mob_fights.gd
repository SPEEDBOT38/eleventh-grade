extends RefCounted
## Reusable named mob fights (Game.fight_config reads FIGHTS). team0 defaults to state.party.

const FIGHTS := {
	"mob_6a_1": {"stage": "corridor", "team1": ["junior", "junior", "prefect"], "max_active1": 2, "time": 45, "intro": "CORRIDOR MOB!", "win_text": "CORRIDOR CLEAR."},
	"mob_6a_2": {"stage": "corridor", "team1": ["junior", "prefect", "prefect"], "max_active1": 2, "time": 45, "intro": "PREFECTS ON PATROL!"},
	"mob_6a_3": {"stage": "corridor", "team1": ["senior", "junior", "junior"], "max_active1": 2, "time": 55, "intro": "SENIOR BATCH SCOUTS!"},
	"mob_queue": {"stage": "corridor", "team1": ["junior", "junior", "bully", "prefect"], "max_active1": 3, "time": 45, "intro": "YOU CUT THE LINE!", "win_text": "LINE CUT. SATISFIED?"},
	"mob_gate": {"stage": "gate", "team1": ["junior", "junior", "junior"], "max_active1": 3, "time": 45, "intro": "LATE-COMERS' REVENGE!"},
	"mob_reception": {"stage": "corridor", "team1": ["prefect", "prefect", "bully"], "max_active1": 2, "time": 45, "intro": "REGISTER-CHECK SQUAD!"},
	"mob_canteen": {"stage": "canteen", "team1": ["bully", "junior", "junior"], "max_active1": 2, "time": 45, "intro": "SAMOSA THIEVES!", "win_text": "SAMOSA RECOVERED."},
	"mob_class": {"stage": "classroom", "team1": ["senior", "bully"], "max_active1": 2, "time": 45, "intro": "BACK-BENCH RIOT!", "win_text": "BACK BENCH: SILENT."},
	"mob_chem": {"stage": "chem_lab", "team1": ["paper_plane", "paper_plane", "prefect"], "max_active1": 2, "time": 75, "intro": "LAB ASSISTANTS!"},
	"mob_physics": {"stage": "physics_lab", "team1": ["prefect", "bully", "paper_plane"], "max_active1": 2, "time": 45, "intro": "MAGNETIC PERSONALITIES!"},
	"mob_exam": {"stage": "exam_hall", "team1": ["prefect", "prefect", "paper_plane", "paper_plane"], "max_active1": 3, "time": 75, "intro": "INVIGILATOR'S INTERNS!"},
	"mob_assembly": {"stage": "assembly", "team1": ["march_minion", "march_minion", "march_minion", "march_minion"], "max_active1": 3, "time": 55, "intro": "MARCH PAST!"},
	"mob_tanks": {"stage": "terrace", "team1": ["march_minion", "march_minion", "senior"], "max_active1": 2, "time": 45, "intro": "ROOFTOP SHAKEDOWN!", "win_text": "WATER TANK: SAFE."},
	"mob_library": {"stage": "library", "team1": ["prefect", "prefect", "junior"], "max_active1": 2, "time": 45, "intro": "SHHHHHH!", "win_text": "LIBRARY: QUIET AGAIN."},
	"mob_sports": {"stage": "sports_room", "team1": ["bully", "senior"], "max_active1": 2, "time": 45, "intro": "LOCKER-ROOM BULLIES!"},
	"mob_store": {"stage": "store_room", "team1": ["march_minion", "march_minion", "senior"], "max_active1": 3, "time": 55, "intro": "THE CURSE'S ERRAND BOYS!"},
	"mob_banyan": {"stage": "banyan", "team1": ["march_minion", "junior", "junior"], "max_active1": 2, "time": 45, "intro": "SACRED SHADE: DISTURBED!"},
	# staff room gauntlet: three timed waves
	"staff_wave1": {"stage": "staff_room", "team1": ["teacher_maths", "prefect"], "max_active1": 2, "time": 40, "intro": "WAVE 1: MATHS MA'AM!", "win_text": "SOLVED."},
	"staff_wave2": {"stage": "staff_room", "team1": ["teacher_pt", "junior", "junior"], "max_active1": 2, "time": 40, "intro": "WAVE 2: PT SIR! (WHISTLE)", "win_text": "SIR IS WINDED."},
	"staff_wave3": {"stage": "staff_room", "team1": ["teacher_maths", "teacher_pt"], "max_active1": 2, "time": 45, "intro": "FINAL WAVE: BOTH. TOGETHER.", "win_text": "STAFF ROOM CLEARED."},
	# bike shed secret duels (team0 is overwritten with 1 fighter)
	"duel_bunty": {"stage": "bike_shed", "team1": [{"kit": "rival_bunty", "max_hp": 1900}], "time": 45, "intro": "BIKE SHED DUEL: BUNTY!"},
	"duel_chintu": {"stage": "bike_shed", "team1": ["rival_chintu"], "time": 45, "intro": "BIKE SHED DUEL: CHINTU!"},
	"duel_topper": {"stage": "bike_shed", "team1": [{"kit": "rival_topper", "max_hp": 1500}], "time": 45, "intro": "BIKE SHED DUEL: THE TOPPER!"},
	"duel_monitor": {"stage": "bike_shed", "team1": [{"kit": "rival_monitor", "max_hp": 1700}], "time": 45, "intro": "BIKE SHED DUEL: THE MONITOR!"},
	"q_whistle": {"stage": "bike_shed", "team1": ["bully", "junior", "junior"], "max_active1": 2, "time": 45, "intro": "THE WHISTLE GANG!", "win_text": "TWEEEET."},
	"training": {"stage": "classroom", "team1": ["dummy", "dummy"], "ai_level": 0.0, "time": 99, "intro": "TRAINING DUMMIES. THEY HAVE NO FEELINGS."},
}
