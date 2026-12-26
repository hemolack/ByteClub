extends RefCounted

const Parts = preload("res://parts.gd")
const S = Parts.Structure
const W = Parts.Weapon
# Tuned game values in the same order as the source catalog.
const SOURCE_HP = [42,64,36,32,0,58]
const CORNERS = ["Rear right","Front right","Rear left","Front left"]

# Combat data lives on the individual instance, never on its saved mount.
static func register(b:Dictionary,part:Dictionary,kind:String,title:String,hp:float,pos:Vector2):
	part.merge({"kind":kind,"title":title,"hp":hp,"max_hp":hp,"working":true,
		"fault":"","pos":pos})
	b.components.append(part)
	return part

static func location(b:Dictionary,m:Dictionary) -> Vector2:
	var p = Parts.position(b.build,m)
	var scale = Vector2(b.s.width,b.s.length) if b.build.frame<=Parts.Frame.BULWARK else Vector2.ONE
	return Vector2(p.x,p.z)*scale

static func initialize(b:Dictionary):
	b.merge({"damage_revision":0,"components":[],"packs":[],"air_units":[],"hyd_units":[],"panels":[],"wheels":[],
		"fire":0.0,"offline":0,"storage":float(b.build.sources),"held_by":-1,"cage":false})
	b.frame = register(b,{},"frame",Parts.frame_name(b.build),b.s.hp,Vector2.ZERO)
	for i in b.build.sources:
		var x = ((i+0.5)/b.build.sources-0.5)*1.42
		var pack = {"burn":0.0,"ignited":false,"watts":0.0}
		var title = "%s %d"%[Parts.options.power[b.build.power][0],i+1]
		b.packs.append(register(b,pack,"source",title,SOURCE_HP[b.build.power],Vector2(x,-0.68)))
	for i in b.build.air:
		b.air_units.append(register(b,{},"air","Pneumatics %d"%(i+1),34,Vector2(-0.89,-0.55)))
	for i in b.build.hydraulics:
		b.hyd_units.append(register(b,{},"hydraulic","Hydraulics %d"%(i+1),44,Vector2(0.89,-0.55)))
	for i in b.arms.size():
		var arm = b.arms[i]
		var spec = Parts.options.weapon[arm.id]
		var hp = 16+spec[3]*2+(16 if Parts.integrated(arm.id) else 0)
		register(b,arm,"weapon","%d  %s"%[i+1,spec[0]],hp,location(b,arm.mount))
		arm.load_watts = Parts.demand(arm.id,b.build.output)
	for i in b.tools.size():
		var tool = b.tools[i]
		var spec = Parts.options.tool[tool.id]
		register(b,tool,"utility","%d  %s"%[i+1,spec[0]],10+3*spec[3],location(b,tool.mount))
	if b.build.armor!=Parts.EMPTY.armor:
		var hp:float = b.s.plate_hp
		for i in 2:
			b.panels.append(register(b,{},"armor",["Right plate","Left plate"][i],hp,Vector2(i*2-1,0)))
	for i in 4:
		var title = CORNERS[i]+(" tread" if b.build.drive==3 else " wheel")
		var hp = [24,19,22,84][b.build.drive]
		b.wheels.append(register(b,{},"drive",title,hp,Vector2(-1.32 if i<2 else 1.32,0.81 if i%2 else -0.81)))
	b.motors = []
	b.supports = []
	b.joints = []
	if b.s.has("design"):
		initialize_custom(b)
	b.computer = {}
	if b.build.has("tactics"):
		var tier = Parts.Tactics.tier(b.build)
		b.computer = register(b,{},"controller",Parts.Tactics.TITLES[tier],14+6*tier,Vector2(0,0.24))
	refresh(b)

static func initialize_custom(b:Dictionary):
	var d = b.build.custom
	b.dents = PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
	for i in b.panels.size():
		var skin = b.s.design.skins[i]
		b.panels[i].hp = float(skin.hp)
		b.panels[i].max_hp = float(skin.hp)
		b.panels[i].title += " / "+Parts.MATERIALS[skin.id][0]
	for i in 2:
		b.motors.append(register(b,{},"motor",["Right motor","Left motor"][i],30,Vector2.ZERO))
	for item in S.hardware(b.build):
		var parts = [b.wheels,b.motors,b.packs,b.air_units,b.hyd_units,b.arms,b.tools][item.kind]
		var part = parts[item.index]
		part.pos = item.p*S.STEP
		part.zone = S.segment(d,item.p.y)
	for beam in d.braces:
		var a = S.point(beam)*S.STEP
		var q = Vector2(beam[2],beam[3])*S.STEP
		var part = {"a":a,"q":q,"zone":S.segment(d,beam[1])}
		b.supports.append(register(b,part,"brace","Brace %d"%(1+b.supports.size()),b.s.hp*0.24,(a+q)/2))
	for j in d.joints:
		var hinge = {"mode":j[1],"limit":deg_to_rad(j[2]),"angle":0.0,"cool":0.0,"zone":1+b.joints.size()}
		b.joints.append(register(b,hinge,"joint",S.MODES[j[1]]+" hinge",b.s.hp*0.32,Vector2(0,j[0]*S.STEP)))

static func condition(part:Dictionary) -> float:
	return part.hp/part.max_hp

static func update_drive(b:Dictionary):
	var right = condition(b.wheels[0])+condition(b.wheels[1])
	var left = condition(b.wheels[2])+condition(b.wheels[3])
	if not b.motors.is_empty():
		right *= condition(b.motors[0])
		left *= condition(b.motors[1])
	b.wheel = (left+right)*0.25
	b.pull = (left-right)*0.5
	if b.lost>=3 or b.wheel<=0:
		b.out = "Drive destroyed"

# Recompute the live bus after a fault. Pressure is assigned in mount order.
# Storage and peak output are independent. Losing a pack removes only its
# remaining share of energy, including when multiple packs fail together.
static func refresh(b:Dictionary):
	var storage = 0.0
	var output = 0.0
	for pack in b.packs:
		var health = condition(pack)
		var factor = health
		var reserve = health
		match b.build.power:
			0: reserve = sqrt(health)
			1:
				factor = sqrt(health)
				reserve = factor
			2: factor = health*0.55 if pack.burn>0 else health
			3: reserve = health*health
			5: factor = health*health
		pack.watts = Parts.OUTPUT[b.build.power]*factor
		output += pack.watts
		storage += reserve
	if b.storage>0.0:
		b.battery *= minf(1.0,storage/b.storage)
	b.storage = storage
	b.supply = output if b.battery>0 else 0.0
	var air = 0
	var hydraulic = 0
	var pump_load = 0
	var demand:int = 95+b.s.drive
	for hinge in b.joints:
		if hinge.mode and hinge.hp>0:
			demand += 360
	b.cage = false
	b.offline = 0
	for part in b.components:
		var fault = ""
		if part.hp<=0:
			fault = "Destroyed"
		elif part.kind=="source" and b.battery<=0:
			fault = "Empty"
		elif part.kind=="utility" and part.id==3:
			b.cage = true
		elif b.supply<=0 and part.kind not in ["armor","source","frame"]:
			fault = "No power"
		elif part.kind=="controller":
			demand += Parts.Tactics.WATTS[b.build.tactics.tier]
		elif part.kind=="air":
			air += Parts.AIR_CAP
		elif part.kind=="hydraulic":
			hydraulic += Parts.HYD_CAP
		elif part.kind in ["weapon","utility"]:
			var load_watts:Vector3i = part.load_watts
			if load_watts.y>air:
				fault = "No air"
			elif load_watts.z>hydraulic:
				fault = "No pressure"
			else:
				air -= load_watts.y
				hydraulic -= load_watts.z
				demand += load_watts.x
				pump_load += load_watts.z
		part.fault = fault
		part.working = fault.is_empty()
		if not part.working:
			b.offline += 1
	b.demand = demand+ceili(pump_load*0.3)
	b.power_ratio = minf(1.0,b.supply/b.demand)

static func damage(b:Dictionary,part:Dictionary,amount:float,event:Dictionary):
	if part.hp<=0 or amount<=0:
		return
	b.damage_revision += 1
	part.hp = maxf(0.0,part.hp-amount)
	if part.kind=="source" and not part.ignited:
		var health = condition(part)
		var hot:bool = event.get("fire",false) or b.heat>=0.5
		# Deterministic ignition thresholds keep identical rematches reproducible.
		if (b.build.power==2 and (health<=0.40 or (hot and health<=0.68))) or (b.build.power==5 and hot and health<=0.55):
			part.burn = 3.0 if b.build.power==2 else 4.0
			part.ignited = true
			event.ignition = true
			b.fire = maxf(b.fire,part.burn)
	if part.hp<=0:
		event.failed = part.title
		if part.kind=="frame":
			b.out = "Frame collapsed"
		elif part.kind=="armor":
			event.strip = true
			event.plate = b.panels.find(part)
			b.plates += 1
			b.mass -= b.s.design.skins[event.plate].mass if b.s.has("design") else Parts.options.armor[b.build.armor][3]*b.build.thickness*0.35
		elif part.kind=="drive":
			event.wheel = b.wheels.find(part)
			b.lost += 1
			b.mass -= Parts.options.drive[b.build.drive][3]*0.15 if b.s.has("design") else Parts.options.drive[b.build.drive][3]*(0.10 if b.build.drive==3 else 0.25)
		elif part.kind=="joint":
			b.mass = maxf(1,b.mass-b.s.design.zones[part.zone])
			for attached in b.components:
				if attached.get("zone",0)>=part.zone and attached.hp>0:
					damage(b,attached,attached.hp,{})
	if part.kind in ["drive","motor"]:
		update_drive(b)
	if part.hp<=0 or part.kind=="source":
		refresh(b)

static func tick_fire(b:Dictionary,dt:float):
	if b.fire<=0:
		return
	b.fire = 0.0
	for pack in b.packs:
		if pack.burn<=0:
			continue
		var step = minf(dt,pack.burn)
		pack.burn = maxf(0.0,pack.burn-step)
		b.fire = maxf(b.fire,pack.burn)
		b.heat = minf(1.0,b.heat+step*0.30)
		b.hp = maxf(0.0,b.hp-step*4.0)
		damage(b,pack,step*3.0,{})

static func nearest(items:Array,point:Vector2,max_distance:float) -> Dictionary:
	var best = {}
	var distance = max_distance*max_distance
	for part in items:
		if part.hp<=0:
			continue
		var d:float = part.pos.distance_squared_to(point)
		if d<distance:
			best = part
			distance = d
	return best

# The contact point is in chassis coordinates, including inverted driving.
static func covered(b:Dictionary,side:int) -> bool:
	return not b.panels.is_empty() and b.panels[side].hp>0

static func hit(b:Dictionary,e:Dictionary,point:Vector2):
	if e.damage<=0:
		return
	var side = int(point.x>=0)
	var kinetic = e.has("joules")
	var wear:float = e.damage*0.75+e.joules*0.008 if kinetic else e.damage
	if b.s.has("design") and not e.get("fire",false):
		var idx = side*2+int(point.y>0)
		var contact = point
		var nearest_distance = INF
		for cell in b.s.design.cells:
			if cell.side!=side or (cell.zone and b.joints[cell.zone-1].hp<=0):
				continue
			if Geometry2D.is_point_in_polygon(point/S.STEP,cell.poly):
				contact = point
				break
			for i in cell.poly.size():
				var edge = Geometry2D.get_closest_point_to_segment(point,cell.poly[i]*S.STEP,cell.poly[i-1]*S.STEP)
				if edge.distance_squared_to(point)<nearest_distance:
					nearest_distance = edge.distance_squared_to(point)
					contact = edge
		var dent = b.dents[idx]
		var depth = minf(0.23,dent.z+wear*0.002)
		b.dents[idx] = Vector3(contact.x,contact.y,depth)
	if covered(b,side):
		# A plate sacrifices itself to stop the entire strike. Only a new
		# impact on this same side can hit the hull or the parts beneath.
		e.surface = b.s.design.skins[side].id if b.s.has("design") else b.build.armor
		e.plate = side
		e.armor_damage = minf(wear,b.panels[side].hp)
		e.damage = 0.0
		damage(b,b.panels[side],e.armor_damage,e)
		return
	e.surface = b.build.base
	if b.s.has("design"):
		var zone = S.segment(b.build.custom,point.y/S.STEP)
		for brace in b.supports:
			if brace.hp>0 and brace.zone==zone and Geometry2D.get_closest_point_to_segment(point,brace.a,brace.q).distance_to(point)<0.41:
				var intercepted = minf(brace.hp,e.damage*0.6)
				damage(b,brace,intercepted,e)
				e.damage -= intercepted
				break
		if zone>0:
			damage(b,b.joints[zone-1],e.damage*1.25,e)
	b.hp = maxf(0,b.hp-e.damage)
	if e.get("hazard","")=="RAIL":
		damage(b,b.frame,e.damage*0.8,e)
		return
	var w:int = e.weapon
	# Concentrated blows can buckle an exposed frame. Cutting tools
	# preferentially disable mounted hardware before outright knockout.
	var structural = w in [W.HAMMER,W.AXE,W.CRUSH]
	damage(b,b.frame,e.damage*(1.15 if structural else 0.84),e)
	if e.deflect:
		return
	var low = w==W.UNDER or e.has("hazard")
	var exposure = absf(point.x)/b.s.width
	if kinetic and not b.s.body and w!=W.OVER and (low or (exposure>=0.79 and e.pitch<=15)):
		var wheel = b.wheels[side*2+int(point.y>0)]
		if b.s.has("design"):
			wheel = nearest(b.wheels,point,0.95)
		var cut:float = (e.joules/1050.0+wear/90.0)*(1.35 if low else 0.79)
		if not wheel.is_empty():
			damage(b,wheel,cut*24.0*(0.48 if exposure<0.68 else 1.0),e)
	# Piercing tools can reach the power bay through a breach. Otherwise
	# only rear strikes can reach a pack beyond the immediate contact.
	var piercing = w in [W.CRUSH,W.HAMMER_SAW]
	var overhead = w in Parts.OVERHEAD or w==W.OVER
	var target = {}
	if piercing:
		target = nearest(b.packs,point,INF)
	if target.is_empty():
		var aim = point*0.48 if overhead else point
		target = nearest(b.arms+b.tools+b.air_units+b.hyd_units+b.packs+b.motors+([b.computer] if b.computer else []),aim,1.24 if overhead else 1.03)
	if target.is_empty() and point.y<0:
		target = nearest(b.packs,point,INF)
	if target.is_empty() and b.s.body:
		target = nearest(b.arms,point,INF)
	if not target.is_empty():
		var amount:float = e.damage*0.95
		if overhead and target.pos.length()>1.0:
			# Roof blows only clip low perimeter equipment.
			amount *= 0.4
		if piercing:
			amount = e.damage*(0.85 if w==W.CRUSH else 0.65)
		damage(b,target,amount,e)
