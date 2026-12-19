extends Node2D
## dev: --scene=res://scripts/fight/banner_sheet.gd [--only=id,id] -> shots/banners.jpg (every fighter's super banner, both sides)
const Cutin = preload("res://scripts/fight/cutin.gd")
const IDS := ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster", "circuit", "rival_bunty", "rival_chintu", "rival_topper", "rival_monitor",
	"rival_twin_a", "rival_twin_b", "senior_lead", "senior_muscle", "senior", "principal", "ashwatthama", "answer_golem", "attendance_assembly",
	"attendance_classroom", "attendance_corridor", "board_results", "teacher_maths", "teacher_pt", "bully", "prefect", "junior", "march_minion", "paper_plane"]
const NAMES := {"hero": "FULL MARKS!", "rage": "STORED SEMESTER!", "sports": "LAP OF FIRE!", "tech": "CCTV STACK!", "tycoon": "CANTEEN BAND", "pen": "PAPER STORM",
	"duster": "BANKAI: DETENTION", "circuit": "JAADU KI JHAPPI!", "rival_bunty": "PATAKHA ROW", "rival_chintu": "ROTI KHA LE!"}
const LONG := "PHASE 3: THE SCHOOL IS HIS BODY"
const LONGTAG := "Bunty bole toh bole... Diwali aaj hi hai! Ab sab sunenge."

func _ready() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var c = Cutin.new()
	cl.add_child(c)
	var ids: Array = IDS
	if Game.cli.has("only"):
		ids = str(Game.cli["only"]).split(",")
	var tw := 400
	var th := 225
	var cols := 4
	var rows := ceili(ids.size() * 2.0 / cols)
	var sheet := Image.create_empty(tw * cols, th * rows, false, Image.FORMAT_RGB8)
	var n := 0
	for id in ids:
		for side in 2:
			var nm: String = NAMES.get(id, "SUPER MOVE")
			var tg := ""
			if side == 1:
				nm = LONG
				tg = LONGTAG
			else:
				tg = str(Game.cli.get("tag", "Poore marks. Poora hisaab. Ab rona mat."))
			c.play_super(id, Game.COLORS.get(id, Color("c0504a")), nm, tg, side)
			c.seek(0.3)
			await get_tree().process_frame
			await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(tw, th, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(0, 0, tw, th), Vector2i((n % cols) * tw, (n / cols) * th))
			n += 1
	c.cancel()
	var out := ProjectSettings.globalize_path("res://shots/banners.png")
	sheet.save_png(out)
	print("SHEET ", n, " ", ids)
	get_tree().quit()
