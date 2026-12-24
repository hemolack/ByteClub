extends Control

# Shared vector art for reward thumbnails, the placement board and the
# paint texture. The chassis origin maps to the center of a four-unit square.
const Parts = preload("res://parts.gd")
const BORDER = Color("0c131d")
var build:Dictionary
var mode := "surface"
var item := 0
var selected := 0
var font:Font
var dragging := false
signal changed
signal committed

func _draw():
	var look = build.look
	var ink = Color(look.ink)
	var center = size/2
	var width = minf(size.x,size.y)
	if mode=="decal":
		symbol(item,center,width*0.86,0.0,Color("ffcf59"),1)
		return
	if mode!="surface":
		draw_rect(Rect2(Vector2.ZERO,size),Color(Parts.body_color(build)))
	if mode=="pattern":
		pattern(item,ink,center,maxf(size.x,size.y)*0.75,0)
		return
	if look.pattern!=0:
		pattern(look.pattern,ink,center,width*look.scale*0.01,look.angle)
	for d in look.decals:
		symbol(d.id,center+Vector2(d.x,d.z)*width*0.004,width*d.size*0.0025,deg_to_rad(d.angle),Color(d.color),d.number)
	if mode=="board":
		draw_set_transform(Vector2.ZERO)
		var p = look.decals[selected]
		draw_rect(Rect2(center-Vector2.ONE*width*0.4,Vector2.ONE*width*0.8),Color.WHITE,false,1.0)
		draw_arc(center+Vector2(p.x,p.z)*width*0.004,width*p.size*0.00165+3,0,TAU,48,Color.WHITE,1.6,true)

func pattern(id:int,ink:Color,center:Vector2,scale_px:float,angle:int):
	var unit = scale_px/12.0
	draw_set_transform(center,deg_to_rad(angle),Vector2.ONE*unit)
	var n = ceili(size.length()/unit/2)+3
	if id>=8:
		design(id,ink,n)
		return
	match id:
		1:
			for k in range(-n*2,n*2,2):
				draw_line(Vector2(k-n,n),Vector2(k+n,-n),ink,0.61,true)
		2:
			for y in range(-n,n):
				for x in range(-n,n):
					if (x+y)%2==0:
						draw_rect(Rect2(x,y,1.005,1.005),ink)
		3:
			for y in range(-n,n):
				for x in range(-n,n):
					var c = Vector2(1.74*x+0.87*(y&1),1.5*y)
					var pts = PackedVector2Array()
					for j in 7:
						pts.append(c+Vector2.UP.rotated(j*PI/3)*0.96)
					draw_polyline(pts,ink,0.105,true)
		4:
			for k in range(-n*2,n*2,3):
				draw_polyline(PackedVector2Array([Vector2(-n,k-n*0.58),Vector2(0,k),Vector2(n,k-n*0.58)]),ink,0.9,true)
				draw_polyline(PackedVector2Array([Vector2(-n,k+0.86-n*0.58),Vector2(0,k+0.86),Vector2(n,k+0.86-n*0.58)]),ink,0.15,true)
		5:
			for y in range(-n,n):
				for x in range(-n,n):
					var v = Vector2(x*2+y%2,y*1.5)
					var t = sin(x*427+y*17)
					poly([v,v+Vector2(2,0),v+Vector2(0.5+t*1.4,1.55)],ink if t>0 else Color(ink,0.5))
		6:
			for i in range(-n,n):
				var x = i*1.1
				var y = 2*sin(i*1.8)
				for k in [-1,1]:
					var tip = Vector2(x+0.7*k,y+1.1*k)
					draw_polyline(PackedVector2Array([Vector2(x,k*n),Vector2(x,y+2*k),tip]),ink,0.12,true)
					draw_arc(tip,0.23,0,TAU,16,ink,0.12,true)
		7:
			for k in range(-n,n):
				for sign_x in [-1,1]:
					var y = k*1.38
					var p = Vector2(sign_x*n,y)
					var tip = Vector2(sign_x*(1.1+sin(k*5.4)),y+sin(k*1.76))
					poly([p,tip+Vector2(sign_x*2,-0.34),tip,tip+Vector2(sign_x*3,0.63),p+Vector2(0,1.25)],ink)

# Coordinates are in pattern units so the same geometry works on the
# thumbnail, placement board and the chassis texture at any rotation.
func design(id:int,ink:Color,n:int):
	var faint = Color(ink,0.45)
	match id:
		8:
			for side in [-1,1]:
				draw_rect(Rect2(side*0.65-0.48,-n,0.96,2*n),ink)
				draw_rect(Rect2(side*1.43-0.08,-n,0.16,2*n),ink)
		17,33:
			for r in range(1,n):
				if id==17:
					draw_arc(Vector2.ZERO,r,0,TAU,96,ink,0.45+0.31*sin(r*1.24),false)
				else:
					for side in [-1,1]:
						draw_arc(Vector2(side*2,0),r,0,TAU,80,ink,0.16,false)
		19,27,51:
			for j in 24:
				var dir = Vector2.UP.rotated(j*TAU/24)
				if id==19:
					draw_line(dir*0.8,dir*n,ink,0.18,false)
				elif id==27:
					poly([Vector2.ZERO,dir*n,dir.rotated(PI/24)*n],ink)
				else:
					var length = n if j%2==0 else 3+sin(17*j)
					poly([dir.rotated(-0.23)*1.1,dir*length,dir.rotated(0.23)*1.1],ink)
			if id!=27:
				draw_arc(Vector2.ZERO,1,0,TAU,36,ink,0.3,false)
		30:
			for j in range(-2*n,2*n):
				draw_rect(Rect2(j*0.5,-n,0.24+0.18*cos(j*21),2*n),ink)
		34,35:
			for j in range(-2*n,2*n,2):
				for sign_x in [-1,1]:
					var dx = n*sign_x*(1.0 if id==34 else 0.58)
					draw_line(Vector2(j-dx,-n),Vector2(j+dx,n),ink,0.24 if id==34 else 0.11,false)
			if id==35:
				for j in range(-n,n):
					draw_line(Vector2(-n,j*1.724),Vector2(n,j*1.724),ink,0.11,false)
		46:
			for j in 6:
				var points = PackedVector2Array()
				for k in 97:
					var a = TAU*k/96
					points.append(Vector2(2*cos(a),n*sin(a)).rotated(j*PI/6))
				draw_polyline(points,ink,0.12,false)
				draw_circle(points[4+j*8],0.42,ink)
		48:
			for arm in 8:
				var points = PackedVector2Array()
				for k in range(n*12):
					var r = k/12.0
					points.append(Vector2.RIGHT.rotated(arm*PI/4+r*0.74)*r)
				draw_polyline(points,ink,0.39,false)
		49:
			for side in [-1,1]:
				for i in range(-n,n):
					var base = Vector2(side*(2.8+0.6*cos(i*0.6)),i)
					for lean in [-1,1]:
						var v = Vector2(lean*0.85,-1.34)
						poly([base,base+v*0.45+Vector2(0.31,0),base+v,base+v*0.45-Vector2(0.31,0)],ink)
					draw_line(base,Vector2(side*(2.8+0.6*cos((i+1)*0.6)),i+1),ink,0.09,false)
		50:
			for y in range(-n,n,3):
				var line = PackedVector2Array()
				for x in range(-n*2,n*2):
					line.append(Vector2(x*0.5,y+sin(x*329+y*71)*0.83))
				draw_polyline(line,faint,0.57,false)
				draw_polyline(line,ink,0.18,false)
		_:
			var count = ceili(n*0.5)
			for row in range(-count,count+1):
				for col in range(-count,count+1):
					var c = Vector2(col*2,row*2)
					var odd = (row+col)&1
					var noise = sin(col*71.32+row*273.11)
					tile(id,c,odd,row,noise,ink,faint)

func tile(id:int,c:Vector2,odd:int,row:int,t:float,ink:Color,faint:Color):
	match id:
		9:
			draw_rect(Rect2(c+Vector2(-0.4,odd-0.5),Vector2(0.8,1.26)),ink)
		10:
			for j in 2:
				var p = c+Vector2(0,j)
				var v = Vector2(2,1-2*odd)
				draw_line(p+v*0.04+Vector2(0,odd),p+v*0.96+Vector2(0,odd),ink,0.64,false)
		11:
			for i in [-1,0,1]:
				var v = Vector2(0.93,0) if odd else Vector2(0,0.93)
				var p = c+v.orthogonal()*i*0.63
				draw_line(p-v,p+v,ink,0.38,false)
		12,41:
			for j in 2:
				var p = c+Vector2(j,j)
				for r in ([1.0] if id==12 else [0.32,0.65,1.0]):
					draw_arc(p,r,0,PI,16,ink,0.19 if id==12 else 0.12,false)
		13:
			for j in 2:
				var p = c+Vector2(0,j)
				draw_arc(p+Vector2(0.5,0),0.5,PI,TAU,12,ink,0.23,false)
				draw_arc(p+Vector2(1.5,0),0.5,0,PI,12,ink,0.23,false)
		14:
			draw_circle(c,0.29,ink)
			draw_arc(c,0.48,0,TAU,20,faint,0.12,false)
			draw_line(c+Vector2(0.56,0),c+Vector2(1.44,0),faint,0.08,false)
		15:
			var v = Vector2(0.83,0.83 if odd else -0.83)
			var u = v.orthogonal()*0.29
			poly([c-v,c-u,c+v,c+u],ink)
		16:
			for i in 2:
				for j in 2:
					var p = c+Vector2(i,j)
					draw_circle(p,0.29+0.19*sin(p.x+p.y*0.52),ink)
		18,40:
			for i in 4:
				var v = Vector2.UP.rotated(i*PI/2)
				if id==18:
					poly([c,c+v,c+v+v.orthogonal()],ink)
				else:
					draw_arc(c+v*0.55,0.42,i*PI/2-PI/2,i*PI/2+PI/2,16,ink,0.33,false)
		20:
			draw_arc(c,0.85,0,TAU,24,ink,0.16,false)
			draw_arc(c+Vector2.ONE,0.85,0,TAU,24,faint,0.22,false)
		21:
			for j in 2:
				draw_rect(Rect2(c+Vector2(j,j),Vector2(1.82,0.82)),ink)
		22,23:
			if id==22:
				if not (row&1):
					poly([c+Vector2(0,-2),c+Vector2.RIGHT,c+Vector2(0,2),c+Vector2.LEFT],ink)
			else:
				poly([c+Vector2.UP,c+Vector2.RIGHT,c+Vector2.DOWN,c+Vector2.LEFT],ink if odd else faint)
				for sign_x in [-1,1]:
					draw_line(c+Vector2(1,0),c+Vector2(1+2*sign_x,2),ink,0.12,false)
		24:
			draw_arc(c,0.56,0,TAU,24,ink,0.34,false)
			for i in 8:
				var v = Vector2.UP.rotated(i*PI/4+odd*PI/8)
				draw_line(c+v*0.62,c+v*0.96,ink,0.32,false)
		25:
			var p = c+Vector2(0,odd*0.7)
			for j in 2:
				draw_line(p+Vector2(-0.86,j),p+Vector2(0.86,j+0.47-odd*0.94),ink,0.55,false)
		26,47:
			var p = c+Vector2(t,cos(t*21))*0.72
			draw_circle(p,0.16+0.08*t,ink)
			if id==47:
				draw_line(c,p,ink,0.09,false)
				draw_line(p,c+Vector2(2,2*odd),ink,0.08,false)
			elif t>0.35:
				for v in [Vector2.RIGHT,Vector2.UP]:
					draw_line(p-v*0.48,p+v*0.48,ink,0.09,false)
		28:
			for j in 4:
				var v = sin(t*71+j*54)
				if v>0:
					draw_rect(Rect2(c+Vector2(j%2,j>>1),Vector2.ONE),ink if v>0.6 else faint)
		29,45:
			for i in 4:
				var v = Vector2.UP.rotated(i*PI/2)
				if id==29:
					draw_line(c,c+v*0.72,ink,0.32,false)
				else:
					var end = c+v*0.85
					poly([c,end+v.orthogonal()*0.55,end-v.orthogonal()*0.55],ink)
		31:
			for i in 3:
				for j in range(1+int(absf(sin(t+i))*4)):
					draw_rect(Rect2(c+Vector2(i*0.66,-j*0.39),Vector2(0.51,0.29)),ink)
		32:
			draw_polyline(PackedVector2Array([c,c+Vector2(0.5,0),c+Vector2(0.86,-1),c+Vector2(1.24,0.83),c+Vector2(1.5,0),c+Vector2(2,0)]),ink,0.15,false)
		36:
			for j in 4:
				draw_rect(Rect2(c+Vector2(t,j*0.5),Vector2(1.23+cos(j+t*8),0.13+0.22*absf(t))),ink if j%2 else faint)
		37:
			var offset = 0 if t>0 else 2
			var start = 0.0 if t>0 else PI/2
			draw_arc(c+Vector2(offset,0),1,start,start+PI/2,16,ink,0.31,false)
			draw_arc(c+Vector2(2-offset,2),1,start+PI,start+PI*1.5,16,ink,0.31,false)
		38:
			var p = c+Vector2(row&1,0)
			draw_circle(p+Vector2(0,0.3),0.48,ink)
			for i in 4:
				draw_circle(p+Vector2.UP.rotated(i*0.68-1.02)*0.8,0.19,ink)
		39:
			for i in 6:
				draw_circle(c+Vector2.UP.rotated(i*PI/3)*0.61,0.29,ink)
			draw_circle(c,0.18,ink)
		42:
			c.x += row&1
			poly([c+Vector2(0,-0.9),c+Vector2(0.65,-0.9),c+Vector2(0,-0.1),c+Vector2(0.48,-0.1),c+Vector2(-0.4,0.9),c+Vector2(-0.14,0.17),c+Vector2(-0.61,0.17)],ink)
		43:
			draw_polyline(PackedVector2Array([c,c+Vector2(1,-1),c+Vector2(2,0)]),ink,0.52,false)
		44:
			draw_polyline(PackedVector2Array([c,c+Vector2(0,-1),c+Vector2(1,-1),c+Vector2(1,0),c+Vector2(2,0)]),ink,0.36,false)

func poly(points:Array,color:Color):
	draw_colored_polygon(PackedVector2Array(points),color)

func symbol(id:int,center:Vector2,span:float,angle:float,ink:Color,number:int):
	draw_set_transform(center,angle,Vector2.ONE*span/100.0)
	var edge = BORDER if ink.get_luminance()>0.22 else Color("f1f5ff")
	if id>=8:
		Parts.Livery.BadgeArt.paint(self,id-8,ink,edge)
		return
	match id:
		0:
			var f = font if font else ThemeDB.fallback_font
			draw_string_outline(f,Vector2(-57,28),"%02d"%number,HORIZONTAL_ALIGNMENT_CENTER,114,78,10,edge)
			draw_string(f,Vector2(-57,28),"%02d"%number,HORIZONTAL_ALIGNMENT_CENTER,114,78,ink)
		1:
			var points = [Vector2(1,-46),Vector2(37,-46),Vector2(9,-9),Vector2(34,-9),Vector2(-24,48),Vector2(-9,8),Vector2(-34,8)]
			outlined(points,ink,edge)
		2:
			for i in 5:
				draw_circle(Vector2.ZERO,43-i*9,edge if i%2==0 else ink,true,-1,true)
			for i in 4:
				draw_line(Vector2.UP.rotated(i*PI/2)*17,Vector2.UP.rotated(i*PI/2)*50,ink,5,true)
		3:
			var pts = []
			for i in 10:
				pts.append(Vector2.UP.rotated(i*PI/5)*(47 if i%2==0 else 21))
			outlined(pts,ink,edge)
		4:
			draw_circle(Vector2(0,-9),38,edge,true,-1,true)
			draw_rect(Rect2(-25,5,50,38),edge)
			draw_circle(Vector2(0,-9),33,ink,true,-1,true)
			draw_rect(Rect2(-20,8,40,30),ink)
			for s in [-1,1]:
				draw_circle(Vector2(s*15,-3),10,edge,true,-1,true)
			poly([Vector2(0,3),Vector2(-5,14),Vector2(5,14)],edge)
			for j in [-1,0,1]:
				draw_rect(Rect2(j*11-2,24,4,15),edge)
		5:
			for s in [-1,1]:
				for j in 3:
					var p = Vector2(12*s,12*j-12)
					outlined([p,p+Vector2((37-j*6)*s,-16),p+Vector2((29-j*6)*s,-4),p+Vector2(0,9)],ink,edge)
			outlined([Vector2(0,-26),Vector2(13,0),Vector2(0,32),Vector2(-13,0)],ink,edge)
		6:
			outlined([Vector2(-44,-24),Vector2(-18,-3),Vector2(0,-39),Vector2(18,-3),Vector2(44,-24),Vector2(32,29),Vector2(-32,29)],ink,edge)
			draw_line(Vector2(-34,16),Vector2(34,16),edge,5)
			draw_circle(Vector2.ZERO,6,edge)
		7:
			draw_circle(Vector2.ZERO,46,edge,true,-1,true)
			for i in 3:
				draw_arc(Vector2.ZERO,27,i*TAU/3,i*TAU/3+PI/3,20,ink,24,true)
			draw_circle(Vector2.ZERO,9,ink,true,-1,true)

func outlined(points:Array,ink:Color,edge:Color):
	poly(points,ink)
	points.append(points[0])
	draw_polyline(PackedVector2Array(points),edge,5,true)

func _gui_input(event):
	if mode!="board":
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if not dragging:
			committed.emit()
	if dragging and (event is InputEventMouseMotion or event is InputEventMouseButton):
		var coord = (event.position-size/2)*250.0/size.x
		var d = build.look.decals[selected]
		d.x = clampi(roundi(coord.x),-100,100)
		d.z = clampi(roundi(coord.y),-100,100)
		queue_redraw()
		changed.emit()
