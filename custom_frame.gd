extends "res://chassis.gd"

const S = Parts.Structure

# Split long edges in matching halves on both faces so a local dent can
# bend the deck without leaving a crack at a triangle boundary.
func triangle(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,depth:=0):
	var ab = a.distance_squared_to(b)
	var bc = b.distance_squared_to(c)
	var ca = c.distance_squared_to(a)
	if depth<8 and maxf(ab,maxf(bc,ca))>0.115:
		if bc>=ab and bc>=ca:
			var mid = (b+c)*0.5
			triangle(surface,b,mid,a,depth+1)
			triangle(surface,mid,c,a,depth+1)
		elif ca>=ab:
			var mid = (c+a)*0.5
			triangle(surface,c,mid,b,depth+1)
			triangle(surface,mid,a,b,depth+1)
		else:
			var mid = (a+b)*0.5
			triangle(surface,a,mid,c,depth+1)
			triangle(surface,mid,b,c,depth+1)
		return
	var normal = (c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		surface.set_normal(normal)
		surface.add_vertex(v)

func extrusion(cell:Dictionary,d:Dictionary,layer:int,thickness:float) -> ArrayMesh:
	var lower = []
	var upper = []
	for p in cell.poly:
		var top = S.top(d,p.y)
		var q = Vector3(p.x*S.STEP,0,p.y*S.STEP)
		lower.append(q+Vector3.UP*[0.23,0.31,top+0.007][layer])
		upper.append(q+Vector3.UP*[0.31,top,top+thickness][layer])
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0,cell.indices.size(),3):
		var a = cell.indices[k]
		var b = cell.indices[k+1]
		var c = cell.indices[k+2]
		triangle(st,upper[a],upper[b],upper[c])
		triangle(st,lower[c],lower[b],lower[a])
	for i in lower.size():
		var j = (i+1)%lower.size()
		triangle(st,lower[i],lower[j],upper[j])
		triangle(st,lower[i],upper[j],upper[i])
	return st.commit()

func custom_frame(bot,hull,b):
	var d = b.custom
	var design = S.analyze(b,Parts.options)
	var sections = [pivot(hull,Vector3.ZERO)]
	var pivots = []
	var covers = []
	var braces = []
	var patches = [[],[]]
	var shells = [[],[]]
	for j in d.joints:
		var hinge = pivot(sections.back(),Vector3(0,0.39,j[0]*S.STEP))
		pivots.append(hinge)
		sections.append(pivot(hinge,-hinge.position))
		cyl(hinge,Vector3.ZERO,0.14,0.98,STEEL,X,12)
		for i in [-1,1]:
			cyl(hinge,Vector3(i*0.45,0,0),0.17,0.17,ACCENT,X,12)
	for side in 2:
		var plate = pivot(hull,Vector3.ZERO)
		bot.get_meta("plates").append(plate)
		for section in sections:
			patches[side].append(pivot(plate,Vector3.ZERO))
			var shell = pivot(section,Vector3.ZERO)
			shells[side].append(shell)
			covers.append(shell)
	for cell in design.cells:
		var skin = design.skins[cell.side]
		var zone = cell.zone
		var thickness = 0.025+0.026*skin.t
		mesh(sections[zone],extrusion(cell,d,0,0),Vector3.ZERO,EDGE,Vector3.ZERO,0)
		mesh(shells[cell.side][zone],extrusion(cell,d,1,0),Vector3.ZERO,BODY_PAINT,Vector3.ZERO,0)
		if b.armor!=Parts.EMPTY.armor:
			mesh(patches[cell.side][zone],extrusion(cell,d,2,thickness),Vector3.ZERO,BODY_PAINT,Vector3.ZERO,0)
		# Exposed edges and the hinge seams remain visible through the paint.
		for i in cell.poly.size():
			var a = cell.poly[i]
			var q = cell.poly[(i+1)%cell.poly.size()]
			var mid = (a+q)/2.0
			var v = (q-a).normalized()
			if S.inside(d,mid+v.orthogonal()*0.05) and S.inside(d,mid-v.orthogonal()*0.05) and not d.joints.any(func(j): return is_equal_approx(mid.y,j[0])):
				continue
			var rot = Vector3(0,-v.angle(),atan2(S.top(d,q.y)-S.top(d,a.y),a.distance_to(q)*S.STEP))
			var pos = Vector3(mid.x*S.STEP,S.top(d,mid.y),mid.y*S.STEP)
			var size = Vector3(a.distance_to(q)*S.STEP,0.052,0.05)
			box(shells[cell.side][zone],pos-Vector3.UP*0.055,size,Parts.MATERIALS[b.base][6],rot)
			if b.armor!=Parts.EMPTY.armor:
				box(patches[cell.side][zone],pos+Vector3.UP*thickness,size,Parts.MATERIALS[skin.id][6],rot)
	for beam in d.braces:
		var a = S.point(beam)
		var q = Vector2(beam[2],beam[3])
		var mid = (a+q)*0.5
		var pos = Vector3(mid.x*S.STEP,S.top(d,mid.y)+0.19,mid.y*S.STEP)
		var length = a.distance_to(q)*S.STEP
		var brace = pivot(sections[S.segment(d,a.y)],pos,Vector3(0,-(q-a).angle(),atan2(S.top(d,q.y)-S.top(d,a.y),length)))
		box(brace,Vector3.ZERO,Vector3(length,0.086,0.12),ACCENT)
		for side in [-1,1]:
			cyl(brace,Vector3(side*(length/2-0.05),0.04,0),0.042,0.04,STEEL,Vector3.ZERO,6)
		braces.append(brace)
	for item in S.hardware(b):
		var parent = sections[S.segment(d,item.p.y)]
		var pos = Vector3(item.p.x*S.STEP,0.51,item.p.y*S.STEP)
		match item.kind:
			0:
				if b.drive!=Parts.EMPTY.drive:
					var side = -1 if item.index<2 else 1
					pos.y = 0.38 if b.drive==3 else 0.48
					cyl(parent,pos-Vector3.RIGHT*side*0.18,0.105,0.46,STEEL,X,12)
					bot.get_meta("wheels").append(tire(parent,pos,side,b.drive,BODY_PAINT))
			1:
				cyl(parent,pos,0.19,0.38,EDGE,X,12)
				cyl(parent,pos,0.20,0.16,"c87736",X,12)
			2:
				box(parent,pos,Vector3(0.49,0.32,0.44),DARK)
				for k in 3:
					box(parent,pos+Vector3(k*0.13-0.13,0.17,0),Vector3(0.047,0.035,0.32),"69d494")
			3,4:
				var tank = pivot(parent,pos)
				bot.get_meta("tanks")[item.kind-3].append(tank)
				cyl(tank,Vector3.ZERO,0.16,0.48,"44bbdf" if item.kind==3 else "ff6531",Z)
				cyl(tank,Vector3.ZERO,0.17,0.08,STEEL,Z)
	bot.set_meta("sections",sections)
	bot.set_meta("hinges",pivots)
	bot.set_meta("patches",patches)
	bot.set_meta("braces",braces)
	bot.set_meta("shells",shells)
	bot.set_meta("covers",covers)

func articulate(node:Node3D,angles:Array):
	var sections = node.get_meta("sections")
	for i in angles.size():
		node.get_meta("hinges")[i].rotation.x = angles[i]
		var local = node.get_meta("hull").global_transform.affine_inverse()*sections[i+1].global_transform
		for side in 2:
			var patch = node.get_meta("patches")[side][i+1]
			if is_instance_valid(node.get_meta("plates")[side]):
				patch.transform = local
				patch.visible = sections[i+1].is_visible_in_tree()
