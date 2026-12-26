extends "res://geometry.gd"

const Arena = preload("res://arena.gd")
const FLOOR = Vector3(-PI/2,0,0)
var world:Node3D
var floor_plan:Arena
var acid:ShaderMaterial
var bubbles:Array[Node3D] = []
var saws:Array[Node3D] = []
var drums:Array[Node3D] = []

func build(root:Node3D,layout:Arena):
	world = root
	floor_plan = layout
	var x = layout.rail.x
	var z = layout.rail.y
	var accent:String = Arena.COLORS[layout.id]
	var royale = layout.id==Arena.ACID
	if royale:
		cauldron(layout)
	else:
		var deck:String = ["273442","1d383f","373335"][layout.id]
		box(world,Vector3(0,-0.47,0),Vector3(110,0.46,110),"0e1621")
		box(world,Vector3(0,-0.24,0),Vector3(x*2+0.4,0.46,z*2+0.28),deck)
		for i in range(-floori(x/2),floori(x/2)+1):
			box(world,Vector3(i*2,0,0),Vector3(0.018,0.01,2*z-0.12),DARK)
		for i in range(-floori(z/2),floori(z/2)+1):
			box(world,Vector3(0,0,i*2),Vector3(2*x,0.01,0.018),DARK)
	for side in [-1,1]:
		var team = "24c5ec" if side<0 else "ff5634"
		if royale:
			team = accent
		for k in [-1,1]:
			var offset = 2*side+0.275*k
			if royale:
				for end in [-1,1]:
					box(world,Vector3(offset,0.053,end*(z+4.2)/2),Vector3(0.57,0.032,z-4.45),"405364",Vector3(0,0,-k*0.23))
			else:
				box(world,Vector3(offset,0.053,0),Vector3(0.57,0.032,2*z-0.25),"405364",Vector3(0,0,-k*0.23))
		box(world,Vector3(side*x,0.32,0),Vector3(0.44,0.74,2*z+0.78),DARK)
		box(world,Vector3(side*x,0.70,0),Vector3(0.16,0.038,2*z+0.78),team,Vector3.ZERO,1.3)
		box(world,Vector3(0,0.32,side*z),Vector3(2*x+0.3,0.74,0.46),DARK)
		box(world,Vector3(0,0.70,side*z),Vector3(2*x+0.3,0.038,0.14),STEEL)
		for p in spacing(z,1.53,0.5):
			box(world,Vector3(side*(x-0.31),0.36,p),Vector3(0.14,0.42,0.83),"ff7525",Vector3.ZERO,1.3)
		for p in spacing(x,1.53,0.3):
			box(world,Vector3(p,0.36,side*(z-0.29)),Vector3(0.83,0.42,0.14),"ff7525",Vector3.ZERO,1.3)
		for p in spacing(x,0.64,0.54):
			box(world,Vector3(p,0.012,side*(z-0.55)),Vector3(0.32,0.01,0.45),"d0952f",Vector3(0,0.55,0))
		for p in spacing(z,1.55):
			box(world,Vector3(side*(x+0.62),-0.17,p),Vector3(0.14,0.08,1.24),team,Vector3.ZERO,0.75)
		for p in spacing(x,1.55):
			box(world,Vector3(p,-0.17,side*(z+0.69)),Vector3(1.24,0.08,0.14),EDGE)
		for p in spacing(z,2.08):
			box(world,Vector3(side*(x-0.01),0.41,p),Vector3(0.75,1.0,0.41),EDGE)
		if layout.id in [Arena.YARD,Arena.FOUNDRY]:
			start_grid(layout,side,team)
	if royale:
		return
	var radius = [3.3,3.46,1.35][layout.id]
	ring(world,Vector3(0,0.012,0),radius,0.041,"8093a2" if layout.id==Arena.PIT else accent)
	ring(world,Vector3(0,0.012,0),radius+0.14,0.015,STEEL)
	box(world,Vector3.ZERO,Vector3(0.05,0.02,2*z-1.72),"8093a2")
	var logo = Sprite3D.new()
	logo.texture = preload("res://byte-club.svg")
	logo.pixel_size = (2.48 if layout.id==Arena.FOUNDRY else 2.98)/logo.texture.get_width()
	logo.position = Vector3(0,0.036,0)
	logo.rotation = FLOOR
	logo.modulate = Color(1,1,1,0.54)
	world.add_child(logo)
	if layout.id==Arena.FOUNDRY:
		for side in [-1,1]:
			saw_track(side)
			for k in [-1,1]:
				stencil(world,"FOUNDRY",Vector3(side*10.9,0.022,k*7.4),1.12,"b6734e",FLOOR)
				for j in 5:
					box(world,Vector3(side*(8.3+j*0.43),0.015,k*5.9),Vector3(0.20,0.012,0.59),"cb8137",Vector3(0,side*0.43,0))
		for point in Arena.GRINDERS:
			shredder(point)
	elif layout.id==Arena.YARD:
		for side in [-1,1]:
			for lane in [5.3,5.55]:
				box(world,Vector3(0,0.015,side*lane),Vector3(x*2-1,0.01,0.07),accent)
			stencil(world,"SWITCHYARD",Vector3(-side*7.3,0.025,side*6.55),0.87,accent,FLOOR)

# Center repeated hardware on each rail without scaling individual parts.
func spacing(extent:float,pitch:float,margin:=0.0) -> Array:
	var count = roundi(2*(extent-margin)/pitch)
	var offsets = []
	for i in count:
		offsets.append((i-(count-1)*0.5)*pitch)
	return offsets

func start_grid(layout:Arena,side:int,color:String):
	var x = absf(layout.spawn.x)*side
	for k in [-1,1]:
		box(world,Vector3(x,0.018,k*2.38),Vector3(4.5,0.016,0.10),color)
		box(world,Vector3(x+2.2*side,0.018,k*1.94),Vector3(0.10,0.016,0.9),color)
		for j in 3:
			box(world,Vector3(x-side*(2.7+j*0.43),0.014,k*0.42),Vector3(0.17,0.012,1.0),color,Vector3(0,side*k*0.55,0))
	stencil(world,"01" if side<0 else "02",Vector3(x,0.023,3.18),0.96,color,FLOOR)

func saw_track(side:int):
	var x = floor_plan.saw_position(side,0).x
	var length = (Arena.TRAVEL+Arena.SAW_RADIUS)*2
	box(world,Vector3(x,0.025,0),Vector3(0.82,0.03,length),RUBBER)
	for k in [-1,1]:
		box(world,Vector3(x+k*0.37,0.063,0),Vector3(0.08,0.08,length),STEEL)
		for p in spacing(length/2,0.72):
			box(world,Vector3(x+k*0.25,0.05,p),Vector3(0.055,0.012,0.51),"ff4817",Vector3.ZERO,1.1)
		box(world,Vector3(x,0.08,k*(length/2+0.11)),Vector3(0.86,0.14,0.21),"eaa127")
	var blade = pivot(world,Vector3.ZERO)
	saws.append(blade)
	var r = Arena.SAW_RADIUS
	cyl(blade,Vector3.ZERO,r-0.12,0.13,STEEL,X,48)
	cyl(blade,Vector3.ZERO,r*0.68,0.144,EDGE,X)
	cyl(blade,Vector3.ZERO,r*0.39,0.15,"ec631e",X)
	for i in 18:
		var a = i*TAU/18
		var dir = Vector3(0,cos(a),sin(a))
		box(blade,dir*(r-0.094),Vector3(0.16,0.16,0.16),STEEL,Vector3(a+side*0.42,0,0))
		if i%3==0:
			cyl(blade,dir*0.51,0.09,0.154,RUBBER,X,10)

func shredder(point:Vector2):
	var rack = pivot(world,Vector3(point.x,0,point.y))
	var half = Arena.DRUM_HALF
	box(rack,Vector3(0,0.045,0),Vector3(2*half.x+0.42,0.065,2*half.y+0.46),RUBBER)
	for k in [-1,1]:
		box(rack,Vector3(k*(half.x+0.1),0.11,0),Vector3(0.17,0.17,2*half.y+0.4),EDGE)
		box(rack,Vector3(0,0.1,k*(half.y+0.11)),Vector3(2*half.x,0.065,0.19),"e5981f")
		for j in range(-3,4):
			box(rack,Vector3(j*0.32,0.14,k*(half.y+0.11)),Vector3(0.15,0.01,0.22),DARK,Vector3(0,0.52,0))
		var shaft = pivot(rack,Vector3(0,-0.08,k*half.y*0.5))
		drums.append(shaft)
		cyl(shaft,Vector3.ZERO,0.28,2*half.x,"8c3824",X,16)
		for j in 7:
			var x = (j-3)*0.31+k*0.05
			cyl(shaft,Vector3(x,0,0),0.365,0.20,EDGE,X,12)
			for n in 3:
				box(shaft,Vector3(x,0,0),Vector3(0.18,0.86,0.12),STEEL,Vector3(n*PI/3+j*0.38,0,0))

func cauldron(layout:Arena):
	var r = Arena.ACID_RADIUS
	var half = layout.rail
	box(world,Vector3(0,-3,0),Vector3(110,0.42,110),"091218")
	# A continuous deck with a circular opening. Each radial strip runs
	# to the rectangle edge, including the exact four corner bearings.
	var angles = []
	for i in 96:
		angles.append(i*TAU/96)
	for sx in [-1,1]:
		for sz in [-1,1]:
			angles.append(fposmod(Vector2(sx*half.x,sz*half.y).angle(),TAU))
	angles.sort()
	var deck = SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in angles.size():
		var a = Vector3(cos(angles[i-1]),0,sin(angles[i-1]))
		var b = Vector3(cos(angles[i]),0,sin(angles[i]))
		var ea = a/maxf(absf(a.x)/half.x,absf(a.z)/half.y)
		var eb = b/maxf(absf(b.x)/half.x,absf(b.z)/half.y)
		for vertex in [a*r,ea,eb,a*r,eb,b*r,a*r,b*r,b*r-Vector3.UP,a*r,b*r-Vector3.UP,a*r-Vector3.UP]:
			deck.set_normal(Vector3.UP)
			deck.add_vertex(vertex)
	var panel = mesh(world,deck.commit(),Vector3.DOWN*0.01,"223238",Vector3.ZERO,0)
	panel.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	for axis in 2:
		for i in range(-floori(half[axis]/2),floori(half[axis]/2)+1):
			var gap = sqrt(maxf(0,(r+0.1)*(r+0.1)-4*i*i))
			var length = half[1-axis]-gap
			for k in [-1,1]:
				var mid = k*(gap+length*0.5)
				box(world,Vector3(2*i,0,mid) if axis==0 else Vector3(mid,0,2*i),Vector3(0.026,0.01,length) if axis==0 else Vector3(length,0.01,0.026),DARK)
	for side in [-1,1]:
		saw_track(side)
		stencil(world,"CAULDRON",Vector3(side*13.9,0.022,side*5.1),0.91,"557376",FLOOR)
		stencil(world,"ACID",Vector3(0,0.024,side*5.23),0.88,"d3ee4c",Vector3(-PI/2,0,PI if side<0 else 0))
	for point in Arena.ACID_GRINDERS:
		shredder(point)
	for i in Arena.PADS.size():
		var p = Arena.PADS[i]
		var color = Arena.BANDS[i]
		ring(world,Vector3(p.x,0.012,p.y),2.16,0.033,color,0.25)
		stencil(world,"%02d"%(i+1),Vector3(p.x,0.025,p.y),1.6,color,FLOOR)
	ring(world,Vector3(0,0.01,0),r+0.32,0.32,DARK).scale.y = 0.12
	for i in 48:
		var a = i*TAU/48
		box(world,Vector3(sin(a),0.058,cos(a))*(r+0.33),Vector3(0.24,0.022,0.57),"ffd235",Vector3(0,a+0.42,0))
	ring(world,Vector3(0,0.06,0),r,0.058,"cdff38",1.1)
	ring(world,Vector3(0,0.024,0),r+0.68,0.033,STEEL)
	var liquid = cyl(world,Vector3(0,-0.51,0),r,0.2,"a8e812",Vector3.ZERO,96)
	acid = ShaderMaterial.new()
	acid.shader = preload("res://acid.gdshader")
	liquid.material_override = acid
	for i in 36:
		var angle = i*2.39996
		var pos = Vector3(cos(angle),0,sin(angle))*sqrt((i+1)/37.0)*(r-0.23)
		bubbles.append(mesh(world,SphereMesh.new(),pos,"d8ff58",Vector3.ZERO,1.25))

func animate(time:float):
	if acid:
		acid.set_shader_parameter("clock",time)
		for i in bubbles.size():
			var phase = fposmod(i*0.713+time*(0.64+0.11*(i%7)),1.0)
			var bubble = bubbles[i]
			bubble.position.y = -0.52+phase*0.34
			bubble.scale = Vector3.ONE*(0.03+sin(phase*PI)*(0.15+0.075*(i%4)))
	for i in saws.size():
		var side = 2*i-1
		var point = floor_plan.saw_position(side,time)
		saws[i].position = Vector3(point.x,-0.12,point.y)
		saws[i].rotation.x = -side*time*19
	for i in drums.size():
		drums[i].rotation.x = time*8*(1 if i%2==0 else -1)
