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

func poly(points:Array,color:Color):
	draw_colored_polygon(PackedVector2Array(points),color)

func symbol(id:int,center:Vector2,span:float,angle:float,ink:Color,number:int):
	draw_set_transform(center,angle,Vector2.ONE*span/100.0)
	var edge = BORDER if ink.get_luminance()>0.22 else Color("f1f5ff")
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
