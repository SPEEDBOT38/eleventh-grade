extends Node2D
const InkD = preload("res://scripts/art/ink.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
## Projectile. Create with fighter.shoot({...}) or Projectile.new() + arena.add_projectile(p).

var owner_f = null  ## Fighter that gets credit (may be null for hazards)
var team := 0  ## hits fighters NOT on this team. Use team = -1 to hit everyone.
var vel := Vector2.ZERO
var gravity := 0.0
var size := Vector2(10, 6)
var dmg := 50.0
var kb := Vector2(160, -40)
var hitstun := 0.3
var tier := 1
var life := 2.0
var hits_left := 1
var multi_gap := 0.12
var knockdown := false
var unblockable := false
var clash := true  ## cancels opposing clashable projectiles
var color := Color.WHITE
var sprite := ""  ## optional prop art name: res://assets/props/<sprite>.png, drawn rotated to the velocity, scaled to `size` (width = length)
var shape := "rect"  ## rect | ball | line | none
var extra := {}  ## merged into the move dict passed to apply_hit (e.g. {"wallsplat": true})
var draw_fn: Callable  ## func(p) -> void, draws in local space
var process_fn: Callable  ## func(p, d) -> void
var on_hit: Callable  ## func(p, target, dmg) -> void
var on_expire: Callable  ## func(p) -> void
var dead := false
var t := 0.0
var hits := {}
var arena = null


func update(d: float) -> void:
	t += d
	life -= d
	vel.y += gravity * d
	position += vel * d
	if process_fn.is_valid():
		process_fn.call(self, d)
	if arena and gravity > 0.0 and position.y >= arena.FLOOR_Y:
		position.y = arena.FLOOR_Y
		if life > 0.0 and not dead:
			life = minf(life, 0.0)
	if life <= 0.0 or position.x < -80.0 or position.x > 720.0 or position.y > 420.0 or position.y < -300.0:
		kill()


func rect() -> Rect2:
	return Rect2(position - size / 2.0, size)


func can_hit(e) -> bool:
	if dead or hits_left <= 0:
		return false
	var last = hits.get(e.get_instance_id())
	return last == null or t - float(last) >= multi_gap


func register_hit(e) -> void:
	hits[e.get_instance_id()] = t
	hits_left -= 1


func as_move() -> Dictionary:
	var m := {"dmg": dmg, "kb": kb, "hitstun": hitstun, "blockstun": hitstun * 0.6, "tier": tier,
		"knockdown": knockdown, "unblockable": unblockable, "projectile": true, "name": "PROJECTILE"}
	m.merge(extra, true)
	if on_hit.is_valid():
		var cb := on_hit
		var me := self
		m["on_hit"] = func(target, d): cb.call(me, target, d)
	return m


func kill() -> void:
	if dead:
		return
	dead = true
	if on_expire.is_valid():
		on_expire.call(self)
	queue_free()


var _pk := []


func _physics_process(_d: float) -> void:
	# draw_fn art may animate (p.t): redraw every step. Plain sprite/shape art only changes with its heading.
	var k := [vel.angle() if vel.length() > 1.0 else 0.0, vel.x < 0.0, size, color, shape, sprite]
	if draw_fn.is_valid() or k != _pk:
		_pk = k
		queue_redraw()


func _draw() -> void:
	if draw_fn.is_valid():
		draw_fn.call(self)
		return
	if sprite != "":
		var tex := Sprites.image("res://assets/props/%s.png" % sprite)
		if tex != null:
			if texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
				texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var ts := tex.get_size()
			var k := maxf(size.x, size.y) * 1.6 / maxf(ts.x, ts.y)  # art is a bit larger than the hitbox
			draw_set_transform(Vector2.ZERO, vel.angle() if vel.length() > 1.0 else 0.0, Vector2(k, -k if vel.x < 0.0 else k))
			draw_texture(tex, -ts * 0.5)
			draw_set_transform(Vector2.ZERO)
			return
	match shape:
		"ball":
			InkD.dot(self, Vector2.ZERO, size.x / 2.0 + 1.0, Color("1a1220"))
			InkD.dot(self, Vector2.ZERO, size.x / 2.0, color)
		"line":
			draw_line(Vector2(-size.x / 2.0, 0), Vector2(size.x / 2.0, 0), color, size.y)
		"none":
			pass
		_:
			draw_rect(Rect2(-size / 2.0, size).grow(1.0), Color("1a1220"))
			draw_rect(Rect2(-size / 2.0, size), color)
