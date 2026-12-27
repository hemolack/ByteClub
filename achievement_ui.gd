extends RefCounted

const Catalog = preload("res://achievement_catalog.gd")
const ATLAS = preload("res://achievement_icons.png")
var g
var book
var group := 0
var seen := []
var notice:Panel

func setup(game):
	g = game
	book = game.profile.achievements
	book.scan(game.profile)
	seen = book.unlocked()
	game.profile.garage_saved.connect(announce)

func icon(index:int,locked:=false) -> TextureRect:
	var tile = AtlasTexture.new()
	tile.atlas = ATLAS
	tile.region = Rect2((index%8)*256,(index/8+Catalog.GROUPS.size()*int(locked))*256,256,256)
	tile.filter_clip = true
	var art = TextureRect.new()
	art.texture = tile
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

func announce():
	var earned = book.unlocked()
	var fresh = earned.filter(func(id): return id not in seen)
	seen = earned
	if not fresh:
		return
	var index = Catalog.ROWS.find_custom(func(row): return row[0]==fresh[0])
	if is_instance_valid(notice):
		notice.queue_free()
	notice = Panel.new()
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.add_theme_stylebox_override("panel",g.style(g.INK,7,g.GOLD))
	g.ui.get_parent().add_child(notice)
	notice.position = Vector2(991,13)
	notice.size = Vector2(426,85)
	var art = icon(index)
	notice.add_child(art)
	art.position = Vector2(9,9)
	art.size = Vector2(67,67)
	for i in 2:
		var line = Label.new()
		notice.add_child(line)
		line.position = Vector2(90,12+i*28)
		line.size = Vector2(328,30)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_font_override("font",g.heavy if i else g.mono)
		line.add_theme_font_size_override("font_size",18 if i else 16)
		line.add_theme_color_override("font_color",Color(g.WHITE if i else g.GOLD))
		line.text = Catalog.ROWS[index][1] if i else "ACHIEVEMENT UNLOCKED"
		if not i and fresh.size()>1:
			line.text += "   +%d MORE"%(fresh.size()-1)
	var tween = notice.create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(notice,"modulate:a",0.0,0.4)
	tween.tween_callback(notice.queue_free)

func choose(index:int):
	group = posmod(index,Catalog.GROUPS.size())
	g.redraw()

func navigate(event:InputEvent):
	if event.is_action_pressed("ui_cancel"):
		g.page(g.MENU)
	elif event.is_action_pressed("ui_right"):
		choose(group+1)
	elif event.is_action_pressed("ui_left"):
		choose(group-1)
	else:
		return
	g.get_viewport().set_input_as_handled()

func draw():
	var total = Catalog.ROWS.size()
	var count = book.unlocked().size()
	g.panel(0,0,1440,900,g.BG)
	g.panel(0,0,1440,88,g.INK)
	g.button("Back",32,20,116,48,g.page.bind(g.MENU),g.CARD,g.WHITE,17,g.LINE)
	g.icon("cup",177,24,40,g.GOLD)
	g.label("ACHIEVEMENTS",236,10,490,66,34,g.WHITE,g.title_font)
	g.label("%d / %d   EARNED"%[count,total],772,18,296,51,20,g.GOLD,g.mono,2)
	g.panel(1089,38,318,10,g.LINE,5)
	if count:
		g.panel(1089,38,318*count/float(total),10,g.GOLD,5)
	for i in Catalog.GROUPS.size():
		var active = i==group
		var color = Catalog.COLORS[i]
		var earned = 0
		for j in 8:
			earned += int(book.earned(Catalog.ROWS[i*8+j][0]))
		var x = 32+198*i
		var tab = g.button(Catalog.GROUPS[i],x,107,188,53,choose.bind(i),color if active else g.CARD,g.INK if active else g.WHITE,18)
		tab.tooltip_text = "%d / 8 earned"%earned
		if not active:
			g.panel(x,156,188*earned/8.0,4,color,2)
	for i in 8:
		card(group*8+i,32+(i%2)*695,179+(i/2)*173)

func card(index:int,x:int,y:int):
	var row = Catalog.ROWS[index]
	var id = row[0]
	var earned = book.earned(id)
	var tint = Catalog.COLORS[group] if earned else g.GRAY
	g.panel(x,y,681,160,g.CARD,8,tint if earned else g.LINE)
	g.put(icon(index,not earned),x+14,y+14,132,132)
	g.label(row[1],x+164,y+11,375,37,23,g.WHITE,g.heavy)
	var status = "EARNED" if earned else "LOCKED"
	if not earned and id in Catalog.GOALS:
		status = "%d / %d"%[book.value(id),Catalog.GOALS[id]]
	g.label(status,x+534,y+15,127,30,16,tint,g.mono,2)
	var task = g.label(row[2],x+164,y+45,501,56,17,g.WHITE)
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	g.panel(x+164,y+102,496,1,g.LINE)
	var lore = g.label("“"+row[3]+"”",x+164,y+103,500,54,16,g.GRAY)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
