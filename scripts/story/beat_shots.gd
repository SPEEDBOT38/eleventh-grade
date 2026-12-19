extends Node2D
## DEV ONLY. Plays cutscenes through the real cutscene player (windowed), one PNG per beat once text/pan/fade settled.
## Run: bash tools/gw.sh 300 --scene=res://scripts/story/beat_shots.gd --beats=a2_register,a2_desks --out=shots/act2
## Writes <out>/<scene>_NN.png (1600x900) and <out>/<scene>_sheet.png (labelled contact sheet). Quits by itself.
## Beats = say / card / notice / choice (first option, loops included) / roll / chapter / hook / title / hush / credits. Walks are not here.
const Player = preload("res://scripts/story/cutscene_player.gd")
const Camp = preload("res://scripts/story/campaign.gd")
var params := {}
var out := ""
var done := false
var meta: Array = []   # per scene: [{label, tex}]


class Sheet extends Node2D:
	var items: Array = []
	var cols := 4
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1920, 4000), Color("101018"))
		var f := ThemeDB.fallback_font
		for i in items.size():
			var p := Vector2((i % cols) * 480, (i / cols) * 296)
			draw_texture_rect(items[i]["tex"], Rect2(p, Vector2(480, 270)), false)
			draw_string(f, p + Vector2(4, 286), "%02d %s" % [i, items[i]["label"]], HORIZONTAL_ALIGNMENT_LEFT, 472, 13, Color("ffe9a0"))


func _ready() -> void:
	out = str(Game.cli.get("out", "shots/beats"))
	if not out.begins_with("res://") and not out.contains(":"):
		out = "res://" + out
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	AudioServer.set_bus_mute(0, true)
	for sid in str(Game.cli.get("beats", "a0_lastbell")).split(",", false):
		await _scene(sid)
	print("BEAT_SHOTS DONE ", out)
	get_tree().quit()


func _scene(sid: String) -> void:
	done = false
	var items: Array = []
	var p = Player.new()
	p.params = {"id": sid, "on_done": func(): done = true}
	add_child(p)
	var stp := -1
	for i in Camp.STEPS.size():
		if Camp.step_key(i) == sid:
			stp = i
			break
	if stp >= Camp.act_start(1):  # PRESENT chip as the player sees it in a campaign scene
		p.cnt_on = true
		p.cnt_to = float(Camp.count_through(stp))
		p.cnt_disp = float(Camp.count_through(stp - 1))
		p.cnt_tgt = p.cnt_disp
		p.cnt_vis = sid != "a1_gate"
	var last := -1
	var n := 0
	var wt := 0.0   # seconds spent on this beat
	var tf := 0     # frames since the forced values were set
	var guard := 0
	while not done and is_instance_valid(p):
		await get_tree().process_frame
		guard += 1
		if guard > 20000:
			push_error("beat_shots: stuck in " + sid)
			break
		var m: String = p.mode
		if m in ["", "end", "wait"]:
			if m == "wait":
				p.wait_t = 0.0
			continue
		if p.idx != last:
			last = p.idx
			wt = 0.0
			tf = 0
		wt += get_process_delta_time()
		tf += 1
		var ready_ := false
		match m:
			"say":
				p.shown = float(p.full.length())
				ready_ = p.fade_t <= 0.0 and p.flash_t <= 0.0 and p.shake_t <= 0.0 and (p.panel == "" or p.panel_t >= 0.55) and wt > 0.45
			"card":
				p.card_t = maxf(p.card_t, 8.0)
				ready_ = p.shake_t <= 0.0 and wt > 0.5
			"notice":
				p.notice_t = maxf(p.notice_t, 1.6)
				ready_ = p.shake_t <= 0.0 and wt > 0.5
			"choice":
				p.choice_t = maxf(p.choice_t, 1.0)
				ready_ = wt > 0.4
			"roll":
				var T: Dictionary = p._roll_times()
				p.roll_t = maxf(p.roll_t, T["ts"] + 0.5)
				ready_ = wt > 0.7
			"chapter":
				p.chap_t = maxf(p.chap_t, 1.8)
				ready_ = wt > 0.2
			"hook":
				p.chap_t = maxf(p.chap_t, 2.2)
				ready_ = wt > 0.2
			"title":
				p.title_t = maxf(p.title_t, 1.7)
				ready_ = wt > 0.3
			"credits":
				p.title_t = maxf(p.title_t, 3.0)
				ready_ = wt > 0.3
			"hush":
				ready_ = wt > 0.3
		if not ready_ and wt < 4.0:
			continue
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.get_size() != Vector2i(1600, 900):
			img.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path("%s/%s_%02d.png" % [out, sid, n]))
		var th := img.duplicate()
		th.resize(480, 270, Image.INTERPOLATE_BILINEAR)
		items.append({"label": _label(p, m), "tex": ImageTexture.create_from_image(th)})
		n += 1
		match m:
			"say": p._next()
			"card":
				p.card.erase("_stamped")
				p._next()
			"notice": p._next()
			"choice":
				var o: Array = p.choice["opts"]
				p._pick(o[0])
			"roll": p._roll_done()
			"chapter", "hook": p._next()
			"title", "credits": p._next()
			"hush":
				p.hush_t = 0.0
		last = -2 if m == "hush" else last
	if is_instance_valid(p):
		p.queue_free()
	await _sheet(sid, items)


func _label(p, m: String) -> String:
	match m:
		"say": return "%s: %s" % [p.spk, str(p.full).substr(0, 48)]
		"card": return "CARD " + str(p.card.get("name", "")) + " " + str(p.card.get("text", "")).substr(0, 36)
		"notice": return "NOTICE " + str(p.notice.get("title", "")).substr(0, 40)
		"choice": return "CHOICE " + str(p.choice.get("opts", []))
		"roll": return "ROLL " + p.roll_name
		"chapter": return "CHAPTER %d" % p.chap_act
		"hook": return "HOOK " + p.hook_txt
		"title": return "TITLE " + p.title_txt
	return m.to_upper()


func _sheet(sid: String, items: Array) -> void:
	if items.is_empty():
		return
	var rows := (items.size() + 3) / 4
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, rows * 296)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	var s := Sheet.new()
	s.items = items
	vp.add_child(s)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s_sheet.png" % [out, sid]))
	vp.queue_free()
