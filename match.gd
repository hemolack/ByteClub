extends RefCounted

const Parts = preload("res://parts.gd")
const Components = preload("res://components.gd")
const Motion = preload("res://motion.gd")
const W = Parts.Weapon
const F = Parts.Frame
const DT = 1.0 / 60.0
const LIMIT = 60.0
const NET_DURATION = 2.7
const Arena = preload("res://arena.gd")
const WALL = Arena.BASE_LIMIT
# Live fights draw a seed once. Zero keeps the neutral setup for physics
# fixtures and paired balance comparisons. A positive seed replays a bout.
const RANDOM_SEED = -1
const CONTROL_SEED = 0
const START_SPREAD = Vector2(0.40,0.72)
var match_seed:int
var rng := RandomNumberGenerator.new()
var arena:Arena
var bots:Array = []
var time := 0.0
var result := -1
var reason := ""
var events:Array = []
# Non-weapon contacts have no damage action or attack rig.
var contacts:Array = []

func _init(a:Dictionary,b:Dictionary,arena_id:=Arena.PIT,bout_seed:=RANDOM_SEED):
	match_seed = randi_range(1,2147483647) if bout_seed==RANDOM_SEED else bout_seed
	rng.seed = match_seed
	arena = Arena.new(arena_id)
	for i in 2:
		var build = [a,b][i]
		var s = Parts.stats(build)
		bots.append({"build":build,"s":s,"hp":float(s.hp),"battery":s.runtime,
			"pos":arena.spawn*(1-2*i),"angle":PI*(0.5-i),"velocity":Vector2.ZERO,
			"hit":0.0,"arms":s.arms,"grabbing":false,"tools":s.tools,"stun":0.0,"net":0.0,"incoming_nets":[],"flip":0.0,"phase":0.0,
			"heat":0.0,"thermal_recovery":0.0,"held":0.0,"down":0.0,"inverted":false,"turn_over":false,
			"height":0.0,"out":"","wheel":1.0,"slip":0.0,"plates":0,"cutter":0.0,"rail":0.0,"hinge":0.0})
		Motion.initialize(bots.back())
		Components.initialize(bots.back())
		var bot = bots.back()
		bot.driver = {"start":0.0,"flank":0.77,"stand_off":0.45,"aim":0.0,"goal":0.0,"next":0.0}
		if match_seed!=CONTROL_SEED:
			bot.pos += Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*START_SPREAD
			bot.angle += rng.randf_range(-0.10,0.10)
			bot.driver.start = rng.randf_range(0.0,0.12)
			bot.driver.flank = rng.randf_range(0.66,0.88)*(-1 if rng.randi()%2 else 1)
			bot.driver.stand_off = rng.randf_range(0.28,0.62)
			choose_line(bot.driver)
			bot.driver.aim = bot.driver.goal

# Commit to a line for part of a second, then ease into the next one.
# Only the fixed combat clock advances these decisions.
func choose_line(driver:Dictionary):
	driver.next = time+rng.randf_range(0.6,1.25)
	driver.goal = rng.randf_range(-0.18,0.18)

func forward(bot:Dictionary) -> Vector2:
	return Vector2(sin(bot.angle),cos(bot.angle))

func separation(a:Dictionary,b:Dictionary) -> float:
	var dir:Vector2 = (b.pos-a.pos).normalized()
	var nose_a = 0.0 if a.s.body else maxf(0,forward(a).dot(dir))
	var nose_b = 0.0 if b.s.body else maxf(0,forward(b).dot(-dir))
	return a.s.radius+b.s.radius+0.51*(nose_a+nose_b)

# Two low transverse ridges sit on the arena panel seams.
static func floor_height(pos:Vector2) -> float:
	return 0.13*clampf(1.0-absf(absf(pos.x)-2.0)/0.55,0.0,1.0)

func disabled(a:Dictionary) -> bool:
	return a.flip>0 or a.stun>0 or a.held>0 or a.down>0 or a.battery<=0 or a.out!=""

func tick(a:Dictionary):
	var descent:float = -a.vz
	Motion.tick(a,DT)
	if descent>2.5 and a.flip==0:
		contacts.append(["land",a.pos,descent*sqrt(a.mass/32.0)])
	# Flight and entanglement run on the combat clock, including headless matches.
	a.net = snappedf(maxf(0.0,a.net-DT),DT)
	for i in range(a.incoming_nets.size()-1,-1,-1):
		var cast = a.incoming_nets[i]
		cast.left -= 1
		if cast.left==0:
			a.incoming_nets.remove_at(i)
			a.net = NET_DURATION
			contacts.append(["snag",a.pos,1.0])
	for key in ["hit","stun","slip","rail","held","thermal_recovery","cutter"]:
		a[key] = maxf(0.0,a[key]-DT)
	Components.tick_fire(a,DT)
	a.heat = maxf(0,a.heat-0.15*DT)
	a.battery = maxf(0,a.battery-DT*(1.0+a.heat*0.5))
	if a.battery<=0 and a.supply>0:
		Components.refresh(a)
	if a.down>0:
		a.down = maxf(0,a.down-DT)
		if a.down==0:
			a.out = "Unable to self-right"
	if a.flip==0 and a.turn_over:
		a.turn_over = false
		a.inverted = not a.inverted
		if a.inverted and not a.s.invertible:
			a.down = 3.0
	for tool in a.tools:
		if tool.working:
			tool.cool = maxf(0,tool.cool-DT*a.power_ratio)
	for arm in a.arms:
		if not arm.working:
			arm.spin = 0.0
			continue
		arm.cool = maxf(0.0,arm.cool-DT*a.power_ratio)
		if arm.spinning:
			if disabled(a):
				arm.spin *= exp(-0.48*DT)
			else:
				arm.spin = sqrt(minf(1.0,arm.spin*arm.spin+arm.watts*a.power_ratio*DT/arm.capacity))
	if a.build.frame==F.JOINT:
		a.hinge = (floor_height(a.pos)-floor_height(a.pos+forward(a)*1.8))*1.4

# Local +Z is the nose. Roll reverses lateral offsets and bearings.
func basis_dir(angle:float) -> Vector2:
	return Vector2(sin(angle),cos(angle))

func firing_angle(a:Dictionary,arm:Dictionary) -> float:
	return deg_to_rad(arm.mount.yaw)*(1 if a.inverted else -1)

func origin_offset(a:Dictionary,arm:Dictionary) -> Vector2:
	var front = forward(a)
	var side = Vector2(-front.y,front.x)*(-1 if a.inverted else 1)
	var pos = Parts.mount_pos(a.build.frame,arm.mount)
	var scaled:bool = a.build.frame<=F.BULWARK
	return front*pos.z*(a.s.length if scaled else 1.0)-side*pos.x*(a.s.width if scaled else 1.0)

# Present the highest sustained damage mount during the approach.
func lead_weapon(a:Dictionary) -> Dictionary:
	var lead = {}
	var best = -1.0
	for arm in a.arms:
		if not arm.working:
			continue
		var score:float = arm.damage/arm.interval
		if Parts.integrated(arm.id):
			score = 0.0
		if score>best:
			best = score
			lead = arm
	if lead.is_empty():
		for tool in a.tools:
			if tool.working and tool.id in [Parts.TORCH,1,2]:
				return tool
	return lead

func move_bot(a:Dictionary,b:Dictionary):
	var delta:Vector2 = b.pos-a.pos
	var gap:float = delta.length()-separation(a,b)
	var lead = lead_weapon(a)
	var bearing = 0.0 if lead.is_empty() else firing_angle(a,lead)
	var target = atan2(delta.x,delta.y)-bearing
	var driver = a.driver
	if match_seed!=CONTROL_SEED:
		if time<driver.start:
			return
		if time>=driver.next:
			choose_line(driver)
		driver.aim = move_toward(driver.aim,driver.goal,0.65*DT)
		# Approach off-center, tightening the aim for contact.
		target += driver.aim*clampf(0.5+gap*0.2,0.5,1.0)
	var thrust := 1.0
	if b.held>0:
		thrust = 1.12 if a.grabbing else 0.0
	elif lead.is_empty() or lead.kind=="utility":
		thrust = 1.0
	elif a.build.aim==1 and gap>lead.reach*0.8 and gap<6:
		target += driver.flank
	elif a.build.aim==2 and gap<lead.reach+driver.stand_off and (lead.cool>0.15 or lead.id==W.FLAME):
		thrust = -0.75
	elif lead.cool>lead.interval*0.68 and gap<0.3:
		thrust = -0.55
	if a.flip>0:
		return
	if disabled(a):
		thrust = 0.0
	else:
		var steering:float = a.s.turn*a.wheel*sqrt(a.power_ratio)*DT*(0.28 if a.net>0 else 1.0)
		a.angle = rotate_toward(a.angle,target,steering)
		a.angle += a.pull*thrust*DT*1.6
	var course = basis_dir(a.angle+bearing)
	var alignment = clampf(course.dot(delta.normalized())*1.4,0.0,1.0)
	var traction:float = a.wheel*(0.12 if a.net>0 else 1.0)*(0.32 if a.slip>0 else 1.0)
	var desired:Vector2 = course*a.s.speed*sqrt(a.power_ratio)*thrust*alignment*traction
	var grip:float = Parts.options.drive[a.build.drive][6]*traction
	var accel = minf(Motion.GRAVITY*0.80*grip,19.0*a.s.speed*a.power_ratio/5.0)
	a.velocity = a.velocity.move_toward(desired,accel*DT)

func attacks(i:int,a:Dictionary,b:Dictionary) -> Array:
	var actions = []
	if disabled(a) or b.down>0:
		return actions
	for idx in a.arms.size():
		var action = attack(i,a,b,idx)
		if not action.is_empty():
			actions.append(action)
	for idx in a.tools.size():
		var action = utility(i,a,b,idx)
		if not action.is_empty():
			actions.append(action)
	return actions

func contact_point(a:Dictionary,b:Dictionary,muzzle:Vector2,aim:Vector2) -> Vector2:
	var n:Vector2 = (b.pos-a.pos).normalized()
	var side = n.orthogonal()
	var edge:Vector2 = b.pos-n*b.s.radius
	var from:Vector2 = a.pos+muzzle
	var projected = from+aim*maxf(0.0,(edge-from).dot(aim))
	var offset = clampf((projected-edge).dot(side),-b.s.radius*0.94,b.s.radius*0.94)
	return edge+side*offset

func utility(i:int,a:Dictionary,b:Dictionary,idx:int) -> Dictionary:
	var tool = a.tools[idx]
	if not tool.working or tool.cool>0 or tool.id==3 or (b.flip>0 and tool.id!=Parts.TORCH):
		return {}
	var muzzle = origin_offset(a,tool)
	var aim = basis_dir(a.angle+firing_angle(a,tool))
	if tool.id==1:
		var support = Parts.fork_support(a.build.frame,tool.mount)
		var offset = aim*support.x
		if a.build.frame<=F.BULWARK:
			var local = offset.rotated(a.angle)*Vector2(a.s.width,a.s.length)
			offset = local.rotated(-a.angle)
		muzzle += offset
	var delta:Vector2 = b.pos-a.pos-muzzle
	var pitch = deg_to_rad(tool.mount.pitch)
	var distance:float = delta.length()-b.s.radius
	var reach:float = {1:1.61,2:4.88,4:3.98,Parts.TORCH:2.93}[tool.id]
	if tool.id!=4:
		var minimum = 0.72 if tool.id==Parts.TORCH else 0.80
		if delta.normalized().dot(aim)<minimum:
			return {}
		var height = Parts.mount_pos(a.build.frame,tool.mount).y
		if tool.id==1:
			height = 0.28
		var tip:float = height+sin(pitch)*minf(distance,2.0)
		if tip< -0.15 or tip>(0.58 if tool.id==1 else 1.85+b.height):
			return {}
		reach *= cos(pitch)
	if distance>reach:
		return {}
	tool.cool = tool.interval
	var fire = tool.id==Parts.TORCH
	return {"source":i,"arm":idx,"weapon":-1,"dir":delta.normalized(),"damage":1.0 if fire else 0.0,
		"push":0.0,"tool":tool.id,"strike":false,"fire":fire,"deflect":false,"strip":false,
		"contact":contact_point(a,b,muzzle,aim)}

func attack(i:int,a:Dictionary,b:Dictionary,idx:int) -> Dictionary:
	var arm = a.arms[idx]
	if not arm.working:
		return {}
	var delta:Vector2 = b.pos-a.pos
	var gap:float = delta.length()-separation(a,b)
	if b.flip>0:
		return {}
	var heading = forward(a)
	var dir = delta.normalized()
	var w:int = arm.id
	var muzzle = origin_offset(a,arm)
	var target = delta-muzzle
	var aim = basis_dir(a.angle+firing_angle(a,arm))
	var align = target.normalized().dot(aim)
	var pitch = deg_to_rad(arm.mount.pitch)
	var action = {"source":i,"arm":idx,"weapon":w,"dir":dir,"damage":0.0,"push":0.0,"tool":0,"strike":false,
		"fire":false,"deflect":false,"energy":1.0,"strip":false}
	var arc = 0.58 if w in [W.DRUM,W.EGG,W.TWIN,W.MID,W.PLATTER] else 0.85
	var ready:bool = arm.cool<=0 and (not arm.spinning or arm.spin>=0.64)
	# The tip must reach from the actual mounting point. Roof mounts
	# have an extended support but sacrifice some forward reach.
	var reach:float = arm.reach*cos(pitch)
	if not Parts.integrated(w):
		# Separation includes a front bumper. A weapon fixed to another
		# edge should retain the same reach measured from its own mount.
		reach += 0.51*(1.0-maxf(0,heading.dot(dir))) if not a.s.body else 0.0
		reach += 0.32*(muzzle.dot(dir)-1.23)
		reach -= 0.15*absf(sin(pitch))
	if w in Parts.LAUNCHERS or w in Parts.VERTICAL or w in Parts.GRAPPLES:
		if a.build.frame==F.JOINT and arm.mount.z>40:
			reach += 0.24
		elif floor_height(a.pos+muzzle+aim*0.57)>0.04:
			reach -= 0.28
	if ready and arm.spinning:
		# Sweep the rotor to its tooth radius from its hub. The front bumper
		# extends beyond the hull. A wide roller can also engage at either end.
		var surface:float = b.s.radius+(0.0 if b.s.body else 0.35*maxf(0.0,-forward(b).dot(dir)))
		var hub:Vector2 = Vector2.ZERO if Parts.integrated(w) else muzzle+aim*arm.hub*cos(pitch)
		var to_target:Vector2 = delta-hub
		if w in [W.DRUM,W.EGG]:
			to_target -= aim.orthogonal()*clampf(to_target.dot(aim.orthogonal()),-0.8,0.8)
		var sweep:float = arm.radius/Parts.METERS
		if not Parts.integrated(w):
			sweep *= cos(pitch)
		if to_target.length()>surface+sweep+0.18:
			return {}
	if ready and gap<=maxf(0.02,reach) and (Parts.integrated(w) or align>arc):
		action.strike = true
		action.pitch = arm.mount.pitch
		var power:float = arm.damage
		action.contact = b.pos-dir*b.s.radius if Parts.integrated(w) else contact_point(a,b,muzzle,aim)
		action.engagement = 1.0 if Parts.integrated(w) else clampf(align*cos(pitch),0.2,1.0)
		var frontal = dir.dot(forward(b)) < -0.60
		if w==W.FLAME:
			action.fire = true
		elif w in Parts.OVERHEAD or w==W.OVER:
			power *= 1.16 if not b.cage else 0.83
		elif not frontal and not b.s.body:
			power *= 1.32
		if frontal and b.build.frame==F.WEDGE and b.wheel>0.55 and w in Parts.HORIZONTAL and w!=W.OVER:
			action.deflect = true
			power *= 0.39
		action.damage += power
		action.push = arm.push*(0.27 if action.deflect else 1.0)
		arm.cool = arm.interval
	return action if action.strike else {}

func resolve(action:Dictionary):
	if action.is_empty():
		return
	var a = bots[action.source]
	var b = bots[1-action.source]
	var w:int = action.weapon
	var arm = a.arms[action.arm] if action.strike else {}
	match action.tool:
		1:
			Motion.launch(b,7.8*sqrt(32.0/b.mass),false)
			action.push += 4.7
		2:
			# Like the other ranged utilities, aim and range are checked at launch.
			var gap:float = (b.pos-a.pos-origin_offset(a,a.tools[action.arm])).length()-b.s.radius
			var ticks = roundi(clampf(0.15+gap*0.035,0.15,0.33)/DT)
			action.flight = {"left":ticks,"ticks":ticks}
			b.incoming_nets.append(action.flight)
		4:
			b.stun = 1.25
			b.battery = maxf(0,b.battery-2.4)
	if action.strike:
		if arm.spinning:
			Motion.spinner(a,b,arm,action)
			action.push = 0.0
		elif w in Parts.LAUNCHERS:
			var force:float = {W.AIR:2.1,W.HYDRAULIC:3.8,W.LIFT:1.65}[w]
			var lift = minf(1.0,force/b.s.grip)
			Motion.launch(b,{W.AIR:14.6,W.HYDRAULIC:12.2,W.LIFT:7.6}[w]*sqrt(32.0/b.mass),lift>=0.86)
			if w==W.HYDRAULIC:
				action.push *= maxf(1.0,b.s.grip*0.74)
		elif w in Parts.GRAPPLES:
			if b.flip<=0:
				a.grabbing = w==W.GRAB or (a.grabbing and b.held>0)
				b.held_by = action.arm
				b.held = maxf(b.held,{W.CRUSH:0.83,W.GRAB:1.46,W.CLAMP:1.73}[w])
				b.velocity = Vector2.ZERO
		elif w==W.HAMMER_SAW:
			b.stun = 0.34
		if action.deflect:
			a.slip = 0.55
	var point = Motion.local_point(b,action.contact-b.pos)
	if action.fire:
		var resistance = b.s.heat if Components.covered(b,int(point.x>=0)) else Parts.MATERIALS[b.build.base][5]
		action.damage /= resistance
		var pinned:bool = b.held>0 or b.flip>0
		if action.tool==Parts.TORCH and pinned:
			action.damage *= 2.5
		var heat = 0.54 if pinned else 0.22
		b.heat = minf(1.0,b.heat+heat/resistance)
		# All jets share the target's thermal trip. Keep heat and battery drain
		# active, but give its motors time to restart between shutdowns.
		if b.heat>=1.0 and b.thermal_recovery<=0:
			b.thermal_recovery = 1.4
			b.stun = maxf(b.stun,0.45)
			b.heat = 0.4
			action.damage += 4.0
	if action.push>0:
		var j:Vector2 = action.dir*action.push*32.0
		Motion.impulse(b,action.contact-b.pos,j,0.0,0.38)
		Motion.impulse(a,action.contact-a.pos,-j,0.0,0.38)
	if action.damage>0:
		action.damage *= (0.88 if b.cage else 1.0)
		Components.hit(b,action,point)
		b.hit = 0.12
	events.append(action)

func boundary(b:Dictionary):
	var p:Vector2 = b.pos
	var over = absf(p.x)>arena.limit.x or absf(p.y)>arena.limit.y
	if not over:
		return
	# The rail face is outside the ground-plane limit for the hull center.
	# Allow a rising robot to clear the rail before its center reaches it.
	var rising:bool = b.vz>0 and b.vz*b.vz/(2*Motion.GRAVITY)+b.height>0.68
	if b.height>0.68 or (rising and absf(p.x)<arena.limit.x+0.60 and absf(p.y)<arena.limit.y+0.60):
		if absf(p.x)>arena.rail.x or absf(p.y)>arena.rail.y:
			b.out = "Ring-out"
		return
	if b.rail<=0 and (b.held>0 or b.velocity.length()>5.7):
		var normal = (p-p.clamp(-arena.limit,arena.limit)).normalized()
		var edge = normal*b.s.radius
		var hit = {"hazard":"RAIL","target":0 if is_same(b,bots[0]) else 1,"weapon":-1,
			"strike":false,"tool":0,"deflect":false,"fire":false,"damage":15.0,
			"strip":false,"contact":p+edge}
		Components.hit(b,hit,Motion.local_point(b,edge))
		events.append(hit)
		b.hit = 0.12
		b.rail = 0.75
		contacts.append(["rail",p,1.0])
	for axis in 2:
		if absf(p[axis])>WALL[axis] and p[axis]*b.velocity[axis]>0:
			if absf(b.velocity[axis])>2.0:
				contacts.append(["wall",p,absf(b.velocity[axis])])
			b.velocity[axis] *= -0.31
	b.pos = p.clamp(-arena.limit,arena.limit)

func floor_hazard(index:int):
	var b = bots[index]
	var hit = arena.contact(b,time)
	if hit.is_empty():
		return
	var saw:bool = hit.hazard=="SAW"
	b.cutter = 0.78 if saw else 0.90
	var r:Vector2 = hit.contact-b.pos
	var j:Vector2 = hit.dir*(80.0 if saw else 19.0)
	hit.merge({"target":index,"weapon":-1,"fire":false,"tool":0,"strike":false,
		"strip":false,"deflect":false,"pitch":0,"impulse":j,"joules":410.0 if saw else 320.0,
		"damage":13.0 if saw else 10.0})
	# A saw pops the chassis free. Counter-rotating drums draw it inward.
	if saw:
		Motion.launch(b,4.7*sqrt(32.0/b.mass),false)
	else:
		b.velocity *= 0.74
		b.slip = maxf(b.slip,0.13)
	Motion.impulse(b,r,j,0.0,-0.42)
	Components.hit(b,hit,Motion.local_point(b,r))
	b.hit = 0.12
	events.append(hit)

func step():
	events.clear()
	contacts.clear()
	if result!=-1:
		return
	time += DT
	var a = bots[0]
	var b = bots[1]
	for bot in bots:
		tick(bot)
	move_bot(a,b)
	move_bot(b,a)
	for i in 2:
		var driver = bots[i]
		var target = bots[1-i]
		if target.held>0:
			if disabled(driver) or (target.held_by>=0 and not driver.arms[target.held_by].working):
				target.held = 0.0
			else:
				target.velocity = driver.velocity
	# Integrate both positions after grip constraints are applied.
	for bot in bots:
		bot.pos += bot.velocity*DT
	var diff:Vector2 = b.pos-a.pos
	var overlap:float = separation(a,b)-diff.length()
	if overlap>0 and absf(a.height-b.height)<1.15:
		var normal = diff.normalized() if diff.length_squared()>0.00001 else forward(a)
		var shift = normal*overlap
		var ratio:float = a.mass/(a.mass+b.mass)
		var approach:float = (a.velocity-b.velocity).dot(normal)
		if approach>2.7:
			contacts.append(["bump",(a.pos+b.pos)*0.5,approach])
		if approach>0:
			var bounce = normal*approach*1.14
			a.velocity -= bounce*(1.0-ratio)
			b.velocity += bounce*ratio
		a.pos -= shift*(1.0-ratio)
		b.pos += shift*ratio
		for i in 2:
			var wedge = bots[i]
			if wedge.build.frame==F.WEDGE and wedge.wheel>0.55 and not disabled(wedge) and forward(wedge).dot(diff.normalized()*(1-2*i))>0.76:
				bots[1-i].slip = 0.37
	for bot in bots:
		boundary(bot)
	# Both weapons commit before either side takes damage.
	var queued = attacks(0,a,b)
	queued.append_array(attacks(1,b,a))
	for action in queued:
		resolve(action)
	if arena.id==Arena.FOUNDRY:
		for i in 2:
			floor_hazard(i)
	for bot in bots:
		if bot.hp<=0:
			bot.out = "Knockout"
		elif bot.storage<=0:
			bot.out = "Power system destroyed"
		elif bot.battery<=0:
			Components.refresh(bot)
			bot.out = "Out of fuel" if bot.build.power==5 else "Battery depleted"
	if a.out or b.out:
		result = 2 if a.out and b.out else (1 if a.out else 0)
		reason = a.out if a.out else b.out
	elif time>=LIMIT:
		var balance:float = a.hp/a.s.hp-b.hp/b.s.hp
		result = 2 if absf(balance)<0.001 else (0 if balance>0 else 1)
		reason = "Time limit / hull remaining"
