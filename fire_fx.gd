extends RefCounted

# A single batch for all fires. Simulated in world space, using the same
# clock as combat rather than an emitter tied to the display frame rate.
const Parts = preload("res://parts.gd")
const LIMIT = 1200
const STEP = 1.0/90.0
const Flame = preload("res://flame.gdshader")
var batch:MultiMesh
var lights:Array = []
var particles:Array = []
var jets := {}
var remainder := 0.0
var rng := RandomNumberGenerator.new()

func _init(world:Node3D,count:=2):
	var quad = QuadMesh.new()
	quad.size = Vector2.ONE
	var mat = ShaderMaterial.new()
	mat.shader = Flame
	quad.material = mat
	batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = LIMIT
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-22,-5,-17),Vector3(44,20,34))
	var flames = MultiMeshInstance3D.new()
	flames.name = "FireParticles"
	flames.multimesh = batch
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(flames)
	for i in count:
		var light = OmniLight3D.new()
		light.light_color = Color("ff7d28")
		light.omni_range = 2.9
		light.visible = false
		world.add_child(light)
		lights.append(light)

func ignite(sim,action:Dictionary,rig:Node3D):
	var bot = sim.bots[action.source]
	var index:int = action.get("target",1-action.source)
	var target = sim.bots[index]
	var mount = (bot.arms if action.strike else bot.tools)[action.arm]
	# Use the calculated contact on the opponent. Follow its motion for
	# the short duration of the burst, even with a lateral or rear nozzle.
	var offset:Vector2 = (action.contact-target.pos).rotated(target.angle)
	if target.inverted:
		offset.x *= -1
	jets[rig.get_instance_id()] = {"muzzle":rig.get_meta("nozzle"),"source":action.source,"target":index,
		"mount":mount,"offset":Vector3(offset.x,0.8,offset.y),"time":0.29 if action.strike else 0.32}

func spawn(pos:Vector3,velocity:Vector3,duration:float,size:float,ember:bool,jet:bool):
	if particles.size()>=LIMIT:
		return
	particles.append({"p":pos,"v":velocity,"duration":duration,"age":0.0,"size":size,
		"seed":rng.randf(),"ember":ember,"jet":jet})

func scatter() -> Vector3:
	return Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))

func torch(jet:Dictionary,opponent:Node3D):
	var nozzle:Node3D = jet.muzzle
	var origin = nozzle.global_position
	var axis = nozzle.global_basis.z.normalized()
	var travel = opponent.to_global(jet.offset)-origin
	var dir = axis
	if travel.dot(axis)>0.01:
		dir = axis.lerp(travel.normalized(),0.78).normalized()
	var distance = clampf(travel.length()+0.42,0.8,5.6)
	var duration = clampf(distance/17.0,0.10,0.32)
	var speed = distance/duration
	for j in 4:
		var velocity = dir*speed+rng.randf_range(0.4,2.1)*scatter()
		var point = origin+0.058*scatter()+dir*speed*STEP*j*0.25
		spawn(point,velocity,duration*rng.randf_range(1.07,1.34),rng.randf_range(0.28,0.53),false,true)
	if rng.randf()<0.4:
		spawn(origin,dir*speed+scatter()*3.1,duration*1.5,0.047,true,true)
	illuminate(jet.source,origin+dir*distance*0.54,1.65)

func burning(origin:Vector3,side:int):
	# The base stays attached to the damaged part. Older particles rise
	# independently and trail behind a moving chassis.
	for i in 2:
		var p = origin+scatter()*Vector3(0.28,0.075,0.16)
		var velocity = Vector3.UP*rng.randf_range(1.5,3.35)+scatter()*0.62
		spawn(p,velocity,rng.randf_range(0.28,0.52),rng.randf_range(0.35,0.78),false,false)
	if rng.randf()<0.31:
		spawn(origin+scatter()*0.17,Vector3.UP*3.9+scatter()*1.8,0.59,0.048,true,false)
	illuminate(side,origin+Vector3.UP*0.3,2.25)

func illuminate(side:int,point:Vector3,energy:float):
	var light:OmniLight3D = lights[side]
	light.visible = true
	light.global_position = point
	light.light_energy = energy*rng.randf_range(0.82,1.13)

func advance(sim,fighters:Array,camera:Camera3D,dt:float):
	if dt<=0:
		return
	remainder += dt
	while remainder>=STEP:
		remainder -= STEP
		for light in lights:
			light.visible = false
		for k in range(particles.size()-1,-1,-1):
			var p = particles[k]
			p.age += STEP
			if p.age>=p.duration:
				particles.remove_at(k)
				continue
			p.p += p.v*STEP
			p.v.y += STEP*(-4.0 if p.ember else 2.4)
			p.v.x += STEP*3.0*sin(p.seed*32.0+12.0*p.age)
		for key in jets.keys():
			var jet = jets[key]
			var bot = sim.bots[jet.source]
			if jet.time<=0 or not jet.mount.working or sim.disabled(bot) or sim.result!=-1:
				jets.erase(key)
				continue
			torch(jet,fighters[jet.target])
			jet.time -= STEP
		for i in sim.bots.size():
			var bot = sim.bots[i]
			if bot.fire<=0 or bot.out!="":
				continue
			for part in bot.components:
				if part.get("burn",0)>0:
					var h = 1.54 if bot.build.frame==Parts.Frame.SHELL else 1.36
					var hull = fighters[i].get_meta("hull")
					burning(hull.to_global(Vector3(part.pos.x,h,part.pos.y)),i)
	draw_batch(camera.global_basis)

func draw_batch(view:Basis):
	batch.visible_instance_count = particles.size()
	for i in particles.size():
		var p = particles[i]
		var age:float = p.age/p.duration
		var size:float = p.size
		if not p.ember:
			size *= (0.60+1.25*age) if p.jet else (1.04-0.46*age)
		var axis:Vector3 = p.v-view.z*p.v.dot(view.z)
		var up:Vector3 = axis.normalized() if axis.length_squared()>0.0001 else view.y
		var stretch = 3.9 if p.ember else (1.75 if p.jet else 1.48)
		var basis = Basis(up.cross(view.z)*size,up*size*stretch,view.z)
		batch.set_instance_transform(i,Transform3D(basis,p.p))
		batch.set_instance_custom_data(i,Color(age,p.seed,float(p.ember),float(p.jet)))
