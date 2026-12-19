extends RefCounted
## Boss fight configs (looked up by Game.fight_config). Team 0 defaults to the player's party.

const FIGHTS = {
	"boss_senior_batch": {
		"stage": "corridor", "team1": [{"kit": "senior_lead", "dmg_bonus": 0.8, "max_hp": 2100}, {"kit": "senior_muscle", "dmg_bonus": 0.8, "max_hp": 2100}], "max_active1": 1, "ai_level": 0.45, "time": 180, "music": "boss",
		"intro": "SENIOR BATCH: \"BOARDS ARE COMING, JUNIOR.\"", "win_text": "JUNIORS PASS!", "lose_text": "SENIORS WIN!",
	},
	"boss_attendance_1": {
		"stage": "classroom", "team1": [{"kit": "attendance_classroom", "dmg_bonus": 0.2, "max_hp": 3450}], "max_active1": 1, "ai_level": 0.5, "time": 240, "music": "boss",
		"intro": "FIRST ROLL CALL: THE REGISTER", "win_text": "PRESENT, SIR!", "lose_text": "ABSENT!",
	},
	"boss_attendance_2": {
		"stage": "corridor", "team1": [{"kit": "attendance_corridor", "dmg_bonus": 0.8, "max_hp": 5300}], "max_active1": 1, "ai_level": 0.65, "time": 240, "music": "boss",
		"intro": "SECOND ROLL CALL: THE ALL-SEEING EYE", "win_text": "A WALL SLIDES OPEN!", "lose_text": "CAUGHT ON CCTV!",
	},
	"boss_attendance_3": {
		"stage": "assembly", "team1": [{"kit": "attendance_assembly", "dmg_bonus": 0.3, "max_hp": 3300}], "max_active1": 1, "ai_level": 0.7, "time": 240, "music": "boss",
		"intro": "THIRD ROLL CALL: THE DRILL MASTER", "win_text": "FALL OUT!", "lose_text": "ATTENTION!",
	},
	"boss_principal": {
		"stage": "exam_hall", "gaze": true, "team1": [{"kit": "principal", "dmg_bonus": 0.55, "max_hp": 5000}], "max_active1": 1, "ai_level": 0.75, "time": 220, "music": "boss",
		"intro": "THE PRINCIPAL... POSSESSED", "win_text": "THE FLAME IS FREE", "lose_text": "DETENTION!",
	},
	"boss_board_results": {
		"stage": "exam_hall", "gaze": true, "team1": [{"kit": "board_results", "dmg_bonus": 0.3, "max_hp": 3800}], "max_active1": 1, "ai_level": 0.75, "time": 260, "music": "boss",
		"intro": "BOARD RESULTS: THE EXAM HALL NIGHTMARE", "win_text": "RESULTS WITHHELD!", "lose_text": "FAILED!",
	},
	"boss_ashwatthama": {
		"stage": "assembly_final", "gaze": true, "team1": [{"kit": "ashwatthama", "max_hp": 5100, "dmg_bonus": 0.3}], "max_active1": 1, "ai_level": 0.8, "time": 300, "music": "ashwatthama", "finish_text": "FULL MARKS!",
		"intro": "ASHWATTHAMA: THE FINAL EXAM", "win_text": "FULL MARKS!", "lose_text": "ABSENT.",
	},
	"test_ash_weak": {"stage": "assembly_final", "team0": [{"kit": "hero", "max_hp": 30000}, {"kit": "rage", "max_hp": 30000}], "team1": [{"kit": "ashwatthama", "max_hp": 900}], "max_active1": 1, "time": 200, "music": "ashwatthama", "finish_text": "FULL MARKS!"},
	# dev: one fight per hazard (headless smoke tests)
	"test_hz_chalk_rain": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["chalk_rain"], "time": 40},
	"test_hz_rising_desks": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["rising_desks"], "time": 40},
	"test_hz_cctv_laser": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["cctv_laser"], "time": 40},
	"test_hz_moving_walls": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["moving_walls"], "time": 40},
	"test_hz_pt_whistle": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["pt_whistle"], "time": 40},
	"test_hz_clock_scythe": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["clock_scythe"], "time": 40},
	"test_hz_acid": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["acid"], "time": 40},
	"test_hz_pendulum": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["pendulum"], "time": 40},
	"test_hz_blackboard_hands": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["blackboard_hands"], "time": 40},
	"test_hz_corridor_mouths": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["corridor_mouths"], "time": 40},
	"test_hz_bell_toll": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["bell_toll"], "time": 40},
	"test_hz_cctv_spotter": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["cctv_spotter"], "time": 40},
	"test_hz_jhappi": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["jhappi"], "time": 40},
	"test_hz_bhai_log": {"stage": "classroom", "team0": ["dummy", "dummy"], "team1": ["dummy", "dummy"], "hazards": ["bhai_log"], "time": 40},
}

const RUSH = ["boss_senior_batch", "boss_attendance_1", "boss_attendance_2", "boss_attendance_3",
	"boss_principal", "boss_board_results", "boss_ashwatthama"]
