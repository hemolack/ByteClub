extends Control

const S = preload("res://structure.gd")
const GRID = 19.0
const METERS = preload("res://parts.gd").METERS
const CENTER = Vector2(300,300)
const GOLD = Color("ffb226")
const CYAN = Color("60d6f8")
const COLORS = ["97a8bc","ff955a","65e5b2","60d6f8","e18bfa","ffb226","fafafa"]
var editor
var drag = -1
var twin = -1
var start = Vector2.ZERO
var current = Vector2.ZERO
var before = {}
var item = {}
var com = Vector2.ZERO
var hover = Vector2.INF

static func tag(part:Dictionary) -> String:
	return ["W","M","P","A","H","WP","U"][part.kind]+str(part.index+1)

func _ready():
	mouse_exited.connect(func(): hover = Vector2.INF; queue_redraw())

func caption(text:String,p:Vector2,w:float,color:Color,align:=HORIZONTAL_ALIGNMENT_CENTER):
	draw_string(editor.g.mono,p,text,align,w,15,color)

func screen(p:Vector2) -> Vector2:
	return CENTER-p*GRID

func pair(p:Vector2) -> Array:
	return [roundi(p.x),roundi(p.y)]

func segment_line(row:Array,color:Color,width:float):
	draw_line(screen(S.point(row)),screen(Vector2(row[2],row[3])),color,width,true)

func hole(a:Vector2,q:Vector2):
	var r = Rect2(screen(a),screen(q)-screen(a)).abs()
	draw_rect(r,Color("0b121b"))
	draw_rect(r,Color("f68765"),false,2)

func _draw():
	var d = editor.draft.custom
	var points = PackedVector2Array()
	for v in d.outline:
		points.append(screen(S.point(v)))
	draw_rect(Rect2(0,0,600,600),Color("0b121b"))
	if points.size()>2 and not Geometry2D.triangulate_polygon(points).is_empty():
		draw_colored_polygon(points,Color("173449"))
	for i in range(-12,13):
		var tint = Color("52758e") if i==0 else (Color("314c60") if i%4==0 else Color("233745"))
		draw_line(screen(Vector2(-12,i)),screen(Vector2(12,i)),tint)
		draw_line(screen(Vector2(i,-12)),screen(Vector2(i,12)),tint)
	for i in points.size():
		draw_line(points[i],points[(i+1)%points.size()],CYAN if not editor.problem or editor.sketch else Color("ff876c"),2,true)
	for c in d.cuts:
		hole(S.point(c),Vector2(c[2],c[3]))
	for r in d.braces:
		segment_line(r,Color("d0a3fb"),7)
		segment_line(r,Color("614477"),2)
	for j in d.joints:
		var v = screen(Vector2(0,j[0]))
		draw_dashed_line(v-Vector2(244,0),v+Vector2(244,0),Color.WHITE if editor.hinge_row==j[0] else GOLD,3,8)
		if editor.tool!=editor.PART:
			draw_rect(Rect2(v+Vector2(-125,-24),Vector2(106,22)),Color("0b121b"))
			caption(S.MODES[j[1]],v+Vector2(-125,-8),106,GOLD)
	var hardware = S.hardware(editor.draft)
	var pick = hardware.find_custom(func(a):return editor.selected==[a.kind,a.index])
	if editor.tool==editor.PART and pick>=0:
		hardware.append(hardware.pop_at(pick))
	for a in hardware:
		if editor.tool!=editor.PART and a.kind!=0:
			continue
		var p = screen(a.p)
		var rect = Rect2(p-a.ext*GRID,a.ext*GRID*2).intersection(Rect2(5,36,590,528))
		var tint = Color("ff755e") if [a.kind,a.index] in editor.conflicts else Color(COLORS[a.kind])
		var selected = editor.selected==[a.kind,a.index] and editor.tool==editor.PART
		draw_rect(rect,Color(tint,0.32 if selected else 0.13))
		draw_rect(rect,tint if editor.tool==editor.PART else Color(tint,0.42),false,3 if selected else 1)
		if editor.tool==editor.PART:
			if selected:
				draw_rect(rect.grow(4),Color.WHITE,false,1)
			draw_rect(Rect2(p-Vector2(18,12),Vector2(36,24)),Color("0b121b"))
			caption(tag(a),p+Vector2(-18,5),36,tint)
			if a.kind>=5:
				var m = (editor.draft.weapons if a.kind==5 else editor.draft.utilities)[a.index]
				var direction = Vector2.UP.rotated(deg_to_rad(m.yaw))
				var end = p+direction*39
				draw_line(p+direction*15,end,tint,2,true)
				for side in [-1,1]:
					draw_line(end,end-direction*8+direction.orthogonal()*side*5,tint,2,true)
		elif a.kind==0:
			for n in range(-3,4):
				if rect.has_point(p+Vector2(0,n*16)):
					draw_line(p+Vector2(-24,n*16),p+Vector2(24,n*16),Color("496376"),3)
	if editor.tool==editor.OUTLINE:
		for p in points:
			draw_circle(p,8,Color("0b121b"))
			draw_circle(p,6,GOLD,true,-1,true)
	if hover.is_finite():
		var cursor = screen(hover)
		if drag>=0 and editor.tool in [editor.CUT,editor.BRACE]:
			for sign_x in ([1,-1] if editor.mirror and start.x*current.x>0 else [1]):
				var mirror = Vector2(sign_x,1)
				if editor.tool==editor.CUT:
					hole(start*mirror,current*mirror)
				else:
					draw_line(screen(start*mirror),screen(current*mirror),GOLD,5,true)
		elif editor.tool==editor.HINGE:
			draw_dashed_line(Vector2(48,cursor.y),Vector2(552,cursor.y),Color.WHITE,1,6)
		elif editor.sketch and points.size():
			draw_dashed_line(points[-1],cursor,GOLD,2,7)
		if editor.tool in [editor.OUTLINE,editor.CUT,editor.BRACE,editor.HINGE]:
			draw_circle(cursor,5,Color.WHITE,false,1.5,true)
	if editor.problem=="":
		var p = screen(com/S.STEP)
		draw_circle(p,8,Color("0b121b"))
		draw_circle(p,7,Color("65e5b2"),false,2,true)
		draw_line(p-Vector2(11,0),p+Vector2(11,0),Color.WHITE,1)
		draw_line(p-Vector2(0,11),p+Vector2(0,11),Color.WHITE,1)
	draw_rect(Rect2(0,0,600,600),Color("33485d"),false,2)
	caption("▲ FRONT",Vector2(214,25),172,CYAN)
	if hover.is_finite() and editor.tool!=editor.VIEW_ONLY:
		caption("X %+d   Z %+d"%[-hover.x,hover.y],Vector2(15,25),172,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	caption("1 CELL  41 mm",Vector2(14,584),171,Color("98afc9"),HORIZONTAL_ALIGNMENT_LEFT)
	if not editor.problem:
		caption("⊕ CENTER OF MASS",Vector2(404,584),180,Color("65e5b2"),HORIZONTAL_ALIGNMENT_RIGHT)
	if points.size()>=3:
		var span = S.bounds(d).size*S.STEP*METERS*1000
		caption("%d × %d mm"%[roundi(span.x),roundi(span.y)],Vector2(200,584),200,Color("b9cedd"))

func _gui_input(event):
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var raw = (CENTER-event.position)/GRID
	var p = raw.clamp(Vector2(-12,-12),Vector2(12,12))
	if drag<0 and (raw.abs().x>12.7 or raw.abs().y>12.7) and editor.tool!=editor.PART:
		hover = Vector2.INF
		queue_redraw()
		return
	if event is InputEventMouseMotion:
		hover = p.round()
		queue_redraw()
		if drag>=0:
			move(p.round())
	elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			if editor.tool==editor.VIEW_ONLY or drag>=0:
				return
			start = p.round()
			current = start
			before = editor.draft.duplicate(true)
			begin(p,event.button_index==MOUSE_BUTTON_RIGHT)
		elif drag>=0:
			move(p.round())
			finish()
		queue_redraw()

func begin(p:Vector2,remove:bool):
	var d = editor.draft.custom
	match editor.tool:
		0:
			var corners = d.outline
			if editor.sketch and not remove:
				if corners.size()>=3 and pair(start)==corners.front():
					editor.set_tool(editor.OUTLINE)
					return
				if corners.size()<24:
					corners.append(pair(start))
				finish()
				return
			for i in corners.size():
				var a = S.point(corners[i])
				if a.distance_to(p)<0.76:
					drag = i
					if editor.mirror and a.x!=0:
						twin = corners.find(pair(Vector2(-a.x,a.y)))
					if remove:
						corners.remove_at(i)
						if twin>=0:
							corners.remove_at(twin-int(twin>i))
						finish()
					return
			if remove or corners.size()<2 or corners.size()>=24:
				return
			for i in corners.size():
				var a = S.point(corners[i])
				var q = S.point(corners[(i+1)%corners.size()])
				if Geometry2D.get_closest_point_to_segment(p,a,q).distance_to(p)<0.75:
					drag = i+1
					corners.insert(drag,pair(start))
					if editor.mirror and start.x and corners.size()<24:
						var mirrored = Vector2(-start.x,start.y)
						for j in corners.size():
							if Geometry2D.get_closest_point_to_segment(mirrored,S.point(corners[j]),S.point(corners[(j+1)%corners.size()])).distance_to(mirrored)<0.76:
								twin = j+1
								corners.insert(twin,pair(mirrored))
								drag += int(twin<=drag)
								break
					return
		1,3:
			var rows = d.cuts if editor.tool==editor.CUT else d.braces
			if remove:
				for r in rows:
					var a = S.point(r)
					var q = Vector2(r[2],r[3])
					if (editor.tool==editor.CUT and Rect2(a,q-a).grow(0.4).has_point(p)) or (editor.tool==editor.BRACE and Geometry2D.get_closest_point_to_segment(p,a,q).distance_to(p)<0.7):
						rows.erase(r)
						finish()
						return
			else:
				drag = 0
		2:
			var best = INF
			for a in S.hardware(editor.draft):
				var gap = (p-a.p).abs()
				if gap.x<=a.ext.x and gap.y<=a.ext.y and (gap.length()<best or (gap.length()==best and editor.selected==[a.kind,a.index])):
					best = gap.length()
					item = a
			if item:
				editor.selected = [item.kind,item.index]
				drag = 0
		4:
			var row = roundi(start.y)
			for j in d.joints:
				if j[0]==row:
					if remove:
						d.joints.erase(j)
						editor.hinge_row = -1
						finish()
					else:
						editor.select_hinge(row)
					return
			if not remove and d.joints.size()<2:
				d.joints.append([row,editor.mode,editor.limit])
				d.joints.sort_custom(func(a,b):return a[0]<b[0])
				editor.hinge_row = row
				finish()
			elif not remove:
				editor.note = "Two hinges fitted. Remove one to add another."
				editor.update_status()

func move(p:Vector2):
	current = p
	var d = editor.draft.custom
	if editor.tool==editor.OUTLINE:
		d.outline[drag] = pair(p)
		if twin>=0:
			d.outline[twin] = pair(Vector2(-p.x,p.y))
	elif editor.tool==editor.PART and item:
		if p==start:
			editor.draft.custom.slots = before.custom.slots.duplicate(true)
			editor.draft.weapons = before.weapons.duplicate(true)
			editor.draft.utilities = before.utilities.duplicate(true)
		elif item.kind<5:
			S.put(d,item.kind,item.index,p)
		else:
			var m = (editor.draft.weapons if item.kind==5 else editor.draft.utilities)[item.index]
			m.x = roundi(-p.x/0.12)
			m.z = roundi(p.y/0.12)

func finish():
	var d = editor.draft.custom
	if drag>=0 and current!=start and editor.tool in [editor.CUT,editor.BRACE]:
		var rows = d.cuts if editor.tool==editor.CUT else d.braces
		for side in ([1,-1] if editor.mirror else [1]):
			var a = start*Vector2(side,1)
			var q = current*Vector2(side,1)
			var row = pair(a.min(q))+pair(a.max(q)) if editor.tool==editor.CUT else pair(a)+pair(q)
			if rows.size()<(6 if editor.tool==editor.CUT else 8) and row not in rows and (editor.tool==editor.BRACE or a.x!=q.x and a.y!=q.y):
				rows.append(row)
			if start.x*current.x<=0:
				break
	drag = -1
	twin = -1
	editor.changed(before)
