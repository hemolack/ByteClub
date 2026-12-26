extends RefCounted

const AI = preload("res://tactics.gd")
const Board = preload("res://tactics_board.gd")
const Handle = preload("res://tactics_handle.gd")
var g
var draft = {}
var selected = 0
var zoom = 1.0
var pan = Vector2.ZERO
var link = []
var library = false
var title = ""
var message = ""
var confirm = ""
var prior_graph = []
var history = []
var subscribed = false
var page = 0

func open(game):
	g = game
	if AI.WORKSTATION not in g.profile.machines:
		g.page(1)
		return
	draft = g.build.get("tactics",AI.preset()).duplicate(true)
	selected = 0
	zoom = 1.0
	pan = Vector2.ZERO
	link = []
	library = false
	subscribed = false
	title = g.build.name
	message = ""
	confirm = ""
	prior_graph = []
	history.clear()
	g.dragging = false
	g.section = g.TACTICS
	if not g.designer.steam.changed.is_connected(sync_status):
		g.designer.steam.changed.connect(sync_status)
	reset_board()

func back():
	if library:
		library = false
		confirm = ""
		draw()
	elif link:
		link = []
		draw()
	else:
		g.page(0)

func apply(stock:=false):
	if stock:
		g.build.erase("tactics")
	else:
		var data = AI.decode(draft)
		if data.is_empty():
			return
		g.build.tactics = data
	g.saved = g.profile.save()
	g.sfx.menu("fit")
	g.page(0)

func dropdown(items:Array,index:int,x,y,w,callback:Callable,h:=42):
	var menu = OptionButton.new()
	menu.fit_to_longest_item = false
	menu.add_theme_font_override("font",g.heavy)
	menu.add_theme_font_size_override("font_size",16)
	menu.add_theme_color_override("font_color",Color(g.WHITE))
	for state in ["normal","hover","pressed","focus"]:
		var skin = g.style(g.BG if state=="normal" else g.HOVER,5,g.LINE)
		skin.content_margin_left = 10
		menu.add_theme_stylebox_override(state,skin)
	for item in items:
		menu.add_item(item)
	menu.select(index)
	g.put(menu,x,y,w,h)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	menu.item_selected.connect(callback)
	return menu

func remember(change_rules:=true):
	history.append([draft.duplicate(true),prior_graph.duplicate(true),selected,pan,zoom])
	if change_rules and draft.tier==AI.BASIC:
		prior_graph = []
	if history.size()>32:
		history.pop_front()

func undo():
	if history:
		var snapshot = history.pop_back()
		draft = snapshot[0]
		prior_graph = snapshot[1]
		selected = snapshot[2]
		pan = snapshot[3]
		zoom = snapshot[4]
		link = []
		draw()

func change_tier(tier):
	if tier==draft.tier:
		return
	remember(false)
	if tier==AI.ADVANCED:
		if prior_graph:
			draft.nodes = prior_graph
			draft.tier = tier
		else:
			AI.upgrade(draft)
	else:
		prior_graph = draft.nodes
		draft.nodes = []
		draft.tier = tier
	reset_board()

func reset_board():
	selected = 0
	link = []
	pan = Vector2.ZERO
	zoom = 1.0
	if draft.tier==AI.ADVANCED:
		fit()
	else:
		draw()

func preset(i:int):
	if i==0:
		return
	remember()
	var advanced = draft.tier==AI.ADVANCED
	draft = AI.preset(i-1)
	if advanced:
		AI.upgrade(draft)
	prior_graph = []
	reset_board()

func edit_row(value:int,row:Array,col:int):
	remember()
	row[col] = value
	if col==0:
		row[1] = AI.default_value(value)
	draw()

func edit_global(value:int,key:String):
	remember(key!="target")
	draft[key] = value
	draw()

func move_rule(i:int,delta:int):
	var to = clampi(i+delta,0,draft.rules.size()-1)
	remember()
	var r = draft.rules.pop_at(i)
	draft.rules.insert(to,r)
	draw()

func remove_rule(i:int):
	remember()
	draft.rules.remove_at(i)
	draw()

func add_rule():
	if draft.rules.size()<AI.MAX_RULES:
		remember()
		draft.rules.append([AI.HULL,30,AI.CHARGE,1])
		draw()

func threshold(row:Array,x:int,y:int):
	var unit = AI.unit(row[0])
	if not unit:
		g.label("—",x,y,135,42,17,g.GRAY,g.mono,1)
		return
	var limit = 12 if unit=="m" else 100
	var step = 1 if unit=="m" else 5
	g.icon_button("minus",x,y,36,42,edit_row.bind(maxi(1,row[1]-step),row,1),"Lower threshold")
	g.label(str(row[1])+unit,x+35,y,66,42,16,g.GOLD,g.mono,1)
	g.icon_button("plus",x+101,y,36,42,edit_row.bind(mini(limit,row[1]+step),row,1),"Raise threshold")

func draw():
	g.wipe()
	g.panel(0,0,1440,900,g.BG)
	if library:
		draw_library()
		return
	g.panel(0,0,1440,84,g.INK)
	g.button("Cancel",30,18,114,46,back,g.CARD,g.WHITE,17,g.LINE)
	g.icon("logo",165,10,60,g.GOLD)
	g.label("COMBAT TACTICS",242,12,362,55,29,g.WHITE,g.title_font)
	g.label(g.build.name,612,16,246,48,20,g.GRAY,g.heavy)
	g.button("Undo",865,18,100,46,undo,g.CARD,g.WHITE,16,g.LINE).disabled = history.is_empty()
	g.button("Programs",979,18,144,46,show_library,g.CARD,g.BLUE,17,g.LINE)
	g.button("Use stock AI",1137,18,160,46,apply.bind(true),g.CARD,g.WHITE,16,g.LINE).tooltip_text = "Remove the module and return to the Tuning preset"
	g.button("Apply",1311,18,99,46,apply,g.GOLD,g.INK).disabled = not AI.issue(draft).is_empty()
	for i in [1,2]:
		var active = i==draft.tier
		var text = "01   Priorities" if i==1 else ("02   Visual program" if active or prior_graph else "02   Upgrade to visual")
		g.button(text,30+(i-1)*253,109,243,50,change_tier.bind(i),g.GOLD if active else g.CARD,g.INK if active else g.WHITE,17,g.LINE)
	dropdown(["Load preset…"]+AI.PRESETS,0,552,113,223,preset)
	g.label("ROYALE TARGET",804,115,172,38,15,g.GRAY,g.mono,2)
	dropdown(AI.TARGETS,draft.target,990,113,185,edit_global.bind("target"))
	g.label("%d W  /  %.1f kg"%[AI.WATTS[draft.tier],AI.KG[draft.tier]],1183,114,223,40,17,g.BLUE,g.mono,2)
	if draft.tier==AI.BASIC:
		priorities()
	else:
		graph()
	g.panel(0,802,1440,98,g.INK)
	var alt = g.build.duplicate(true)
	alt.tactics = draft
	var stats = g.Parts.stats(alt)
	var problem = AI.issue(draft)
	g.label(problem if problem else ("First matching rule wins." if draft.tier==AI.BASIC else "Program valid. Each path ends in an action."),32,810,808,38,19,g.RED if problem else g.MINT,g.heavy)
	g.label("Apply installs this module. Save reusable copies in Programs.",32,847,800,32,16,g.GRAY)
	g.label("%.2f kg   /   %s"%[stats.mass,g.Weight.description(g.Weight.of(alt))],836,814,565,35,19,g.WHITE,g.heavy,2)
	g.label("%d / %d W main"%[stats.draw,stats.available]+("" if stats.ready else "   ·   Check power systems"),835,849,566,29,16,g.MINT if stats.ready else g.RED,g.mono,2)

func priorities():
	g.panel(30,185,1008,591,g.INK,9,g.LINE)
	for item in [["ORDER",54],["USE",129],["IF",219],["VALUE",500],["THEN",641]]:
		g.label(item[0],item[1],192,125,38,15,g.GRAY,g.mono)
	for i in draft.rules.size():
		var r = draft.rules[i]
		var y = 238+i*76
		g.panel(43,y,982,67,g.CARD,6)
		g.label("%02d"%(i+1),87,y+11,39,44,17,g.GOLD,g.mono)
		g.button("On" if r[3] else "Off",127,y+12,66,42,edit_row.bind(1-r[3],r,3),g.BG,g.MINT if r[3] else g.GRAY,16,g.LINE)
		dropdown(AI.CONDITIONS,r[0],206,y+12,251,edit_row.bind(r,0))
		threshold(r,472,y+12)
		dropdown(AI.ACTIONS,r[2],624,y+12,224,edit_row.bind(r,2))
		g.button("↑",859,y+12,44,42,move_rule.bind(i,-1),g.BG,g.WHITE,20).disabled = i==0
		g.button("↓",910,y+12,44,42,move_rule.bind(i,1),g.BG,g.WHITE,20).disabled = i==draft.rules.size()-1
		g.icon_button("close",965,y+12,44,42,remove_rule.bind(i),"Remove rule",g.RED,g.BG)
		var handle = Handle.new()
		handle.row = i
		handle.editor = self
		g.put(handle,47,y+4,40,59)
		handle.mouse_filter = Control.MOUSE_FILTER_STOP
		handle.mouse_default_cursor_shape = Control.CURSOR_DRAG
		handle.tooltip_text = "Drag to change priority"
	g.panel(44,696,980,66,"152534",6)
	g.label("OTHERWISE",62,706,190,44,17,g.BLUE,g.mono)
	g.label("When no enabled rule matches",249,706,371,44,16,g.GRAY)
	dropdown(AI.ACTIONS,draft.fallback,624,708,224,edit_global.bind("fallback"))
	g.button("+ Add rule",862,708,147,42,add_rule,g.GOLD,g.INK).disabled = draft.rules.size()>=AI.MAX_RULES
	g.panel(1058,185,352,591,g.CARD,9,g.LINE)
	g.label("PRIORITY MODULE",1080,203,306,42,20,g.WHITE,g.heavy)
	g.label("%d / %d RULES"%[draft.rules.size(),AI.MAX_RULES],1080,248,300,32,16,g.GOLD,g.mono)
	g.meter(1080,288,305,5,draft.rules.size()/float(AI.MAX_RULES),g.GOLD)
	paragraph("The bot checks from the top every combat tick. Drag a handle to move a rule. Switch it off to test another strategy.",316,132)
	paragraph("Try putting hazard avoidance first. Move an attack above it to take more risks.",446,119)
	g.label("ADVANCED MODULE",1080,568,302,34,16,g.BLUE,g.mono)
	if prior_graph:
		paragraph("Switch back to Visual program to keep your graph. Editing these priorities builds a fresh graph on upgrade.",607,142)
	else:
		paragraph("Upgrade to turn enabled rules into a branching program. Connect decisions to test several conditions at once.",607,142)

func paragraph(text:String,y:int,h:int):
	var l = g.label(text,1080,y,306,h,17,g.GRAY)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP

func connect_to(i:int):
	var source = link[0]
	var port = link[1]
	link = []
	if i!=source:
		edit_row(i,draft.nodes[source],port)
	else:
		draw()

func destination(index:int,port:int):
	edit_row(index-1,draft.nodes[selected],port)

func insert_node(action:bool):
	var nodes = draft.nodes
	if nodes.size()>=AI.MAX_NODES:
		return
	remember()
	var from = nodes[selected]
	var at = Vector2(from[4],from[5])+(Vector2(344,0) if action else Vector2(0,116))
	while nodes.any(func(n):return abs(n[4]-at.x)<290 and abs(n[5]-at.y)<100):
		at.y += 116
	if at.y>3600 or at.x>3600:
		at = Vector2(40,40)
	var node = [AI.ACTION,AI.CHARGE,-1,-1,int(at.x),int(at.y)] if action else [AI.READY,30,-1,-1,int(at.x),int(at.y)]
	if link:
		var old = nodes[link[0]][link[1]]
		nodes[link[0]][link[1]] = nodes.size()
		if not action:
			node[3] = old
	nodes.append(node)
	selected = nodes.size()-1
	link = []
	fit()

func remove_node():
	if draft.nodes.size()==1:
		return
	remember()
	draft.nodes.remove_at(selected)
	for n in draft.nodes:
		for port in [2,3]:
			if n[port]==selected:
				n[port] = -1
			elif n[port]>selected:
				n[port] -= 1
	selected = 0
	link = []
	draw()

func start_here():
	remember()
	var nodes = draft.nodes
	var old = nodes[0]
	nodes[0] = nodes[selected]
	nodes[selected] = old
	for n in nodes:
		for port in [2,3]:
			if n[port]==0:
				n[port] = selected
			elif n[port]==selected:
				n[port] = 0
	selected = 0
	link = []
	draw()

func fit():
	var bounds = Rect2(Vector2(draft.nodes[0][4],draft.nodes[0][5]),Board.BOX)
	for n in draft.nodes:
		bounds = bounds.merge(Rect2(Vector2(n[4],n[5]),Board.BOX))
	zoom = minf(1.1,minf(933/bounds.size.x,437/bounds.size.y))
	pan = Vector2(504,246)-bounds.get_center()*zoom
	draw()

func graph():
	g.panel(30,185,1008,591,g.INK,9,g.LINE)
	g.button("+ Decision",45,197,146,42,insert_node.bind(false),g.CARD,g.GOLD,16,g.LINE).disabled = draft.nodes.size()>=AI.MAX_NODES
	g.button("+ Action",201,197,130,42,insert_node.bind(true),g.CARD,g.BLUE,16,g.LINE).disabled = draft.nodes.size()>=AI.MAX_NODES
	g.button("Fit view",343,197,112,42,fit,g.CARD,g.WHITE,16,g.LINE)
	g.label("%d / %d NODES"%[draft.nodes.size(),AI.MAX_NODES],472,197,158,42,16,g.GRAY,g.mono)
	g.label("Click a colored dot to rewire",645,197,360,42,16,g.GRAY,g.regular,2)
	var board = Board.new()
	board.editor = self
	g.put(board,31,249,1006,477)
	board.clip_contents = true
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	var hint = "Drag nodes or the canvas. Scroll to zoom. Click a Yes or No dot, then a destination."
	if link:
		hint = "Connect %s from node %d. Click a destination or add a node. Right-click to cancel."%["YES" if link[1]==2 else "NO",link[0]+1]
	g.label(hint,48,730,960,37,16,g.GOLD if link else g.GRAY)
	g.panel(1058,185,352,591,g.CARD,9,g.LINE)
	var row = draft.nodes[selected]
	var action = row[0]==AI.ACTION
	g.label("NODE %02d   /   %s"%[selected+1,"ACTION" if action else "DECISION"],1080,203,306,42,18,g.BLUE if action else g.GOLD,g.mono)
	g.label("Execute" if action else "If",1080,257,300,32,17,g.GRAY)
	if action:
		dropdown(AI.ACTIONS,row[1],1080,294,306,edit_row.bind(row,1))
		paragraph("This ends the decision for the current tick. Evaluation starts again at node 01 on the next tick.",366,158)
	else:
		dropdown(AI.CONDITIONS,row[0],1080,294,306,edit_row.bind(row,0))
		if AI.unit(row[0]):
			g.label("Threshold",1080,351,147,42,17,g.GRAY)
			threshold(row,1249,351)
		var choices = ["Unconnected"]
		for i in draft.nodes.size():
			var other = draft.nodes[i]
			var text = AI.ACTIONS[other[1]] if other[0]==AI.ACTION else AI.CONDITIONS[other[0]]
			choices.append("%02d   %s"%[i+1,text])
		for k in 2:
			g.label("YES" if k==0 else "NO",1080,408+k*92,300,30,16,g.MINT if k==0 else g.RED,g.mono)
			dropdown(choices,row[k+2]+1,1080,443+k*92,306,destination.bind(k+2))
	g.button("Start here" if selected else "Start node",1080,623,306,45,start_here,g.BG,g.WHITE,16,g.LINE).disabled = selected==0
	g.button("Delete node",1080,683,306,45,remove_node,g.BG,g.RED,16,g.LINE).disabled = draft.nodes.size()==1

func show_library():
	library = true
	subscribed = false
	page = 0
	message = ""
	confirm = ""
	draw()

func save_program():
	title = title.strip_edges()
	if title.is_empty():
		message = "Name your program first."
	elif title in g.profile.programs and confirm!="save":
		confirm = "save"
		message = "Replace the saved program?"
	elif g.profile.programs.size()>=12 and not title in g.profile.programs:
		message = "All 12 slots are full."
	elif AI.decode(draft):
		g.profile.programs[title] = draft.duplicate(true)
		g.saved = g.profile.save()
		confirm = ""
		message = "Program saved." if g.saved else "Could not write garage."
		subscribed = false
		page = g.profile.programs.keys().find(title)/5
	draw()

func remove_program(name:String):
	if confirm=="delete"+name:
		g.profile.programs.erase(name)
		g.saved = g.profile.save()
		confirm = ""
	else:
		confirm = "delete"+name
	draw()

func load_program(name:String,data:Dictionary):
	remember()
	draft = data.duplicate(true)
	prior_graph = []
	title = name
	library = false
	confirm = ""
	reset_board()

func turn_page(delta):
	page += delta
	confirm = ""
	draw()

func draw_library():
	g.panel(0,0,1440,84,g.INK)
	g.button("Back to editor",32,18,173,46,back,g.CARD,g.WHITE)
	g.label("TACTICS PROGRAMS",242,12,550,55,30,g.WHITE,g.title_font)
	g.panel(32,122,857,734,g.INK,8,g.LINE)
	g.button("My programs",60,151,223,48,show_library,g.CARD,g.GRAY if subscribed else g.GOLD,17,g.LINE)
	g.button("Steam subscriptions",296,151,273,48,sync,g.CARD,g.GOLD if subscribed else g.GRAY,17,g.LINE)
	if subscribed:
		g.button("Sync",721,151,135,48,sync,g.CARD,g.BLUE,17,g.LINE)
	var docs = []
	for name in g.profile.programs:
		docs.append({"name":name,"program":g.profile.programs[name]})
	var steam = g.designer.steam
	if subscribed:
		docs = steam.programs
	page = clampi(page,0,maxi(0,ceili(docs.size()/5.0)-1))
	for i in range(page*5,mini(docs.size(),page*5+5)):
		var y = 230+i%5*102
		var doc = docs[i]
		g.panel(60,y,796,89,g.CARD,6)
		g.label(doc.name,81,y+6,403,40,20,g.WHITE,g.heavy)
		g.label(AI.TITLES[doc.program.tier]+"   /   "+AI.TARGETS[doc.program.target],81,y+44,412,34,16,g.GRAY)
		g.button("Load",545,y+20,122,47,load_program.bind(doc.name,doc.program),g.BG,g.BLUE)
		if not subscribed:
			g.button("Confirm" if confirm=="delete"+doc.name else "Delete",681,y+20,148,47,remove_program.bind(doc.name),g.BG,g.RED)
	if docs.is_empty():
		g.label("No subscribed tactics found." if subscribed else "No programs saved yet.",60,384,793,46,22,g.GRAY,g.heavy,1)
	if docs.size()>5:
		g.button("Previous",61,772,135,46,turn_page.bind(-1)).disabled = page==0
		g.button("Next",722,772,135,46,turn_page.bind(1)).disabled = (page+1)*5>=docs.size()
	g.label("%d / 12 local programs"%g.profile.programs.size(),203,772,506,46,17,g.GRAY,g.mono,1)
	g.panel(916,122,492,734,g.CARD,8,g.LINE)
	g.label("SAVE CURRENT PROGRAM",944,151,430,48,21,g.WHITE,g.heavy)
	var field = LineEdit.new()
	field.max_length = 24
	field.text = title
	field.placeholder_text = "Program name"
	field.add_theme_font_size_override("font_size",20)
	field.add_theme_stylebox_override("normal",g.style(g.INK,5,g.LINE))
	g.put(field,944,225,433,54)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.text_changed.connect(edited_name)
	g.button("Replace saved copy" if confirm=="save" else "Save program",944,299,433,50,save_program,g.GOLD,g.INK).disabled = not AI.issue(draft).is_empty()
	g.label(message if message else AI.issue(draft),944,363,438,64,16,g.GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.label("Load a copy, then choose Apply to install it on the current robot.",944,435,429,80,17,g.GRAY).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	g.label("STEAM WORKSHOP",944,540,431,37,17,g.BLUE,g.mono)
	var note = steam.status if steam.available() else "Steam offline. Sign in to sync or publish."
	if confirm=="publish":
		note = "Publish this named program publicly? Only the program and title are shared. By publishing you agree to the Steam Workshop terms."
		if steam.api.getAppID()==480:
			note += " Spacewar 480 is shared."
	g.label(note,944,580,434,121,16,g.GOLD if confirm=="publish" else g.GRAY).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if confirm=="publish":
		g.button("Workshop terms",944,703,433,40,func(): OS.shell_open(steam.TERMS),g.BG,g.BLUE)
		g.button("Cancel",944,764,157,50,show_library,g.BG,g.WHITE)
		g.button("Publish publicly",1115,764,262,50,publish,g.GOLD,g.INK)
	else:
		g.button("Browse",944,764,157,50,steam.browse,g.BG,g.BLUE).disabled = not steam.available()
		g.button("Publish…",1115,764,262,50,publish,g.BG,g.GOLD).disabled = not steam.available() or not steam.pending.is_empty() or not AI.issue(draft).is_empty()

func edited_name(t):
	title = t
	if confirm:
		confirm = ""
		message = ""
		draw()

func sync():
	if not g.designer.steam.available():
		g.setup_steam()
	g.designer.steam.refresh()
	subscribed = true
	confirm = ""
	page = 0
	draw()

func sync_status():
	if is_instance_valid(g) and g.section==g.TACTICS and library and not confirm:
		draw()

func publish():
	if not title.strip_edges():
		message = "Name the program before publishing."
	elif confirm!="publish":
		confirm = "publish"
	else:
		confirm = ""
		g.designer.steam.publish({"format":"byte_tactics_1","name":title.strip_edges(),"program":draft})
	draw()
