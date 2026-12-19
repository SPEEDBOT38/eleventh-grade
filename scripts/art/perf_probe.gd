extends Node2D
## Perf probe. Run: --scene=res://scripts/art/perf_probe.gd --quit=40 --nosave   (windowed). Prints load + frame timings.
const Rig = preload("res://scripts/art/rig.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
var params := {}
var rigs: Array = []
var bg: Texture2D
var times: PackedFloat64Array = PackedFloat64Array()
var phase := 0
var frames_left := 0
var last := 0
var t := 0.0
var id := "hero"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	print("PROBE _ready at engine t=%d ms" % Time.get_ticks_msec())
	id = str(Game.cli.get("look", "hero"))
	var t0 := Time.get_ticks_usec()
	Sprites.preload_char(id)
	print("PROBE preload_char(%s): %.1f ms  steps(ms) %s" % [id, (Time.get_ticks_usec() - t0) / 1000.0, Sprites.stats_ms()])
	t0 = Time.get_ticks_usec()
	bg = Sprites.image("res://assets/stages/assembly.png")
	print("PROBE stage load: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
	t0 = Time.get_ticks_usec()
	Sprites.image("res://assets/rooms/assembly_a.png")
	print("PROBE room load: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
	for i in 6:
		rigs.append(Rig.new(id))
	Post.enabled = true
	frames_left = 300
	last = Time.get_ticks_usec()


func _process(d: float) -> void:
	t += d
	queue_redraw()
	var now := Time.get_ticks_usec()
	if frames_left > 0:
		times.append((now - last) / 1000.0)
		frames_left -= 1
		if frames_left == 0:
			_report()
			phase += 1
			if phase == 1:
				Post.enabled = false
				times = PackedFloat64Array()
				frames_left = 300
			else:
				get_tree().quit()
	last = now


func _report() -> void:
	var a := times.duplicate()
	a.sort()
	var sum := 0.0
	for x in a:
		sum += x
	print("PROBE frames post=%s avg %.2f ms  p95 %.2f ms  max %.2f ms" % [Post.enabled, sum / a.size(), a[int(a.size() * 0.95)], a[a.size() - 1]])


var draw_us := 0
var draw_n := 0


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_draw_all()
	draw_us += Time.get_ticks_usec() - t0
	draw_n += 1
	if draw_n == 300:
		print("PROBE _draw cpu avg %.3f ms (6 rigs + stage)" % [draw_us / 300000.0])


func _draw_all() -> void:
	if bg != null:
		draw_texture_rect(bg, Rect2(0, 0, 640, 360), false)
	var anims := ["idle", "walk", "run", "block", "idle", "walk"]
	for i in rigs.size():
		var r: Rig = rigs[i]
		r.pose(anims[i], t)
		r.draw(self, Vector2(60 + i * 100, 300), 1 if i % 2 == 0 else -1, 1.45, {"flash": 0.3 if i == 1 else 0.0})
