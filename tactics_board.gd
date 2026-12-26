extends Control

const AI = preload("res://tactics.gd")
const BOX = Vector2(268,84)
const YES = Vector2(268,42)
const NO = Vector2(134,84)
var editor
var moving = -1
var dragging = false
var panning = false
var offset = Vector2.ZERO

func pos(n:Array) -> Vector2:
	return Vector2(n[4],n[5])

func local_point(p:Vector2) -> Vector2:
	return (p-editor.pan)/editor.zoom

func _draw():
	var g = editor.g
	draw_rect(Rect2(Vector2.ZERO,size),Color(g.INK))
	draw_set_transform(editor.pan,0,Vector2.ONE*editor.zoom)
	var step = 32
	var start = local_point(Vector2.ZERO).snapped(Vector2.ONE*step)
	for y in range(0,ceili(size.y/editor.zoom)+step,step):
		for x in range(0,ceili(size.x/editor.zoom)+step,step):
			draw_circle(start+Vector2(x,y),1.4,Color(g.LINE))
	var nodes = editor.draft.nodes
	for i in nodes.size():
		var node = nodes[i]
		if node[0]==AI.ACTION:
			continue
		for port in [2,3]:
			var j = node[port]
			var pending = editor.link==[i,port]
			if j<0 and not pending:
				continue
			var src = pos(node)+(YES if port==2 else NO)
			var dst = local_point(get_local_mouse_position()) if pending else pos(nodes[j])+(Vector2(0,42) if port==2 else Vector2(134,0))
			var curve = Curve2D.new()
			var handle = minf(125,src.distance_to(dst)*0.5)*(Vector2.RIGHT if port==2 else Vector2.DOWN)
			curve.add_point(src,Vector2.ZERO,handle)
			curve.add_point(dst,-handle,Vector2.ZERO)
			var tint = Color(g.MINT if port==2 else g.RED)
			if not src.is_equal_approx(dst):
				draw_polyline(curve.tessellate(5,4.0),tint,3,true)
				var dir = handle.normalized()
				draw_colored_polygon(PackedVector2Array([dst,dst-dir*12+dir.orthogonal()*6,dst-dir*12-dir.orthogonal()*6]),tint)
	for i in nodes.size():
		var node = nodes[i]
		var p = pos(node)
		var action = node[0]==AI.ACTION
		var tint = g.GOLD if i==editor.selected else (g.BLUE if action else "41566b")
		var rect = Rect2(p,BOX)
		draw_style_box(g.style(g.CARD,8,tint),rect)
		if i==editor.selected:
			draw_rect(Rect2(p+Vector2(0,9),Vector2(4,66)),Color(g.GOLD))
		var kind = "ACTION" if action else "IF"
		var title = "%02d  %s"%[i+1,kind]+("   /   START" if i==0 else "")
		draw_string(g.mono,p+Vector2(16,25),title,0,183,15,Color(g.BLUE if action else g.GOLD))
		var text = AI.ACTIONS[node[1]] if action else AI.caption(node[0],node[1])
		draw_string(g.heavy,p+Vector2(16,53),text,0,211,16,Color(g.WHITE))
		if not action:
			draw_string(g.mono,p+Vector2(231,30),"YES",0,34,14,Color(g.MINT))
			draw_string(g.mono,p+Vector2(151,77),"NO",0,34,14,Color(g.RED))
			for port in [2,3]:
				var pin = p+(YES if port==2 else NO)
				draw_circle(pin,10,Color(g.INK))
				draw_circle(pin,7,Color(g.GOLD if editor.link==[i,port] else (g.MINT if port==2 else g.RED)),node[port]>=0,-1 if node[port]>=0 else 2,true)

func _gui_input(event):
	if event is InputEventMouseMotion:
		if moving>=0:
			var at = (local_point(event.position)-offset).clamp(Vector2.ZERO,Vector2(3600,3600))
			var node = editor.draft.nodes[moving]
			if not dragging:
				editor.remember()
				dragging = true
			node[4] = roundi(at.x)
			node[5] = roundi(at.y)
		elif panning:
			editor.pan += event.relative
		queue_redraw()
	if not event is InputEventMouseButton:
		return
	var p = local_point(event.position)
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		editor.zoom = clampf(editor.zoom*(1.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.12),0.3,1.35)
		editor.pan = event.position-p*editor.zoom
		queue_redraw()
		return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		editor.link = []
		editor.draw()
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		panning = false
		if moving>=0:
			moving = -1
			editor.draw()
		return
	for i in range(editor.draft.nodes.size()-1,-1,-1):
		var node = editor.draft.nodes[i]
		var at = pos(node)
		if editor.link.is_empty() and node[0]!=AI.ACTION:
			for port in [2,3]:
				if p.distance_to(at+(YES if port==2 else NO))<17:
					editor.link = [i,port]
					editor.selected = i
					editor.draw()
					return
		if Rect2(at,BOX).has_point(p):
			if editor.link:
				editor.connect_to(i)
			else:
				editor.selected = i
				moving = i
				offset = p-at
				queue_redraw()
			return
	panning = true
