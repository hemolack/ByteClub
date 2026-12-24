extends Control
var kind:String
var tint:Color
func line(points:Array, w:=1.8):
	var pts = PackedVector2Array()
	for j in range(0,points.size(),2):
		pts.append(Vector2(points[j],points[j+1]))
	draw_polyline(pts,tint,w,true)
func circle(x,y,r):
	draw_arc(Vector2(x,y),r,0,TAU,32,tint,1.8,true)
func _draw():
	draw_set_transform(Vector2.ZERO,0,size/24.0)
	match kind:
		"logo":
			draw_colored_polygon(PackedVector2Array([Vector2(0,4),Vector2(24,4),Vector2(21,9),Vector2(9,9),Vector2(3,20),Vector2(-2,20),Vector2(4,9),Vector2(-3,9)]),tint)
			draw_colored_polygon(PackedVector2Array([Vector2(10,11),Vector2(20,11),Vector2(17,16),Vector2(13,16),Vector2(16,20),Vector2(10,20),Vector2(7,16)]),tint)
		"undo","redo":
			if kind=="redo":
				draw_set_transform(Vector2(size.x,0),0,Vector2(-size.x,size.y)/24)
			line([9,4,3,10,9,16])
			line([4,10,16,10,19,11,21,14,21,17,19,20,16,21,12,21])
		"library":
			line([2,20,2,4,10,4,13,7,22,7,22,20,2,20])
			line([2,10,22,10])
		"mirror":
			line([9,5,2,18,9,18,9,5])
			line([15,5,22,18,15,18,15,5])
			line([12,2,12,22],1.3)
		"joint":
			line([3,7,9,7,9,17,3,17,3,7])
			line([15,7,21,7,21,17,15,17,15,7])
			line([12,4,12,20])
			line([9,12,15,12])
		"frame":
			line([2,7,12,2,22,7,12,12,2,7,2,17,12,22,22,17,22,7])
			line([12,12,12,22])
		"base":
			line([2,7,12,2,22,7,12,12,2,7])
			line([2,12,12,17,22,12])
			line([2,17,12,22,22,17])
		"armor":
			line([12,2,21,5,20,14,17,19,12,22,7,19,4,14,3,5,12,2])
			line([12,6,12,17])
		"drive":
			circle(12,12,10)
			circle(12,12,5)
			circle(12,12,1)
		"power":
			line([14,1,4,14,11,14,10,23,20,10,13,10,14,1],2.1)
		"weapon":
			circle(12,12,3)
			for n in 9:
				draw_set_transform(size/2,TAU*n/9,size/24)
				line([0,-8,5,-10,5,-6])
		"tool":
			line([17,2,12,3,10,6,10,10,2,18,6,22,14,14,18,14,21,11,22,7,17,10,14,7,17,2])
		"cup":
			line([6,3,18,3,18,8,17,12,14,15,10,15,7,12,6,8,6,3])
			line([6,5,2,5,2,8,4,11,7,12])
			line([18,5,22,5,22,8,20,11,17,12])
			line([12,15,12,20])
			line([7,22,8,20,16,20,17,22,7,22])
		"cash":
			circle(12,12,10)
			line([16,8,10,8,8,10,10,12,14,12,16,14,14,16,8,16])
			line([12,5,12,8])
			line([12,16,12,19])
		"right": line([9,5,16,12,9,19],2.3)
		"left": line([15,5,8,12,15,19],2.3)
		"edit":
			line([4,15,16,3,21,8,9,20,3,21,4,15])
			line([13,6,18,11])
		"rotate":
			draw_arc(Vector2(12,12),9,-1.57,3.65,36,tint,2,true)
			line([6,14,4,8,0,13])
		"network":
			circle(12,12,10)
			line([2,12,22,12])
			line([12,2,9,6,8,12,9,18,12,22,15,18,16,12,15,6,12,2])
		"battle":
			line([3,2,8,3,20,18,17,21,3,7,3,2])
			line([21,2,16,3,4,18,7,21,21,7,21,2])
			line([2,14,10,22])
			line([14,22,22,14])
		"lock":
			line([5,10,19,10,19,21,5,21,5,10,8,10,8,6,10,3,14,3,16,6,16,10])
			line([12,14,12,17])
		"check": line([3,12,9,18,21,5],2.6)
		"sound","mute":
			line([3,9,7,9,12,4,12,20,7,15,3,15,3,9])
			if kind=="sound":
				line([15,8,17,12,15,16])
				line([18,5,21,12,18,19])
			else:
				line([16,9,22,15])
				line([22,9,16,15])
		"speed":
			draw_arc(Vector2(12,14),10,2.7,6.75,28,tint,2,true)
			line([11,15,17,8],2.5)
		"mass":
			circle(12,5,3)
			line([6,9,18,9,22,21,2,21,6,9])
		"close":
			line([5,5,19,19])
			line([5,19,19,5])
		"plus":
			line([4,12,20,12])
			line([12,4,12,20])
		"minus": line([4,12,20,12])
