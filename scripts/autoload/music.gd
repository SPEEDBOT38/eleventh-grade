extends Node
## Procedural chiptune + tabla/dhol fusion. Music.play("menu|battle|boss|ashwatthama|sad|lowhp|none"). Also listens to Game.event "music" {"id"}.
## Real tracks (assets/audio/music/<id>.ogg via manifest) crossfade; the procedural SONGS below are only a fallback when a file is missing.

const RATE := 11025
const MAJOR := [0, 2, 4, 5, 7, 9, 11]
const MINOR := [0, 2, 3, 5, 7, 8, 10]
const PHRYG := [0, 1, 3, 5, 7, 8, 10]
## drums: k=dhol thump  s=snare  h=hat  t=tabla ding  d=tabla low  K=thump+hat  .=rest. lead/bass = scale degrees (-1 rest), 16 per bar.
const SONGS := {
	"menu": {  # assembly-ground march
		"bpm": 112, "root": 60, "scale": MAJOR, "wave": 0.5, "decay": 1.4, "chords": [0, 3, 4, 0],
		"lead": [0, -1, 2, -1, 4, -1, 2, -1, 4, -1, 5, 4, 2, -1, 0, -1],
		"bass": [0, -1, -1, -1, 4, -1, -1, -1, 0, -1, -1, -1, 4, -1, -1, -1],
		"drums": "k.h.s.h.k.hks.t.",
	},
	"battle": {
		"bpm": 152, "root": 57, "scale": MINOR, "wave": 0.25, "decay": 1.1, "chords": [0, 5, 3, 4],
		"lead": [0, 2, 4, -1, 7, -1, 4, 2, 0, -1, 2, 4, 5, -1, 4, -1],
		"bass": [0, 0, -1, 0, 0, -1, 0, 0, 0, 0, -1, 0, 0, -1, 0, 4],
		"drums": "KhtkshdkKhtkshdt",
	},
	"boss": {
		"bpm": 138, "root": 52, "scale": PHRYG, "wave": 0.125, "decay": 1.8, "chords": [0, 1, 0, 4],
		"lead": [7, -1, 7, 6, 7, -1, 4, -1, 5, -1, 5, 4, 3, -1, 1, -1],
		"bass": [0, -1, 0, 0, -1, 0, 0, -1, 0, -1, 0, 0, -1, 0, 1, 0],
		"drums": "k.t.s.dkk.tks.d.",
	},
	"ashwatthama": {  # slow, eerie drone with tabla patter
		"bpm": 88, "root": 45, "scale": PHRYG, "wave": 0.5, "decay": 3.5, "chords": [0, 0, 1, 0],
		"lead": [0, -1, -1, -1, 3, -1, 2, -1, -1, -1, 1, -1, 0, -1, -1, -1],
		"bass": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, 4, -1, -1, -1],
		"drums": "k...t.d.k.t.d.tt",
	},
	"sad": {
		"bpm": 66, "root": 62, "scale": MINOR, "wave": 0.5, "decay": 4.0, "chords": [0, 5, 3, 4],
		"lead": [4, -1, -1, -1, 2, -1, -1, -1, 0, -1, -1, -1, 1, -1, 2, -1],
		"bass": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1],
		"drums": "k...............",
	},
	"lowhp": {  # heartbeat dhol + tense pulse
		"bpm": 168, "root": 55, "scale": MINOR, "wave": 0.25, "decay": 0.8, "chords": [0, 0, 5, 4],
		"lead": [7, -1, 7, -1, 7, -1, 7, -1, 6, -1, 6, -1, 4, -1, 4, -1],
		"bass": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
		"drums": "kk..k...kk..k.t.",
	},
}

const BASE_DB := -10.0
const STINGS := ["victory", "defeat"]    ## one-shots, no loop
const ALIAS := {"title": "menu", "rival": "battle2", "classroom": "school", "corridor": "school", "credits_theme": "credits"}
const FADE := 0.5
## track not on disk yet -> closest existing track
const FALLBACK := {"school_tense": "school", "alone": "sad", "mystery": "fear", "banter": "menu", "tension": "boss", "warm": "canteen", "resolve": "credits", "myth": "ashwatthama", "ptm": "battle2"}

var cache := {}          ## procedural fallback renders
var streams := {}        ## file tracks
var current := ""        ## base track id
var layer := ""          ## "lowhp" while layered over current
var queue: Array = []
var _t := 0.0
var _a: AudioStreamPlayer      ## active track player
var _b: AudioStreamPlayer      ## fading-out player
var _lay: AudioStreamPlayer    ## lowhp layer
var _ducked := false
var _tw: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.event.connect(_on_event)
	for n in ["_a", "_b", "_lay"]:
		var p := AudioStreamPlayer.new()
		add_child(p)
		set(n, p)
	# procedural fallbacks only render lazily for ids with no file
	queue = []


func _on_event(name: String, data: Dictionary) -> void:
	if name == "music":
		play(String(data.get("id", "")))


func _mv() -> float:
	return Game.state.get("settings", {}).get("music", 0.8)


func _target_db() -> float:
	return BASE_DB + linear_to_db(maxf(_mv(), 0.001)) + (-9.0 if _ducked else 0.0)


func _stream_for(id: String) -> AudioStream:
	if streams.has(id):
		return streams[id]
	var s: AudioStream = null
	if Sfx.music_files.has(id):
		s = Sfx.load_audio(Sfx.music_files[id])
		if s is AudioStreamOggVorbis or s is AudioStreamMP3:
			s.loop = not STINGS.has(id)
	elif SONGS.has(id):
		s = get_song(id)
	streams[id] = s
	return s


func play(id: String) -> void:
	id = ALIAS.get(id, id)
	if id == "none":
		stop()
		return
	if id == "":
		return
	if id == "lowhp" and current != "":  # layer over the running track
		if layer != "lowhp":
			var l := _stream_for("lowhp")
			if l:
				layer = "lowhp"
				_lay.stream = l
				_lay.volume_db = -80.0
				_lay.play()
				create_tween().tween_property(_lay, "volume_db", _target_db() - 3.0, 0.6)
		return
	if not Sfx.music_files.has(id) and FALLBACK.has(id):
		id = FALLBACK[id]
	_drop_layer()
	var s := _stream_for(id)
	if s == null or (current == id and _a.playing):
		return
	current = id
	_swap(s)


func _drop_layer() -> void:
	if layer != "":
		layer = ""
		var tw := create_tween()
		tw.tween_property(_lay, "volume_db", -80.0, 0.6)
		tw.tween_callback(_lay.stop)


func _swap(s: AudioStream) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	var old := _a
	_a = _b
	_b = old
	_a.stream = s
	var sting: bool = STINGS.has(current)
	_a.volume_db = -80.0 if (_b.playing and not sting) else _target_db()
	_a.play()
	if _b.playing:
		_tw = create_tween().set_parallel(true)
		if not sting:
			_tw.tween_property(_a, "volume_db", _target_db(), FADE)
		_tw.tween_property(_b, "volume_db", -80.0, FADE)
		_tw.chain().tween_callback(_b.stop)


func stop() -> void:
	current = ""
	_drop_layer()
	if _tw and _tw.is_valid():
		_tw.kill()
	for p in [_a, _b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -80.0, 0.5)
			tw.tween_callback(p.stop)


## Voice lines call this: music dips while someone talks.
func duck(on: bool) -> void:
	_ducked = on
	for p in [_a, _lay]:
		if p.playing:
			create_tween().tween_property(p, "volume_db", _target_db() - (3.0 if p == _lay else 0.0), 0.2)


## Call after changing Game.state.settings.music.
func refresh_volume() -> void:
	for p in [_a, _lay]:
		if p.playing:
			p.volume_db = _target_db() - (3.0 if p == _lay else 0.0)


func get_song(id: String) -> AudioStreamWAV:
	if not cache.has(id):
		cache[id] = _render(SONGS[id])
	return cache[id]


func _midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


func _deg_hz(scale: Array, root: int, deg: int, oct := 0) -> float:
	var o := floori(float(deg) / 7.0)
	return _midi_hz(root + (o + oct) * 12 + int(scale[posmod(deg, 7)]))


func _render(s: Dictionary) -> AudioStreamWAV:
	var spl := int(RATE * 60.0 / float(s["bpm"]) / 4.0)
	var chords: Array = s["chords"]
	var steps := chords.size() * 16
	var total := steps * spl
	var out := PackedByteArray()
	out.resize(total * 2)
	var scale: Array = s["scale"]
	var root: int = s["root"]
	var lead: Array = s["lead"]
	var bass: Array = s["bass"]
	var drums: String = s["drums"]
	var duty: float = s["wave"]
	var decay: float = s["decay"]
	var lph := 0.0
	var bph := 0.0
	var lf := 0.0
	var bf := 0.0
	var kph := 0.0
	var tph := 0.0
	var kage := 99999.0
	var sage := 99999.0
	var hage := 99999.0
	var tage := 99999.0
	var tfreq := 420.0
	var inv := 1.0 / RATE
	var pos := 0
	var step := 0
	for i in total:
		if pos == 0:
			var bar := step / 16
			var k := step % 16
			var c: int = chords[bar]
			var ld: int = lead[k]
			lf = _deg_hz(scale, root, ld + c) if ld >= 0 else 0.0
			var bs: int = bass[k]
			bf = _deg_hz(scale, root, bs + c, -2) if bs >= 0 else bf
			match drums[k]:
				"k": kage = 0.0
				"K":
					kage = 0.0
					hage = 0.0
				"s": sage = 0.0
				"h": hage = 0.0
				"t":
					tage = 0.0
					tfreq = 460.0
				"d":
					tage = 0.0
					tfreq = 210.0
		var v := 0.0
		# lead (pulse), staccato-ish envelope
		if lf > 0.0:
			lph += lf * inv
			if lph >= 1.0:
				lph -= 1.0
			var le := maxf(0.0, 1.0 - float(pos) / (spl * decay))
			v += (0.18 if lph < duty else -0.18) * le
		# bass (triangle-ish), gated to the step
		if bf > 0.0:
			bph += bf * inv
			if bph >= 1.0:
				bph -= 1.0
			var be := 1.0 - float(pos) / (spl * 1.6)
			v += (absf(bph - 0.5) * 4.0 - 1.0) * 0.2 * maxf(0.0, be)
		# dhol thump
		if kage < 6000.0:
			kph += (38.0 + 110.0 * exp(-kage * 0.0022)) * inv
			v += sin(kph * TAU) * exp(-kage * 0.0011) * 0.55
			kage += 1.0
		if sage < 4000.0:
			v += (randf() * 2.0 - 1.0) * exp(-sage * 0.0032) * 0.22
			sage += 1.0
		if hage < 2000.0:
			v += (randf() * 2.0 - 1.0) * exp(-hage * 0.014) * 0.10
			hage += 1.0
		if tage < 5000.0:
			tph += tfreq * (1.0 + 0.3 * exp(-tage * 0.004)) * inv
			v += sin(tph * TAU) * exp(-tage * 0.0035) * 0.2
			tage += 1.0
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 28000.0))
		pos += 1
		if pos >= spl:
			pos = 0
			step += 1
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = out
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total
	return w
