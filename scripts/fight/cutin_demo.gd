extends Node2D
## dev: --scene=res://scripts/fight/cutin_demo.gd --demo=vs|result|super --ct=secs --shot=1
const Cutin = preload("res://scripts/fight/cutin.gd")
func _ready() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var c = Cutin.new()
	cl.add_child(c)
	var ct := float(Game.cli.get("ct", "3.5"))
	match str(Game.cli.get("demo", "vs")):
		"vs":
			c.play_vs(["hero", "rage"], ["rival_bunty", "rival_chintu"], [])
		"super":
			c.play_super("rage", Color("ff7a2a"), "INSULT STORM", "Tum log kuch bhi bolte ho", 0)
		"result":
			if Game.cli.has("fightkey"):  # dev: --fightkey=act1_bunty puts the story step on that fight
				var C = load("res://scripts/story/campaign.gd")
				for i in C.STEPS.size():
					if C.step_key(i) == str(Game.cli["fightkey"]):
						Game.state["step"] = i
				Game.mode = "story"
			var st := {"time": 41.0, "dmg_taken": 120, "max_combo": 9}
			c.play_result(st, true, {"marks": 46, "coins": 9, "level_ups": ["hero"], "grade": "A", "lines": []})
	c.seek(ct)
