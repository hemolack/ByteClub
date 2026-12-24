extends Node
const Glyph = preload("res://glyph.gd")
const INK = "0b1017"
const BG = "101720"
const CARD = "19232f"
const HOVER = "253447"
const LINE = "2a3645"
const GRAY = "a0afbf"
const WHITE = "f2f6fb"
const GOLD = "ffb226"
const MINT = "65e5b2"
const RED = "ff755e"
const BLUE = "60d6f8"

var ui:Control
var regular:Font
var heavy:Font
var title_font:Font
var mono:Font
const Mixer = preload("res://sound.gd")
var sfx = Mixer.new()
var muted := false:
	set(value):
		muted = value
		sfx.mute(value)

func setup_ui():
	var canvas = CanvasLayer.new()
	add_child(canvas)
	ui = Control.new()
	canvas.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	regular = face(["Segoe UI","DejaVu Sans"],500)
	heavy = face(["Segoe UI","DejaVu Sans"],700)
	title_font = face(["Arial Black","DejaVu Sans"],900,true)
	mono = face(["Consolas","DejaVu Sans Mono"],600)
	add_child(sfx)

func face(names:Array, weight:int, italic:=false) -> Font:
	var f = SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	if italic:
		var variation = FontVariation.new()
		variation.base_font = f
		variation.variation_transform = Transform2D(Vector2(1,0.14),Vector2(0,1),Vector2.ZERO)
		return variation
	return f

func wipe():
	for node in ui.get_children():
		ui.remove_child(node)
		node.queue_free()

func put(node:Control,x,y,w,h):
	ui.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func style(color:String,r:=5,border:="") -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(color)
	s.set_corner_radius_all(r)
	if border:
		s.border_color = Color(border)
		s.set_border_width_all(1)
	return s

func panel(x,y,w,h,color:String,r:=0,border:=""):
	var p = Panel.new()
	p.add_theme_stylebox_override("panel",style(color,r,border))
	put(p,x,y,w,h)
	return p

func label(t:String,x,y,w,h,sz:=18,color:=WHITE,font:Font=null,align:=0) -> Label:
	var l = Label.new()
	l.text = t
	l.clip_text = true
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.add_theme_font_override("font",font if font else regular)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(color))
	put(l,x,y,w,h)
	return l

func icon(kind,x,y,sz,color:=GRAY):
	var node = Glyph.new()
	node.kind = kind
	node.tint = Color(color)
	put(node,x,y,sz,sz)
	return node

func button(t,x,y,w,h,action:Callable,color:=CARD,fg:=WHITE,sz:=17,outline:="",radius:=6) -> Button:
	var b = Button.new()
	b.text = t
	b.add_theme_font_override("font",heavy)
	b.add_theme_font_size_override("font_size",sz)
	for key in ["normal","hover","pressed","focus"]:
		var col:String = color
		if key=="hover":
			col = "ffc552" if color==GOLD else HOVER
		if key=="pressed":
			col = "ec9412" if color==GOLD else LINE
		b.add_theme_stylebox_override(key,style(col,radius,outline))
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,Color(fg))
	put(b,x,y,w,h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		match action.get_method():
			&"page", &"change_tab", &"pause_match", &"cycle_speed", &"open_diagnostics", &"close_diagnostics":
				sfx.menu("toggle")
			&"equip", &"purchase", &"fight", &"toggle_sound", &"remove_arm", &"store_plan", &"palette", &"choose_art":
				pass # These play their own sound after validation.
			_:
				sfx.menu("click")
		action.call())
	return b

func icon_button(g,x,y,w,h,action,tip:="",col:=GRAY,bg:=CARD):
	var b = button("",x,y,w,h,action,bg)
	b.tooltip_text = tip
	icon(g,x+(w-20)/2.0,y+(h-20)/2.0,20,col)
	return b

func shade(x,y,w,h,top:String,bottom:String):
	var rect = TextureRect.new()
	var texture = GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color(top),Color(bottom)])
	texture.fill_from = Vector2(0,0)
	texture.fill_to = Vector2(0,1)
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	put(rect,x,y,w,h)
	return rect

func meter(x,y,w,h,value:float,col:String):
	panel(x,y,w,h,LINE,2)
	return panel(x,y,w*clampf(value,0,1),h,col,2)
