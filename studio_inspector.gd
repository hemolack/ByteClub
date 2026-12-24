extends RefCounted

const P = preload("res://parts.gd")
const S = P.Structure
const Board = preload("res://design_board.gd")
var g

func draw(editor,active:int):
	g = editor.g
	match active:
		editor.SHAPE: shape(editor)
		editor.ARMOR: armor(editor)
		editor.COMPONENTS: components(editor)
		editor.STRUCTURE: structure(editor)

func heading(title:String,y:int,count:=""):
	g.label(title,44,y,280,30,16,g.BLUE,g.mono)
	if count:
		g.label(count,270,y,106,30,15,g.GRAY,g.mono,2)

func help(text:String,y:int,height:int):
	g.designer.paragraph(text,44,y,332,height,g.GRAY)

func divider(y:int):
	g.panel(44,y,332,1,g.LINE)

func tools(names:Array,first:int,y:int):
	var ed = g.designer
	for i in 2:
		var active = ed.tool==first+i
		g.button(names[i],44+i*170,y,162,44,ed.set_tool.bind(first+i),g.CARD,g.GOLD if active else g.WHITE,17,g.GOLD if active else g.LINE)

func mirror(y:int):
	var ed = g.designer
	g.icon("mirror",44,y+9,22,g.MINT if ed.mirror else g.GRAY)
	g.label("Mirror edits",77,y,166,40,17,g.WHITE,g.heavy)
	var btn = g.button("On" if ed.mirror else "Off",282,y,94,40,ed.toggle.bind("mirror"),"17332d" if ed.mirror else g.CARD,g.MINT if ed.mirror else g.GRAY,16,g.MINT if ed.mirror else g.LINE)
	btn.tooltip_text = "Move paired corners together and mirror new cuts and braces"

func step(key:String,title:String,value:String,y:int,n:int,low:int,high:int,side:=-1):
	g.label(title,44,y,141,40,16,g.GRAY)
	g.label(value,224,y,111,40,17,g.WHITE,g.heavy,1)
	for i in 2:
		var enabled = n<high if i else n>low
		var b = g.button("+" if i else "−",183+i*153,y,40,40,g.designer.change.bind(key,1 if i else -1,side),g.CARD,g.WHITE if enabled else g.GRAY,21,g.LINE)
		b.disabled = not enabled
		b.tooltip_text = ("Increase " if i else "Decrease ")+title.to_lower()

func choice(key:String,title:String,y:int,index:int,side:=-1,enabled:=true):
	var menu = OptionButton.new()
	var mechanism = key=="mode"
	var labels = S.MODES if mechanism else P.options.armor.map(func(row):return row[0])
	if key=="skin":
		labels = ["Use default"]+labels.slice(0,5)
	elif key=="base":
		labels = labels.slice(0,5)
	var selected = index+int(key=="skin")
	var color = g.WHITE if enabled else g.GRAY
	for i in labels.size():
		var id = i-int(key=="skin")
		var locked = not mechanism and id in [1,2,3,4] and id not in g.profile.machines
		menu.add_item(labels[i])
		if locked:
			menu.get_popup().set_item_text(i,labels[i]+"  ·  "+P.SHOPS[id][0])
			if i==selected:
				color = g.GOLD
				menu.tooltip_text = "Requires "+P.SHOPS[id][0]
	menu.fit_to_longest_item = false
	menu.select(selected)
	menu.text = labels[selected]
	menu.disabled = not enabled
	menu.clip_text = true
	menu.add_theme_font_override("font",g.heavy)
	menu.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var box = g.style(g.HOVER if state=="hover" else g.CARD,5,g.BLUE if state=="focus" else g.LINE)
		box.content_margin_left = 11
		box.content_margin_right = 10
		menu.add_theme_stylebox_override(state,box)
	menu.add_theme_color_override("font_color",Color(color))
	var popup = menu.get_popup()
	popup.add_theme_stylebox_override("panel",g.style(g.CARD,6,g.LINE))
	popup.add_theme_stylebox_override("hover",g.style(g.HOVER,4))
	popup.add_theme_font_override("font",g.regular)
	popup.add_theme_font_size_override("font_size",17)
	popup.add_theme_constant_override("v_separation",14)
	g.label(title,44,y,137,42,16,g.GRAY)
	g.put(menu,183,y,193,42)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	menu.item_selected.connect(g.designer.choose_option.bind(key,side))

func shape(ed):
	var d = ed.draft.custom
	var cutting = ed.tool==ed.CUT
	heading("DRAWING TOOL",176,"%d / 6"%d.cuts.size() if cutting else "%d / 24"%d.outline.size())
	if ed.sketch:
		g.button("Finish outline",44,221,332,46,ed.set_tool.bind(ed.OUTLINE),g.GOLD,g.INK,17).disabled = d.outline.size()<3
		help("Click each corner in order. The last point connects to the first. Finish the outline to adjust its corners.",283,125)
	else:
		tools(["Outline","Cutouts"],ed.OUTLINE,219)
		mirror(279)
		if cutting:
			help("Drag a rectangle inside the frame for a hole or across an edge for a wheel well. Right-click a cutout to remove it.",328,106)
		else:
			help("Drag a corner to reshape the frame. Click an edge to add a corner. Right-click a corner to remove it.",328,106)
	divider(446)
	heading("FRAME PROPERTIES",462)
	choice("base","Material",505,ed.draft.base)
	step("height","Body height","%d mm"%roundi(d.height*S.STEP*P.METERS*1000),559,d.height,5,12)
	step("slope","Nose drop","%d cells"%d.slope,611,d.slope,0,8)
	divider(674)
	if ed.sketch:
		g.button("Undo last point" if d.outline else "Restore frame",44,692,332,44,ed.undo,g.CARD,g.WHITE,16,g.LINE).disabled = ed.history.is_empty()
	else:
		g.button("Draw from scratch",44,692,332,44,ed.draw_new,g.CARD,g.WHITE,16,g.LINE).tooltip_text = "Clear the frame and draw an outline. Undo restores the previous design."

func armor(ed):
	var b = ed.draft
	heading("DEFAULT ARMOR",176)
	choice("armor","Material",216,b.armor)
	if b.armor==P.EMPTY.armor:
		help("Choose a material to activate both panels.",264,64)
	else:
		step("thickness","Thickness","Level %d"%b.thickness,270,b.thickness,1,5)
	for side in [1,0]:
		var y = 349+176*(1-side)
		var skin = b.custom.skins[side]
		divider(y-14)
		heading("LEFT PANEL" if side==1 else "RIGHT PANEL",y)
		choice("skin","Material",y+39,skin[0],side)
		step("thick","Thickness","Level %d"%skin[1] if skin[1] else "Use default",y+92,skin[1],0,5,side)
	help("Panels are inactive until you enable armor." if b.armor==P.EMPTY.armor else "Choose Use default to inherit the armor settings above.",674,66)

func part_name(it:Dictionary) -> String:
	var robot = g.designer.draft
	if it.kind>=5:
		var mount = (robot.weapons if it.kind==5 else robot.utilities)[it.index]
		return P.options["weapon" if it.kind==5 else "tool"][mount.id][0]
	if it.kind==2:
		return P.options.power[robot.power][0]
	return it.label

func components(ed):
	var items = S.hardware(ed.draft)
	var index = maxi(0,items.find_custom(func(a):return [a.kind,a.index]==ed.selected))
	var part = items[index]
	var page = floori(index/5.0)
	heading("INSTALLED PARTS",176,str(items.size()))
	help("Select a part, then drag it on the grid or use the arrow keys.",205,52)
	for i in range(page*5,mini(page*5+5,items.size())):
		var it = items[i]
		var key = [it.kind,it.index]
		var col = g.RED if key in ed.conflicts else Board.COLORS[it.kind]
		var y = 266+i%5*42
		var name = part_name(it)
		g.button("",44,y,332,38,ed.select_part.bind(key),g.HOVER if index==i else g.CARD,g.WHITE,16,col if index==i or key in ed.conflicts else "")
		g.label(Board.tag(it),54,y,57,38,16,col,g.mono)
		g.label(name,104,y,230,38,16,g.WHITE,g.heavy)
		if key in ed.conflicts:
			g.label("!",341,y,25,38,20,g.RED,g.heavy,1)
		elif index==i:
			g.icon("check",342,y+10,18,col)
	for i in 2:
		var next = (page+2*i-1)*5
		var enabled = next>=0 and next<items.size()
		var target = items[clampi(next,0,items.size()-1)]
		g.button("Next" if i else "Previous",44+223*i,480,109,36,ed.select_part.bind([target.kind,target.index]),g.CARD,g.WHITE if enabled else g.GRAY,15,g.LINE).disabled = not enabled
	g.label("%d / %d"%[page+1,ceili(items.size()/5.0)],154,480,113,36,15,g.GRAY,g.mono,1)
	divider(530)
	heading("POSITION",541,Board.tag(part))
	step("x","Left / right","%+d"%roundi(-part.p.x),578,roundi(-part.p.x),-12,12)
	step("z","Rear / front","%+d"%roundi(part.p.y),623,roundi(part.p.y),-12,12)
	if part.kind>=5:
		var m = (ed.draft.weapons if part.kind==5 else ed.draft.utilities)[part.index]
		step("yaw","Yaw","%d°"%m.yaw,668,m.yaw,-1,360)
		step("pitch","Pitch","%d°"%m.pitch,713,m.pitch,-45,45)
	else:
		help("Use X-ray to see inside. Add or remove parts in Builder.",673,72)

func structure(ed):
	var d = ed.draft.custom
	var hinge = ed.tool==ed.HINGE
	heading("STRUCTURE TOOL",176,"%d / 2"%d.joints.size() if hinge else "%d / 8"%d.braces.size())
	tools(["Braces","Hinges"],ed.BRACE,219)
	if not hinge:
		mirror(280)
		help("Drag between two points on a solid section. Right-click a brace to remove it.",333,94)
		divider(443)
		heading("SUPPORTS",464)
		help("A brace absorbs local damage until it breaks. Keep both ends on the same side of a hinge.",504,101)
		help("Add a hinge to let the front section move independently.",627,85)
		return
	help("Click a row ahead of center to add a hinge. Select a hinge to adjust its settings.",273,85)
	g.button("New",44,366,85,40,ed.select_hinge.bind(-1),g.CARD,g.GOLD if ed.hinge_row<0 else g.WHITE,16,g.LINE)
	for i in d.joints.size():
		var z = d.joints[i][0]
		g.button("Row +%d"%z,139+123*i,366,114,40,ed.select_hinge.bind(z),g.CARD,g.GOLD if ed.hinge_row==z else g.WHITE,16,g.LINE)
	divider(424)
	heading("NEW HINGE" if ed.hinge_row<0 else "HINGE AT ROW +%d"%ed.hinge_row,438)
	choice("mode","Mechanism",480,ed.mode)
	step("limit","Travel","%d°"%ed.limit,534,ed.limit,5,40)
	help(["Tracks uneven floor panels without drawing extra power.","Raises the nose on contact. Draws 360 W.","Swings the nose down on contact. Draws 360 W."][ed.mode],584,80)
	if ed.hinge_row>=0:
		g.button("Remove hinge",44,689,332,44,ed.remove_hinge,g.CARD,g.RED,16,g.LINE)
	else:
		help("Leave two cells between hinges and at the nose. Pose shows maximum travel.",661,88)
