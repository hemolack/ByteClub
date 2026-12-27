extends RefCounted

const Parts = preload("res://parts.gd")
const Components = preload("res://components.gd")
const Motion = preload("res://motion.gd")
const AI = Parts.Tactics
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
	add_bot(a)
	add_bot(b)

func add_bot(build:Dictionary):
	var i = bots.size()
	var s = Parts.stats(build)
	bots.append({"slot_id":i,"holder":-1,"build":build,"s":s,"hp":float(s.hp),"battery":s.runtime,
		"pos":arena.spawn*(1-2*i),"angle":PI*(0.5-i),"velocity":Vector2.ZERO,
		"hit":0.0,"arms":s.arms,"grabbing":false,"tools":s.tools,"stun":0.0,"net":0.0,"incoming_nets":[],"flip":0.0,"phase":0.0,
		"heat":0.0,"thermal_recovery":0.0,"held":0.0,"down":0.0,"righting":0.0,"right_tool":-1,"inverted":false,"turn_over":false,
		"height":0.0,"out":"","wheel":1.0,"slip":0.0,"plates":0,"cutter":0.0,"rail":0.0,"hinge":0.0})
	Motion.initialize(bots.back())
	Components.initialize(bots.back())
	var bot = bots.back()
	bot.driver = {"info":{},"desired":Vector2.ZERO,"target":-1,"start":0.0,"flank":0.77,"stand_off":0.45,"aim":0.0,"goal":0.0,"next":0.0}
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

func support(bot:Dictionary,dir:Vector2) -> float:
	if not bot.s.has("design"):
		return bot.s.radius
	var limit = 0.2
	var local = Motion.local_point(bot,dir)
	for cell in bot.s.design.cells:
		if cell.zone and bot.joints[cell.zone-1].hp<=0:
			continue
		for v in cell.poly:
			limit = maxf(limit,local.dot(v)*Parts.Structure.STEP)
	for wheel in bot.wheels:
		if wheel.hp>0:
			limit = maxf(limit,local.dot(wheel.pos)+0.22+0.2*absf(local.y))
	return limit

func ramp(b:Dictionary) -> bool:
	return b.build.frame==F.WEDGE or (b.s.has("design") and b.build.custom.slope>=b.build.custom.height-2 and b.joints.all(func(j):return j.hp>0))

func separation(a:Dictionary,b:Dictionary) -> float:
	var dir:Vector2 = (b.pos-a.pos).normalized()
	var nose_a = 0.0 if a.s.body or a.s.has("design") else maxf(0,forward(a).dot(dir))
	var nose_b = 0.0 if b.s.body or b.s.has("design") else maxf(0,forward(b).dot(-dir))
	return support(a,dir)+support(b,-dir)+0.51*(nose_a+nose_b)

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
			if cast.has("source"):
				bots[cast.source].NET = true
			contacts.append(["snag",a.pos,1.0])
	for key in ["hit","stun","slip","rail","held","thermal_recovery","cutter"]:
		a[key] = maxf(0.0,a[key]-DT)
	Components.tick_fire(a,DT)
	a.heat = maxf(0,a.heat-0.15*DT)
	a.battery = maxf(0,a.battery-DT*(1.0+a.heat*0.5))
	if a.battery<=0 and a.supply>0:
		Components.refresh(a)
	for tool in a.tools:
		if tool.working:
			tool.cool = maxf(0,tool.cool-DT*a.power_ratio)
	if a.down>0:
		recover(a)
	if a.flip==0 and a.turn_over:
		a.turn_over = false
		a.inverted = not a.inverted
		if a.inverted and not a.s.invertible:
			a.down = 3.0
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

# Only the selected actuator spends a stroke. A backup can take over
# after a fault, but must perform its own stroke within the original count.
func recover(b:Dictionary):
	b.down = maxf(0.0,b.down-DT)
	if b.right_tool>=0 and not b.tools[b.right_tool].working:
		b.right_tool = -1
		b.righting = 0.0
	if b.flip<=0 and b.stun<=0 and b.held<=0 and b.power_ratio>0 and b.hp>0 and not b.out:
		if b.right_tool<0:
			for i in b.tools.size():
				var candidate = b.tools[i]
				if candidate.id in Parts.RIGHTERS and candidate.working and candidate.cool<=0:
					b.right_tool = i
					contacts.append(["right",b.pos,candidate.id])
					break
		if b.right_tool>=0:
			var tool = b.tools[b.right_tool]
			var speed = b.power_ratio*sqrt(Components.condition(tool))
			b.righting += DT*speed/Parts.righting_time(tool.id,b.mass)
			if b.righting>=1.0-0.000001:
				tool.cool = tool.interval
				b.recovered = true
				b.inverted = false
				b.down = 0.0
				b.right_tool = -1
				b.righting = 0.0
				b.rock_rate.y += 1.7
				contacts.append(["land",b.pos,7.0])
				return
	if b.down<=0.000001:
		b.down = 0.0
		b.righting = 0.0
		b.right_tool = -1
		b.out = "Unable to self-right"

# Local +Z is the nose. Roll reverses lateral offsets and bearings.
func basis_dir(angle:float) -> Vector2:
	return Vector2(sin(angle),cos(angle))

func firing_angle(a:Dictionary,arm:Dictionary) -> float:
	return deg_to_rad(arm.mount.yaw)*(1 if a.inverted else -1)

func origin_offset(a:Dictionary,arm:Dictionary) -> Vector2:
	var front = forward(a)
	var side = Vector2(-front.y,front.x)*(-1 if a.inverted else 1)
	var pos = Parts.position(a.build,arm.mount)
	for idx in arm.get("zone",0):
		var joint = a.joints[idx]
		pos.z = joint.pos.y+(pos.z-joint.pos.y)*cos(joint.angle)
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

func approach(a:Dictionary,b:Dictionary) -> Vector2:
	return b.pos-a.pos

# Programs set steering goals only. Drive damage, grip, available power and
# weapon reach still govern execution, including while trying to escape.
func steer(a:Dictionary,b:Dictionary,direct:Vector2,action:int,info:Dictionary) -> Vector2:
	var delta:Vector2 = b.pos-a.pos
	var dir = delta.normalized()
	var gap = delta.length()-separation(a,b)
	match action:
		AI.EVADE:
			var away:Vector2 = a.pos-info.point
			if away.is_zero_approx():
				away = -a.pos.normalized()
			return away.normalized()*4.0+dir*0.8
		AI.FACE:
			return delta
		AI.INTERCEPT:
			return direct+b.velocity*clampf(gap/maxf(1,a.s.speed),0,0.7)
		AI.FLANK:
			return direct.rotated(signf(a.driver.flank)*clampf((gap-0.28)*0.42,0.0,0.85))
		AI.WEAK_SIDE:
			if b.panels and b.panels[0].hp!=b.panels[1].hp:
				var side = 1 if b.panels[1].hp<b.panels[0].hp else -1
				var weak = forward(b).orthogonal()*side*(-1 if b.inverted else 1)
				if weak.dot(-dir)<0.60:
					return (dir*0.32+dir.orthogonal()*signf(weak.dot(dir.orthogonal())+0.00001))*3.5
		AI.PUSH:
			var hazard = arena.sense(b,time)
			var push:Vector2 = b.pos.direction_to(hazard.point)
			if b.held>0 or dir.dot(push)>0.74:
				return (dir+push).normalized()*3.0
			return delta-push*(separation(a,b)+0.5)+dir.orthogonal()*signf(a.driver.flank)*0.85
	return direct

func move_bot(a:Dictionary,b:Dictionary):
	var delta = approach(a,b)
	var driver = a.driver
	driver.target = b.slot_id
	driver.desired = Vector2.ZERO
	var action = AI.STOCK
	if a.computer and a.computer.working:
		var info = arena.sense(a,time)
		info.distance *= Parts.METERS
		info.wall *= Parts.METERS
		info.range_m = a.pos.distance_to(b.pos)*Parts.METERS
		info.behind = forward(a).dot(b.pos-a.pos)<0
		action = AI.evaluate(a.build.tactics,a,b,info)
		info.action = action
		driver.info = info
		delta = steer(a,b,delta,action,info)
	elif driver.info:
		driver.info = {}
	var gap:float = delta.length()-separation(a,b)
	var lead = lead_weapon(a)
	var bearing = 0.0 if lead.is_empty() else firing_angle(a,lead)
	var target = atan2(delta.x,delta.y)-bearing
	if match_seed!=CONTROL_SEED:
		if time<driver.start:
			return
		if time>=driver.next:
			choose_line(driver)
		driver.aim = move_toward(driver.aim,driver.goal,0.65*DT)
		# Approach off-center, tightening the aim for contact.
		target += driver.aim*clampf(0.5+gap*0.2,0.5,1.0)
	var thrust := 1.0
	if action!=AI.STOCK:
		match action:
			AI.FACE: thrust = 0.0
			AI.WAIT:
				target = a.angle
				thrust = 0.0
			AI.BACK_OFF: thrust = -0.9
			AI.KEEP_RANGE: thrust = clampf((a.pos.distance_to(b.pos)-separation(a,b)-2.5)*0.85,-0.85,0.8)
			AI.CHARGE,AI.PUSH: thrust = 1.12
			AI.EVADE:
				# Reverse immediately if the escape vector is behind the current heading.
				if basis_dir(a.angle+bearing).dot(delta)<0:
					target += PI
					delta = -delta
					thrust = -1.0
	elif b.held>0:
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
	driver.desired = desired
	var grip:float = Parts.options.drive[a.build.drive][6]*traction
	if a.s.has("design"):
		grip *= a.s.design.balance
	var accel = minf(Motion.GRAVITY*0.80*grip,19.0*a.s.speed*a.power_ratio/5.0)
	a.velocity = a.velocity.move_toward(desired,accel*DT)

# Hinges run on the match clock. A passive pod follows panel seams, a powered
# pod cycles under load and transfers an impulse only inside its contact arc.
func mechanisms(i:int,a:Dictionary,b:Dictionary,actions:Array):
	for j in a.joints:
		j.cool = maxf(0,j.cool-DT)
		if not j.working:
			continue
		var front = forward(a)
		var delta:Vector2 = b.pos-a.pos
		var ready = not disabled(a) and b.flip<=0 and b.down<=0 and front.dot(delta.normalized())>0.86 and delta.length()<=separation(a,b)+0.20
		var target = -atan2(floor_height(a.pos+front*(j.pos.y+0.55))-floor_height(a.pos),0.55)
		if j.mode and j.cool<=0 and ready:
			j.cool = 2.6
			var lift = j.mode==1
			var power = a.power_ratio*j.limit/deg_to_rad(40)
			actions.append({"source":i,"target":b.slot_id,"hazard":"LIFTER" if lift else "STRIKER",
				"weapon":W.HAMMER if not lift else W.LIFT,"tool":0,"strike":false,"fire":false,
				"deflect":false,"strip":false,"dir":front,"push":2.2*power,"lift":5.8*power if lift else 0.0,
				"damage":(3 if lift else 11)*power,"contact":b.pos-delta.normalized()*support(b,-delta.normalized())})
		if j.mode==1 and j.cool>1.95:
			target = -j.limit
		elif j.mode==2 and j.cool<1.4:
			target = -j.limit
		j.angle = move_toward(j.angle,clampf(target,-j.limit,j.limit),DT*(2.1 if j.mode==1 else 5.5))

func attacks(i:int,a:Dictionary,b:Dictionary) -> Array:
	var actions = []
	mechanisms(i,a,b,actions)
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
	var edge:Vector2 = b.pos-n*support(b,-n)
	var from:Vector2 = a.pos+muzzle
	var projected = from+aim*maxf(0.0,(edge-from).dot(aim))
	var offset = clampf((projected-edge).dot(side),-b.s.radius*0.94,b.s.radius*0.94)
	return edge+side*offset

func utility(i:int,a:Dictionary,b:Dictionary,idx:int) -> Dictionary:
	var tool = a.tools[idx]
	if not tool.working or tool.cool>0 or tool.id==Parts.Tool.CAGE or tool.id in Parts.RIGHTERS or (b.flip>0 and tool.id!=Parts.TORCH):
		return {}
	var muzzle = origin_offset(a,tool)
	var aim = basis_dir(a.angle+firing_angle(a,tool))
	if tool.id==1:
		var support = Parts.fork_support(a.build.frame,tool.mount,a.build)
		var offset = aim*support.x
		if a.build.frame<=F.BULWARK:
			var local = offset.rotated(a.angle)*Vector2(a.s.width,a.s.length)
			offset = local.rotated(-a.angle)
		muzzle += offset
	var delta:Vector2 = b.pos-a.pos-muzzle
	var pitch = deg_to_rad(tool.mount.pitch)
	var distance:float = delta.length()-support(b,-delta.normalized())
	var reach:float = {1:1.61,2:4.88,4:3.98,Parts.TORCH:2.93}[tool.id]
	if tool.id!=4:
		var minimum = 0.72 if tool.id==Parts.TORCH else 0.80
		if delta.normalized().dot(aim)<minimum:
			return {}
		var height = Parts.position(a.build,tool.mount).y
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
	return {"source":i,"target":b.slot_id,"arm":idx,"weapon":-1,"dir":delta.normalized(),"damage":1.0 if fire else 0.0,
		"push":0.0,"tool":tool.id,"strike":false,"fire":fire,"deflect":false,"strip":false,
		"contact":contact_point(a,b,muzzle,aim)}

# The debugger runs the actual weapon checks without consuming a strike.
func weapon_status(a:Dictionary,b:Dictionary,idx:int) -> String:
	var arm = a.arms[idx]
	if not arm.working:
		return arm.fault
	if disabled(a):
		return "Drive disabled"
	if b.down>0 or b.flip>0:
		return "Target unavailable"
	if arm.cool>0:
		return "Recharge %.1f s"%arm.cool
	if arm.spinning and arm.spin<0.64:
		return "Spin up %d%%"%int(arm.spin*100)
	var probe = attack(a.slot_id,a,b,idx,true)
	return probe.get("blocked","Ready to strike")

func attack(i:int,a:Dictionary,b:Dictionary,idx:int,probe:=false) -> Dictionary:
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
	var action = {"source":i,"target":b.slot_id,"arm":idx,"weapon":w,"dir":dir,"damage":0.0,"push":0.0,"tool":0,"strike":false,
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
		var surface:float = support(b,-dir)+(0.0 if b.s.body or b.s.has("design") else 0.35*maxf(0.0,-forward(b).dot(dir)))
		var hub:Vector2 = Vector2.ZERO if Parts.integrated(w) else muzzle+aim*arm.hub*cos(pitch)
		var to_target:Vector2 = delta-hub
		if w in [W.DRUM,W.EGG]:
			to_target -= aim.orthogonal()*clampf(to_target.dot(aim.orthogonal()),-0.8,0.8)
		var sweep:float = arm.radius/Parts.METERS
		if not Parts.integrated(w):
			sweep *= cos(pitch)
		if to_target.length()>surface+sweep+0.18:
			return {"blocked":"Outside sweep"} if probe else {}
	if probe:
		if gap>maxf(0.02,reach):
			return {"blocked":"Out of range"}
		return {} if Parts.integrated(w) or align>arc else {"blocked":"Outside arc"}
	if ready and gap<=maxf(0.02,reach) and (Parts.integrated(w) or align>arc):
		action.strike = true
		action.pitch = arm.mount.pitch
		var power:float = arm.damage
		action.contact = b.pos-dir*support(b,-dir) if Parts.integrated(w) else contact_point(a,b,muzzle,aim)
		action.engagement = 1.0 if Parts.integrated(w) else clampf(align*cos(pitch),0.2,1.0)
		var frontal = dir.dot(forward(b)) < -0.60
		if w==W.FLAME:
			action.fire = true
		elif w in Parts.OVERHEAD or w==W.OVER:
			power *= 1.16 if not b.cage else 0.83
		elif not frontal and not b.s.body:
			power *= 1.32
		if frontal and ramp(b) and b.wheel>0.55 and w in Parts.HORIZONTAL and w!=W.OVER:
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
	var b = bots[action.get("target",1-action.source)]
	var w:int = action.weapon
	var arm = a.arms[action.arm] if action.strike else {}
	if action.get("lift",0)>0:
		Motion.launch(b,action.lift*sqrt(32.0/b.mass),false)
	match action.tool:
		1:
			Motion.launch(b,7.8*sqrt(32.0/b.mass),false)
			action.push += 4.7
		2:
			# Like the other ranged utilities, aim and range are checked at launch.
			var gap:float = (b.pos-a.pos-origin_offset(a,a.tools[action.arm])).length()-support(b,-action.dir)
			var ticks = roundi(clampf(0.15+gap*0.035,0.15,0.33)/DT)
			action.flight = {"left":ticks,"ticks":ticks,"source":action.source}
			b.incoming_nets.append(action.flight)
		4:
			a.EMP = true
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
				b.holder = action.source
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
		if b.s.has("design") and Components.covered(b,int(point.x>=0)):
			resistance = b.s.design.skins[int(point.x>=0)].heat
		action.damage /= resistance
		var pinned:bool = b.held>0 or b.flip>0
		if action.tool==Parts.TORCH and pinned:
			a.TORCH = true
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
		var edge = normal*support(b,normal)
		var hit = {"hazard":"RAIL","target":b.slot_id,"weapon":-1,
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

func separate(a:Dictionary,b:Dictionary):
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
			var wedge = a if i==0 else b
			if ramp(wedge) and wedge.wheel>0.55 and not disabled(wedge) and forward(wedge).dot(diff.normalized()*(1-2*i))>0.76:
				var other = b if i==0 else a
				other.slip = 0.37

func check_failure(bot:Dictionary):
	if bot.hp<=0:
		bot.out = "Knockout"
	elif bot.storage<=0:
		bot.out = "Power system destroyed"
	elif bot.battery<=0:
		Components.refresh(bot)
		bot.out = "Out of fuel" if bot.build.power==5 else "Battery depleted"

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
	separate(a,b)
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
		check_failure(bot)
	if a.out or b.out:
		result = 2 if a.out and b.out else (1 if a.out else 0)
		reason = a.out if a.out else b.out
	elif time>=LIMIT:
		var balance:float = a.hp/a.s.hp-b.hp/b.s.hp
		result = 2 if absf(balance)<0.001 else (0 if balance>0 else 1)
		reason = "Time limit / hull remaining"
