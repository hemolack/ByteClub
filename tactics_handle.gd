extends Control

var editor
var row:int
var held := false

func _draw():
	for y in [22,29,36]:
		draw_line(Vector2(10,y),Vector2(30,y),Color(editor.g.GOLD if held else editor.g.GRAY),2,true)
	if held:
		var dest = clampi(row+roundi((get_local_mouse_position().y-29)/76),0,editor.draft.rules.size()-1)
		draw_rect(Rect2(Vector2(-4,76*(dest-row)-4),Vector2(973,66)),Color(editor.g.GOLD),2)

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		held = event.pressed
		if not held:
			editor.move_rule(row,roundi((event.position.y-29)/76))
	queue_redraw()
