extends RefCounted
## Stage interactables (Injustice-style): hazards/obj_*.gd, one or two per stage. Taunt near one to use it. Read by Stages.objects(stage).

const BY_STAGE := {
	"classroom": ["obj_desk_throw"],
	"corridor": ["obj_dustbin_kick"],
	"canteen": ["obj_chair_throw", "obj_samosa_tray"],
	"chem_lab": ["obj_acid_flask"],
	"physics_lab": ["obj_pendulum_swing"],
	"library": ["obj_bookshelf"],
	"terrace": ["obj_water_tank"],
	"assembly": ["obj_bell_ring"],
	"sports_room": ["obj_hockey_stick"],
	"bike_shed": ["obj_tyre_roll"],
}


static func ids(stage: String) -> Array:
	return BY_STAGE.get(stage, [])
