extends RefCounted

const Parts = preload("res://parts.gd")
const S = Parts.Structure
const Board = preload("res://design_board.gd")
const Workshop = preload("res://chassis_workshop.gd")
const Weight = preload("res://weight_class.gd")
const Inspector = preload("res://studio_inspector.gd")
const GRID_ORIGIN = Vector2(416,158)
const VIEW = Rect2(1036,158,380,320)
enum { SHAPE, COMPONENTS, STRUCTURE, LIBRARY, ARMOR }
enum { OUTLINE, CUT, PART, BRACE, HINGE, VIEW_ONLY }
var inspector = Inspector.new()
var steam = Workshop.new()
var g
var draft = {}
var layout_mode = false
var return_page = 0
var history = []
var renaming = false
var future = []
var original = {}
var conflicts = []
var leave_prompt = false
var prior_tab = SHAPE
var saved_shape = {}
var name_field:LineEdit
var status_label:Label
var board:Control
var hinge_row = -1
var problem = ""
var clearance = ""
var note = ""
var tab = SHAPE
var tool = OUTLINE
var mode = 0
var limit = 20
var mirror = true
var sketch = false
var selected = []
var xray = false
var pose = false
var page = 0
var subscribed = false
var confirm = false
var deleting = -1
var last = {}

func _init():
	steam.changed.connect(sync_status)

func sync_status():
	if is_instance_valid(g) and g.section==7 and tab==LIBRARY and not confirm:
		g.redraw()

func new_frame() -> Dictionary:
	var frame = Parts.frame_draft()
	var number = 1
	while g.profile.designs.any(func(doc):return doc.shape.name==frame.custom.name):
		number += 1
		frame.custom.name = "Chassis %d"%number
	return frame

func open(game,layout:=false):
	g = game
	return_page = g.section if g.section in [0,2] else 0
	layout_mode = layout
	draft = g.build.duplicate(true) if layout_mode else new_frame()
	original = draft.duplicate(true)
	saved_shape = {}
	leave_prompt = false
	hinge_row = -1
	subscribed = false
	prior_tab = SHAPE
	history.clear()
	future.clear()
	last.clear()
	mirror = true
	sketch = false
	pose = false
	xray = false
	confirm = false
	deleting = -1
	selected = []
	note = ""
	g.preview_pending = false
	g.dragging = false
	g.section = 7
	g.view.position = VIEW.position
	g.view.size = VIEW.size
	reset_preview()
	conflicts.clear()
	if layout_mode:
		S.clearance(draft,conflicts)
	select_tab(COMPONENTS if layout_mode else SHAPE)

func reset_preview():
	g.stage.tilt = 0.77
	g.stage.zoom = 1.14 if layout_mode else 0.94
	g.stage.angle = 0.12
	g.stage.orbit()

func modal() -> bool:
	return leave_prompt or tab==LIBRARY

func shortcut(event:InputEventKey) -> bool:
	if event.keycode==KEY_ESCAPE:
		if leave_prompt:
			toggle("leave_prompt")
		elif confirm:
			toggle("confirm")
		elif tab==LIBRARY:
			close_library()
		elif not layout_mode and name_field.has_focus():
			name_field.release_focus()
		else:
			back()
		return true
	if modal() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return false
	if event.is_command_or_control_pressed() and event.keycode==KEY_S:
		if not save_button.disabled:
			if layout_mode:
				apply_layout()
			else:
				save_local()
		return true
	if not layout_mode and name_field.has_focus():
		return false
	if tab==COMPONENTS and selected and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]:
		change("x" if event.keycode in [KEY_LEFT,KEY_RIGHT] else "z",1 if event.keycode in [KEY_RIGHT,KEY_UP] else -1)
		return true
	if event.is_command_or_control_pressed():
		if event.keycode==KEY_Z or event.keycode==KEY_Y:
			if event.shift_pressed or event.keycode==KEY_Y:
				redo()
			else:
				undo()
			return true
	return false

func dirty() -> bool:
	if draft==original:
		return false
	return layout_mode or saved_shape!=Parts.design_of(draft)

func back():
	if dirty():
		toggle("leave_prompt")
	else:
		g.page(return_page)

func close_library():
	tab = prior_tab
	deleting = -1
	confirm = false
	g.redraw()

func open_library():
	if layout_mode:
		return
	prior_tab = tab
	tab = LIBRARY
	subscribed = false
	page = 0
	g.redraw()

func snapshot(build:Dictionary) -> Dictionary:
	return {"build":build,"sketch":sketch,"mirror":mirror}

func remember(state:Dictionary):
	future.clear()
	history.append(state)
	if history.size()>60:
		history.pop_front()

func changed(before:Dictionary):
	if before!=draft:
		remember(snapshot(before))
	note = ""
	confirm = false
	g.redraw()

func undo():
	restore(history,future)

func redo():
	restore(future,history)

func restore(source:Array,destination:Array):
	if source.is_empty():
		return
	destination.append(snapshot(draft))
	var state = source.pop_back()
	draft = state.build
	mirror = state.mirror
	sketch = state.sketch and tab==SHAPE and tool==OUTLINE
	hinge_row = -1
	note = ""
	g.redraw()

func select_tab(n:int):
	if layout_mode!=(n==COMPONENTS):
		return
	if n==LIBRARY:
		open_library()
		return
	tab = n
	tool = [OUTLINE,PART,BRACE,VIEW_ONLY,VIEW_ONLY][tab]
	sketch = tab==SHAPE and draft.custom.outline.size()<3
	pose = false
	hinge_row = -1
	confirm = false
	deleting = -1
	note = ""
	if tab==COMPONENTS:
		if conflicts:
			selected = conflicts.front()
		elif not selected:
			var first = S.hardware(draft).front()
			selected = [first.kind,first.index]
	g.redraw()

func set_tool(n:int):
	note = ""
	tool = n
	hinge_row = -1
	sketch = n==OUTLINE and draft.custom.outline.size()<3
	g.redraw()

func toggle(key:String):
	set(key,not get(key))
	g.redraw()

func draw_new():
	remember(snapshot(draft.duplicate(true)))
	draft.custom = S.blank()
	draft.custom.name = "New chassis"
	draft.custom.outline.clear()
	tool = OUTLINE
	sketch = true
	mirror = false
	note = ""
	g.redraw()

func select_part(key:Array):
	selected = key
	g.redraw()

func select_hinge(row:int):
	hinge_row = row
	for j in draft.custom.joints:
		if j[0]==row:
			mode = j[1]
			limit = j[2]
	g.redraw()

func remove_hinge():
	var before = draft.duplicate(true)
	draft.custom.joints = draft.custom.joints.filter(func(j): return j[0]!=hinge_row)
	hinge_row = -1
	changed(before)

func choose_option(index:int,key:String,side:int):
	var before = draft.duplicate(true)
	match key:
		"base","armor": draft[key] = index
		"skin": draft.custom.skins[side][0] = index-1
		"mode": mode = index
	if key=="mode":
		update_hinge()
	changed(before)

func update_hinge():
	for j in draft.custom.joints:
		if j[0]==hinge_row:
			j[1] = mode
			j[2] = limit

func change(key:String,delta:int,side:=-1):
	var before = draft.duplicate(true)
	var d = draft.custom
	match key:
		"height": d.height = clampi(d.height+delta,5,12)
		"slope": d.slope = clampi(d.slope+delta,0,8)
		"thick": d.skins[side][1] = clampi(d.skins[side][1]+delta,0,5)
		"thickness": draft.thickness = clampi(draft.thickness+delta,1,5)
		"limit":
			limit = clampi(limit+delta*5,5,40)
			update_hinge()
		"x","z":
			var step = Vector2(-delta,0) if key=="x" else Vector2(0,delta)
			var k = selected[0]
			var i = selected[1]
			if k<5:
				var p = (S.anchor(d,k,i)+step).clamp(Vector2(-12,-12),Vector2(12,12))
				S.put(d,k,i,p)
			else:
				var m = (draft.weapons if k==5 else draft.utilities)[i]
				m[key] = clampi(roundi((roundi(m[key]*0.12)+delta)/0.12),-100,100)
		"yaw","pitch":
			var m = (draft.weapons if selected[0]==5 else draft.utilities)[selected[1]]
			m[key] = wrapi(m[key]+delta*15,0,360) if key=="yaw" else clampi(m[key]+delta*5,-45,45)
	changed(before)

func save_local():
	if layout_mode:
		return
	var doc = Parts.read_design(Parts.design_of(draft))
	if doc.is_empty():
		note = "Give the chassis a name and fix the outline."
	elif doc in g.profile.designs:
		saved_shape = doc
		note = "Already saved in My chassis."
	else:
		g.profile.designs.push_front(doc)
		g.saved = g.profile.save()
		if g.saved:
			saved_shape = doc
			note = "Saved to My chassis."
		else:
			g.profile.designs.pop_front()
			note = "Save failed. Check your user folder."
		page = 0
		subscribed = false
		deleting = -1
	g.redraw()

func load_doc(doc:Dictionary):
	var before = snapshot(draft.duplicate(true))
	draft = Parts.frame_draft(doc) if doc else new_frame()
	if doc.is_empty():
		original = draft.duplicate(true)
	saved_shape = doc if not subscribed else {}
	tab = SHAPE
	tool = OUTLINE
	selected = []
	hinge_row = -1
	pose = false
	sketch = false
	deleting = -1
	if before.build!=draft:
		remember(before)
	note = ""
	g.redraw()

func remove(index:int):
	if deleting==index:
		if saved_shape==g.profile.designs[index]:
			saved_shape = {}
		g.profile.designs.remove_at(index)
		g.saved = g.profile.save()
		deleting = -1
	else:
		deleting = index
	g.redraw()

func apply_layout():
	if not layout_mode or modal() or S.clearance(draft):
		return
	# The layout editor only owns placement. Never write back a library frame.
	g.build.custom.slots = draft.custom.slots.duplicate(true)
	g.build.weapons = draft.weapons.duplicate(true)
	g.build.utilities = draft.utilities.duplicate(true)
	g.saved = g.profile.save()
	g.page(0)

# A fixed workspace keeps the drawing surface and the camera still across tools.
func draw():
	var d = draft.custom
	problem = "" if layout_mode else S.problem(d)
	conflicts.clear()
	clearance = S.clearance(draft,conflicts) if layout_mode else ""
	g.panel(0,0,1440,78,g.INK)
	g.panel(0,78,1440,1,g.LINE)
	g.panel(0,79,1440,79,g.BG)
	g.panel(0,158,1036,600,g.BG)
	g.panel(1416,158,24,600,g.BG)
	g.panel(1036,478,380,280,g.BG)
	g.panel(0,758,1440,142,g.BG)
	header()
	var active = prior_tab if tab==LIBRARY else tab
	if layout_mode:
		g.label("Component layout",24,92,353,50,25,g.WHITE,g.heavy)
		g.label("Position the parts installed on this robot.",416,92,600,50,18,g.GRAY)
	else:
		for i in 3:
			var n = [SHAPE,ARMOR,STRUCTURE][i]
			var x = 24+i*331
			var title = ["Frame","Armor","Structure"][i]
			var fg = g.GOLD if n==active else g.GRAY
			g.button("     "+title,x,94,329,50,select_tab.bind(n),g.CARD if n==active else g.INK,fg,18,"",3)
			g.icon(["frame","armor","joint"][i],x+[114,113,101][i],108,22,fg)
			if n==active:
				g.panel(x,141,329,3,g.GOLD)
	g.panel(24,158,372,600,g.INK,8,g.LINE)
	inspector.draw(self,active)
	board = Board.new()
	board.editor = self
	board.name = "ChassisGrid"
	g.put(board,GRID_ORIGIN.x,GRID_ORIGIN.y,600,600)
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.mouse_default_cursor_shape = Control.CURSOR_ARROW if tool==VIEW_ONLY else Control.CURSOR_CROSS
	board.clip_contents = true
	preview()
	footer()
	if modal():
		var blocker = g.panel(0,0,1440,900,"040911d9")
		blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		if leave_prompt:
			discard_dialog()
		elif confirm:
			publish_dialog()
		else:
			library()

func header():
	renaming = false
	g.button("    Blueprints" if return_page==2 else "    Builder",24,16,134,46,back,g.CARD,g.WHITE,17,g.LINE)
	g.icon("left",38,29,20,g.GRAY)
	if layout_mode:
		g.label("ROBOT BUILDER",181,12,224,54,23,g.WHITE,g.title_font)
		g.label(draft.name,416,12,354,54,22,g.WHITE,g.heavy)
		g.label(draft.custom.name,1036,16,284,46,18,g.BLUE,g.heavy)
	else:
		g.label("CHASSIS STUDIO",181,12,224,54,23,g.WHITE,g.title_font)
		g.label("NAME",416,15,60,48,15,g.GRAY,g.mono)
		name_field = LineEdit.new()
		name_field.text = draft.custom.name
		name_field.placeholder_text = "Name your chassis"
		name_field.editable = not modal()
		name_field.max_length = 20
		name_field.add_theme_font_override("font",g.heavy)
		name_field.add_theme_font_size_override("font_size",18)
		for state in ["normal","focus"]:
			var skin = g.style(g.CARD,6,g.BLUE if state=="focus" else g.LINE)
			skin.content_margin_left = 13
			skin.content_margin_right = 32
			name_field.add_theme_stylebox_override(state,skin)
		g.put(name_field,474,16,304,46)
		name_field.mouse_filter = Control.MOUSE_FILTER_STOP
		g.icon("edit",745,29,19,g.GRAY)
		name_field.text_changed.connect(rename)
		name_field.text_submitted.connect(func(_t): name_field.release_focus())
	for i in 2:
		var x = 792+i*116
		var b = g.button("    Redo" if i else "    Undo",x,16,108,46,redo if i else undo,g.CARD,g.WHITE,16)
		b.name = "Redo" if i else "Undo"
		b.disabled = (future if i else history).is_empty()
		b.tooltip_text = "Redo (Ctrl+Y)" if i else "Undo (Ctrl+Z)"
		g.icon("redo" if i else "undo",x+12,29,20,g.GRAY)
	if not layout_mode:
		g.button("     Design library",1036,16,250,46,open_library,g.CARD,g.BLUE,17,g.LINE)
		g.icon("library",1070,28,22,g.BLUE)
	g.icon_button("mute" if g.muted else "sound",1368,16,48,46,g.toggle_sound,"Toggle sound",g.GRAY,g.CARD)

func rename(value:String):
	if not renaming and draft.custom.name!=value:
		remember(snapshot(draft.duplicate(true)))
		renaming = true
		g.ui.get_node("Undo").disabled = false
		g.ui.get_node("Redo").disabled = true
	draft.custom.name = value
	note = ""
	update_status()

func preview():
	g.label("3D PREVIEW",1036,97,120,44,16,g.BLUE,g.mono)
	var hinges = draft.custom.joints.size()>0
	for i in 2:
		var on = [xray,pose][i]
		var enabled = not problem and (i==0 or hinges)
		if i==0 and not layout_mode:
			g.button("Plates",1160,98,93,42,toggle.bind("xray"),g.CARD,g.GRAY if xray else g.MINT,16,g.LINE if xray else g.MINT).disabled = draft.armor==Parts.EMPTY.armor
			continue
		var btn = g.button(["X-ray","Pose"][i],1160+i*101,98,93,42,toggle.bind(["xray","pose"][i]),g.CARD,g.MINT if on and enabled else (g.WHITE if enabled else g.GRAY),16,g.MINT if on and enabled else g.LINE)
		btn.disabled = not enabled
		btn.tooltip_text = "Reveal internal components" if i==0 else ("Show maximum hinge travel" if hinges else "Add a hinge in Structure to preview its travel")
	g.icon_button("rotate",1362,98,54,42,reset_preview,"Reset camera",g.WHITE,g.CARD)
	if problem:
		g.panel(1036,158,380,600,g.INK,7,g.LINE)
		g.icon("frame",1203,328,46,g.GRAY)
		g.label("Preview paused",1054,392,344,38,21,g.WHITE,g.heavy,1)
		paragraph(problem,1064,433,324,115,g.GOLD,1)
		return
	if draft!=last:
		if layout_mode:
			g.stage.set_build(draft.duplicate(true))
		else:
			g.stage.set_chassis(draft)
		last = draft.duplicate(true)
	var model = g.stage.model
	var covers = model.get_meta("plates").duplicate()
	if layout_mode:
		covers += model.get_meta("covers")+model.get_meta("rigs")+model.get_meta("utilities")
	for cover in covers:
		cover.visible = not xray
	g.stage.articulate(model,draft.custom.joints.map(func(j):return -deg_to_rad(j[2]) if pose else 0.0))
	g.shade(1036,418,380,60,"08101a00","08101afa")
	g.label("Drag to orbit    /    Scroll to zoom",1036,442,380,30,15,g.WHITE,g.regular,1)
	var s = Parts.stats(draft) if layout_mode else {}
	var desc = s.design if layout_mode else S.analyze(draft,Parts.options)
	board.com = desc.com
	g.panel(1036,478,380,280,g.INK,6,g.LINE)
	g.icon("mass",1055,497,23,g.GOLD)
	g.label("%.2f kg"%desc.mass,1089,486,160,45,24,g.WHITE,g.heavy)
	var caption = Weight.description(Weight.for_mass(desc.mass)) if layout_mode else "Chassis only"
	g.label(caption,1220,490,176,39,16,g.BLUE,g.heavy,2)
	g.panel(1056,538,340,1,g.LINE)
	var stats = [["Frame health","%d HP"%desc.hp],["Armor  L / R","%d / %d HP"%[desc.skins[1].hp,desc.skins[0].hp]],["Volume","%.1f L"%(desc.volume*S.STEP*S.STEP*pow(Parts.METERS,3)*1000)],["Yaw inertia","%.2f kg·m²"%(desc.yaw*desc.mass*Parts.METERS*Parts.METERS)]]
	if layout_mode:
		stats.push_front(["Power draw","%d / %d W"%[s.draw,s.available]])
		stats.append(["Balance","%d%%"%roundi(desc.balance*100)])
		stats.append(["Turn rate","%.1f rad/s"%s.turn])
	else:
		var mm = S.STEP*Parts.METERS*1000
		var span = S.bounds(draft.custom).size*mm
		stats.push_front(["Width × length","%d × %d mm"%[roundi(span.x),roundi(span.y)]])
		stats.append(["Height","%d mm"%roundi(draft.custom.height*mm)])
		stats.append(["Braces / hinges","%d / %d"%[draft.custom.braces.size(),draft.custom.joints.size()]])
	for i in stats.size():
		g.label(stats[i][0],1056,546+29*i,140,28,16,g.GRAY)
		g.label(stats[i][1],1197,546+29*i,199,28,16,g.RED if layout_mode and i==0 and not s.ready else g.WHITE,g.mono,2)

var save_button:Button
var status_title:Label

func footer():
	g.panel(0,780,1440,120,g.INK)
	g.panel(0,780,1440,1,g.LINE)
	status_title = g.label("",32,792,820,34,19,g.WHITE,g.heavy)
	status_label = g.label("",32,823,852,55,16,g.GRAY)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if layout_mode:
		save_button = g.button("Apply layout",1155,807,261,62,apply_layout,g.GOLD,g.INK,19)
		save_button.tooltip_text = "Save this robot’s component positions (Ctrl+S)"
	else:
		g.button("New chassis",916,807,226,62,load_doc.bind({}),g.CARD,g.WHITE,18,g.LINE)
		save_button = g.button("Save chassis",1155,807,261,62,save_local,g.GOLD,g.INK,19)
		save_button.tooltip_text = "Save a reusable frame in My chassis (Ctrl+S)"
	save_button.add_theme_stylebox_override("disabled",g.style(g.CARD,6,g.LINE))
	save_button.add_theme_color_override("font_disabled_color",Color(g.GRAY))
	update_status()

func update_status():
	var title = "Ready to save"
	var msg = "Save a reusable frame. Choose it later in Builder under Chassis frame → My chassis."
	var blocked = false
	if layout_mode:
		title = "Layout clear"
		msg = "These positions apply only to this robot."
		if clearance:
			blocked = true
			title = "Check component placement"
			msg = clearance
			for part in S.hardware(draft):
				if [part.kind,part.index] in conflicts:
					msg = msg.replace(part.label,Board.tag(part)+" ("+inspector.part_name(part)+")")
	elif problem:
		blocked = true
		title = "Finish the frame"
		msg = problem
	elif not draft.custom.name.strip_edges():
		blocked = true
		title = "Name this chassis"
		msg = "Enter a name above to save your design."
	elif saved_shape==Parts.design_of(draft):
		title = "Saved in My chassis"
		msg = "Start with Blueprints → New robot, then select this frame under My chassis."
	status_title.text = note if note and not blocked else title
	status_title.add_theme_color_override("font_color",Color(g.GOLD if blocked or note.begins_with("Save failed") else g.MINT))
	status_label.text = msg
	save_button.disabled = blocked
	save_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if blocked else Control.CURSOR_POINTING_HAND

func paragraph(t:String,x:int,y:int,w:int,h:int,col:String,align:=0):
	var l = g.label(t,x,y,w,h,17,col,g.regular,align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func discard_dialog():
	g.panel(432,300,576,288,g.BG,10,g.LINE)
	g.label("Leave component layout?" if layout_mode else "Leave Chassis Studio?",466,326,510,44,26,g.WHITE,g.heavy)
	var message = "Apply your layout to keep the new positions." if layout_mode else "Save your chassis before leaving to keep your edits."
	paragraph(message,466,379,506,94,g.GRAY)
	g.button("Discard edits",466,500,236,53,g.page.bind(return_page),g.CARD,g.RED,17,g.LINE)
	g.button("Keep editing",718,500,254,53,toggle.bind("leave_prompt"),g.GOLD,g.INK,17)

func sync():
	g.setup_steam()
	steam.refresh()
	subscribed = true
	page = 0
	deleting = -1
	g.redraw()

func library():
	g.panel(280,96,880,708,g.BG,12,g.LINE)
	g.icon("library",317,131,30,g.BLUE)
	g.label("Design library",362,119,600,54,29,g.WHITE,g.heavy)
	g.icon_button("close",1080,120,46,46,close_library,"Close library",g.WHITE)
	g.button("My chassis",318,190,225,46,local,g.CARD,g.WHITE if subscribed else g.GOLD,17,g.LINE if subscribed else g.GOLD)
	g.button("Steam subscriptions",555,190,259,46,sync,g.CARD,g.GOLD if subscribed else g.WHITE,17,g.GOLD if subscribed else g.LINE)
	if subscribed:
		g.button("Sync",974,190,150,46,sync,g.CARD,g.BLUE,17,g.LINE)
	var docs = steam.items if subscribed else g.profile.designs
	page = clampi(page,0,maxi(0,ceili(docs.size()/5.0)-1))
	for i in range(page*5,mini(page*5+5,docs.size())):
		var doc = docs[i]
		var y = 259+i%5*62
		g.panel(318,y,806,56,g.INK,5)
		g.label(doc.shape.name,333,y,246,56,18,g.WHITE,g.heavy)
		g.label("%s   /   %d corners"%[Parts.MATERIALS[doc.base][0],doc.shape.outline.size()],590,y,260,56,16,g.GRAY)
		g.button("Open",855,y+8,115,40,load_doc.bind(doc),g.CARD,g.BLUE,16,g.LINE)
		if not subscribed:
			g.button("Confirm" if deleting==i else "Delete",981,y+8,131,40,remove.bind(i),g.CARD,g.RED,16,g.LINE)
	if docs.is_empty():
		g.icon("base",694,323,52,g.GRAY)
		g.label("No subscriptions found" if subscribed else "No saved designs yet",329,388,782,40,22,g.WHITE,g.heavy,1)
		paragraph("Subscribe in Steam, then sync to import a chassis." if subscribed else "Use Save chassis in the editor to keep a reusable chassis here.",362,437,716,58,g.GRAY,1)
	if docs.size()>5:
		var pages = ceili(docs.size()/5.0)
		g.button("Previous",318,578,136,39,turn.bind(-1),g.CARD,g.WHITE,16).disabled = page==0
		g.label("%d / %d"%[page+1,pages],456,578,526,39,17,g.GRAY,g.mono,1)
		g.button("Next",988,578,136,39,turn.bind(1),g.CARD,g.WHITE,16).disabled = page+1>=pages
	g.panel(318,636,806,1,g.LINE)
	g.label("STEAM WORKSHOP",318,650,240,33,16,g.BLUE,g.mono)
	paragraph(steam.status if steam.status else ("Share your current chassis as a public item." if steam.available() else "Steam offline. Sign in and open Steam subscriptions to reconnect."),318,681,372,90,g.GRAY)
	var online = steam.available()
	g.button("Browse Workshop",712,698,201,49,steam.browse,g.CARD,g.BLUE if online else g.GRAY,16,g.LINE).disabled = not online
	var enabled = online and not problem and not draft.custom.name.strip_edges().is_empty() and steam.pending.is_empty()
	g.button("Publish design…",923,698,201,49,toggle.bind("confirm"),g.CARD,g.GOLD if enabled else g.GRAY,16,g.LINE).disabled = not enabled

func publish_dialog():
	g.panel(380,178,680,544,g.BG,12,g.LINE)
	g.label("Publish to Steam Workshop?",416,209,614,53,26,g.WHITE,g.heavy)
	paragraph("Publish “"+draft.custom.name+"” as a new public chassis? The upload includes only the frame, armor, braces and hinges.",416,273,608,120,g.WHITE)
	if steam.available() and steam.api.getAppID()==480:
		paragraph("Spacewar 480 is a shared test app. Other Steam users may see this item.",416,390,606,75,g.GOLD)
	paragraph("By submitting, you agree to the Workshop terms of service.",416,470,606,61,g.GRAY)
	g.button("Read Workshop terms",416,541,608,42,func(): OS.shell_open(Workshop.TERMS),g.CARD,g.BLUE)
	g.button("Cancel",416,628,279,54,toggle.bind("confirm"),g.CARD,g.WHITE)
	g.button("Publish publicly",709,628,315,54,submit,g.GOLD,g.INK)

func turn(delta:int):
	page += delta
	deleting = -1
	g.redraw()

func local():
	subscribed = false
	page = 0
	deleting = -1
	g.redraw()

func submit():
	if confirm:
		confirm = false
		steam.publish(Parts.design_of(draft))
		g.redraw()
