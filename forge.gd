extends "res://custom_frame.gd"

func robot(root:Node,b:Dictionary) -> Node3D:
	var bot = pivot(root,Vector3.ZERO)
	var hull = pivot(bot,Vector3.ZERO)
	bot.set_meta("hull",hull)
	bot.set_meta("tanks",[[],[]])
	var paint:String = BODY_PAINT
	var trim:String = ACCENT
	for part in ["wheels","plates","jaws","links"]:
		bot.set_meta(part,[])
	var pod = hull
	if b.has("custom"):
		custom_frame(bot,hull,b)
	elif b.frame in Parts.BODY:
		spinner_body(bot,hull,b)
	elif b.frame<=F.BULWARK:
		box_frame(bot,hull,b)
	else:
		pod = special_frame(bot,hull,b)
	if not b.has("custom"):
		systems(bot,hull,b)
	var rigs = []
	var tools = []
	for i in b.weapons.size()+b.utilities.size():
		var utility = i>=b.weapons.size()
		var m = b.utilities[i-b.weapons.size()] if utility else b.weapons[i]
		if not utility and Parts.integrated(m.id):
			rigs.append(bot)
			continue
		var parent = pod if b.frame==F.JOINT and m.z>40 else hull
		var pos = Parts.position(b,m)
		if b.has("custom"):
			parent = bot.get_meta("sections")[S.segment(b.custom,S.mount(m).y)]
		var roof = pos.y>=1.5
		var rig = pivot(parent,pos,Vector3(0,-deg_to_rad(m.yaw),0))
		rig.set_meta("hardware",true)
		rig.set_meta("links",[])
		rig.set_meta("jaws",[])
		if roof:
			cyl(rig,Vector3(0,-0.14,0),0.26,0.42,EDGE,Vector3.ZERO,12)
			cyl(rig,Vector3.ZERO,0.28,0.075,paint,Vector3.ZERO,12)
		else:
			box(rig,Vector3.ZERO,Vector3(0.36,0.33,0.32),trim)
		var arm = pivot(rig,Vector3.ZERO,Vector3(-deg_to_rad(m.pitch),0,0))
		if (utility and m.id==Parts.TORCH) or (not utility and m.id==W.FLAME):
			rig.set_meta("nozzle",pivot(arm,Vector3(0,0,0.88 if utility else 0.97)))
		if utility:
			mount_utility(rig,arm,m,paint,b)
			tools.append(rig)
		else:
			mount_weapon(rig,arm,m.id,paint,trim)
			rigs.append(rig)
	bot.set_meta("utilities",tools)
	bot.set_meta("rigs",rigs)
	coat_robot(bot,hull,b)
	return bot

func mount_utility(rig,arm,m,paint,b:Dictionary):
	match m.id:
		1:
			var support = Parts.fork_support(b.frame,m,b)
			box(rig,Vector3(0,0,support.x/2),Vector3(0.18,0.13,support.x),paint)
			box(rig,Vector3(0,-support.y/2,support.x),Vector3(0.19,support.y+0.11,0.22),EDGE)
			arm.position = Vector3(0,-support.y,support.x)
			var axle = pivot(arm,Vector3.ZERO)
			rig.set_meta("axle",axle)
			cyl(axle,Vector3.ZERO,0.115,0.63,paint,X)
			for side in [-1,1]:
				box(axle,Vector3(side*0.22,0,0.51),Vector3(0.135,0.105,1.08),STEEL)
				box(axle,Vector3(side*0.22,0.04,0.81),Vector3(0.14,0.035,0.26),paint)
			axle.rotation.x = 0.17
		2:
			cyl(arm,Vector3(0,0,0.35),0.20,0.77,EDGE,Z)
			cyl(arm,Vector3(0,0,0.73),0.22,0.08,paint,Z)
			cyl(arm,Vector3(0,0,0.78),0.16,0.04,RUBBER,Z)
			rig.set_meta("muzzle",pivot(arm,Vector3(0,0,0.81)))
		3:
			for side in [-1,1]:
				box(arm,Vector3(side*0.83,0.04,0),Vector3(0.10,0.10,1.86),EDGE)
				box(arm,Vector3(0,0.04,side*0.88),Vector3(1.68,0.12,0.12),EDGE)
				for end in [-1,1]:
					box(arm,Vector3(side*0.83,-0.24,end*0.88),Vector3(0.10,0.58,0.10),STEEL)
		4:
			cyl(arm,Vector3(0,0.13,0),0.21,0.4,EDGE)
			for k in 3:
				ring(arm,Vector3(0,0.04+k*0.11,0),0.26,0.038,"36dafb",1.5)
		Parts.TORCH:
			burner(arm,Vector3(0,0,0.44))
		Parts.Tool.RIGHT_ARM:
			var elbow = pivot(arm,Vector3(0,0.13,0))
			rig.set_meta("actuator",elbow)
			cyl(arm,elbow.position,0.18,0.56,EDGE,X)
			for side in [-1,1]:
				cyl(arm,elbow.position+Vector3.RIGHT*side*0.3,0.115,0.08,paint,X)
				box(elbow,Vector3(side*0.16,0,0.61),Vector3(0.11,0.13,1.22),paint)
				box(elbow,Vector3(side*0.16,0.07,0.6),Vector3(0.07,0.02,0.78),STEEL)
			var roller = pivot(elbow,Vector3(0,0,1.22))
			cyl(roller,Vector3.ZERO,0.115,0.57,RUBBER,X)
			cyl(roller,Vector3.ZERO,0.064,0.61,STEEL,X)
			rig.set_meta("foot",roller)
		Parts.Tool.POPPER,Parts.Tool.JACK:
			var jack = m.id==Parts.Tool.JACK
			var radius = 0.22 if jack else 0.16
			cyl(arm,Vector3(0,0.14,0),radius,0.34,EDGE)
			for y in [0.04,0.26]:
				cyl(arm,Vector3(0,y,0),radius+0.02,0.07,paint)
			var rod = pivot(arm,Vector3(0,0.30,0))
			cyl(rod,Vector3(0,0.5,0),radius*0.56,1,STEEL)
			rod.scale.y = 0.06
			rig.set_meta("actuator",rod)
			var foot = pivot(arm,Vector3(0,0.36,0))
			if jack:
				box(foot,Vector3.ZERO,Vector3(0.55,0.09,0.38),paint)
				for x in [-0.18,0.0,0.18]:
					box(foot,Vector3(x,0.06,0),Vector3(0.105,0.045,0.36),RUBBER)
			else:
				cyl(foot,Vector3.ZERO,0.24,0.09,paint)
				cyl(foot,Vector3(0,0.055,0),0.2,0.04,RUBBER)
			rig.set_meta("foot",foot)

func systems(bot,hull,b):
	var height = 1.47 if b.frame!=F.SHELL else 1.83
	if b.power==5:
		for j in 4:
			cyl(hull,Vector3(-0.39+j*0.26,height,-0.69),0.099,0.38,EDGE)
			cyl(hull,Vector3(-0.39+j*0.26,height+0.19,-0.69),0.064,0.024,RUBBER)
	if b.sources>1:
		for j in mini(5,b.sources-1):
			box(hull,Vector3(0,height+0.055*j,-1.01),Vector3(0.94,0.044,0.18),STEEL)
	for i in [-1,1]:
		var units = b.air if i<0 else b.hydraulics
		var color = "44bbdf" if i<0 else "ff6531"
		for j in mini(3,units):
			var tank = pivot(hull,Vector3(i*0.89,height-0.16+j*0.26,-0.55))
			bot.get_meta("tanks")[0 if i<0 else 1].append(tank)
			cyl(tank,Vector3.ZERO,0.125,0.89,color,Z)
			for sign_z in [-1,1]:
				cyl(tank,Vector3(0,0,sign_z*0.35),0.145,0.075,EDGE,Z)
				cyl(tank,Vector3(0,0,sign_z*0.46),0.076,0.11,STEEL,Z)

func mount_weapon(bot,arm,w:int,paint,trim):
	var rotor = pivot(arm,Vector3(0,0.04,0.62))
	match w:
		0:
			for i in [-1,1]:
				box(arm,Vector3(i*0.135,0.0,0.28),Vector3(0.105,0.16,0.89),DARK,Vector3(-0.13,0,0))
				cyl(arm,Vector3(i*0.2,0.04,0.62),0.125,0.08,paint,X,8)
				cyl(arm,Vector3(i*0.25,0.04,0.62),0.064,0.03,EDGE,X,6)
			cyl(rotor,Vector3.ZERO,0.611,0.083,STEEL,X,48)
			cyl(rotor,Vector3.ZERO,0.51,0.09,EDGE,X,48)
			cyl(rotor,Vector3.ZERO,0.44,0.10,STEEL,X,48)
			for j in 20:
				var a = j*TAU/20
				box(rotor,Vector3(0,cos(a),sin(a))*0.62,Vector3(0.093,0.147,0.108),STEEL,Vector3(a+0.59,0,0))
				if j%2 == 0:
					cyl(rotor,Vector3(0,cos(a),sin(a))*0.35,0.068,0.115,DARK,X,10)
		1:
			rotor.position = Vector3(0,0.38,-0.31)
			box(rotor,Vector3(0,0,0.65),Vector3(0.21,0.22,1.48),EDGE)
			box(rotor,Vector3(0,0,1.35),Vector3(0.66,0.84,0.57),DARK)
			box(rotor,Vector3(0,0,1.35),Vector3(0.68,0.29,0.59),paint)
			box(rotor,Vector3(0,-0.42,1.35),Vector3(0.72,0.09,0.63),STEEL)
		2:
			box(arm,Vector3(0,0,0.35),Vector3(0.34,0.23,0.85),EDGE)
			rotor.position.y = -0.3
			cyl(rotor,Vector3.ZERO,0.15,0.84,trim)
			box(rotor,Vector3.ZERO,Vector3(2.36,0.14,0.37),STEEL)
			for i in [-1,1]:
				box(rotor,Vector3(i,0,0),Vector3(0.27,0.19,0.48),paint)
		3:
			cyl(arm,Vector3(0,0,0.38),0.24,1.05,EDGE,Z)
			for j in 5:
				cyl(arm,Vector3(0,0,0.28+0.12*j),0.264,0.057,trim,Z)
			cyl(arm,Vector3(0,0,0.93),0.18,0.06,"ff5011",Z,16,2)
		_:
			weapon_model(bot,arm,rotor,w,paint,trim)
	bot.set_meta("rotor",rotor)

func toothed_disk(root,r:float,paint,teeth:int):
	cyl(root,Vector3.ZERO,r,0.16,STEEL,X,40)
	cyl(root,Vector3.ZERO,0.86*r,0.175,EDGE,X,40)
	cyl(root,Vector3.ZERO,0.56*r,0.19,paint,X)
	cyl(root,Vector3.ZERO,0.29*r,0.25,DARK,X,8)
	for j in teeth:
		var a = j*TAU/teeth
		var radial = Vector3(0,cos(a),sin(a))
		box(root,radial*r,Vector3(0.21,r*0.24,r*0.32),STEEL,Vector3(a-0.42,0,0))
		cyl(root,radial*r*0.72,r*0.091,0.18,RUBBER,X,10)

func weapon_model(bot,arm,rotor,w:int,paint:String,trim:String):
	match w:
		W.DISK,W.DRUM,W.EGG:
			var width = 0.54 if w==W.DISK else 1.83
			rotor.position = Vector3(0,-0.015,0.74) if w==W.DISK else Vector3(0,-0.23,0.81)
			for i in [-1,1]:
				var support = pivot(arm,Vector3(i*width/2,rotor.position.y,rotor.position.z))
				box(support,Vector3(0,0.09,-0.51),Vector3(0.146,0.225,1.12),trim,Vector3(0.18,0,0))
				cyl(support,Vector3.ZERO,0.173,0.19,paint,X,12)
				cyl(support,Vector3.ZERO,0.083,0.23,STEEL,X,6)
			cyl(rotor,Vector3.ZERO,0.091,width,STEEL,X)
			if w==W.DISK:
				toothed_disk(rotor,0.635,paint,6)
			elif w==W.DRUM:
				cyl(rotor,Vector3.ZERO,0.37,1.55,EDGE,X)
				for j in 9:
					cyl(rotor,Vector3(-0.72+j*0.18,0,0),0.381,0.054,trim,X)
				for j in 4:
					var blade = pivot(rotor,Vector3.ZERO,Vector3(j*PI/2,0,0))
					for k in 3:
						box(blade,Vector3(k*0.52-0.52,0.403,0),Vector3(0.43,0.13,0.15),STEEL if k==1 else paint)
			else:
				for i in [-1,1]:
					box(rotor,Vector3(i*0.71,0,0),Vector3(0.16,0.83,0.22),EDGE)
					box(rotor,Vector3(0,i*0.34,0),Vector3(1.58,0.17,0.22),paint)
					box(rotor,Vector3(0,i*0.418,i*0.075),Vector3(1.62,0.054,0.11),STEEL)
				rotor.rotation.x = 0.47
		W.UNDER,W.PLATTER,W.MID,W.OVER:
			var high = w==W.OVER
			rotor.position = Vector3(0,1.22,-1.21) if high else Vector3(0,-0.565 if w==W.UNDER else -0.04,0.91)
			if high:
				cyl(arm,Vector3(0,0.65,-1.21),0.24,1.1,EDGE)
			else:
				box(arm,Vector3(0,0.075,0.36),Vector3(0.32,0.21,1.13),EDGE)
				cyl(arm,Vector3(0,-0.22,0.91),0.135,0.74,trim)
			cyl(rotor,Vector3.ZERO,0.23,0.30,paint,Vector3.ZERO,12)
			cyl(rotor,Vector3.ZERO,0.115,0.33,STEEL,Vector3.ZERO,8)
			if w==W.MID or high:
				var reach = 2.46 if high else 1.47
				box(rotor,Vector3.ZERO,Vector3(2*reach,0.16,0.31),trim)
				for i in [-1,1]:
					box(rotor,Vector3(i*reach*0.71,0,0),Vector3(reach*0.48,0.18,0.325),paint)
					box(rotor,Vector3(i*reach,0,i*0.084),Vector3(0.26,0.22,0.49),STEEL)
				rotor.rotation.y = 0.32
			else:
				cyl(rotor,Vector3.ZERO,0.94,0.12,EDGE,Vector3.ZERO,48)
				ring(rotor,Vector3(0,0.06,0),0.78,0.03,paint)
				for j in 8:
					var blade = pivot(rotor,Vector3.ZERO,Vector3(0,j*PI/4,0))
					cyl(blade,Vector3(0,0,0.54),0.14,0.14,RUBBER,Vector3.ZERO,12)
					box(blade,Vector3(0,0,0.96),Vector3(0.31,0.157,0.21),STEEL,Vector3(0,0.36,0))
		W.AIR,W.HYDRAULIC,W.LIFT:
			var front = w==W.HYDRAULIC
			rotor.position = Vector3(0,-0.55,0.99) if front else Vector3(0,-0.075,-0.19)
			rotor.rotation.x = 0.37
			cyl(rotor,Vector3.ZERO,0.144,1.67,EDGE,X)
			for i in [-1,1]:
				cyl(rotor,Vector3(i*0.83,0,0),0.109,0.08,paint,X,8)
				if w==W.LIFT:
					for h in [0,0.23]:
						var link = pivot(rotor,Vector3(0.67*i,h,0))
						box(link,Vector3(0,0,0.78),Vector3(0.16,0.118,1.61),paint if h==0 else EDGE)
					var fork = pivot(rotor,Vector3(i*0.67,0,1.53))
					bot.get_meta("links").append(fork)
					box(fork,Vector3(0,0,0.26),Vector3(0.22,0.117,0.74),STEEL)
					box(fork,Vector3(0,0.13,0),Vector3(0.18,0.34,0.14),EDGE)
				else:
					var piston = pivot(arm,Vector3(i*0.78,-0.31,0.23),Vector3(1.26,0,0))
					cyl(piston,Vector3.ZERO,0.124,0.69,EDGE)
					cyl(piston,Vector3(0,0.46,0),0.071,0.41,STEEL)
			if w!=W.LIFT:
				var d = -1 if front else 1
				box(rotor,Vector3(0,0,d*0.72),Vector3(1.36,0.16,1.5),paint)
				box(rotor,Vector3(0,0,d*1.39),Vector3(1.46,0.185,0.18),STEEL)
				for j in 4:
					box(rotor,Vector3(0,0.086,d*(0.3+j*0.25)),Vector3(0.91,0.023,0.108),trim,Vector3(0,0.27,0))
		W.HAMMER_SAW,W.AXE,W.CLAMP:
			rotor.position = Vector3(0,0.53,-0.55)
			rotor.rotation.x = -0.49
			cyl(rotor,Vector3.ZERO,0.23,0.77,trim,X)
			for i in [-1,1]:
				box(rotor,Vector3(i*0.21,0,0.94),Vector3(0.118,0.18,2.08),paint)
				cyl(rotor,Vector3(i*0.41,0,0),0.14,0.12,STEEL,X,8)
			if w==W.HAMMER_SAW:
				var blade = pivot(rotor,Vector3(0,0,1.91))
				bot.set_meta("saw",blade)
				toothed_disk(blade,0.53,paint,12)
			elif w==W.AXE:
				box(rotor,Vector3(0,0,1.95),Vector3(0.36,0.62,0.29),EDGE)
				for j in 4:
					box(rotor,Vector3(0,-0.26-j*0.09,1.97),Vector3(0.31-j*0.079,0.091,0.45+j*0.11),STEEL)
			else:
				box(rotor,Vector3(0,0,1.89),Vector3(1.48,0.17,0.29),EDGE)
				for j in 5:
					box(rotor,Vector3(j*0.31-0.62,-0.21,1.91),Vector3(0.129,0.31,0.18),STEEL)
				for i in [-1,1]:
					box(arm,Vector3(i*0.68,-0.52,0.81),Vector3(0.21,0.13,1.76),EDGE,Vector3(0.12,0,0))
		W.GRAB,W.CRUSH:
			box(arm,Vector3.ZERO,Vector3(2.2,0.36,0.44),EDGE)
			for i in [-1,1]:
				var jaw = pivot(rotor,Vector3(i*0.94,0,-0.53))
				bot.get_meta("jaws").append(jaw)
				cyl(jaw,Vector3.ZERO,0.23,0.51,trim,Vector3.ZERO,12)
				cyl(jaw,Vector3.ZERO,0.14,0.54,STEEL,Vector3.ZERO,6)
				box(jaw,Vector3(0,0,0.68),Vector3(0.245,0.41,1.47),paint)
				box(jaw,Vector3(-i*0.24,0,1.46),Vector3(0.82,0.4,0.27),EDGE,Vector3(0,i*0.44,0))
				if w==W.CRUSH:
					for j in 4:
						box(jaw,Vector3(-i*(0.56+0.08*j),0,1.54),Vector3(0.092,0.41-j*0.088,0.32-j*0.07),STEEL)
				else:
					for j in 5:
						box(jaw,Vector3(-i*0.16,0,0.37+0.22*j),Vector3(0.18,0.43,0.127),RUBBER)
				jaw.rotation.y = i*0.19
