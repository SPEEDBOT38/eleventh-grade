extends Node2D
## Hazard base. Subclass overrides tick(arena, d) and _draw(). victims: 0 = team 0 only, -1 = everyone.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Sprites = preload("res://scripts/art/sprites.gd")

var victims := 0
var hz_name := "HAZARD"
var t := 0.0
var cds := {}
var proxy := Node2D.new()  ## knockback source (apply_hit reads src.position.x)


func _exit_tree() -> void:
	proxy.free()


var _sig = null


## What the picture depends on. Redraw only when this changes; null (default) = redraw every step.
func sig():
	return null


func _physics_process(_d: float) -> void:
	var s = sig()
	if s == null or s != _sig:
		_sig = s
		queue_redraw()


func update(arena, d: float) -> void:
	if Game.cli.has("bossshot"):  # dev screenshot clock (--bossshot=t1,t2,..)
		load("res://scripts/fight/bosses/boss_base.gd").shot_clock(self, arena)
	t += d
	for k in cds.keys():
		cds[k] -= d
		if cds[k] <= 0.0:
			cds.erase(k)
	if arena.phase == "fight":
		tick(arena, d)


func tick(_arena, _d: float) -> void: pass


func targets(arena) -> Array:
	return arena.field().filter(func(f): return (victims < 0 or f.team == victims) and f.hittable())


## Damage a fighter. from_x decides knockback direction. cd = per-target re-hit delay.
func strike(arena, f, dmg: float, from_x: float, kb := Vector2(180, -220), cd := 0.8, tier := 2, stun := 0.4) -> bool:
	var k: int = f.get_instance_id()
	if cds.has(k):
		return false
	cds[k] = cd
	proxy.position = Vector2(from_x, f.position.y)
	var mv := {"name": hz_name, "dmg": dmg, "kb": kb, "hitstun": stun, "tier": tier, "knockdown": kb.y < -280.0, "unblockable": true}
	arena.apply_hit(null, f, mv, f.position + Vector2(0, -25), proxy)
	return true


func target_x(arena) -> float:
	var ts: Array = arena.field().filter(func(f): return f.team == 0 and f.state not in ["bench", "ko"])
	if ts.is_empty():
		return randf_range(80.0, 560.0)
	return clampf(ts.pick_random().position.x + randf_range(-30.0, 30.0), 40.0, 600.0)


## Additive helpers for restyled hazards (sprites instead of rectangles).
## Draw a texture (path under res://) into rect; flip mirrors horizontally.
func img(path: String, rect: Rect2, col := Color.WHITE, flip := false) -> void:
	var tex: Texture2D = Sprites.image(path)
	if tex == null:
		return
	if texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if flip:
		rect = Rect2(Vector2(rect.end.x, rect.position.y), Vector2(-rect.size.x, rect.size.y))
	draw_texture_rect(tex, rect, false, col)


## fx sheet frame (assets/fx/<sheet>_1..8.png) centred on p, width w.
func fxs(sheet: String, p: Vector2, w: float, tt: float, col := Color.WHITE, fps := 14.0) -> void:
	var tex: Texture2D = Sprites.image("res://assets/fx/%s_%d.png" % [sheet, int(tt * fps) % 8 + 1])
	if tex == null:
		return
	var ts := tex.get_size()
	var h := w * ts.y / ts.x
	draw_texture_rect(tex, Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h), false, col)
