extends RefCounted

# Coordinates are integral drawing-grid units. +Z is forward, -X is right.
const STEP = 0.125
const EMPTY_DRIVE = 4
const KEYS = ["outline","cuts","braces","joints","slots","skins"]
const WIDTHS = [2,4,4,3,4,2]
const LIMITS = [24,6,8,2,40,2]
const MODES = ["Follower","Lifter","Striker"]

static func blank() -> Dictionary:
	return {"name":"Mk I","outline":[[-10,-11],[10,-11],[10,11],[-10,11]],
		"cuts":[],"braces":[],"joints":[],"slots":[],"skins":[[-1,0],[-1,0]],"height":8,"slope":0}

static func point(pair:Array) -> Vector2:
	return Vector2(pair[0],pair[1])

static func polygon(d:Dictionary) -> PackedVector2Array:
	var p = PackedVector2Array()
	for v in d.outline:
		p.append(point(v))
	return p

static func integer(v,lo:int,hi:int) -> bool:
	return (v is int or v is float) and is_finite(v) and v>=lo and v<=hi and int(v)==v

# Reconstruct known fields only. Used for Workshop files, network and saves.
static func decode(raw) -> Dictionary:
	if not raw is Dictionary or not raw.get("name") is String or raw.name.length()>20 or raw.name.strip_edges()=="" or raw.name!=raw.name.strip_escapes():
		return {}
	if not integer(raw.get("height"),5,12) or not integer(raw.get("slope"),0,8):
		return {}
	var d = {"name":raw.name,"height":int(raw.height),"slope":int(raw.slope)}
	for k in KEYS.size():
		var key = KEYS[k]
		if not raw.get(key) is Array or raw[key].size()>LIMITS[k]:
			return {}
		d[key] = []
		for row in raw[key]:
			if not row is Array or row.size()!=WIDTHS[k]:
				return {}
			var line = []
			for value in row:
				if not integer(value,-40,40):
					return {}
				line.append(int(value))
			d[key].append(line)
	return d if problem(d)=="" else {}

static func bounds(d:Dictionary) -> Rect2:
	var box = Rect2(point(d.outline[0]),Vector2.ZERO)
	for v in d.outline:
		box = box.expand(point(v))
	return box

static func inside(d:Dictionary,p:Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(p,polygon(d)):
		return false
	for cut in d.cuts:
		if p.x>cut[0] and p.x<cut[2] and p.y>cut[1] and p.y<cut[3]:
			return false
	return true

static func rect_poly(x0,y0,x1,y1) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0,y0),Vector2(x1,y0),Vector2(x1,y1),Vector2(x0,y1)])

static func problem(d:Dictionary) -> String:
	if d.outline.size()<3:
		return "Draw at least three corners."
	var p = polygon(d)
	var n = p.size()
	for i in n:
		if (absf(p[i].x)>12 or absf(p[i].y)>12):
			return "Keep the outline on the grid."
		var a = p[i]
		var b = p[(i+1)%n]
		if a.distance_to(b)<1:
			return "Separate adjacent corners."
		for j in n:
			if j==i or j==(i+1)%n:
				continue
			if Geometry2D.get_closest_point_to_segment(p[j],a,b).distance_to(p[j])<0.01:
				return "The outline touches itself."
			if (j+1)%n!=i and Geometry2D.segment_intersects_segment(a,b,p[j],p[(j+1)%n])!=null:
				return "Edges cannot cross."
	if Geometry2D.triangulate_polygon(p).is_empty():
		return "Invalid outline."
	var box = bounds(d)
	if box.size.x<9 or box.size.y<10 or box.position.x> -3 or box.end.x<3 or box.position.y> -2 or box.end.y<2:
		return "Make a wider, longer body across the centerline."
	var outer = p
	var taken = []
	for cut in d.cuts:
		var r = Rect2(point(cut),Vector2(cut[2],cut[3])-point(cut))
		if r.position.x< -12 or r.position.y< -12 or r.end.x>12 or r.end.y>12 or not r.has_area():
			return "Draw an opening with width and length."
		for other in taken:
			if r.intersects(other,true):
				return "Separate the openings."
		taken.append(r)
		var hole = rect_poly(cut[0],cut[1],cut[2],cut[3])
		if Geometry2D.intersect_polygons(outer,hole).is_empty():
			return "An opening must touch the body."
		var remaining = Geometry2D.clip_polygons(outer,hole)
		var solids = 0
		for item in remaining:
			if not Geometry2D.is_polygon_clockwise(item):
				outer = item
				solids += 1
		if solids!=1:
			return "That cut splits the body."
	if not inside(d,Vector2.ZERO):
		return "Keep the center of the drive body solid."
	if d.skins.size()!=2:
		return "Both panel settings are required."
	for skin in d.skins:
		if skin[0]< -1 or skin[0]>4 or skin[1]<0 or skin[1]>5:
			return "Invalid panel settings."
	var last = 0
	for j in d.joints:
		if j[0]<last+2 or j[0]>box.end.y-2 or j[1]<0 or j[1]>=MODES.size() or j[2]<5 or j[2]>40:
			return "Keep hinges two cells apart, ahead of center and away from the nose."
		for x in range(-3,4):
			if not inside(d,Vector2(x,j[0])):
				return "Leave a solid strip for the hinge."
		last = j[0]
	for beam in d.braces:
		var a = point(beam)
		var b = Vector2(beam[2],beam[3])
		if a.distance_to(b)<2 or segment(d,a.y)!=segment(d,b.y):
			return "Braces span at least two cells within one section."
		for t in 65:
			if not inside(d,a.lerp(b,t/64.0)):
				return "Braces must lie on solid material."
	var ids = []
	for row in d.slots:
		if row[0]<0 or row[0]>4 or row[1]<0 or row[1]>31 or abs(row[2])>12 or abs(row[3])>12 or [row[0],row[1]] in ids:
			return "Invalid component anchor."
		ids.append([row[0],row[1]])
	var areas = [0.0,0.0]
	for piece in pieces(d):
		areas[piece.side] += piece.area
	if minf(areas[0],areas[1])<36 or areas[0]+areas[1]<140:
		return "Leave more material on each side."
	return ""

static func segment(d:Dictionary,z:float) -> int:
	var index = 0
	for hinge in d.joints:
		if z>hinge[0]:
			index += 1
	return index

static func top(d:Dictionary,z:float) -> float:
	return 0.23+STEP*maxf(1.0,d.height-d.slope*clampf(z/bounds(d).end.y,0,1))

# Partition at cutout edges and hinges. No triangle bridges an opening.
static func pieces(d:Dictionary) -> Array:
	var xs = [-12,0,12]
	var zs = [-12,12]
	for cut in d.cuts:
		for k in [0,2]:
			if cut[k] not in xs:
				xs.append(cut[k])
	for hinge in d.joints:
		zs.append(hinge[0])
	if d.slope:
		zs.append(0)
		if d.slope>d.height-1:
			zs.append(bounds(d).end.y*(d.height-1)/d.slope)
	xs.sort()
	zs.sort()
	var hull = polygon(d)
	var result = []
	for i in xs.size()-1:
		var x = (xs[i]+xs[i+1])*0.5
		var edges = zs.duplicate()
		for cut in d.cuts:
			if x>cut[0] and x<cut[2]:
				for k in [1,3]:
					if cut[k] not in edges:
						edges.append(cut[k])
		edges.sort()
		for j in edges.size()-1:
			var z = (edges[j]+edges[j+1])*0.5
			var remove = false
			for cut in d.cuts:
				if x>cut[0] and x<cut[2] and z>cut[1] and z<cut[3]:
					remove = true
			if remove:
				continue
			var region = rect_poly(xs[i],edges[j],xs[i+1],edges[j+1])
			for poly in Geometry2D.intersect_polygons(hull,region):
				var tri = Geometry2D.triangulate_polygon(poly)
				var area = 0.0
				var center = Vector2.ZERO
				for k in range(0,tri.size(),3):
					var a = poly[tri[k]]
					var b = poly[tri[k+1]]
					var c = poly[tri[k+2]]
					var size = absf((b-a).cross(c-a))*0.5
					area += size
					center += (a+b+c)*size/3
				if area>0.001:
					result.append({"poly":poly,"indices":tri,"side":int(x>0),"zone":segment(d,z),"area":area,"center":center/area})
	return result

# Slots use stable kind/index pairs so adding a pack does not move a motor.
static func anchor(d:Dictionary,kind:int,i:int) -> Vector2:
	for row in d.slots:
		if row[0]==kind and row[1]==i:
			return Vector2(row[2],row[3])
	match kind:
		0: return Vector2(-11 if i<2 else 11,-6 if i%2==0 else 6)
		1: return Vector2(-6 if i==0 else 6,0)
		2: return Vector2([0,-5,5][i%3],-6+5*floori(i/3.0))
		3: return Vector2(-5+i%3*5,5-5*floori(i/3.0))
		_: return Vector2(5-i%3*5,5-5*floori(i/3.0))

static func put(d:Dictionary,kind:int,i:int,p:Vector2):
	for row in d.slots:
		if row[0]==kind and row[1]==i:
			row[2] = roundi(p.x)
			row[3] = roundi(p.y)
			return
	if d.slots.size()<40:
		d.slots.append([kind,i,roundi(p.x),roundi(p.y)])

static func mount(m:Dictionary) -> Vector2:
	return Vector2(-m.x,m.z)*0.12

static func hardware(b:Dictionary) -> Array:
	var items = []
	if not b.has("drive"):
		return items
	var driven = b.drive!=EMPTY_DRIVE
	var counts = [4 if driven else 0,2 if driven else 0,b.sources,b.air,b.hydraulics,b.weapons.size(),b.utilities.size()]
	for k in counts.size():
		for i in mini(32,counts[k]):
			var p = anchor(b.custom,k,i) if k<5 else mount((b.weapons if k==5 else b.utilities)[i])
			p = p.clamp(Vector2(-12,-12),Vector2(12,12))
			var ext = [Vector2(1.7,3.5),Vector2(1.6,2),Vector2(2,1.8),Vector2(1.4,2),Vector2(1.4,2),Vector2(1.35,1.35),Vector2(1.2,1.2)][k]
			var title = ["Wheel","Motor","Source","Air","Hydraulic","Weapon","Utility"][k]+" "+str(i+1)
			items.append({"kind":k,"index":i,"p":p,"ext":ext,"label":title})
	return items

static func clearance(b:Dictionary,conflicts:Array=[]) -> String:
	conflicts.clear()
	var d = b.custom
	if b.sources>32 or b.air>32 or b.hydraulics>32 or b.sources+b.air+b.hydraulics>34 or b.weapons.size()>32 or b.utilities.size()>32:
		return "Too many components for this deck."
	var placed = []
	for item in hardware(b):
		conflicts.assign([[item.kind,item.index]])
		var p:Vector2 = item.p
		var ext:Vector2 = item.ext
		if item.kind==0:
			var side = -1 if item.index<2 else 1
			if p.x*side<4 or not inside(d,p-Vector2(2*side,0)):
				return item.label+" needs an axle on the frame."
		elif item.kind<5:
			var foot = Rect2(p-ext,2*ext)
			var boundary = rect_poly(foot.position.x,foot.position.y,foot.end.x,foot.end.y)
			if not Geometry2D.clip_polygons(boundary,polygon(d)).is_empty():
				return item.label+" extends past the frame."
			for cut in d.cuts:
				if foot.intersects(Rect2(point(cut),Vector2(cut[2],cut[3])-point(cut))):
					return item.label+" overlaps an opening."
			for dx in [-1,0,1]:
				for dz in [-1,0,1]:
					var q = p+Vector2(dx,dz)*ext
					if not inside(d,q) or top(d,q.y)<0.76 or segment(d,q.y)!=segment(d,p.y):
						return item.label+" needs solid space within one section."
		else:
			if not inside(d,p) and not inside(d,p-p.normalized()*2.2):
				return item.label+" is off the frame."
			for cut in d.cuts:
				if p.x>cut[0] and p.x<cut[2] and p.y>cut[1] and p.y<cut[3]:
					return item.label+" sits in an opening."
		for other in placed:
			if (item.kind>=5)!=(other.kind>=5):
				continue
			var gap = (p-other.p).abs()-ext-other.ext
			if gap.x< -0.01 and gap.y< -0.01:
				conflicts.append([other.kind,other.index])
				return item.label+" overlaps "+other.label+"."
		placed.append(item)
	conflicts.clear()
	return ""

static func analyze(b:Dictionary,options:Dictionary) -> Dictionary:
	var d = b.custom
	var cells = pieces(d)
	var skins = []
	var mass = 0.0
	var moment = Vector2.ZERO
	var inertia = 0.0
	var volume = 0.0
	var area = 0.0
	var zones = [0.0,0.0,0.0]
	var base = options.base[b.base]
	for pair in d.skins:
		var id = b.armor if pair[0]<0 or b.armor==5 else pair[0]
		var t = pair[1] if pair[1]>0 else b.thickness
		skins.append({"id":id,"t":t,"mass":0.0,"hp":0,"area":0.0,"heat":options.armor[id][5]})
	for cell in cells:
		var skin = skins[cell.side]
		var v = cell.area*(top(d,cell.center.y)-0.23)
		volume += v
		area += cell.area
		skin.area += cell.area
		var frame_kg = (6+base[3]*1.6)*(cell.area+v)/880.0
		var plate_kg = options.armor[skin.id][3]*skin.t*0.7*cell.area/440.0
		skin.mass += plate_kg
		zones[cell.zone] += frame_kg
		var kg = frame_kg+plate_kg
		mass += kg
		moment += cell.center*STEP*kg
		# Integrate the second moment of each triangular lamina about the origin.
		var tri = cell.indices
		for k in range(0,tri.size(),3):
			var a = cell.poly[tri[k]]
			var q = cell.poly[tri[k+1]]
			var c = cell.poly[tri[k+2]]
			var r2 = a.length_squared()+q.length_squared()+c.length_squared()+a.dot(q)+a.dot(c)+q.dot(c)
			inertia += kg*absf((q-a).cross(c-a))*r2*STEP*STEP/(12*cell.area)
	for skin in skins:
		skin.hp = roundi(options.armor[skin.id][4]*skin.t*0.95*sqrt(skin.area/220))
	var points = []
	var watts = 0
	for beam in d.braces:
		var a = point(beam)
		var q = Vector2(beam[2],beam[3])
		var kg = a.distance_to(q)*base[3]*0.015
		points.append([(a+q)*0.5,kg])
		zones[segment(d,a.y)] += kg
	for joint in d.joints:
		points.append([Vector2(0,joint[0]),1.0 if joint[1]==0 else 2.5])
		if joint[1]:
			watts += 360
	for item in hardware(b):
		var kg = 0.0
		match item.kind:
			0: kg = options.drive[b.drive][3]*0.15
			1: kg = options.drive[b.drive][3]*0.2
			2: kg = options.power[b.power][3]
			3: kg = 3.5
			4: kg = 5.5
			5: kg = options.weapon[b.weapons[item.index].id][3]
			6: kg = options.tool[b.utilities[item.index].id][3]
		points.append([item.p,kg])
		if item.kind!=0:
			zones[segment(d,item.p.y)] += kg
	for entry in points:
		var pos = entry[0]*STEP
		mass += entry[1]
		moment += pos*entry[1]
		inertia += pos.length_squared()*entry[1]
	var com = moment/mass
	var yaw = maxf(0.38,inertia/mass-com.length_squared())
	var center = Vector2.ZERO
	for i in 4:
		center += anchor(d,0,i)*STEP*0.25
	var balance = clampf(1.0-(com-center).length()*0.30,0.55,1.0)
	return {"cells":cells,"area":area,"volume":volume,"skins":skins,"com":com,"yaw":yaw,
		"balance":balance,"zones":zones,"watts":watts,"mass":mass,
		"hp":roundi((47+base[4])*sqrt((area+volume)/880.0))}
