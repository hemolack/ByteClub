extends Control
const Arena = preload("res://arena.gd")
var layout:Arena

func _draw():
	var scale_factor = minf(size.x/35.0,size.y/25.0)
	if layout.id==Arena.ACID:
		scale_factor = minf(size.x/41.0,size.y/31.0)
	var center = size*0.5
	var extent = layout.rail*scale_factor
	var field = Rect2(center-extent,extent*2)
	var accent = Color(Arena.COLORS[layout.id])
	draw_rect(field,accent.darkened(0.79))
	draw_rect(field,accent,false,1.5,true)
	if layout.id==Arena.ACID:
		draw_circle(center,Arena.ACID_RADIUS*scale_factor,accent,true,-1,true)
		draw_arc(center,(Arena.ACID_RADIUS+0.65)*scale_factor,0,TAU,48,Color("e9bf32"),1.8,true)
		for side in [-1,1]:
			var x = side*Arena.ACID_SAW_X*scale_factor
			var y = Arena.TRAVEL*scale_factor
			draw_line(center+Vector2(x,-y),center+Vector2(x,y),Color("ff784c"),2.5)
			draw_circle(center+Vector2(x,y*side*0.4),4.2,Color.WHITE)
		for point in Arena.ACID_GRINDERS:
			draw_rect(Rect2(center+(point-Arena.DRUM_HALF)*scale_factor,Arena.DRUM_HALF*2*scale_factor),Color("ffbb38"))
		for i in Arena.PADS.size():
			draw_circle(center+Arena.PADS[i]*scale_factor,5,Color(Arena.BANDS[i]),true,-1,true)
		return
	draw_line(center-Vector2(0,extent.y),center+Vector2(0,extent.y),Color("73909c"),1.0)
	draw_arc(center,scale_factor*2.6,0,TAU,32,accent,1.1,true)
	for side in [-1,1]:
		var color = Color("4cd4ff" if side==1 else "ff6845")
		var end = center-Vector2(side*extent.x,0)
		draw_line(end-Vector2(0,extent.y),end+Vector2(0,extent.y),color,3)
		draw_circle(center+layout.spawn*scale_factor*side,4.0,color,true,-1,true)
		if layout.id==Arena.FOUNDRY:
			var track = Vector2(0,Arena.TRAVEL*scale_factor)
			var mid = center+Vector2(side*Arena.SAW_X*scale_factor,0)
			draw_line(mid-track,mid+track,Color("ff6e42"),2.0)
			draw_circle(mid+track*0.33*side,3.6,Color("ffdbac"),true,-1,true)
	if layout.id==Arena.FOUNDRY:
		for point in Arena.GRINDERS:
			draw_rect(Rect2(center+(point-Arena.DRUM_HALF)*scale_factor,Arena.DRUM_HALF*2*scale_factor),Color("ffbb38"))
