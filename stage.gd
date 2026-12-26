extends "res://forge.gd"

const ArenaFloor = preload("res://arena_floor.gd")
var deck:ArenaFloor
const Duel = preload("res://match.gd")
var camera:Camera3D
var world:Node3D
var model:Node3D
var angle := 0.0
var tilt := 0.54
var zoom := 1.0
# Battle framing is independent of the builder's model rotation.
const DEFAULT_PITCH = 0.845
const MIN_PITCH = 0.24
const MAX_PITCH = 1.50
const MIN_ZOOM = 0.65
const MAX_ZOOM = 2.2
var yaw := 0.0
var pitch := DEFAULT_PITCH
var magnification := 1.0
var follow_limit := 28.0
var focus := Vector3.ZERO
var half_span := Vector3.ZERO
var wreck_time := 0.0
var field_points:Array[Vector3] = []
var royale := false
var field_distance := 0.0
var player_focus := Vector3.ZERO
const FireFX = preload("res://fire_fx.gd")
var flames:FireFX
const NetFX = preload("res://net_fx.gd")
var nets:Array[NetFX] = []
var smoke_clock := 0.0
var cloud:GradientTexture2D
var fighters:Array = []
var sparks:Array = []

func setup(root:Node3D, arena:bool):
	world = root

	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("101923")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9cbe3")
	env.environment.ambient_light_energy = 0.55
	root.add_child(env)
	var light = DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-54,-34,0)
	light.light_energy = 0.93
	light.light_color = Color("ffefe0")
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 70 if arena else 40
	light.shadow_bias = 0.04
	var rim = DirectionalLight3D.new()
	root.add_child(rim)
	rim.rotation_degrees = Vector3(-27,142,0)
	rim.light_color = Color("acdfff")
	rim.light_energy = 0.66
	camera = Camera3D.new()
	root.add_child(camera)
	camera.fov = 35 if arena else 31
	camera.current = true
	if not arena:
		workshop()
		orbit()

func orbit():
	var target = Vector3(0,0.49,0.18)
	camera.position = target + Vector3(sin(0.87)*cos(tilt),sin(tilt),cos(0.87)*cos(tilt))*(11.25 if model and model.get_meta("wide") else 9.8)*zoom
	camera.look_at(target)
	if model:
		model.rotation.y = angle

func set_build(b:Dictionary):
	if model:
		model.free()
	model = robot(world,b)
	model.set_meta("wide",b.weapons.size()>1 or Parts.has_weapon(b,[W.OVER,W.UNDER,W.PLATTER,W.GRAB,W.CRUSH,W.AIR,W.LIFT,W.MID,W.HAMMER_SAW,W.AXE,W.CLAMP]))
	orbit()

# A reusable chassis is rendered without a robot, livery, or fitted hardware.
func set_chassis(draft:Dictionary):
	if model:
		model.free()
	model = pivot(world,Vector3.ZERO)
	var hull = pivot(model,Vector3.ZERO)
	model.set_meta("wide",false)
	model.set_meta("hull",hull)
	model.set_meta("plates",[])
	custom_frame(model,hull,draft)
	for obj in hull.find_children("*","MeshInstance3D",true,false):
		if obj.has_meta("coat"):
			obj.material_override = material("ef8211" if obj.get_meta("coat")==BODY_PAINT else EDGE)
	orbit()

func workshop():
	var room = pivot(world,Vector3.ZERO,Vector3(0,0.87,0))
	box(room,Vector3(0,-0.59,0),Vector3(28,0.28,28),"171e28")
	for i in range(-6,7):
		box(room,Vector3(i*2,-0.445,0),Vector3(0.022,0.01,28),EDGE)
		box(room,Vector3(0,-0.445,i*2),Vector3(28,0.01,0.022),EDGE)
	for i in [-1,1]:
		for n in 13:
			box(room,Vector3(4.65*i,-0.436,n*0.54-3.5),Vector3(0.62,0.014,0.27),"ae7420",Vector3(0,i*0.48,0))
		box(room,Vector3(4.15*i,-0.427,0),Vector3(0.04,0.015,15),"67717a")
	# Industrial shutter and recessed wall lights behind the lift.
	box(room,Vector3(0,3,-7),Vector3(26,8,0.3),"141d28")
	for n in 19:
		box(room,Vector3(0,n*0.30-0.2,-6.78),Vector3(6,0.272,0.18),"263340")
	for i in [-1,1]:
		for j in 4:
			var x = i*(3.32+j*2.05)
			box(room,Vector3(x,2.8,-6.4),Vector3(0.55,6.7,0.8),DARK)
			box(room,Vector3(x,2.8,-5.96),Vector3(0.14,4.3,0.05),"92daee",Vector3.ZERO,1.3)
			box(room,Vector3(x,0.04,-6),Vector3(0.88,1.1,1.1),EDGE)
		box(room,Vector3(i*5.9,0.34,-4.8),Vector3(3.65,1.53,1.45),DARK)
		box(room,Vector3(i*5.9,1.13,-4.8),Vector3(3.76,0.11,1.56),EDGE)
		for j in 4:
			box(room,Vector3(i*5.9,0.11+j*0.25,-4.04),Vector3(3.2,0.19,0.06),"394652")
			box(room,Vector3(i*5.9,0.13+j*0.25,-4.0),Vector3(1.3,0.049,0.05),DARK)
		box(room,Vector3(i*2.79,1.63,-6.61),Vector3(0.07,4.1,0.09),"bd791e")
	box(room,Vector3(0,-0.15,-6.6),Vector3(5.4,0.075,0.1),LIGHT,Vector3.ZERO,1.4)
	cyl(room,Vector3(0,-0.29,0),3.75,0.33,RUBBER,Vector3.ZERO,96)
	cyl(room,Vector3(0,-0.13,0),3.65,0.19,EDGE,Vector3.ZERO,96)
	cyl(room,Vector3(0,-0.066,0),3.23,0.13,"303e4b",Vector3.ZERO,96)
	ring(room,Vector3(0,-0.024,0),3.36,0.022,"ffaf22",1.0)
	ring(room,Vector3(0,-0.018,0),3.60,0.017,STEEL)
	ring(room,Vector3(0,0,0),2.89,0.014,"697887")
	ring(room,Vector3(0,0,0),2.77,0.009,EDGE)
	for n in 96:
		var a = TAU*n/96
		var dir = Vector3(sin(a),0,cos(a))
		box(room,dir*3.05,Vector3(0.032,0.012,0.22 if n%4==0 else 0.094),"9da8af" if n%4==0 else "586777",Vector3(0,a,0))
		if n%4==0:
			cyl(room,dir*3.49-Vector3(0,0.03,0),0.046,0.03,DARK,Vector3.ZERO,6)
		if n%12==0:
			box(room,dir*3.69-Vector3(0,0.16,0),Vector3(0.75,0.072,0.055),LIGHT,Vector3(0,a,0),1.6)
			box(room,dir*2.29,Vector3(0.022,0.01,0.90),DARK,Vector3(0,a,0))

func start_fight(sim):
	follow_limit = maxf(28.0,sim.arena.spawn.length()*3.2+10.2)
	deck = ArenaFloor.new()
	deck.build(world,sim.arena)
	royale = sim.bots.size()>2
	flames = FireFX.new(world,sim.bots.size())
	for bot in sim.bots:
		var node = robot(world,bot.build)
		# A returning career robot may already be missing these parts.
		for i in bot.wheels.size():
			if bot.wheels[i].hp<=0:
				node.get_meta("wheels")[i].visible = false
		for i in bot.panels.size():
			if bot.panels[i].hp<=0:
				node.get_meta("plates")[i].visible = false
		var color = "45d6fa" if fighters.is_empty() else "ff6041"
		if royale:
			color = Duel.Arena.BANDS[bot.slot_id]
			var tag = Label3D.new()
			tag.text = "01   YOU" if fighters.is_empty() else "%02d"%(bot.slot_id+1)
			tag.modulate = Color(color)
			tag.outline_modulate = Color("06101c")
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.font_size = 32
			tag.outline_size = 12
			tag.pixel_size = 0.00042
			tag.fixed_size = true
			world.add_child(tag)
			node.set_meta("tag",tag)
		var marker = ring(world,Vector3.ZERO,1.89,0.052 if royale else 0.026,color,0.9)
		node.set_meta("marker",marker)
		fighters.append(node)
	animate(sim,0)

func adjust_view(turn:Vector2,zoom_factor:float):
	yaw = wrapf(yaw+turn.x,-PI,PI)
	pitch = clampf(pitch+turn.y,MIN_PITCH,MAX_PITCH)
	magnification = clampf(magnification*zoom_factor,MIN_ZOOM,MAX_ZOOM)
	frame_battle()
	# Billboards must face the new camera even when combat is paused.
	flames.draw_batch(camera.global_basis)

func reset_battle_view():
	yaw = 0.0
	pitch = DEFAULT_PITCH
	magnification = 1.0
	frame_battle()
	flames.draw_batch(camera.global_basis)

func frame_battle(dt:=0.0):
	var back = Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var right = Vector3(cos(yaw),0,-sin(yaw))
	var up = back.cross(right)
	var depth = absf(half_span.dot(back))
	var horizontal = absf(half_span.dot(right))
	var vertical = absf(half_span.dot(up))
	var slope = tan(deg_to_rad(camera.fov)*0.5)
	var viewport_size = camera.get_viewport().get_visible_rect().size
	var width = slope*viewport_size.aspect()
	if royale:
		var fit_all = 16.0
		for p in field_points:
			var v = p-focus
			var across = (absf(v.dot(right))+2.2)/(width*0.92)
			var high = (absf(v.dot(up))+2.1)/(slope*0.66)
			fit_all = maxf(fit_all,v.dot(back)+maxf(across,high))
		if dt==0.0 or fit_all>field_distance:
			field_distance = fit_all
		else:
			field_distance = lerpf(field_distance,fit_all,1.0-exp(-dt*2.1))
		var center = focus.lerp(player_focus,clampf(magnification-1.0,0,1))
		camera.position = center+back*(field_distance/magnification)
		camera.look_at(center)
		return
	# Allow for the upper and lower HUD. Along the line of action the
	# nearer fighter projects larger, so account for its depth as well.
	var fit = maxf((horizontal+2.0)/(width*0.91),(vertical+1.78)/(slope*0.56))
	var follow = clampf(half_span.length()*3.2+10.2,15.7,follow_limit)
	var distance = maxf(follow,depth+fit)/magnification
	# Even a close-up should keep both centers on screen as they separate.
	var minimum = depth+maxf(horizontal/(width*0.87),vertical/(slope*0.62))
	camera.position = focus+back*maxf(distance,minimum+0.45)
	camera.look_at(focus)

func animate(sim,dt:float):
	deck.animate(sim.time)
	smoke_clock -= dt
	var emit_smoke = smoke_clock<=0 and dt>0
	if emit_smoke:
		smoke_clock = 0.085
	if sim.result!=-1:
		wreck_time += dt
	field_points.clear()
	for i in sim.bots.size():
		var b = sim.bots[i]
		var node = fighters[i]
		node.position = Vector3(b.pos.x,Duel.floor_height(b.pos),b.pos.y)
		node.get_meta("marker").position = node.position + Vector3.UP*0.024
		var aim = node.position+Vector3.UP*(0.70+b.height)
		if royale:
			var tag = node.get_meta("tag")
			tag.position = aim+Vector3.UP*1.75
			tag.visible = not b.out
			node.get_meta("marker").visible = not b.out
			if b.out:
				var age = sim.time-b.exit_time+wreck_time
				node.position.y += b.height-5*age*age
				node.rotation.z = age*1.9
				node.visible = age<0.86
				continue
			field_points.append(aim)
		elif i==0:
			focus = aim
		else:
			half_span = (aim-focus)*0.5
			focus += half_span
		node.rotation = Vector3(0,b.angle,0)
		var roll = PI if b.inverted else 0.0
		var clearance = 1.46 if b.build.frame==F.INVERTIBLE else 1.3
		if b.turn_over:
			roll += PI*b.turn_progress
		elif b.right_tool>=0:
			var side = -1 if b.tools[b.right_tool].pos.x>0 else 1
			roll += side*PI*smoothstep(0.10,1.0,b.righting)
		node.position.y += b.height
		node.rotation.x = b.pitch_roll.x
		node.rotation.z = roll+b.pitch_roll.y
		# Rotate about the center and keep the low edge above the ground.
		node.position.y += clearance*0.5*(1-cos(roll))
		node.position.y += maxf(0.0,1.14*(absf(sin(node.rotation.z))+absf(sin(node.rotation.x)))-b.height)
		if b.hp<=0:
			node.rotation.z += 0.34*minf(1,wreck_time*5)
			node.position.y += absf(sin(wreck_time*9))*maxf(0,0.52-wreck_time)+0.19
		if node.has_meta("hinges"):
			articulate(node,b.joints.map(func(j):return j.angle))
		if node.has_meta("joint"):
			node.get_meta("joint").rotation.x = b.hinge
		for k in b.tools.size():
			var tool = b.tools[k]
			if tool.id==1 and tool.working:
				var axle = node.get_meta("utilities")[k].get_meta("axle")
				axle.rotation.x = 0.17-1.16*sin(PI*clampf((tool.interval-tool.cool)/0.54,0.0,1.0))
			elif tool.id in Parts.RIGHTERS:
				var rig = node.get_meta("utilities")[k]
				var stroke = b.righting if k==b.right_tool else 0.0
				var extension = smoothstep(0,0.4,stroke)*(1.0-smoothstep(0.5,0.94,stroke))
				var actuator = rig.get_meta("actuator")
				var foot = rig.get_meta("foot")
				if tool.id==Parts.Tool.RIGHT_ARM:
					actuator.rotation.x = -1.76*extension
				else:
					actuator.scale.y = 0.06+extension*(1.4 if tool.id==Parts.Tool.JACK else 1.08)
					foot.position.y = 0.30+actuator.scale.y
				if b.inverted:
					# Keep the contact pad on the floor while it lifts the chassis.
					node.position.y += maxf(0.0,Duel.floor_height(b.pos)+0.09-foot.global_position.y)
		show_wear(node,b)
		if emit_smoke:
			for pack in b.packs:
				if pack.hp<=pack.max_hp*0.73 or pack.burn>0:
					var v = node.to_global(Vector3(pack.pos.x,1.58,pack.pos.y))
					puff(v,pack.hp<pack.max_hp*0.4)
			for k in 2:
				var units = b.air_units if k==0 else b.hyd_units
				for j in node.get_meta("tanks")[k].size():
					if units[j].hp<=0:
						puff(node.get_meta("tanks")[k][j].global_position,false,true)
		if sim.result!=-1:
			continue
		for wheel in node.get_meta("wheels"):
			if is_instance_valid(wheel):
				wheel.rotate_x(b.velocity.dot(sim.forward(b))*dt*2)
		for j in b.arms.size():
			if b.arms[j].working:
				animate_weapon(node.get_meta("rigs")[j],b.arms[j],dt)
	if royale and not field_points.is_empty():
		var bounds = AABB(field_points[0],Vector3.ZERO)
		for point in field_points:
			bounds = bounds.expand(point)
		var blend = 1.0-exp(-dt*3.0) if dt>0 else 1.0
		focus = focus.lerp(bounds.get_center(),blend)
		player_focus = player_focus.lerp(field_points[0] if not sim.bots[0].out else bounds.get_center(),blend)
	frame_battle(dt)
	flames.advance(sim,fighters,camera,dt)
	# A fresh catch replaces the old wrap without obscuring the fighter
	# with several layers. Each projectile still has its own flight.
	var wrapped = []
	wrapped.resize(fighters.size())
	wrapped.fill(false)
	for i in range(nets.size()-1,-1,-1):
		var net = nets[i]
		if royale and sim.bots[net.side].out:
			net.queue_free()
			nets.remove_at(i)
			continue
		if net.flight.left==0:
			if wrapped[net.side]:
				net.queue_free()
				nets.remove_at(i)
				continue
			wrapped[net.side] = true
		net.advance(sim.bots[net.side],fighters[net.side],dt)
		if net.loose>=NetFX.RELEASE:
			net.queue_free()
			nets.remove_at(i)
	for k in range(sparks.size()-1,-1,-1):
		var p = sparks[k]
		p.life -= dt
		p.obj.position += p.vel*dt
		p.vel.y -= dt*p.get("gravity",13)
		if p.has("smoke"):
			var remaining:float = maxf(0,p.life/p.duration)
			p.obj.scale = Vector3.ONE*(0.24+(1.0-remaining)*p.smoke)
			p.obj.modulate.a = sqrt(remaining)
		if p.has("spin"):
			p.obj.rotation += p.spin*dt
		if p.has("floor") and p.obj.position.y<p.floor and p.vel.y<0:
			p.obj.position.y = p.floor
			p.vel *= Vector3(0.76,-0.38,0.76)
			p.spin *= 0.73
		if p.life <= 0:
			p.obj.queue_free()
			sparks.remove_at(k)

func animate_weapon(node,b,dt:float):
	var rotor = node.get_meta("rotor")
	var w:int = b.id
	var elapsed:float = b.interval-b.cool
	var swing = sin(PI*clampf(elapsed/0.72,0,1))
	if b.spinning:
		if w in Parts.VERTICAL:
			rotor.rotate_x(-dt*b.omega*b.spin)
		else:
			rotor.rotate_y(dt*b.omega*b.spin)
	elif w==W.SAW:
		rotor.rotate_x(-dt*19)
	elif w in Parts.OVERHEAD:
		rotor.rotation.x = -0.52+0.81*sin(PI*clampf(elapsed/0.54,0,1))
		if node.has_meta("saw"):
			node.get_meta("saw").rotate_x(-dt*26.0)
	elif w in Parts.LAUNCHERS:
		if w==W.LIFT:
			rotor.rotation.x = 0.37-sin(PI*clampf(elapsed/1.36,0,1))*1.13
			for link in node.get_meta("links"):
				link.rotation.x = -rotor.rotation.x
		elif w==W.HYDRAULIC:
			rotor.rotation.x = 0.37+1.07*swing
		else:
			rotor.rotation.x = 0.37-1.38*swing
	elif w in Parts.GRAPPLES:
		var hold:float = {W.GRAB:1.46,W.CLAMP:1.73,W.CRUSH:0.83}[w]
		var close = clampf(minf(elapsed,hold-elapsed)*5.0,0,1)
		for jaw in node.get_meta("jaws"):
			jaw.rotation.y = signf(jaw.position.x)*(0.19-close*0.56)
		if w==W.CLAMP:
			rotor.rotation.x = -0.49+0.74*close

func debris(target,key:String,index:int,kick:Vector2,floor_y:float):
	var pieces = target.get_meta(key)
	if index>=pieces.size() or not is_instance_valid(pieces[index]):
		return
	var piece = pieces[index]
	pieces[index] = null
	if key=="wheels":
		var axle = pivot(piece.get_parent(),piece.position)
		var side = signf(piece.position.x)
		cyl(axle,Vector3(-0.08*side,0,0),0.087,0.51,STEEL,X,8)
		cyl(axle,Vector3(0.16*side,0,0),0.14,0.08,EDGE,X,8)
		box(axle,Vector3(0.12*side,-0.1,0.13),Vector3(0.065,0.06,0.33),"b45123",Vector3(0.67,0,0))
	piece.reparent(world,true)
	var outward:Vector3 = (piece.position-target.position).normalized()
	var vel = Vector3(kick.x,4.0,kick.y)+outward*3.3
	sparks.append({"obj":piece,"vel":vel,"spin":Vector3(6,4,9),"gravity":Duel.Motion.GRAVITY,
		"floor":floor_y,"life":3.2})

func burst(sim,action):
	var hazard = action.has("hazard")
	var index:int = action.target if action.has("target") else 1-action.source
	var target = fighters[index]
	var fire:bool = action.fire
	var victim = sim.bots[index]
	show_wear(target,victim)
	var launch:Vector2 = action.get("impulse",Vector2.ZERO)/victim.mass
	if action.strip:
		debris(target,"plates",action.plate,launch,0.13)
	if action.has("wheel"):
		debris(target,"wheels",action.wheel,launch,0.39)
	if not hazard:
		var src = fighters[action.source]
		var rigs = src.get_meta("rigs" if action.strike else "utilities")
		if action.tool==2:
			var net = NetFX.new()
			world.add_child(net)
			net.setup(action,rigs[action.arm].get_meta("muzzle"),victim)
			nets.append(net)
			return
		if fire:
			flames.ignite(sim,action,rigs[action.arm])
	var pos = Vector3(action.contact.x,target.position.y+(0.36 if hazard or action.weapon==W.UNDER else 0.94),action.contact.y)
	var armored = action.has("armor_damage")
	var amount = action.get("armor_damage",action.damage)
	if amount>0:
		var text = Label3D.new()
		text.text = "-%d"%maxi(1,roundi(amount))
		if armored:
			var side = "R" if action.plate==0 else "L"
			text.text = side+" PLATE LOST" if action.strip else side+" ARMOR  "+text.text
		if hazard:
			text.text = action.hazard+"  "+text.text
		if action.has("ignition"):
			text.text += "  FIRE"
		elif action.has("wheel"):
			text.text += "  WHEEL LOST"
		elif action.has("failed") and not action.strip:
			text.text += "  OFFLINE"
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		text.modulate = Color("6de4ff" if armored and not action.strip else ("ff9d5f" if hazard or action.strip else "ffdf90"))
		text.font_size = 44 if armored or hazard or action.has("failed") or action.has("ignition") else 64
		text.pixel_size = 0.006
		text.outline_size = 12
		text.no_depth_test = true
		text.position = target.position+Vector3.UP*1.82
		if armored:
			text.position += target.global_basis.x*(0.84 if action.plate==1 else -0.84)
		world.add_child(text)
		sparks.append({"obj":text,"vel":Vector3.UP*1.7,"gravity":1.0,"life":0.52})
	if fire:
		return
	for n in 13:
		var vel = Vector3(randf_range(-3,3),randf_range(1,5),randf_range(-3,3))
		var obj = box(world,pos,Vector3(0.039,0.14,0.039),
			"69eaff" if action.tool==4 else ("ff5a12" if n%2 else "ffce3a"),vel,2.1)
		sparks.append({"obj":obj,"vel":vel,"life":randf_range(0.14,0.37)})

func elimination(bot:Dictionary):
	var acid = bot.out=="Acid pit"
	var pos = Vector3(bot.pos.x,bot.height+0.32,bot.pos.y)
	for i in 38:
		var color = ["caff39","77e321","f1ffa8"][i%3] if acid else ["ffa127","ff5419",STEEL][i%3]
		var angle = i*2.4
		var dir = Vector3(sin(angle),0,cos(angle))
		var velocity = dir*randf_range(0.5,3.2)+Vector3.UP*randf_range(2,7)
		var drop = box(world,pos+dir*0.68,Vector3(0.11,0.26,0.11),color,dir,1.7)
		sparks.append({"obj":drop,"vel":velocity,"spin":velocity*1.4,"life":randf_range(0.38,0.97)})

func knockout(sim):
	for i in 2:
		if sim.bots[i].hp>0:
			continue
		var pos = fighters[i].position+Vector3.UP
		for n in 44:
			var color = ["ff6a10","ffc135",EDGE,Parts.body_color(sim.bots[i].build)][n%4]
			var size = Vector3(0.055,0.24,0.06) if n%4<2 else Vector3(0.22,0.083,0.23)
			var obj = box(world,pos+Vector3(randf_range(-1,1),0,randf_range(-1,1)),size,color,Vector3.ZERO,1.8 if n%4<2 else 0.0)
			var vel = Vector3(randf_range(-4,4),randf_range(2,6),randf_range(-4,4))
			sparks.append({"obj":obj,"vel":vel,"spin":vel*3.1,"life":randf_range(0.5,0.96)})

func puff(origin:Vector3,heavy:bool,vapor:=false):
	if not cloud:
		cloud = GradientTexture2D.new()
		cloud.width = 64
		cloud.height = 64
		cloud.gradient = Gradient.new()
		cloud.gradient.offsets = PackedFloat32Array([0.0,0.46,1.0])
		cloud.gradient.colors = PackedColorArray([Color(1,1,1,0.88),Color(1,1,1,0.55),Color(1,1,1,0)])
		cloud.fill = GradientTexture2D.FILL_RADIAL
		cloud.fill_from = Vector2(0.5,0.5)
		cloud.fill_to = Vector2(1,0.5)
	var sprite = Sprite3D.new()
	sprite.texture = cloud
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 1.0/64.0
	sprite.modulate = Color("cdedff" if vapor else ("26232a" if heavy else "9a99a2"))
	sprite.position = origin
	world.add_child(sprite)
	var duration = 0.5 if vapor else (1.34 if heavy else 1.06)
	var v = Vector3(randf_range(-0.44,0.44),randf_range(1.22,1.9),randf_range(-0.48,0.24))
	sparks.append({"obj":sprite,"vel":v,"gravity":0.0,"life":duration,"duration":duration,"smoke":1.44 if heavy else 1.0})

# Apply changes once per damage revision. Hardware has private transforms
# and shared pristine materials, so replace materials only on the damaged part.
func show_wear(node:Node3D,b:Dictionary):
	if node.get_meta("revision",0)==b.damage_revision:
		return
	node.set_meta("revision",b.damage_revision)
	var wear = Vector2.ONE*(1.0-Duel.Components.condition(b.frame))
	for i in b.panels.size():
		wear[i] = 1.0-Duel.Components.condition(b.panels[i])
		var panel = node.get_meta("plates")[i]
		if is_instance_valid(panel) and wear[i]>0.5:
			var bend = (wear[i]-0.5)*0.46
			panel.rotation.z = bend*(-1 if i==0 else 1)
			panel.rotation.x = -bend*0.52
			if not b.s.body and not b.s.has("design"):
				panel.position.y = (1.075+0.05*b.build.thickness if b.build.frame<=F.BULWARK else 0.95)+bend*0.43
	if b.s.has("design"):
		for i in b.supports.size():
			var brace = node.get_meta("braces")[i]
			if is_instance_valid(brace):
				brace.rotation.x = (1.0-Duel.Components.condition(b.supports[i]))*0.32
				if b.supports[i].hp<=0:
					debris(node,"braces",i,b.velocity,0.08)
		for i in b.joints.size():
			var hinge = node.get_meta("hinges")[i]
			if b.joints[i].hp<=0 and hinge.is_visible_in_tree():
				# Keep the disabled rig nodes available to diagnostics and FX.
				var shard = hinge.duplicate(0)
				hinge.get_parent().add_child(shard)
				hinge.hide()
				node.set_meta("scrap",[shard])
				debris(node,"scrap",0,b.velocity,0.2)
				for side in 2:
					if is_instance_valid(node.get_meta("plates")[side]):
						node.get_meta("patches")[side][i+1].hide()
		for side in 2:
			for shell in node.get_meta("shells")[side]:
				shell.scale.y = 1.0-0.06*wear[side]
	for entry in node.get_meta("surfaces"):
		entry[1].set_shader_parameter("damage",wear)
		if b.s.has("design"):
			entry[1].set_shader_parameter("custom_deck",true)
			entry[1].set_shader_parameter("dents",b.dents)
	for i in b.wheels.size():
		var wheel = node.get_meta("wheels")[i]
		if is_instance_valid(wheel):
			var lost = 1.0-Duel.Components.condition(b.wheels[i])
			wheel.rotation.z = lost*(0.32 if i<2 else -0.32)
			if lost>0.36 and not wheel.has_meta("torn"):
				wheel.set_meta("torn",true)
				for j in [2,3,8]:
					if j<wheel.get_child_count():
						wheel.get_child(j).visible = false
	for i in b.arms.size():
		var arm = b.arms[i]
		if Parts.integrated(arm.id):
			if arm.hp<=0:
				node.get_meta("rotor").rotation.z = 0.13
		else:
			worn_mount(node.get_meta("rigs")[i],arm)
	for i in b.tools.size():
		worn_mount(node.get_meta("utilities")[i],b.tools[i])
	for k in 2:
		var units = b.air_units if k==0 else b.hyd_units
		for j in node.get_meta("tanks")[k].size():
			worn_mount(node.get_meta("tanks")[k][j],units[j])

func worn_mount(rig:Node3D,part:Dictionary):
	var fraction = Duel.Components.condition(part)
	if fraction>0.65:
		return
	var severity = 2 if part.hp<=0 else 1
	if rig.get_meta("bent",0)==severity:
		return
	rig.set_meta("bent",severity)
	rig.rotation.z = 0.07 if severity==1 else 0.39
	rig.rotation.x = 0.07 if severity==1 else 0.32
	var n = 0
	for obj in rig.find_children("*","MeshInstance3D",true,false):
		if n%4==0 or severity==2:
			obj.material_override = material("4f4841" if severity==1 else "302d2d")
		if severity==2 and n%6==3:
			obj.visible = false
		n += 1
	if severity==2:
		for j in 3:
			box(rig,Vector3(0.12*j-0.12,0.16,0.14),Vector3(0.055,0.05,0.41),"b8602d" if j==0 else EDGE,Vector3(-0.7,0.67*j-0.6,0))
