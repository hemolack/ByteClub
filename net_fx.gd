extends Node3D

# A cast net is a connected diamond lattice. Local coordinates follow the
# caught chassis. Only the simulation decides when the drive is entangled.
const Parts = preload("res://parts.gd")
const F = Parts.Frame
const N = 8
const RELEASE = 0.42
var flight:Dictionary
var launch:Transform3D
var inverted:bool
var side:int
var age := 0.0
var releasing := false
var loose := 0.0
var cords:MultiMesh
var knots:MultiMesh
var weights:MultiMesh
var uv := PackedVector2Array()
var rest := PackedVector3Array()
var points := PackedVector3Array()
var velocity := PackedVector3Array()
var links:Array[Vector2i] = []
var lengths := PackedFloat32Array()
var last_angle := 0.0
var twist := 0.0
var hem := 0
var sinkers := PackedInt32Array()
var slip := Vector3.ZERO
var last_velocity := Vector2.ZERO

func batch(shape:PrimitiveMesh,count:int,color:String,glow:float) -> MultiMesh:
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = 0.57
	material.emission_enabled = true
	material.emission = Color(color)
	material.emission_energy_multiplier = glow
	shape.material = material
	var data = MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = shape
	data.instance_count = count
	data.custom_aabb = AABB(Vector3(-20,-12,-20),Vector3(40,24,40))
	var node = MultiMeshInstance3D.new()
	node.multimesh = data
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return data

func bead(radius:float) -> SphereMesh:
	var shape = SphereMesh.new()
	shape.radius = radius
	shape.height = 2*radius
	shape.radial_segments = 8
	shape.rings = 4
	return shape

func setup(action:Dictionary,muzzle:Node3D,b:Dictionary):
	flight = action.flight
	side = action.get("target",1-action.source)
	launch = muzzle.global_transform.orthonormalized()
	inverted = b.inverted
	last_velocity = b.velocity
	last_angle = b.angle
	var ids = {}
	for z in range(-N,N+1):
		for x in range(-N,N+1):
			if (x+z)%2!=0:
				continue
			var id = uv.size()
			ids[Vector2i(x,z)] = id
			var q = Vector2(x,z)/N
			uv.append(q)
			rest.append(drape(q,b))
			if max(abs(x),abs(z))==N and x%N==0 and z%N==0:
				sinkers.append(id)
	for cell in ids:
		for step in [Vector2i(-1,1),Vector2i(1,1)]:
			if ids.has(cell+step):
				links.append(Vector2i(ids[cell],ids[cell+step]))
	hem = links.size()
	for cell in ids:
		for step in [Vector2i(2,0),Vector2i(0,2)]:
			if (abs(cell.y)==N and step.y==0) or (abs(cell.x)==N and step.x==0):
				if ids.has(cell+step):
					links.append(Vector2i(ids[cell],ids[cell+step]))
	for edge in links:
		lengths.append(maxf(0.46,rest[edge.x].distance_to(rest[edge.y])+0.025))
	points.resize(uv.size())
	velocity.resize(uv.size())
	var rope = CylinderMesh.new()
	rope.top_radius = 1
	rope.bottom_radius = 1
	rope.height = 1
	rope.radial_segments = 6
	rope.cap_top = false
	rope.cap_bottom = false
	cords = batch(rope,links.size()*2,"70e1e9",0.33)
	knots = batch(bead(0.034),uv.size(),"175067",0.08)
	weights = batch(bead(0.089),sinkers.size(),"de802a",0.05)

# Fold the hanging skirt over the shoulders of a chassis-sized support
# surface. Leave slack at the corners, over the wheels and around the pack.
func drape(q:Vector2,b:Dictionary) -> Vector3:
	var f:int = b.build.frame
	var size = Vector2(b.s.width,b.s.length) if f<=F.BULWARK else Vector2.ONE
	var half_size = Vector2(1.59,1.43)*size
	# The casting bias keeps knots from forming straight rails along each edge.
	var flat = q.rotated(0.091)*(half_size+Vector2(1.07,1.05))
	var spill = (flat.abs()-half_size).max(Vector2.ZERO)
	var drop = spill.length()
	var pos = flat.clamp(-half_size,half_size)+flat.sign()*spill*0.14
	var roof = 1.16
	if b.s.body:
		var unit = Vector2(q.x*sqrt(1-0.5*q.y*q.y),q.y*sqrt(1-0.5*q.x*q.x))
		var radius = unit.length()*2.85
		drop = maxf(0,radius-1.83)
		pos = unit.normalized()*(minf(1.83,radius)+0.10*drop)
		roof = 1.16+0.26*(1.0-smoothstep(1.08,1.78,radius))
		if f==F.SHELL:
			roof = 1.02+0.79*sqrt(maxf(0,1-pow(radius/1.86,2)))
	elif not inverted:
		var p = pos/size
		if f<=F.BULWARK:
			roof = 1.23+0.05*b.build.thickness
			roof -= 0.17*smoothstep(1.21,1.65,absf(p.x))
		elif f==F.INVERTIBLE:
			roof += 0.38*smoothstep(0.70,1.12,absf(p.x))
		elif f==F.WEDGE or f==F.JOINT:
			roof -= (0.61 if f==F.WEDGE else 0.23)*smoothstep(0.18,1.43,p.y)
		var pack = Vector2(p.x*0.84,p.y+0.65)
		roof += 0.29*(1-smoothstep(0.49,1.02,pack.length()))
		if b.cage:
			roof = maxf(roof,1.68-0.52*smoothstep(0.93,1.6,maxf(absf(p.x),absf(p.y))))
	else:
		roof = 1.58
	var wave = sin(8*pos.x+1.7*pos.y)*cos(4.8*pos.y-pos.x)
	pos += Vector2(wave,sin(pos.x*4+pos.y*7))*(0.038+0.085*drop)
	if not b.s.body:
		pos += pos.sign()*spill*0.12*(0.58+wave)
		roof += 0.025 + 0.085*wave*drop
	return Vector3(pos.x,maxf(0.13,roof-drop+0.063*wave),pos.y)

func advance(bot:Dictionary,target:Node3D,dt:float):
	if not releasing:
		global_transform = target.global_transform
		if inverted:
			var clearance = 1.46 if bot.build.frame==F.INVERTIBLE else 1.3
			global_transform *= Transform3D(Basis(Vector3.BACK,PI),Vector3(0,clearance,0))
	if flight.left>0:
		unfold(1.0-float(flight.left)/flight.ticks)
	else:
		if bot.net<=0 and not releasing:
			releasing = true
			# Split the mesh along the middle and let both halves fall in world space.
			for i in points.size():
				points[i] = to_global(points[i])
				var parting = 3.1+2.8*(1-absf(uv[i].x))
				var kick = Vector3(-parting if uv[i].x<0 else parting,2.5-absf(uv[i].x)*2,uv[i].y)
				velocity[i] = global_basis*kick+Vector3(bot.velocity.x,0,bot.velocity.y)*0.48
			global_transform = Transform3D.IDENTITY
		var dv:Vector2 = (last_velocity-bot.velocity).rotated(bot.angle)
		last_velocity = bot.velocity
		twist = clampf(twist+angle_difference(last_angle,bot.angle),-0.16,0.16)*exp(-9*dt)
		last_angle = bot.angle
		slip = (slip+Vector3(dv.x,0,dv.y)*0.014).limit_length(0.16)*exp(-6*dt)
		if age==0:
			unfold(1.0)
		var remaining = dt
		while remaining>0:
			var step = minf(remaining,1.0/90.0)
			if releasing:
				loose += step
				if loose>=RELEASE:
					return
				fall(step)
			else:
				settle(step)
			remaining -= step
	draw_ropes()

func unfold(t:float):
	var origin = to_local(launch.origin)
	var open = smoothstep(0.03,0.96,t)
	var spread = 0.018+0.982*open
	var axis = global_basis.inverse()*launch.basis.z
	var center = origin.lerp(Vector3(0,1.79,0),t)+(Vector3.UP*1.12+axis*0.45)*4*t*(1-t)
	for i in uv.size():
		var q = uv[i]
		var edge = maxf(absf(q.x),absf(q.y))
		var sweep = (q.x*axis.x+q.y*axis.z)*sin(PI*t)
		var flat = q.rotated(0.58*(1-open))*2.60*spread
		var ripple = sin(5*q.x+3*q.y+6*t)*0.12
		var billow = 0.52*sweep+0.43*(1-edge)+ripple-0.21*edge
		var floating = center+Vector3(flat.x,spread*billow,flat.y)
		points[i] = floating.lerp(rest[i],smoothstep(0.76,1,t)*(1.0-0.72*edge))
		velocity[i] = Vector3.DOWN*(1.9+edge*2.0)

func settle(dt:float):
	age += dt
	for i in uv.size():
		var q = uv[i]
		var edge = maxf(absf(q.x),absf(q.y))
		var goal = rest[i].rotated(Vector3.UP,-twist*edge)+slip*(0.36+edge)
		var weight = 1.0 if i not in sinkers else 0.62
		var acceleration = (goal-points[i])*260.0*weight-velocity[i]*18.5*weight
		velocity[i] += acceleration*dt
		points[i] += velocity[i]*dt
	# Rope can go slack but won't freely stretch. Tugs propagate across
	# neighboring knots when the target turns or is knocked sideways.
	for i in links.size():
		var a = links[i].x
		var b = links[i].y
		var d = points[b]-points[a]
		var extent = d.length()
		if extent>lengths[i]:
			var correction = d*(0.42*(1.0-lengths[i]/extent))
			points[a] += correction
			points[b] -= correction
	for i in points.size():
		points[i].y = maxf(points[i].y,rest[i].y-0.02)

func fall(dt:float):
	for i in points.size():
		velocity[i].y -= 23.0*dt
		points[i] += velocity[i]*dt
		if points[i].y<0.075:
			points[i].y = 0.075
			velocity[i] *= 0.65

func strand(index:int,a:Vector3,b:Vector3,r:float):
	var d = b-a
	var axis = d.normalized()
	var u = axis.cross(Vector3.RIGHT if absf(axis.y)>0.9 else Vector3.UP).normalized()
	cords.set_instance_transform(index,Transform3D(Basis(u*r,d,u.cross(axis)*r),(a+b)*0.5))

func draw_ropes():
	var scale_factor = 1.0-smoothstep(0.08,RELEASE,loose)
	if flight.left>0:
		scale_factor *= 0.18+0.82*smoothstep(0,0.55,1.0-float(flight.left)/flight.ticks)
	var size = Basis.IDENTITY.scaled(Vector3.ONE*scale_factor)
	for i in points.size():
		knots.set_instance_transform(i,Transform3D(size,points[i]))
	for i in sinkers.size():
		weights.set_instance_transform(i,Transform3D(size,points[sinkers[i]]))
	for i in links.size():
		var a = points[links[i].x]
		var b = points[links[i].y]
		if releasing and (uv[links[i].x].x<0)!=(uv[links[i].y].x<0):
			# The severed ends trail behind the falling halves.
			var tail = Vector3.DOWN*0.19*scale_factor
			strand(2*i,a,a+tail,0.016*scale_factor)
			strand(2*i+1,b,b+tail,0.016*scale_factor)
			continue
		var rim = i>=hem
		var slack = 0.074 if rim else 0.022
		var mid = (a+b)*0.5-Vector3.UP*slack*scale_factor
		var thickness = (0.028 if rim else 0.018)*scale_factor
		strand(2*i,a,mid,thickness)
		strand(2*i+1,mid,b,thickness)
