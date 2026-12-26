extends RefCounted

# The playable rectangle measures travel of a robot's center. Keep the rail
# setback and the hardware in world units as the floor grows.
enum { PIT, YARD, FOUNDRY, ACID }
# The duel selector, career rotation and Steam queues share this list.
# The Cauldron is reserved for the eight-entrant format.
const ACID_NAME = "The Cauldron"
const ACID_RADIUS = 3.45
const ACID_SAW_X = 8.1
const ACID_GRINDERS = [Vector2(-4.6,-7.3),Vector2(4.6,-7.3),Vector2(4.6,7.3),Vector2(-4.6,7.3)]
const PADS = [Vector2(-15,0),Vector2(-10,-9),Vector2(0,-11),Vector2(10,-9),
	Vector2(15,0),Vector2(10,9),Vector2(0,11),Vector2(-10,9)]
const BANDS = ["4bdcff","ff704c","f3cf42","be97ff","35e4aa","ff76b1","ff9e32","c4d5ee"]
const NAMES = ["Quick Pit","Switchyard","The Foundry"]
const AREA = [1,2,4]
const COLORS = ["90b2ce","42dac7","ff8a42","adfa43"]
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
	if id==ACID:
		limit = Vector2(18,13)
		rail = limit+SETBACK
		spawn = PADS[0]
		return
	var factor = sqrt(float(AREA[id]))
	limit = BASE_LIMIT*factor
	rail = limit+SETBACK
	spawn = Vector2(-5.4*factor,0.45)

# Two mirrored blades cross the central lane simultaneously. Render and
# collision queries use the same clock, even on pause and fast-forward.
static func saw(side:int,time:float) -> Vector2:
	return Vector2(SAW_X,TRAVEL*cos(TAU*time/PERIOD))*side

func saw_position(side:int,time:float) -> Vector2:
	var point = saw(side,time)
	if id==ACID:
		point.x = ACID_SAW_X*side
	return point

# Distance from the collision envelope to the nearest active hazard.
# The acid pit and rails use the robot center, matching the elimination rules.
func sense(bot:Dictionary,time:float) -> Dictionary:
	var p:Vector2 = bot.pos
	var room = limit-p.abs()
	var rail_dir = Vector2.ZERO
	var axis = room.min_axis_index()
	rail_dir[axis] = 1.0 if p[axis]>=0 else -1.0
	var wall = room[axis]
	var info = {"point":p+rail_dir*wall,"distance":wall,"wall":wall,"hazard":"Shock rail"}
	if id==ACID and p.length()-ACID_RADIUS<info.distance:
		info.point = p.normalized()*ACID_RADIUS
		info.distance = p.length()-ACID_RADIUS
		info.hazard = "Acid pit"
	if id in [FOUNDRY,ACID]:
		for side in [-1,1]:
			var center = saw_position(side,time)
			var half = Vector2(0.1,SAW_RADIUS)
			var d = p.distance_to(p.clamp(center-half,center+half))-bot.s.radius
			if d<info.distance:
				info.point = center
				info.distance = d
				info.hazard = "Saw"
		for center in (ACID_GRINDERS if id==ACID else GRINDERS):
			var d = p.distance_to(p.clamp(center-DRUM_HALF,center+DRUM_HALF))-bot.s.radius
			if d<info.distance:
				info.point = center
				info.distance = d
				info.hazard = "Shredder"
	return info

func contact(bot:Dictionary,time:float) -> Dictionary:
	if id not in [FOUNDRY,ACID] or bot.cutter>0 or bot.out!="":
		return {}
	var p:Vector2 = bot.pos
	var radius:float = bot.s.radius
	var height:float = bot.height
	if height<SAW_RADIUS-0.12:
		# The exposed part of a circular blade narrows with height.
		var reach = sqrt(SAW_RADIUS*SAW_RADIUS-pow(height+0.12,2))
		for side in [-1,1]:
			var center = saw_position(side,time)
			var point = p.clamp(center-Vector2(0.1,reach),center+Vector2(0.1,reach))
			if p.distance_squared_to(point)<=radius*radius:
				return {"hazard":"SAW","contact":point,"dir":Vector2(0.35,-1).normalized()*side}
	if height<0.36:
		for center in (ACID_GRINDERS if id==ACID else GRINDERS):
			var point = p.clamp(center-DRUM_HALF,center+DRUM_HALF)
			if p.distance_squared_to(point)<=radius*radius:
				return {"hazard":"SHREDDER","contact":point,"dir":p.direction_to(center)}
	return {}
