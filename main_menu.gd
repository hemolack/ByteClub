extends Control

# The menu is drawn over the live garage viewport. Keep navigation on ordinary
# buttons so mouse, keyboard and controller all activate the same actions.
const ORIGIN = Vector2(386,0)
const VIEW_SIZE = Vector2(1152,900)
const X = 74
const Y = 271
const WIDTH = 462
const STEP = 111
const HEIGHT = 96
const TITLES = ["Workshop","Practice","Career","Online"]
const SYMBOLS = ["tool","battle","cup","network"]
var game
var buttons = []
var icons = []
var captions = []
var arrows = []
var selected = -1

func setup(g):
	game = g
	var gradient = g.shade(0,0,1440,900,"070d16","070d1600")
	gradient.texture.fill_from = Vector2(0.30,0)
	gradient.texture.fill_to = Vector2(0.55,0.0)
	gradient.texture.gradient.add_point(0.30,Color("070d16ef"))
	g.shade(0,0,1440,213,"070d16cf","070d1600")
	var floor_fade = g.shade(0,588,1440,312,"070d1600","070d16")
	floor_fade.texture.gradient.add_point(0.57,Color("070d16d0"))
	g.put(self,0,0,1440,900)
	g.icon("logo",65,47,190,g.GOLD)
	g.label("BYTE",270,54,295,90,72,g.WHITE,g.title_font)
	g.label("CLUB",255,121,310,92,72,g.GOLD,g.title_font)
	g.panel(1001,12,416,58,"070d16cf",6)
	g.account_bar()
	var details = ["Build, customize and upgrade robots","Duel a rival or enter Battle Royale",
		"Resume your tournament" if g.profile.career.active() else "Climb the leagues to the world title",
		"Steam challenge received" if g.net.invite_id else "Quick Match or challenge a friend"]
	var actions = [g.page.bind(0),g.page.bind(g.PRACTICE),g.page.bind(6),g.online_menu]
	for i in TITLES.size():
		var y = Y+i*STEP
		var b = g.button(TITLES[i],X,y,WIDTH,HEIGHT,actions[i],g.CARD,g.WHITE,27)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var empty = StyleBoxEmpty.new()
		empty.content_margin_left = 83
		empty.content_margin_bottom = 24
		for state in ["normal","hover","pressed","focus"]:
			b.add_theme_stylebox_override(state,empty)
		b.mouse_entered.connect(select.bind(i))
		buttons.append(b)
		icons.append(g.icon(SYMBOLS[i],X+25,y+30,35,g.GOLD))
		captions.append(g.label(details[i],X+84,y+52,341,29,16,g.GRAY))
		arrows.append(g.icon("right",X+416,y+37,21,g.GRAY))
	select(g.menu_selection)
	var stats = g.Parts.stats(g.build)
	var division = g.Weight.NAMES[g.Weight.for_mass(stats.mass)]
	g.label("ACTIVE ROBOT",750,729,618,29,17,g.GOLD,g.mono,2)
	g.label(g.build.name.to_upper(),631,753,735,68,48,g.WHITE,g.title_font,2).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	g.label("%s    /    %.2f kg    /    %s"%[g.Parts.frame_name(g.build),stats.mass,division],704,821,664,35,19,g.WHITE,g.mono,2)
	g.button("Quit game",X,801,137,48,get_tree().quit,g.BG,g.GRAY,17,g.LINE)
	var connected = g.net.available()
	var status = "Steam connected" if connected else "Steam offline"
	g.panel(242,821,9,9,g.MINT if connected else g.GRAY,5)
	g.label(status,263,804,271,42,17,g.GRAY)
	g.button("Achievements",422,801,212,48,g.page.bind(g.ACHIEVEMENTS),g.CARD,g.GOLD,18,g.LINE).tooltip_text = "View achievement progress (A)"
	if not g.saved:
		g.label("Could not save your profile.",X,726,457,44,18,g.RED,g.heavy)

func select(index:int):
	if selected==index:
		return
	selected = index
	game.menu_selection = index
	for i in buttons.size():
		var active = selected==i
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			buttons[i].add_theme_color_override(state,Color(game.INK if active else game.WHITE))
		captions[i].add_theme_color_override("font_color",Color("392b14" if active else "b2c2d2"))
		icons[i].tint = Color(game.INK if active else game.GOLD)
		arrows[i].tint = Color(game.INK if active else game.GRAY)
		icons[i].queue_redraw()
		arrows[i].queue_redraw()
	queue_redraw()

func navigate(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_A:
		get_viewport().set_input_as_handled()
		game.page(game.ACHIEVEMENTS)
		return
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		select(posmod(selected+(1 if event.is_action_pressed("ui_down") else -1),buttons.size()))
	elif event.is_action_pressed("ui_accept"):
		buttons[selected].pressed.emit()
	else:
		return
	game.get_viewport().set_input_as_handled()

func _draw():
	var gold = Color(game.GOLD)
	for i in 3:
		var x = 77+i*14
		draw_line(Vector2(x,233),Vector2(x+9,218),gold,7,true)
	draw_line(Vector2(128,226),Vector2(539,226),Color("455362"),1,true)
	for i in buttons.size():
		var y = Y+i*STEP
		var bright = i==selected
		var edge = X+WIDTH
		var points = PackedVector2Array([Vector2(X,y),Vector2(edge,y),Vector2(edge,y+HEIGHT-20),
			Vector2(edge-20,y+HEIGHT),Vector2(X,y+HEIGHT),Vector2(X,y)])
		draw_colored_polygon(points,gold if bright else Color("15202ff2"))
		draw_polyline(points,Color("ffcc64") if bright else Color("344557"),1.4,true)
		if bright:
			draw_line(Vector2(X-10,y),Vector2(X-10,y+HEIGHT),gold,4)
	draw_line(Vector2(X,772),Vector2(532,772),Color("314053"),1,true)
