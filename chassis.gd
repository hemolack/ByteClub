extends "res://geometry.gd"

func box_frame(bot:Node3D,hull:Node3D,b:Dictionary):
	var s = Parts.stats(b)
	var paint:String = BODY_PAINT
	var trim:String = ACCENT
	var plating:String = Parts.options.armor[b.armor][6]
	var armored = b.armor != Parts.EMPTY.armor
	var h:float = 0.05*b.thickness if armored else -0.14
	hull.scale = Vector3(s.width,1,s.length)
	box(hull,Vector3(0,0.45,0),Vector3(2.26,0.46,2.55),DARK)
	box(hull,Vector3(0,0.62,0),Vector3(2.32,0.12,2.66),Parts.MATERIALS[b.base][6])
	if b.drive == Parts.EMPTY.drive:
		box(hull,Vector3(0,0.11,0),Vector3(1.84,0.22,1.94),EDGE)
	if not armored:
		for i in [-1,1]:
			box(hull,Vector3(i*1.035,0.78,0),Vector3(0.20,0.20,2.67),Parts.MATERIALS[b.base][6])
			for j in [-1,1]:
				cyl(hull,Vector3(1.18*i,0.50,j*0.81),0.08,0.65,STEEL,X)
		for j in 5:
			box(hull,Vector3(0,0.79,0.61*j-1.22),Vector3(1.88,0.17,0.16),paint)
			for i in [-1,1]:
				cyl(hull,Vector3(i*1.035,0.89,0.61*j-1.22),0.06,0.03,EDGE,Vector3.ZERO,6)
	if armored:
		box(hull,Vector3(0,0.82,0),Vector3(2.25,0.32,2.54),trim)
		box(hull,Vector3(0,0.98+h/2,-0.15),Vector3(1.95,h+0.07,2.14),plating)
	var wheels = bot.get_meta("wheels")
	for i in [-1,1]:
		for j in [-1,1]:
			if b.drive != Parts.EMPTY.drive:
				wheels.append(tire(hull,Vector3(1.32*i,0.50,0.81*j),i,b.drive,paint))
		if b.drive == 3:
			for j in [-1,1]:
				box(hull,Vector3(i*1.32,0.50+j*0.4,0),Vector3(0.49,0.15,1.70),RUBBER)
				for n in 9:
					var a = PI*n/8
					box(hull,Vector3(i*1.32,0.5+cos(a)*0.405,j*(0.81+sin(a)*0.405)),Vector3(0.49,0.15,0.16),RUBBER,Vector3(a*j,0,0))
			for n in 12:
				box(hull,Vector3(i*1.32,0.964,n*0.14-0.77),Vector3(0.5,0.07,0.09),EDGE)
		if armored:
			box(hull,Vector3(i*1.24,0.57,0),Vector3(0.48,0.62,0.52),paint)
			box(hull,Vector3(i*1.49,0.57,0),Vector3(0.04,0.46,0.36),trim)
			for j in 4:
				box(hull,Vector3(i*1.517,0.44+j*0.085,0),Vector3(0.025,0.024,0.25),EDGE)
			# Segmented fenders, exposed bolts and headlamps.
			box(hull,Vector3(i*1.12,1.055,0),Vector3(0.43,0.12,2.44),DARK)
			for j in [-1,1]:
				box(hull,Vector3(i*1.12,1.14,0.61*j),Vector3(0.42,0.095,1.17),paint)
				for k in [-1,1]:
					cyl(hull,Vector3(i*1.23,1.194,0.61*j+0.455*k),0.04,0.018,trim,Vector3.ZERO,6)
				box(hull,Vector3(i*0.83,0.86,j*1.303),Vector3(0.50,0.25,0.13),RUBBER)
				for k in 3:
					box(hull,Vector3(i*(0.685+0.142*k),0.87,j*1.374),Vector3(0.11,0.096,0.024),LIGHT if j==1 else "ff2810",Vector3.ZERO,2.4)
			var top = pivot(hull,Vector3(i*0.455,1.075+h,-0.11))
			bot.get_meta("plates").append(top)
			box(top,Vector3.ZERO,Vector3(0.87,0.13,2.19),paint)
			box(top,Vector3(-i*0.18,0.068,0),Vector3(0.14,0.012,2.18),trim)
			box(top,Vector3(-i*0.305,0.068,0),Vector3(0.034,0.013,2.18),trim)
			for j in [-1,1]:
				cyl(top,Vector3(i*0.34,0.078,j*0.99),0.038,0.025,EDGE,Vector3.ZERO,6)
			var nose = pivot(hull,Vector3(i*0.752,0.484,1.38),Vector3(0.72,0,0))
			box(nose,Vector3.ZERO,Vector3(0.78,0.145,1.04),paint)
			box(nose,Vector3(0,0.01,0.45),Vector3(0.80,0.17,0.17),EDGE)
			for k in 3:
				box(nose,Vector3((k-1)*0.2,0.076,0.215),Vector3(0.1,0.015,0.235),trim,Vector3(0,0.52,0))
			for k in [-1,1]:
				cyl(nose,Vector3(0.294*k,0.079,-0.235),0.044,0.02,STEEL,Vector3.ZERO,6)
	# Raised power unit, cooling slots and charge indicators.
	if b.power != Parts.EMPTY.power:
		var unit = pivot(hull,Vector3(0,1.22+h,-0.62))
		box(unit,Vector3.ZERO,Vector3(1.43,0.21,0.84),trim)
		box(unit,Vector3(0,0.11,0),Vector3(1.27,0.06,0.7),RUBBER)
		for j in 7:
			box(unit,Vector3(-0.47+j*0.124,0.15,0),Vector3(0.067,0.055,0.55),EDGE,Vector3(0,0,-0.24))
		for j in 4:
			box(unit,Vector3(0.46,0.15,-0.198+j*0.13),Vector3(0.15,0.03,0.071),[LIGHT,"ffd83c","aaff60","f373ff",LIGHT,"ff692e"][b.power],Vector3.ZERO,1.4)

func burner(root:Node3D,pos:Vector3):
	var jet = pivot(root,pos)
	cyl(jet,Vector3.ZERO,0.13,0.81,EDGE,Z)
	for j in 4:
		cyl(jet,Vector3(0,0,0.07+j*0.095),0.156,0.046,DARK,Z)
	cyl(jet,Vector3(0,0,0.42),0.085,0.046,"ff5514",Z,12,2.0)

func running_gear(bot,hull,b,track:float,axle:float,radius:float):
	if b.drive==Parts.EMPTY.drive:
		box(hull,Vector3(0,0.15,0),Vector3(1.4,0.3,1.4),EDGE)
		return
	for i in [-1,1]:
		for j in [-1,1]:
			var wheel = tire(hull,Vector3(track*i,radius,axle*j),i,b.drive,BODY_PAINT)
			var scale_r = radius/[0.5,0.47,0.5,0.47][b.drive]
			wheel.scale = Vector3(0.93,scale_r,scale_r)
			bot.get_meta("wheels").append(wheel)
			if b.drive==3:
				for k in 10:
					var a = PI*k/9
					box(wheel,Vector3(0,cos(a),sin(a)*j)*0.4,Vector3(0.49,0.14,0.16),RUBBER,Vector3(a*j,0,0))
		if b.drive==3:
			for j in [-1,1]:
				box(hull,Vector3(i*track,radius+j*(radius-0.07),0),Vector3(0.47,0.14,2*axle),RUBBER)
				for n in 11:
					box(hull,Vector3(i*track,radius+j*(radius-0.02),axle*(n*0.2-1)),Vector3(0.49,0.04,0.067),EDGE)

func spinner_body(bot,hull,b):
	var paint = BODY_PAINT
	var trim = ACCENT
	var shell = b.frame==F.SHELL
	var outer = pivot(hull,Vector3(0,0.65,0))
	bot.set_meta("rotor",outer)
	running_gear(bot,hull,b,0.83,0.56,0.48 if shell else 0.65)
	cyl(hull,Vector3(0,0.58,0),0.81,0.59,Parts.MATERIALS[b.base][6])
	box(hull,Vector3(0,0.64,0),Vector3(1.12,0.64,2.26),paint)
	if b.power!=Parts.EMPTY.power:
		box(hull,Vector3(0,0.95,0),Vector3(1.16,0.29,1.75),trim)
		for k in 6:
			box(hull,Vector3(0,1.104,0.165*k-0.53),Vector3(0.87,0.044,0.08),EDGE)
	box(hull,Vector3(0,0.7,1.14),Vector3(0.77,0.14,0.045),LIGHT,Vector3.ZERO,1.6)
	if shell:
		var dome = SphereMesh.new()
		dome.radius = 1.69
		dome.height = 1.69
		dome.is_hemisphere = true
		dome.radial_segments = 48
		var cap = mesh(outer,dome,Vector3(0,0.03,0),paint,Vector3.ZERO,0)
		cap.scale.y = 0.5
		for n in 12:
			var rib = pivot(outer,Vector3.ZERO,Vector3(0,n*PI/6.0,0))
			box(rib,Vector3(0,0.676,1.07),Vector3(0.095,0.065,0.72),trim,Vector3(0.41,0,0))
			cyl(rib,Vector3(0,0.754,0.89),0.051,0.064,STEEL,Vector3.ZERO,6)
		cyl(outer,Vector3(0,-0.06,0),1.67,0.37,trim,Vector3.ZERO,48)
		for n in 3:
			ring(outer,Vector3(0,0.38+0.15*n,0),sqrt(2.86-4*pow(0.35+0.15*n,2)),0.023,trim)
		cyl(outer,Vector3(0,0.87,0),0.48,0.1,EDGE,Vector3.ZERO,12)
		cyl(hull,Vector3(0,1.59,0),0.29,0.12,trim,Vector3.ZERO,12)
		box(hull,Vector3(0,1.66,0.12),Vector3(0.08,0.03,0.31),LIGHT,Vector3.ZERO,1.7)
	else:
		for j in [-1,1]:
			ring(outer,Vector3(0,j*0.208,0),1.55,0.097,EDGE)
		for n in 4:
			var bearing = pivot(hull,Vector3.ZERO,Vector3(0,TAU*n/4+PI/4,0))
			cyl(bearing,Vector3(0,0.65,1.21),0.15,0.42,STEEL)
	var rim = Parts.options.armor[b.armor][6] if b.armor!=Parts.EMPTY.armor else DARK
	for n in 24:
		var part = pivot(outer,Vector3.ZERO,Vector3(0,TAU*n/24,0))
		box(part,Vector3(0,0,1.588),Vector3(0.41,0.39+0.027*b.thickness,0.24),paint if n%3 else trim)
		box(part,Vector3(0,0.22+0.014*b.thickness,1.59),Vector3(0.4,0.052,0.238),paint if n%3 else rim)
		cyl(part,Vector3(0,0,1.721),0.05,0.049,STEEL,Z,6)
		if n%6==0:
			box(part,Vector3(0.085,0,1.8),Vector3(0.51,0.39,0.26),EDGE,Vector3(0,-0.25,0))
			box(part,Vector3(0.29,0,1.88),Vector3(0.14,0.4,0.23),STEEL,Vector3(0,-0.25,0))
		if n==1 or n==13:
			bot.get_meta("plates").append(part)

func special_frame(bot,hull,b) -> Node3D:
	var paint = BODY_PAINT
	var trim = ACCENT
	var frame = Parts.MATERIALS[b.base][6]
	var armor = Parts.options.armor[b.armor][6]
	var pod = hull
	var wedge = b.frame==F.WEDGE
	var symmetric = b.frame==F.INVERTIBLE
	var length = 1.3 if symmetric else 0.91
	var rear = 0.0 if symmetric else -0.45
	var center = Vector3(0,0.65,rear)
	running_gear(bot,hull,b,1.28,0.78 if symmetric else 0.58,0.73 if symmetric else 0.51)
	box(hull,center,Vector3(2.17,0.57,2*length),frame if b.armor!=Parts.EMPTY.armor else paint)
	box(hull,center,Vector3(2.19,0.29,2*length+0.07),trim)
	for i in [-1,1]:
		box(hull,center+Vector3(i*1.09,0,0),Vector3(0.21,0.37,length*1.93),EDGE)
		box(hull,center+Vector3(i*0.73,0,1.02*length),Vector3(0.36,0.1,0.06),LIGHT,Vector3.ZERO,1.5)
		if b.armor!=Parts.EMPTY.armor:
			var panel = pivot(hull,center+Vector3(i*0.54,0.30,0))
			bot.get_meta("plates").append(panel)
			box(panel,Vector3.ZERO,Vector3(1.05,0.07+0.03*b.thickness,length*2),armor)
			box(panel,Vector3(0,0.045+0.015*b.thickness,0),Vector3(1.04,0.05,length*1.98),paint)
			for j in [-1,1]:
				cyl(panel,Vector3(i*0.39,0.09+0.015*b.thickness,j*length*0.85),0.051,0.032,trim,Vector3.ZERO,6)
			box(panel,Vector3(-i*0.15,0.076+0.015*b.thickness,0),Vector3(0.175,0.012,length*1.98),trim)
			if symmetric:
				box(hull,Vector3(i*0.54,0.29,0),Vector3(1.05,0.16,2.6),paint)
	if b.power!=Parts.EMPTY.power:
		var pack = pivot(hull,Vector3(0,1.14,-0.76))
		box(pack,Vector3.ZERO,Vector3(1.38,0.22,0.78),trim)
		for j in 7:
			box(pack,Vector3(-0.48+0.16*j,0.13,0),Vector3(0.09,0.062,0.55),EDGE)
		box(pack,Vector3(0,0.03,-0.401),Vector3(0.84,0.06,0.038),"ff5b26",Vector3.ZERO,1.8)
	if wedge:
		var ramp = pivot(hull,Vector3(0,0.55,0.97),Vector3(0.49,0,0))
		box(ramp,Vector3.ZERO,Vector3(2.36,0.15,2.01),armor)
		for i in [-1,1]:
			box(ramp,Vector3(i*0.59,0.086,0),Vector3(1.15,0.062,1.91),paint)
			for k in 3:
				box(ramp,Vector3(i*(0.48+0.21*k),0.126,0.60),Vector3(0.116,0.019,0.46),trim,Vector3(0,0.41*i,0))
			for j in 4:
				cyl(ramp,Vector3(i*1.08,0.132,j*0.5-0.76),0.034,0.021,EDGE,Vector3.ZERO,6)
		box(ramp,Vector3(0,0.048,0.965),Vector3(2.44,0.11,0.19),STEEL)
	elif not symmetric:
		var joint = pivot(hull,Vector3(0,0.51,0.52))
		bot.set_meta("joint",joint)
		cyl(joint,Vector3.ZERO,0.21,2.36,EDGE,X)
		for i in [-1,1]:
			cyl(joint,Vector3(i*1.18,0,0),0.15,0.1,paint,X,8)
			box(joint,Vector3(i*0.65,0,0.19),Vector3(0.23,0.22,0.82),STEEL)
			box(joint,Vector3(i*0.87,-0.07,0.73),Vector3(0.29,0.62,0.83),paint)
			cyl(joint,Vector3(i*0.85,-0.27,0.88),0.23,0.46,RUBBER,X)
			cyl(joint,Vector3(i*1.09,-0.27,0.88),0.13,0.04,STEEL,X)
		box(joint,Vector3(0,-0.06,0.79),Vector3(1.73,0.44,0.76),trim)
		box(joint,Vector3(0,0.18,0.8),Vector3(1.41,0.094,0.68),paint)
		pod = pivot(joint,Vector3(0,-0.58,-0.22))
	return pod
