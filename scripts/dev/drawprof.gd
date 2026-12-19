extends Node
## dev: --drawprof. Says where a fight's CPU time goes: every 2 s it prints ms per second spent in each node type's _draw, in
## fight logic (physics) and in _process scripts. The engine emits a node's `draw` signal just BEFORE its _draw runs and flushes
## redraws back to back, so a node's cost is the time from its signal to the next signal (or to the end of the flush). No edits
## in the drawing code needed. ENGINE(gap) = engine work between the scripts and the first redraw.
var last := 0
var prev := ""  # node whose _draw is running now
var acc := {}
var cnt := {}
var t0 := 0
var p0 := 0
var f0 := 0


func _ready() -> void:
	process_priority = 1 << 20  # run last: stamps the end of each script phase
	process_physics_priority = 1 << 20
	get_tree().node_added.connect(_hook)
	get_tree().physics_frame.connect(func(): _close(); p0 = Time.get_ticks_usec())
	get_tree().process_frame.connect(func(): _close(); f0 = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(_close)


func _hook(n: Node) -> void:
	if n is CanvasItem:
		var sc: Script = n.get_script()
		var tag := sc.resource_path.get_file().get_basename() if sc != null else ""
		var c: Node = Game.current
		if tag == "" and c != null:
			for k in ["bg", "fx_node", "overlay"]:
				if k in c and c.get(k) == n:
					tag = "arena." + k
		if tag == "":  # plain node drawn through a connected callback: name it by its owner
			var par := n.get_parent()
			var psc: Script = par.get_script() if par != null else null
			tag = "%s/%s" % [psc.resource_path.get_file().get_basename() if psc != null else "?", str(n.name).rstrip("0123456789@")]
		n.draw.connect(_drew.bind(tag))


func _add(tag: String, us: int) -> void:
	acc[tag] = int(acc.get(tag, 0)) + us
	cnt[tag] = int(cnt.get(tag, 0)) + 1


func _close() -> void:  # the redraw flush is over: bill the last node
	if prev != "":
		_add("draw:" + prev, Time.get_ticks_usec() - last)
		prev = ""


func _drew(tag: String) -> void:
	var now := Time.get_ticks_usec()
	_add("draw:" + prev if prev != "" else "ENGINE(gap)", now - last)
	last = now
	prev = tag


func _physics_process(_d: float) -> void:
	last = Time.get_ticks_usec()
	_add("LOGIC(physics)", last - p0)


func _process(_d: float) -> void:
	last = Time.get_ticks_usec()
	_add("PROCESS(scripts)", last - f0)
	if last - t0 < 2000000:
		return
	var secs := (last - t0) / 1e6
	t0 = last
	var c: Node = Game.current
	if c != null and str(c.get("phase")) == "fight":
		var ks: Array = acc.keys()
		ks.sort_custom(func(a, b): return acc[a] > acc[b])
		var tot := 0
		for k in ks:
			tot += acc[k]
		print("DRAWPROF total=%.0f ms/s | " % (tot / 1000.0 / secs) + " ".join(ks.slice(0, 12).map(func(k): return "%s=%.0f(x%d)" % [k, acc[k] / 1000.0 / secs, int(cnt[k] / secs)])))
	acc = {}
	cnt = {}
