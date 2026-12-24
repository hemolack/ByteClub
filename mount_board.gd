extends Control

const Parts = preload("res://parts.gd")
const CENTER = Vector2(212,117)
const HALF = Vector2(105,77)
const GOLD = Color("ffb226")
const CYAN = Color("60d6f8")
signal selected(index:int)
signal preview
signal committed
var custom = {}
var mounts:Array
var others:Array = []
var active:int
var drag := 0
var font:Font

func point(m:Dictionary) -> Vector2:
	return CENTER+Vector2(m.x,-m.z)*HALF/100.0

func direction(m:Dictionary) -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(m.yaw))

func caption(t:String,p:Vector2,w:float,color:Color,sz:=14):
	draw_string(font,p,t,HORIZONTAL_ALIGNMENT_CENTER,w,sz,color)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b121b"))
	for n in 21:
		draw_line(Vector2(12+n*20,8),Vector2(12+n*20,222),Color("152231"))
	for n in 11:
		draw_line(Vector2(8,17+n*20),Vector2(416,17+n*20),Color("152231"))
	if custom:
		for cell in Parts.Structure.pieces(custom):
			var poly = PackedVector2Array()
			for v in cell.poly:
				poly.append(CENTER-v*HALF/12)
			draw_colored_polygon(poly,Color("263b4e"))
			poly.append(poly[0])
			draw_polyline(poly,Color("60839d"),1.4)
		for i in 4:
			var pos = CENTER-Parts.Structure.anchor(custom,0,i)*HALF/12
			draw_rect(Rect2(pos-Vector2(10,22),Vector2(20,44)),Color("334759"))
	else:
		draw_rect(Rect2(CENTER-HALF,2*HALF),Color("263b4e"))
		draw_rect(Rect2(CENTER-HALF,2*HALF),Color("60839d"),false,1.4)
		for sign_x in [-1,1]:
			for sign_y in [-1,1]:
				var wheel = Rect2(CENTER+Vector2(sign_x*119-10,sign_y*45-22),Vector2(20,44))
				draw_rect(wheel,Color("334759"))
				for n in 5:
					draw_line(wheel.position+Vector2(2,n*8+6),wheel.position+Vector2(18,n*8+6),Color("16212d"),3)
	for p in [Vector2(HALF.x,0),Vector2(0,HALF.y)]:
		draw_dashed_line(CENTER-p,CENTER+p,Color("57768d"),1,5)
	caption("FRONT",Vector2(7,24),69,CYAN)
	caption("REAR",Vector2(7,214),69,Color("94afc1"))
	# Ghosts indicate the other type of attachment without intercepting clicks.
	for m in others:
		if not Parts.integrated(m.id):
			draw_circle(point(m),11,Color("8298a9"),false,2,true)
			draw_line(point(m),point(m)+direction(m)*25,Color("8298a9"),2,true)
	for pass_index in 2:
		for i in mounts.size():
			if (i==active)!=(pass_index==1):
				continue
			var m = mounts[i]
			var p = point(m)
			var tint = GOLD if i==active else CYAN
			if Parts.integrated(m.id):
				draw_arc(CENTER,68,0,TAU,64,tint,2,true)
			else:
				var d = direction(m)
				var end = p+d*33
				draw_line(p,end,tint,3,true)
				for j in [-1,1]:
					draw_line(end,end-d*8+d.orthogonal()*j*6,tint,3,true)
			draw_circle(p,15,Color("0b1017"),true,-1,true)
			draw_circle(p,13,tint,true,-1,true)
			caption(str(i+1),p+Vector2(-16,5),32,Color("0a1016"))

func adjust(p:Vector2):
	var m = mounts[active]
	if drag==MOUSE_BUTTON_LEFT:
		var pos = ((p-CENTER)/HALF*100.0).clamp(-Vector2.ONE*100,Vector2.ONE*100)
		m.x = roundi(pos.x)
		m.z = -roundi(pos.y)
	elif drag==MOUSE_BUTTON_RIGHT and p.distance_to(point(m))>5:
		m.yaw = posmod(roundi(rad_to_deg(Vector2.UP.angle_to(p-point(m)))),360)
	queue_redraw()
	preview.emit()

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		accept_event()
		if event.pressed:
			var p = event.position
			if event.button_index==MOUSE_BUTTON_LEFT:
				if p.distance_to(point(mounts[active]))>15:
					for i in mounts.size():
						if point(mounts[i]).distance_to(p)<=15:
							selected.emit(i)
							return
			if Parts.integrated(mounts[active].id):
				return
			drag = event.button_index
			adjust(p)
		elif drag==event.button_index:
			drag = 0
			committed.emit()
	elif event is InputEventMouseMotion and drag!=0:
		adjust(event.position)
