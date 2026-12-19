extends CanvasLayer
## Post: global comic post-process (autoload "Post", layer 50). Paper grain, vignette, halftone in dark tones only,
## chromatic misregistration, impact-frame silhouette mode, tone presets. HUD (layer 60) and cut-ins (55) stay clean.
## Disabled by `--nopost`. Screenshots (viewport texture) include the effect.
##
## API
##   Post.enabled: bool                      master switch
##   Post.impact(frames := 3, col := WHITE)  impact-frame mode for `frames` steps of 0.05s: luminance-threshold to 2 tones
##                                           (ink + flat col). Last frame is the INVERTED variant. Pixels brighter than
##                                           `impact_thresh` (paper/backdrop) -> col, everything else -> ink. fx.impact_frame()
##                                           draws a white backdrop behind the fighters so they become silhouettes.
##   Post.hold(frame := 0, col)              freeze at impact frame index (0..) for screenshots; Post.release() resumes
##   Post.aberrate(amount := 3.0, secs := 0.2)  spike misregistration (logical px), decays quadratically
##   Post.tone(name)                         "comedy"|"none" | "myth" | "fear" | "flashback"
##   Post.preview_split(on)                  debug: tone presets side by side (comedy|myth|fear|flashback)
##   Post.is_impact() -> bool

const STEP := 0.05          ## seconds per impact frame (matches fx.gd IMPACT_STEP)
const TONES := {"comedy": 0, "none": 0, "myth": 1, "fear": 2, "flashback": 3}

var enabled := true:
	set(v):
		enabled = v
		if _rect:
			_rect.visible = v
var base_aberration := 0.3
var _rect: ColorRect
var _mat: ShaderMaterial
var _ab_amt := 0.0
var _ab_t := 0.0
var _ab_t0 := 0.0
var _imp_left := 0
var _imp_total := 0
var _imp_clock := 0.0
var _held := -1


func _ready() -> void:
	if "--drawprof" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/dev/drawprof.gd").new())
	if "--steplog" in OS.get_cmdline_user_args():
		RenderingServer.frame_post_draw.connect(_steplog)
	if "--pacelog" in OS.get_cmdline_user_args():
		RenderingServer.frame_post_draw.connect(_pacelog)
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/post.gdshader")
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	preload("res://scripts/art/ink.gd").boot_warm()
	if Game.cli.has("nopost"):
		enabled = false
	_apply()


func impact(frames := 3, col := Color.WHITE) -> void:
	_imp_total = maxi(1, frames)
	_imp_left = _imp_total
	_imp_clock = 0.0
	_held = -1
	_mat.set_shader_parameter("impact_col", col)
	_apply()


func hold(frame := 0, col := Color.WHITE) -> void:
	_imp_total = 3
	_imp_left = 3
	_held = frame
	_mat.set_shader_parameter("impact_col", col)
	_apply()


func release() -> void:
	_held = -1
	_imp_left = 0
	_apply()


func is_impact() -> bool:
	return _imp_left > 0 or _held >= 0


func aberrate(amount := 3.0, secs := 0.2) -> void:
	_ab_amt = amount
	_ab_t = secs
	_ab_t0 = maxf(secs, 0.001)


func tone(name: String) -> void:
	_mat.set_shader_parameter("tone", TONES.get(name, 0))


func preview_split(on: bool) -> void:
	_mat.set_shader_parameter("split", 1 if on else 0)


var _fl := {"t": 0.0, "n": 0, "mx": 0.0, "cpu": 0.0, "gpu": 0.0, "scr": 0.0, "dc": 0}


## dev: --fpslog prints, every 2 s, the screen, fps, worst frame, script ms, render cpu/gpu ms and draw calls.
func _fpslog(d: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	if _fl["n"] == 0 and _fl["t"] == 0.0:
		RenderingServer.viewport_set_measure_render_time(vp, true)
	_fl["t"] += d / maxf(Engine.time_scale, 0.01)
	_fl["n"] += 1
	_fl["mx"] = maxf(_fl["mx"], d / maxf(Engine.time_scale, 0.01) * 1000.0)
	_fl["cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_fl["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_fl["scr"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_fl["dc"] += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if _fl["t"] >= 2.0:
		var n: float = _fl["n"]
		var c: Node = Game.current
		var nm := str(c.get_script().resource_path.get_file().get_basename()) if c != null and is_instance_valid(c) and c.get_script() != null else "-"
		for k in ["rid", "phase", "sid"]:
			if c != null and is_instance_valid(c) and k in c:
				nm += ":" + str(c.get(k))
		print("FPSLOG %s fps=%d worst=%.1f script=%.2f rcpu=%.2f rgpu=%.2f draws=%d vram=%dMB" % [nm, int(n / _fl["t"]), _fl["mx"], _fl["scr"] / n, _fl["cpu"] / n, _fl["gpu"] / n, int(_fl["dc"] / n), 0])
		_fl = {"t": 0.0, "n": 0, "mx": 0.0, "cpu": 0.0, "gpu": 0.0, "scr": 0.0, "dc": 0}


var _pace := {"last": 0, "n": {}, "t0": 0}
var _sl := {"last": 0, "pf": 0, "t0": 0, "step": [], "idle": []}


## dev: --steplog (run with --disable-vsync) prints every 2 s of a fight what a frame costs when it contains a fight step
## (logic + every redraw) and when it does not. The step cost is what has to fit in 16.6 ms on a throttled CPU.
func _steplog() -> void:
	var now := Time.get_ticks_usec()
	var pf := Engine.get_physics_frames()
	var c: Node = Game.current
	if _sl["last"] > 0 and c != null and is_instance_valid(c) and str(c.get("phase")) == "fight":
		(_sl["step"] if pf != _sl["pf"] else _sl["idle"]).append((now - _sl["last"]) / 1000.0)
	_sl["last"] = now
	_sl["pf"] = pf
	if now - _sl["t0"] > 2000000:
		_sl["t0"] = now
		var st: Array = _sl["step"]
		var idl: Array = _sl["idle"]
		if st.size() > 10:
			st.sort()
			idl.sort()
			print("STEPLOG step med=%.2f p90=%.2f max=%.2f n=%d | idle med=%.2f n=%d" % [st[st.size() / 2], st[st.size() * 9 / 10], st[-1], st.size(),
				idl[idl.size() / 2] if idl.size() > 0 else 0.0, idl.size()])
		_sl["step"] = []
		_sl["idle"] = []




## dev: --pacelog prints, every 5 s of a fight, how long each frame stayed on screen, counted in screen refreshes
## ("2x=360" = 360 frames shown for exactly two refreshes). Evenly paced = one bucket holds nearly everything.
func _pacelog() -> void:
	var now := Time.get_ticks_usec()
	var c: Node = Game.current
	if _pace["last"] > 0 and c != null and is_instance_valid(c) and str(c.get("phase")) == "fight":
		var k := int(round((now - _pace["last"]) * DisplayServer.screen_get_refresh_rate() / 1e6))
		_pace["n"][k] = int(_pace["n"].get(k, 0)) + 1
	_pace["last"] = now
	if now - _pace["t0"] > 5000000:
		_pace["t0"] = now
		if not _pace["n"].is_empty():
			var ks: Array = _pace["n"].keys()
			ks.sort()
			var tot := 0
			for k in ks:
				tot += _pace["n"][k]
			print("PACE fps=%d " % (tot / 5) + " ".join(ks.map(func(k): return "%dx=%d" % [k, _pace["n"][k]])))
		_pace["n"] = {}


var _sm := {"t": 0.0, "h": [], "done": false}


## dev: --smoothtest=T grabs 40 screen frames in a row T seconds after boot and prints how much the picture changed between each
## pair (use with --nopost). A fight stepping at 60/s without motion blending shows many near-zero pairs ("still"); with it, none.
func _smoothtest(d: float) -> void:
	_sm["t"] += d
	if _sm["done"] or _sm["t"] < float(Game.cli["smoothtest"]):
		return
	var im := get_viewport().get_texture().get_image()
	im.resize(160, 90, Image.INTERPOLATE_BILINEAR)
	im.convert(Image.FORMAT_L8)
	_sm["h"].append(im.get_data())
	if _sm["h"].size() >= 41:
		_sm["done"] = true
		var ds: Array = []
		for i in range(1, 41):
			var a: PackedByteArray = _sm["h"][i]
			var b: PackedByteArray = _sm["h"][i - 1]
			var sum := 0
			for k in a.size():
				sum += absi(a[k] - b[k])
			ds.append(sum)
		var srt := ds.duplicate()
		srt.sort()
		var med: float = maxf(float(srt[20]), 1.0)
		print("SMOOTHTEST still=%d/40 median_change=%d fps=%d changes=%s" % [ds.filter(func(v): return v < 2000).size(), int(med), Engine.get_frames_per_second(), ds])


func _process(d: float) -> void:
	if Game.cli.has("fpslog"):
		_fpslog(d)
	if Game.cli.has("smoothtest"):
		_smoothtest(d)
	if _held < 0 and _imp_left > 0:
		_imp_clock += d
		while _imp_clock >= STEP and _imp_left > 0:
			_imp_clock -= STEP
			_imp_left -= 1
	if _ab_t > 0.0:
		_ab_t -= d
	_apply()


func _apply() -> void:
	if _mat == null:
		return
	var k := 0.0
	if _ab_t > 0.0:
		k = pow(_ab_t / _ab_t0, 2.0)
	_mat.set_shader_parameter("aberration", base_aberration + _ab_amt * k)
	var mode := 0
	if _held >= 0:
		mode = 2 if _held >= _imp_total - 1 else 1
	elif _imp_left > 0:
		mode = 2 if _imp_left == 1 else 1
	_mat.set_shader_parameter("impact", mode)
