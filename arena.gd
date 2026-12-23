extends RefCounted

# The playable rectangle measures travel of a robot's center. Keep the rail
# setback and the hardware in world units as the floor grows.
enum { PIT, YARD, FOUNDRY }
const NAMES = ["Quick Pit","Switchyard","The Foundry"]
const AREA = [1,2,4]
const COLORS = ["90b2ce","42dac7","ff8a42"]
const BASE_LIMIT = Vector2(7.85,5.2)
const SETBACK = Vector2(1.65,1.66)
const SAW_X = 3.55
const TRAVEL = 5.6
const PERIOD = 12.8
const SAW_RADIUS = 0.98
const GRINDERS = [Vector2(-6.4,-3.95),Vector2(6.4,3.95),Vector2(6.4,-3.95),
	Vector2(-6.4,3.95),Vector2(0,5.0),Vector2(0,-5.0)]
const DRUM_HALF = Vector2(1.16,0.88)

var id:int
var limit:Vector2
var rail:Vector2
var spawn:Vector2

func _init(index:=PIT):
	id = index
	var factor = sqrt(float(AREA[id]))
	limit = BASE_LIMIT*factor
	rail = limit+SETBACK
	spawn = Vector2(-5.4*factor,0.45)

# Two mirrored blades cross the central lane simultaneously. Render and
# collision queries use the same clock, even on pause and fast-forward.
static func saw(side:int,time:float) -> Vector2:
	return Vector2(SAW_X,TRAVEL*cos(TAU*time/PERIOD))*side

func contact(bot:Dictionary,time:float) -> Dictionary:
	if id!=FOUNDRY or bot.cutter>0 or bot.out!="":
		return {}
	var p:Vector2 = bot.pos
	var radius:float = bot.s.radius
	var height:float = bot.height
	if height<SAW_RADIUS-0.12:
		# The exposed part of a circular blade narrows with height.
		var reach = sqrt(SAW_RADIUS*SAW_RADIUS-pow(height+0.12,2))
		for side in [-1,1]:
			var center = saw(side,time)
			var point = p.clamp(center-Vector2(0.1,reach),center+Vector2(0.1,reach))
			if p.distance_squared_to(point)<=radius*radius:
				return {"hazard":"SAW","contact":point,"dir":Vector2(0.35,-1).normalized()*side}
	if height<0.36:
		for center in GRINDERS:
			var point = p.clamp(center-DRUM_HALF,center+DRUM_HALF)
			if p.distance_squared_to(point)<=radius*radius:
				return {"hazard":"SHREDDER","contact":point,"dir":p.direction_to(center)}
	return {}
