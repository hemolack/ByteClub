extends RefCounted

const Parts = preload("res://parts.gd")
const W = Parts.Weapon
const SCALE = Parts.METERS
const GRAVITY = 9.81/SCALE

static func initialize(b:Dictionary):
	b.merge({"pitch_roll":Vector2.ZERO,"rock_rate":Vector2.ZERO,"yaw_rate":0.0,
		"vz":0.0,"pull":0.0,
		"mass":b.s.mass,"lost":0,"turn_progress":0.0})

static func tick(b:Dictionary,dt:float):
	b.angle += b.yaw_rate*dt
	if b.flip>0:
		b.height += (b.vz-0.5*GRAVITY*dt)*dt
		b.vz -= GRAVITY*dt
		b.flip = maxf(0.0001,b.flip-dt)
		b.turn_progress = clampf(1.0-b.flip/b.phase,0,1)
		if b.height<=0:
			b.height = 0.0
			b.flip = 0.0
			b.rock_rate -= b.pitch_roll*absf(b.vz)*0.45
			b.vz = 0.0
	if b.flip<=0:
		var grip:float = Parts.options.drive[b.build.drive][6]*b.wheel
		b.yaw_rate = move_toward(b.yaw_rate,0.0,dt*10.0*grip)
		b.rock_rate -= (b.pitch_roll*135.0+b.rock_rate*13.0)*dt
	else:
		b.rock_rate *= exp(-dt*2.4)
	b.pitch_roll += b.rock_rate*dt
	for axis in 2:
		if absf(b.pitch_roll[axis])>0.62:
			b.pitch_roll[axis] = signf(b.pitch_roll[axis])*0.62
			b.rock_rate[axis] *= -0.25

static func launch(b:Dictionary,velocity:float,overturn:bool):
	b.held = 0.0
	b.vz = maxf(b.vz,velocity)
	b.flip = (b.vz+sqrt(b.vz*b.vz+2*GRAVITY*b.height))/GRAVITY
	b.phase = b.flip
	b.turn_progress = 0.0
	b.turn_over = b.turn_over or (overturn and (b.s.invertible or not b.cage))

static func local_point(b:Dictionary,r:Vector2) -> Vector2:
	var v = r.rotated(b.angle)
	return Vector2(-v.x if b.inverted else v.x,v.y)

# World distances are in arena units. Inertia here is kg * arena units squared.
static func yaw_inertia(b:Dictionary) -> float:
	if b.s.has("design"):
		return b.mass*b.s.design.yaw
	if b.s.body:
		return 0.5*b.mass*b.s.radius*b.s.radius
	return b.mass*(b.s.width*b.s.width+b.s.length*b.s.length)*0.67

static func point_speed(b:Dictionary,r:Vector2) -> Vector2:
	return b.velocity+r.orthogonal()*b.yaw_rate

static func impulse(b:Dictionary,r:Vector2,j:Vector2,up:float,y:float):
	if b.s.has("design"):
		r -= b.s.design.com.rotated(-b.angle)
	b.velocity += j/b.mass
	b.yaw_rate -= r.cross(j)/yaw_inertia(b)
	var lever = local_point(b,r)
	var force = local_point(b,j)
	var moment = lever*up-force*y
	b.rock_rate += Vector2(-moment.y,moment.x)*0.32/(b.mass*0.76)

# Resolve a tooth contact along a mixed normal/tangential direction.
# Stored energy and surface velocity bound the impulse independently.
static func spinner(a:Dictionary,b:Dictionary,arm:Dictionary,e:Dictionary):
	var vertical = arm.id in Parts.VERTICAL
	var speed:float = arm.spin*arm.omega
	var tip:float = speed*arm.radius/SCALE
	var energy:float = 0.5*arm.inertia*speed*speed
	var n:Vector2 = e.dir
	var pitch = deg_to_rad(arm.mount.pitch)
	var lift = clampf(0.83+0.25*sin(pitch),0.4,0.97) if vertical else maxf(0.0,0.42*sin(pitch))
	var tangent = 0.0 if vertical else (-0.60 if a.inverted else 0.60)
	var axis = (n+n.orthogonal()*tangent).normalized()*sqrt(1.0-lift*lift)
	var ra:Vector2 = e.contact-a.pos
	var rb:Vector2 = e.contact-b.pos
	var relative = (point_speed(b,rb)-point_speed(a,ra)).dot(axis)
	var inv:float = 1.0/b.mass+axis.length_squared()/a.mass
	inv += pow(ra.cross(axis),2)/yaw_inertia(a)+pow(rb.cross(axis),2)/yaw_inertia(b)
	# Ground braces the downward reaction. Allow for energy spent rocking the chassis.
	inv += lift*lift*0.18*(rb.length_squared()/b.mass+ra.length_squared()/a.mass)
	var bite = clampf((tip-relative)/maxf(tip,0.01),0.0,1.08)*e.engagement
	if e.deflect:
		bite *= 0.32
	var fraction = clampf(bite*0.88,0.0,0.96)
	var released = energy*fraction
	var available = released*(0.22 if vertical else 0.17)/(SCALE*SCALE)
	var limit = (sqrt(relative*relative+2*inv*available)-relative)/inv
	var j = minf(maxf(0.0,tip-relative)*bite/inv,limit)
	var offset = -0.37 if arm.id==W.UNDER else (0.62 if arm.id==W.OVER else 0.08)
	impulse(a,ra,-axis*j,-lift*j,offset)
	impulse(b,rb,axis*j,lift*j,offset)
	if lift*j/b.mass>0.65:
		launch(b,lift*j/b.mass,false)
	e.impulse = axis*j
	e.joules = released
	e.rpm = speed*60.0/TAU
	e.energy = arm.spin*arm.spin
	arm.spin *= sqrt(1.0-fraction)
	# Nominal ratings are calibrated at the middle output setting.
	e.damage *= released/(arm.capacity*0.88)
