extends Control

# A stable nose-up schematic. Local -X is the robot's right side.
const Parts = preload("res://parts.gd")
const F = Parts.Frame
const OK = Color("62e4b4")
const WORN = Color("ffbc45")
const CRITICAL = Color("ff6155")
const DOWN = Color("acb3c4")
const FIRE = Color("ff7928")
const BG = Color("08121e")
const CENTER = Vector2(76,78)
var bot:Dictionary
var team:Color
var font:Font
var right_side:bool
var revision := -1
var clock := 0.0
var until := -1.0
var last:Dictionary
var health := []
var old_faults := []
var last_fire := false

static func tint(part:Dictionary) -> Color:
	if part.get("burn",0)>0:
		return FIRE
	if not part.working:
		return DOWN
	if part.hp<=part.max_hp*0.35:
		return CRITICAL
	return OK if part.hp>=part.max_hp else WORN

func sync(time:float):
	clock = time
	var burning:bool = bot.fire>0
	var changed:bool = revision!=bot.damage_revision or last_fire!=burning
	if changed:
		var worst := 0.0
		for i in bot.components.size():
			var part = bot.components[i]
			if revision<0:
				health.append(part.hp)
				old_faults.append(part.fault)
				continue
			var loss:float = (health[i]-part.hp)/part.max_hp
			if old_faults[i]!=part.fault and not part.working:
				loss += 2.0 if part.hp<=0 else 0.5
			if part.get("burn",0)>0 and not last_fire:
				loss += 3.0
			if loss>worst and loss>0.005:
				last = part
				worst = loss
				until = time+1.6
			health[i] = part.hp
			old_faults[i] = part.fault
		revision = bot.damage_revision
		last_fire = burning
	if changed or burning or until>=0:
		if time>until:
			until = -1.0
		queue_redraw()

func outline(points:PackedVector2Array,col:Color,width:=1.5):
	var path = points.duplicate()
	path.append(path[0])
	draw_polyline(path,col,width,true)

func cross_mark(p:Vector2,r:float):
	draw_circle(p,r+2,BG)
	for s in [-1,1]:
		var d = Vector2(1,s)*r*0.76
		draw_line(p-d,p+d,Color("ff796a"),2.2,true)

func alarm(part:Dictionary,p:Vector2,r:=5.0):
	if part.get("burn",0)>0:
		var glow = 0.5+0.5*sin(clock*13)
		draw_circle(p,10+3*glow,Color(FIRE,0.34))
		draw_colored_polygon(PackedVector2Array([p+Vector2(-6,3),p+Vector2(-3,-5),p+Vector2(-1,-2),p+Vector2(2,-10),p+Vector2(6,2),p+Vector2(3,7),p+Vector2(-3,7)]),Color("ff5720"))
		draw_circle(p+Vector2(0,3),3.3,Color("fff29c"))
	elif not part.working:
		cross_mark(p,r)
	if is_same(last,part) and until-clock>1.18:
		var progress = (clock-until+1.6)/0.42
		draw_arc(p,r+3+progress*11,0,TAU,28,Color(Color.WHITE,1-progress),1.7,true)

func chip(p:Vector2,half:Vector2,part:Dictionary,corner:=2.0):
	var c = tint(part)
	var x = half.x
	var y = half.y
	var pts = PackedVector2Array([p+Vector2(-x+corner,-y),p+Vector2(x-corner,-y),p+Vector2(x,-y+corner),p+Vector2(x,y-corner),p+Vector2(x-corner,y),p+Vector2(-x+corner,y),p+Vector2(-x,y-corner),p+Vector2(-x,-y+corner)])
	draw_colored_polygon(pts,BG)
	draw_colored_polygon(pts,Color(c,0.1 if c==OK else 0.38))
	outline(pts,c)
	if c==CRITICAL:
		for y0 in range(-int(y)+4,int(y)-2,6):
			draw_line(p+Vector2(-x+1,y0+2),p+Vector2(x-1,y0-2),Color(c,0.62),1.3,true)

func frame_shape(r:Vector2):
	var color = tint(bot.frame)
	if bot.s.body:
		var rotor = tint(bot.arms[0])
		draw_arc(CENTER,61,0,TAU,48,rotor,3,true)
		draw_arc(CENTER,56,0,TAU,48,color,1.4,true)
		for j in 12:
			var v = Vector2.UP.rotated(j*PI/6)
			draw_line(CENTER+v*59,CENTER+v*64,rotor,2.8,true)
		alarm(bot.arms[0],CENTER+Vector2(0,-60))
	else:
		var x = r.x
		var y = r.y
		var bevel = 14 if bot.build.frame==F.WEDGE else 6
		var pts = PackedVector2Array([CENTER+Vector2(-x+bevel,-y),CENTER+Vector2(x-bevel,-y),CENTER+Vector2(x,-y+bevel),CENTER+Vector2(x,y-6),CENTER+Vector2(x-6,y),CENTER+Vector2(-x+6,y),CENTER+Vector2(-x,y-6),CENTER+Vector2(-x,-y+bevel)])
		outline(pts,color,2.1)
		if bot.build.frame in [F.WEDGE,F.JOINT]:
			draw_line(CENTER+Vector2(-x,-y+17),CENTER+Vector2(x,-y+17),color,2.0)
		if bot.build.frame==F.JOINT:
			for sign_x in [-1,1]:
				draw_circle(CENTER+Vector2(x*sign_x,-y+17),3,color)
	for sign_x in [-1,1]:
		var brace = Vector2(sign_x*r.x*0.48,-r.y*0.64)
		draw_polyline(PackedVector2Array([CENTER+brace,CENTER+Vector2(sign_x*4,0),CENTER+Vector2(brace.x,-brace.y)]),Color(color,0.55),1.3,true)
	alarm(bot.frame,CENTER)

func drive(r:Vector2):
	for i in 4:
		var wheel = bot.wheels[i]
		var x = (r.x+10)*(1 if i<2 else -1)
		var p = CENTER+Vector2(x,r.y*0.6*(-1 if i%2 else 1))
		var tread = bot.build.drive==3
		var h = r.y*(0.55 if tread else 0.34)
		if bot.build.frame==F.INVERTIBLE:
			h += 3.0
		chip(p,Vector2(7.5,h),wheel)
		for j in 5:
			var q = p+Vector2(0,(j-2)*h*0.34)
			draw_line(q-Vector2(5,0),q+Vector2(5,0),tint(wheel),1.1)
		alarm(wheel,p)

func mount_marker(m:Dictionary,p:Vector2,utility:bool):
	var color = tint(m)
	var d = Vector2.UP.rotated(deg_to_rad(m.mount.yaw))
	var end = p+d*12
	draw_line(p,end,color,3,true)
	if utility:
		var diamond = PackedVector2Array([p+Vector2.UP*8,p+Vector2.RIGHT*8,p+Vector2.DOWN*8,p+Vector2.LEFT*8])
		draw_colored_polygon(diamond,BG)
		outline(diamond,color,2)
		draw_line(p-Vector2(3,0),p+Vector2(3,0),color,1.7)
		draw_line(p-Vector2(0,3),p+Vector2(0,3),color,1.7)
	else:
		draw_circle(p,7,BG)
		draw_arc(p,7,0,TAU,20,color,2,true)
		draw_circle(p,3,color)
	alarm(m,p)

static func mount_offset(m:Dictionary,r:Vector2) -> Vector2:
	# Mount coordinates already use screen-right +X, with +Z toward the nose.
	return Vector2(m.x,-m.z)*r*0.0092

func internals(r:Vector2):
	var packs:Array = bot.packs
	var width = (r.x*0.91)/maxi(1,packs.size())
	var warnings = []
	for i in packs.size():
		var pack = packs[i]
		var p = CENTER+Vector2((packs.size()*0.5-0.5-i)*width,r.y*0.52)
		chip(p,Vector2(maxf(1.0,width/2-1.3),10),pack,minf(2,width*0.15))
		if width>12 and pack.working:
			draw_colored_polygon(PackedVector2Array([p+Vector2(1,-7),p+Vector2(-5,1),p+Vector2(0,1),p+Vector2(-2,7),p+Vector2(5,-2),p+Vector2(0,-2)]),tint(pack))
		warnings.append([pack,p])
	for k in 2:
		var units:Array = bot.air_units if k==0 else bot.hyd_units
		for j in units.size():
			var p = CENTER+Vector2((1-2*k)*r.x*0.34,9-j*minf(12.0,26.0/units.size()))
			chip(p,Vector2(6,4.5),units[j])
			alarm(units[j],p,4)
	# Co-located mounts share a symbol. Show the worst condition on top.
	var markers = {}
	for part in bot.arms+bot.tools:
		if part.kind=="weapon" and Parts.integrated(part.id):
			continue
		var p = mount_offset(part.mount,r)
		var key = Vector2i((p/9.0).round())
		if not markers.has(key) or not part.working or (markers[key][0].working and part.hp/part.max_hp<markers[key][0].hp/markers[key][0].max_hp):
			markers[key] = [part,CENTER+p]
	for entry in markers.values():
		mount_marker(entry[0],entry[1],entry[0].kind=="utility")
	# Keep a fire visible even below a roof-mounted weapon.
	for pair in warnings:
		alarm(pair[0],pair[1])

func custom_shape():
	for cell in bot.s.design.cells:
		var pts = PackedVector2Array()
		for p in cell.poly:
			pts.append(CENTER-p*4.45)
		var cover = bot.panels[cell.side] if bot.panels else bot.frame
		if cell.zone>0 and bot.joints[cell.zone-1].hp<=0:
			cover = bot.joints[cell.zone-1]
		draw_colored_polygon(pts,Color(tint(cover),0.12))
		outline(pts,tint(cover),1.25)
	for part in bot.supports:
		draw_line(CENTER-part.a*35.6,CENTER-part.q*35.6,tint(part),2,true)
	for joint in bot.joints:
		chip(CENTER-joint.pos*35.6,Vector2(15,2),joint)
	for part in bot.wheels+bot.motors+bot.packs+bot.air_units+bot.hyd_units:
		var p = CENTER-part.pos*35.6
		chip(p,Vector2(6,13) if part.kind=="drive" else Vector2(7,6),part)
		alarm(part,p)
	for part in bot.arms+bot.tools:
		mount_marker(part,CENTER-part.pos*35.6,part.kind=="utility")
	alarm(bot.frame,CENTER)

func _draw():
	if not bot:
		return
	draw_rect(Rect2(1,2,150,150),Color("091621d9"))
	for j in range(16,150,15):
		draw_line(Vector2(1,j),Vector2(151,j),Color("1b3040"),0.7)
		draw_line(Vector2(j,2),Vector2(j,152),Color("1b3040"),0.7)
	for x in [-1,1]:
		for y in [-1,1]:
			var p = CENTER+Vector2(74*x,74*y)
			draw_polyline(PackedVector2Array([p-Vector2(0,10*y),p,p-Vector2(10*x,0)]),team,1.5,true)
	draw_colored_polygon(PackedVector2Array([Vector2(70,12),Vector2(76,5),Vector2(82,12)]),team)
	var r = Vector2(43*bot.s.width,50*bot.s.length) if not bot.s.body else Vector2(34,35)
	if bot.s.has("design"):
		custom_shape()
	else:
		frame_shape(r)
		for i in bot.panels.size():
			var panel = bot.panels[i]
			var q = CENTER+Vector2((1-2*i)*r.x*0.74,0)
			chip(q,Vector2(r.x*0.155,r.y*0.72),panel,3.0)
			alarm(panel,q)
		drive(r)
		internals(r)
	if bot.get("computer",{}):
		var cpu = CENTER-Vector2(0,9)
		chip(cpu,Vector2(8,7),bot.computer)
		alarm(bot.computer,cpu)
	if until>clock and not last.is_empty():
		var tag = last.title+"   "+(str(ceili(100*last.hp/last.max_hp))+"%" if last.working else "OFFLINE")
		var w = minf(335,font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+24)
		var x = 152-w if right_side else 0.0
		draw_rect(Rect2(x,163,w,29),Color("07101bf0"))
		draw_rect(Rect2(x,163,3,29),tint(last))
		draw_string(font,Vector2(x+11,183),tag,HORIZONTAL_ALIGNMENT_LEFT,w-14,15,tint(last))
