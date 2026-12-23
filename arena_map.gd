extends Control
const Arena = preload("res://arena.gd")
var layout:Arena

func _draw():
	var scale_factor = minf(size.x/35.0,size.y/25.0)
	var center = size*0.5
	var extent = layout.rail*scale_factor
	var field = Rect2(center-extent,extent*2)
	var accent = Color(Arena.COLORS[layout.id])
	draw_rect(field,accent.darkened(0.79))
	draw_rect(field,accent,false,1.5,true)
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
