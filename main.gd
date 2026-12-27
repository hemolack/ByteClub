extends "res://interface.gd"

const Parts = preload("res://parts.gd")
const MountBoard = preload("res://mount_board.gd")
const Stage = preload("res://stage.gd")
const Profile = preload("res://profile.gd")
const DamageMap = preload("res://damage_map.gd")
const BAR_WIDTH = 421.0
const Match = preload("res://match.gd")
const Weight = preload("res://weight_class.gd")
# Open is a per-mode opt-in. Only registered tournament choices persist.
var skirmish_open := false
var quick_open := false
var career_open := false
var match_class := -1
var reward_mode := 0
var reward_class := -1
var recorded := false
var prizes := PackedStringArray()
const CareerUI = preload("res://career_ui.gd")
var career_fight := false
var career_prize := 0
var career_round := ""
var profile = Profile.new()
var build:Dictionary:
	get: return profile.build
var stage
var view:SubViewportContainer
var sim
const FightIntro = preload("res://fight_intro.gd")
var intro:FightIntro
var tab := 0
const Art = preload("res://paint_art.gd")
const Livery = preload("res://livery.gd")
var paint_tab := 0
var art_page := 0
var art_mode := 0
var art_class := 0
var art_status := 0
var decal_index := 0
var gallery := false
var color_popup := false
var decal_board:Control
const DECAL_UNDO_LIMIT = 50
var decal_history:Array[Dictionary] = []
var decal_owner:Dictionary
var decal_before:Dictionary
var undo_button:Button
const PALETTES = [
	["01a7a4","ff6124","123349"],["fcb121","1d2431","c03621"],["44308d","dfedf7","eb4c98"],
	["a21f36","eeb549","451729"],["e0ebf2","1c3345","3b86d0"],["313946","a5fd3b","121920"]
]
var chassis_page := 0
var designer = preload("res://designer.gd").new()
const MainMenu = preload("res://main_menu.gd")
const MENU = 8
const PRACTICE = 9
const ROYALE = 10
const TACTICS = 11
const BOT_HUB = 12
const ACHIEVEMENTS = 13
var honors = preload("res://achievement_ui.gd").new()
var steam_awards = preload("res://steam_achievements.gd").new()
var traced_fight := false
const BOT_PRIZE = 100
var bot_hub = preload("res://bot_workshop.gd").new()
var community_rival = {}
var workshop_duel := false
var tactics = preload("res://tactics_editor.gd").new()
const Royale = preload("res://royale.gd")
const RoyaleUI = preload("res://royale_ui.gd")
var royale_hud = RoyaleUI.new()
var diagnostic_pair := 0
var menu:MainMenu
var menu_selection := 0
var section := 0
var material_preview := -1
var slot := "":
	set(value):
		slot = value
		material_preview = -1
var selected_arm := 0
var preview_pending := false
var enemy := 0
const Arena = preload("res://arena.gd")
const ArenaMap = preload("res://arena_map.gd")
var arena_id := Arena.PIT
var family := 0
const RIVALS_PER_PAGE = 5
var rival_page := 0
var rival_group := 0
var rival_refits := false
var rival_division := -1
var dragging := false
var paused := false:
	set(value):
		paused = value
		sfx.freeze(value)
var inspecting := false
var was_paused := false
var damage_pages = [0,0]
const ROWS = 11
var speed := 1.0
var elapsed := 0.0
var finishing := 0.0
var hud := []
var debug_ai := false
var debug_overlay:Control
var timer:Label
var pause_button:Button
var speed_button:Button
var camera_hint:Label
var saved := true
var steam
var steam_online := false
var platform := "Local profile"
var field:LineEdit

const Net = preload("res://steam_match.gd")
var net = Net.new()
var online_side := -1
var online_name := ""
var online_note := ""
var friend_page := -1
var friend_arena := false

func _ready():
	net.changed.connect(online_changed)
	net.failed.connect(online_failed)
	net.started.connect(online_start)
	profile.load_data()
	honors.setup(self)
	profile.garage_saved.connect(steam_awards.sync)
	if not "--script" in OS.get_cmdline_args() and DisplayServer.get_name()!="headless":
		setup_steam()
	net.invited.connect(on_invite)
	bot_hub.setup(self)
	muted = profile.muted
	setup_ui()
	garage(MENU)
	if net.invite_id:
		online_menu()

func scene(arena:bool):
	if view:
		view.free()
	view = SubViewportContainer.new()
	add_child(view)
	view.position = Vector2.ZERO if arena else Vector2(0,82)
	view.size = Vector2(1440,900) if arena else Vector2(964,710)
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	view.add_child(vp)
	var world = Node3D.new()
	vp.add_child(world)
	stage = Stage.new()
	stage.setup(world,arena)

func garage(destination:=0):
	clear_intro()
	career_fight = false
	net.cancel()
	online_side = -1
	online_name = ""
	online_note = ""
	sfx.stop_match()
	sim = null
	scene(false)
	stage.set_build(build)
	page(destination)

func commit():
	saved = profile.save()
	redraw()

func open_designer():
	designer.open(self)

func open_layout():
	if build.has("custom") and not Parts.Structure.hardware(build).is_empty():
		designer.open(self,true)

func page(n:int):
	dragging = false
	if section==BOT_HUB and n!=BOT_HUB:
		stage.set_build(build)
		reset_view()
	if n==MENU:
		if section in [0,1,2]:
			menu_selection = 0
		elif section==6:
			menu_selection = 2
		elif section==5 or (section==4 and friend_arena):
			menu_selection = 3
		elif section!=ACHIEVEMENTS:
			menu_selection = 1
		view.position = MainMenu.ORIGIN
		view.size = MainMenu.VIEW_SIZE
		stage.angle = -0.17
		stage.tilt = 0.39
		stage.zoom = 1.06
		stage.orbit()
	elif section==MENU or (section==7 and n!=7):
		view.position = Vector2(0,82)
		view.size = Vector2(964,710)
		if section==7:
			stage.set_build(build)
		reset_view()
		tab = 0
	if n==4 and section!=4:
		friend_arena = section==5
	section = n
	if n==3:
		reset_rival_picker()
	slot = ""
	redraw()

func change_tab(n:int):
	if n==2 and tab!=2:
		stage.tilt = 0.94
		stage.zoom = 1.08
		stage.angle = 0.43
		stage.orbit()
	tab = n
	page(0)

func choose(key:String):
	slot = key
	family = 0
	if slot=="frame" and build.has("custom"):
		family = Parts.GROUPS.frame.size()
		chassis_page = 0
	elif slot in ["weapon","tool"]:
		selected_arm = clampi(selected_arm,0,maxi(0,current_mounts().size()-1))
	elif slot in Parts.GROUPS:
		for n in Parts.GROUPS[slot].size():
			if build[slot] in Parts.GROUPS[slot][n][1]:
				family = n
	redraw()

func select_family(index:int):
	chassis_page = 0
	family = index
	redraw()

func equip(key:String,i:int):
	if (key=="weapon" and i==Parts.Weapon.EMPTY_MOUNT) or (key=="tool" and i==0):
		return
	if key in Parts.options and Parts.options[key][i][1] not in profile.machines:
		return
	if key=="weapon":
		selected_arm = Parts.add_weapon(build,i)
		slot = "weapon"
	elif key=="tool":
		selected_arm = Parts.add_tool(build,i)
		slot = "tool"
	else:
		Parts.fit(build,key,i)
		slot = "power" if key=="power" else ""
	sfx.menu("click" if key in Parts.TUNE else "fit")
	stage.set_build(build)
	commit()

func redraw():
	if not is_same(decal_owner,build):
		decal_owner = build
		decal_history.clear()
		decal_index = 0
		gallery = false
	decal_before = {}
	undo_button = null
	decal_board = null
	wipe()
	field = null
	if section==ACHIEVEMENTS:
		honors.draw()
		return
	if section==BOT_HUB:
		bot_hub.draw()
		return
	if section==TACTICS:
		tactics.draw()
		return
	if section==7:
		designer.draw()
		return
	if section==MENU:
		menu = MainMenu.new()
		menu.setup(self)
		return
	menu = null
	var online = section==5 or (section==4 and friend_arena)
	var in_workshop = section in [0,1,2]
	panel(0,0,1440,82,INK)
	panel(0,81,1440,1,LINE)
	button("Main menu",28,18,145,46,page.bind(MENU),CARD,WHITE,17,LINE)
	icon("logo",195,9,64,GOLD)
	var mode = "Workshop" if in_workshop else ("Career" if section==6 else ("Online" if online else "Practice"))
	label(mode.to_upper(),270,9,255,62,29,WHITE,title_font)
	if in_workshop:
		for n in 3:
			var x = 536+n*148
			button(["Builder","Machines","Blueprints"][n],x,13,144,56,page.bind(n),INK,GOLD if section==n else GRAY,19)
			if section==n:
				panel(x+12,78,120,4,GOLD,2)
	elif section in [PRACTICE,ROYALE]:
		for format_id in [PRACTICE,ROYALE]:
			var active = section==format_id
			var x = 528 if format_id==PRACTICE else 671
			var w = 133 if format_id==PRACTICE else 222
			button("Duel" if format_id==PRACTICE else "Battle Royale",x,13,w,56,page.bind(format_id),INK,GOLD if active else GRAY,19)
			if active:
				panel(x+8,78,w-16,4,GOLD,2)
		if net.invite_id:
			button("Invite",906,16,98,48,online_menu,CARD,BLUE,16,LINE)
	elif net.invite_id and not online:
		button("Steam invite",765,16,177,48,online_menu,CARD,BLUE,18,LINE)
	account_bar()
	if section==6:
		CareerUI.new().draw(self)
		return
	shade(0,82,964,201,"080e16ff","080e1600")
	shade(0,551,964,241,"080e1600","080e16ff")
	label("ASSEMBLY BAY   /   01" if in_workshop else "YOUR ROBOT",40,109,380,25,16,GOLD,mono)
	var name_label = label(build.name.to_upper(),36,128,770,77,54,WHITE,title_font)
	var width = minf(706,title_font.get_string_size(name_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,54).x)
	if in_workshop:
		icon_button("edit",60+width,150,38,38,rename_bot,"Rename robot",WHITE,"16212dce")
	icon_button("rotate",40,616,40,40,reset_view,"Reset view",WHITE,"131d29da")
	panel(85,616,209,40,"121b26cd",5)
	label("Drag to orbit  /  Scroll zoom",91,616,197,40,15,"dce5ef",regular,1)
	if section==0 and slot=="" and tab==0:
		tactics_button(701,105,229,47)
	if in_workshop:
		panel(304,616,213,40,"111d29f2",5)
		label(Weight.description(Weight.of(build)),304,616,213,40,17,BLUE,heavy,1)
	else:
		weight_selector(build,quick_open if online else skirmish_open,304,616)
	show_stats()
	panel(964,82,476,710,BG)
	panel(964,82,1,710,LINE)
	match section:
		0: builder()
		1: machines()
		2: plans()
		3: rivals()
		4: arenas()
		5: online_panel()
		PRACTICE: practice_panel()
		ROYALE: RoyaleUI.setup_panel(self)
	if section==0 and slot in ["base","armor"]:
		material_actions()
	elif in_workshop:
		workshop_footer()
	elif not online:
		practice_footer()
	else:
		panel(0,792,1440,108,INK)
		if not net.state:
			button("Back to online" if section==4 else "Workshop",990,815,424,59,page.bind(5 if section==4 else 0),CARD,WHITE,19,LINE)
			label("CURRENT ROBOT",40,807,300,30,15,GRAY,mono)
			label(build.name,40,834,400,42,26,WHITE,heavy)
			label("FRIEND ARENA",526,807,229,30,15,GRAY,mono)
			button(Arena.NAMES[arena_id],526,837,204,39,page.bind(4),CARD,BLUE,17,LINE)
	if not saved:
		label("Save failed · check user folder permissions",420,94,510,32,16,RED,heavy,2)

func account_bar():
	var record = label("%d W   /   %d L"%[profile.wins,profile.losses],1021,18,154,46,17,GRAY,mono,2)
	record.tooltip_text = platform
	record.mouse_filter = Control.MOUSE_FILTER_STOP
	panel(1197,26,1,30,LINE)
	icon("cash",1223,28,26,GOLD)
	label("$%d"%profile.cash,1261,16,104,48,23,WHITE,heavy)
	icon_button("mute" if muted else "sound",1364,19,44,44,toggle_sound,"Toggle sound",GRAY,BG)

func toggle_sound():
	muted = not muted
	profile.muted = muted
	sfx.menu("toggle")
	commit()

func rename_bot():
	if field:
		return
	field = LineEdit.new()
	field.max_length = 15
	field.text = build.name
	field.add_theme_font_size_override("font_size",31)
	field.add_theme_font_override("font",heavy)
	field.add_theme_stylebox_override("normal",style(BG,4,GOLD))
	put(field,39,139,404,57)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.grab_focus()
	field.select_all()
	field.text_submitted.connect(save_name)
	icon_button("check",450,139,56,57,func(): save_name(field.text),"Save name",MINT)
	icon_button("close",512,139,56,57,redraw,"Cancel")

func save_name(value:String):
	if not value.strip_edges().is_empty():
		build.name = value.strip_edges()
	commit()

func reset_view():
	stage.angle = 0
	stage.zoom = 1
	stage.tilt = 0.54
	stage.orbit()

func weight_selector(robot:Dictionary,is_open:bool,x:int,y:int):
	var division = Weight.of(robot)
	var shade_color = RED if division==Weight.OVER else BLUE
	var auto = button(Weight.description(division),x,y,202,40,set_open.bind(false),CARD,GRAY if is_open else shade_color,16,LINE if is_open else shade_color)
	auto.tooltip_text = "Automatic by total mass. Light up to 35 kg, Middle 50 kg, Cruiser 70 kg, Heavy 100 kg."
	var open = button("Open",x+209,y,83,40,set_open.bind(true),CARD,GOLD if is_open else GRAY,16,GOLD if is_open else LINE)
	open.tooltip_text = "Open removes weight limits. Normal equipment and power requirements still apply."

func set_open(value:bool):
	if net.state or sim:
		return
	if section==6:
		if not profile.career.grid.is_empty():
			return
		career_open = value
	elif section==5 or (section==4 and friend_arena):
		quick_open = value
		online_note = ""
	else:
		skirmish_open = value
		if section==3:
			reset_rival_picker()
	redraw()

func armor_text(s:Dictionary) -> String:
	if s.has("design") and s.plate_hp:
		return "%d + %d"%[s.design.skins[1].hp,s.design.skins[0].hp]
	return "2 x %d"%s.plate_hp if s.plate_hp else "None"

func show_stats():
	var s = Parts.stats(build)
	var status = "%d / %d W"%[s.draw,s.available]
	if s.air>build.air*Parts.AIR_CAP:
		status = "Air short by %d W"%(s.air-build.air*Parts.AIR_CAP)
	elif s.hydraulics>build.hydraulics*Parts.HYD_CAP:
		status = "Hydraulics short by %d W"%(s.hydraulics-build.hydraulics*Parts.HYD_CAP)
	var col = MINT if s.ready else RED
	button("",606,616,324,40,finish_build.bind("power"),"111d29f2",WHITE,15,LINE)
	icon("power",620,626,20,col)
	label(status,650,616,240,40,16,col,mono)
	icon("right",898,626,20,GRAY)
	if section==0 and slot in ["base","armor"]:
		return # The material comparison replaces the normal stat strip.
	var stats = [
		["mass","Mass","%.2f kg"%s.mass,s.mass/float(Weight.LIMITS.back())],
		["frame","Hull","%d HP"%s.hp,s.hp/150.0],
		["armor","Armor",armor_text(s),s.plate_hp/361.0],
		["speed","Speed","%.1f m/s"%(s.speed*Parts.METERS),s.speed/9.0],
		["weapon","Damage","%.1f /s"%s.dps,s.dps/32.0],
		["power","Runtime","%.1f s"%s.runtime,s.runtime/60.0]]
	for i in stats.size():
		var data = stats[i]
		var x = 40+i*150
		icon(data[0],x,690,20,GOLD)
		label(data[1].to_upper(),x+29,686,116,28,16,GRAY,mono)
		label(data[2],x,711,146,39,23,WHITE,heavy)
		meter(x,758,136,4,data[3],GOLD)

func tactics_button(x,y,w,h):
	var locked = Parts.Tactics.WORKSTATION not in profile.machines
	var text = "Unlock tactics" if locked else "Combat tactics"
	if build.has("tactics"):
		text = "Tactics  /  "+("Priorities" if build.tactics.tier==Parts.Tactics.BASIC else "Visual")
	var btn = button(text,x,y,w,h,tactics.open.bind(self),CARD,GRAY if locked else BLUE,17,LINE)
	btn.tooltip_text = "Buy the %s in Machines"%Parts.SHOPS[Parts.Tactics.WORKSTATION][0] if locked else "Edit priorities and visual AI programs"

func builder():
	for n in 3:
		var x = 990+n*144
		button(["Parts","Tuning","Paint"][n],x,106,136,47,change_tab.bind(n),CARD if n==tab else BG,GOLD if n==tab else GRAY,18)
	panel(990,170,424,1,LINE)
	if slot in ["weapon","tool"]:
		mount_panel()
		return
	if slot=="power":
		power_panel()
		return
	if slot:
		choices()
		return
	match tab:
		0:
			var i = 0
			for key in Parts.SLOTS:
				var y = 187+i*83
				button("",990,y,424,73,choose.bind(key),CARD,WHITE,18,"2b3948")
				icon(key,1010,y+22,29,GOLD)
				label(Parts.SLOTS[key].to_upper(),1060,y+7,300,24,15,GRAY,mono)
				var text:String
				if key=="weapon":
					text = "%d mounted   /   Edit"%build.weapons.size() if build.weapons else "Add a weapon"
				elif key=="tool":
					text = "%d mounted   /   Edit"%build.utilities.size() if build.utilities else "Add a utility"
				elif key=="power":
					text = "%s   x%d"%[Parts.options.power[build.power][0],build.sources]
				else:
					text = Parts.options[key][build[key]][0]
				if key=="frame":
					label(Parts.frame_name(build),1060,y+28,208,35,20,WHITE,heavy)
					if build.has("custom") and not Parts.Structure.hardware(build).is_empty():
						button("Layout",1278,y+13,119,46,open_layout,BG,BLUE,17,LINE).tooltip_text = "Position components on this robot"
					else:
						button("Design…",1278,y+13,119,46,open_designer,BG,GOLD,17,LINE)
				else:
					label(text,1060,y+28,308,35,20,WHITE,heavy)
					icon("right",1372,y+26,20,GRAY)
				i += 1
		1: tuning()
		2: paint()

func choices():
	var key = {"catalog":"weapon","gadgets":"tool","source":"power"}.get(slot,slot)
	var back = key if slot!=key else ""
	icon_button("left",990,187,42,40,choose.bind(back),"Back to parts")
	label("Add weapon" if key=="weapon" else ("Source type" if key=="power" else Parts.SLOTS[key]),1045,185,365,44,24,WHITE,heavy)
	if key=="frame":
		button("Chassis Studio",1264,187,150,40,open_designer,CARD,GOLD,16,LINE)
	var entries = Parts.options[key]
	var current = Parts.stats(build)
	if key in ["base","armor"]:
		material_choices(entries,current)
		return
	var ids = range(1 if key=="tool" else 0,entries.size())
	var start = 236
	if key in Parts.GROUPS:
		var groups = Parts.GROUPS[key]
		if key=="frame":
			groups = groups+[["My chassis",[]]]
		var cols = 2 if key=="tool" else 3
		var width = 432.0/cols
		for n in groups.size():
			button(groups[n][0],990+n%cols*width,235+int(float(n)/cols)*40,width-8,34,select_family.bind(n),GOLD if n==family else CARD,INK if n==family else WHITE,15)
		if key=="frame" and family==Parts.GROUPS.frame.size():
			saved_chassis()
			return
		ids = groups[family][1]
		start = 279 if key in ["frame","tool"] else 320
	var spacing = mini(104,int((780-start)/float(ids.size())))
	for row in ids.size():
		var i = ids[row]
		var entry = entries[i]
		var locked = entry[1] not in profile.machines
		var active = key not in ["weapon","tool"] and i==build[key] and not (key=="frame" and build.has("custom"))
		var y = start+row*spacing
		var alt = build.duplicate(true)
		if key=="weapon":
			Parts.add_weapon(alt,i)
		elif key=="tool":
			Parts.add_tool(alt,i)
		else:
			Parts.fit(alt,key,i)
		var s = Parts.stats(alt)
		button("",990,y,424,spacing-5,page.bind(1) if locked else equip.bind(key,i),CARD,WHITE,18,GOLD if active else LINE)
		label(entry[0],1006,y+4,358,32,19,GOLD if active else WHITE,heavy)
		var detail = entry[2]
		if key=="tool" and i in Parts.RIGHTERS:
			# Show the mass with the minimum pressure modules needed for this build.
			var kg = s.mass+maxi(0,ceili(float(s.air)/Parts.AIR_CAP)-alt.air)*Parts.AIR_KG
			kg += maxi(0,ceili(float(s.hydraulics)/Parts.HYD_CAP)-alt.hydraulics)*Parts.HYD_KG
			detail = "%.2f s at %.1f kg   /   %d s recharge"%[Parts.righting_time(i,kg),kg,Parts.RIGHTERS[i].reset]
		label(detail,1006,y+33,398,26,15,GRAY)
		var change = "%+.1f kg   %+d HP   %+.1f DPS   %+.1f s"%[s.mass-current.mass,s.hp-current.hp,s.dps-current.dps,s.runtime-current.runtime]
		if key=="weapon":
			change = "%d kg   /   %s"%[entry[3],Parts.requirements(i,build.output)]
			if Parts.integrated(i):
				change = "Fits matching frame   /   "+Parts.requirements(i,build.output)
		elif key=="tool":
			change = Parts.tool_rating(i)
		elif key=="power":
			change = "%d kg   /   %d W   /   %d HP"%[entry[3],Parts.OUTPUT[i],Match.Components.SOURCE_HP[i]]
		elif build.frame in Parts.BODY and alt.frame not in Parts.BODY and not active:
			change = "Removes integrated spinner"
		label(("Unlock in Machines · "+Parts.SHOPS[entry[1]][0]) if locked else change,1006,y+59,398,28,15,GOLD if locked else MINT,mono)
		if active:
			label("Equipped",1290,y+4,108,32,16,GOLD,heavy,2)
		else:
			icon("lock" if locked else "right",1375,y+11,18,GRAY)

	if key=="tool" and family==1:
		panel(990,602,424,162,CARD,6,LINE)
		label("AUTO RECOVERY",1006,610,390,28,16,GOLD,mono)
		label("Starts when upside down. Beat the 3 s count.",1006,639,396,25,15,WHITE)
		label("More weight or less power slows recovery.",1006,665,396,25,15,GRAY)
		label("Fit air or hydraulics under Power systems.",1006,691,396,25,15,GRAY)
		label("Mount a backup for repeat flips.",1006,717,396,25,15,GRAY)

func preview_material(index:int):
	material_preview = -1 if index==build[slot] else index
	redraw()

func material_choices(entries:Array,current:Dictionary):
	var preview = {}
	var spacing = 90 if slot=="armor" else 104
	for i in entries.size():
		var entry = entries[i]
		var active = i==build[slot]
		var selected = i==material_preview
		var locked = entry[1] not in profile.machines
		var y = 236+i*spacing
		var stats = current
		if not active:
			var candidate = build.duplicate(true)
			Parts.fit(candidate,slot,i)
			stats = Parts.stats(candidate)
		if selected:
			preview = stats
		var edge = GOLD if active else (BLUE if selected else LINE)
		button("",990,y,424,spacing-5,preview_material.bind(i),"163040" if selected else CARD,WHITE,18,edge)
		label(entry[0],1006,y+3,206,30,19,GOLD if active else WHITE,heavy)
		if active or selected:
			label("Equipped" if active else "Preview",1276,y+3,122,30,16,edge,heavy,2)
		elif locked:
			label(Parts.SHOPS[entry[1]][0],1208,y+3,164,30,15,GRAY,regular,2)
		if locked:
			icon("lock",1248 if selected else 1380,y+9,17,GRAY)
		label(entry[2],1006,y+30,396,25,15,GRAY)
		var hp = "%d hull HP"%stats.hp
		if slot=="armor":
			hp = armor_text(stats)+" HP" if stats.plate_hp else "No armor"
		var division = Weight.NAMES[Weight.for_mass(stats.mass)]
		label("%.2f kg   /   %s   /   %s"%[stats.mass,hp,division],1006,y+spacing-35,396,26,15,BLUE if selected else MINT,mono)
	material_comparison(current,preview)

func material_comparison(current:Dictionary,preview:Dictionary):
	panel(0,675,964,225,INK)
	panel(0,675,964,1,LINE)
	label("ROBOT STATS",40,687,171,33,16,GRAY,mono)
	label(Parts.options[slot][build[slot]][0],40,728,171,38,18,GOLD,heavy)
	var comparing = not preview.is_empty()
	if comparing:
		panel(28,774,908,44,"122634",5)
		label(Parts.options[slot][material_preview][0],40,776,171,40,18,BLUE,heavy)
		label("Change",40,833,171,38,18,WHITE,heavy)
	else:
		label("Select a material to compare it with the equipped one.",40,792,885,48,19,GRAY)
	# plate_hp is the mean for custom chassis with different left and right plates.
	var armor = slot=="armor"
	var columns = [
		["Mass","mass","%.2f kg",1,-1],
		["Armor HP" if armor else "Hull HP","plate_hp" if armor else "hp","%d",2 if armor else 1,1],
		["Speed","speed","%.2f m/s",Parts.METERS,1],
		["Draw","draw","%d W",1,-1],
		["Runtime","runtime","%.2f s",1,1]]
	for i in columns.size():
		var col = columns[i]
		var x = 202+i*122
		label(col[0],x,687,116,33,16,GRAY,heavy,2)
		# Round first so each difference agrees with the two displayed totals.
		var before = snappedf(current[col[1]]*col[3],0.01)
		label(col[2]%before,x,728,116,38,17,WHITE,mono,2)
		if comparing:
			var after = snappedf(preview[col[1]]*col[3],0.01)
			label(col[2]%after,x,776,116,40,17,BLUE,mono,2)
			var delta = after-before
			var change = col[2].replace("%","%+")%delta if delta else "—"
			var tint = MINT if delta*col[4]>0 else RED
			label(change,x,833,116,38,17,tint if delta else GRAY,mono,2)
	var division = Weight.for_mass(current.mass)
	label("Class",812,687,116,33,16,GRAY,heavy,2)
	label(Weight.NAMES[division],812,728,116,38,17,WHITE,mono,2)
	if comparing:
		var projected = Weight.for_mass(preview.mass)
		label(Weight.NAMES[projected],812,776,116,40,17,BLUE,mono,2)
		var direction = "Up" if projected>division else "Down"
		var color = RED if projected==Weight.OVER else BLUE
		label(direction if projected!=division else "—",812,833,116,38,17,color if projected!=division else GRAY,mono,2)

func material_actions():
	panel(964,792,476,108,INK)
	panel(964,792,476,1,LINE)
	button("Cancel",990,818,155,55,choose.bind(""),CARD,WHITE,18,LINE)
	if material_preview<0:
		var apply = button("Apply",1157,818,257,55,Callable(),CARD,GRAY,19)
		apply.disabled = true
		apply.mouse_default_cursor_shape = Control.CURSOR_ARROW
		apply.add_theme_stylebox_override("disabled",style(CARD,6,LINE))
		apply.add_theme_color_override("font_disabled_color",Color(GRAY))
		return
	var machine = Parts.options[slot][material_preview][1]
	if machine not in profile.machines:
		button("Machines",1157,806,257,47,page.bind(1),CARD,GOLD,18,LINE)
		label("Requires "+Parts.SHOPS[machine][0],1157,856,257,30,15,GOLD,regular,1)
	else:
		button("Apply",1157,818,257,55,equip.bind(slot,material_preview),GOLD,INK,19)

func saved_chassis():
	var designs = profile.designs
	if designs.is_empty():
		label("No saved chassis yet",990,397,424,46,23,WHITE,heavy,1)
		label("Create a frame in Chassis Studio to use it here.",990,450,424,40,17,GRAY,regular,1)
		button("Open Chassis Studio",1036,512,332,51,open_designer,CARD,GOLD,18,LINE)
		return
	var pages = ceili(designs.size()/5.0)
	chassis_page = clampi(chassis_page,0,pages-1)
	var fitted = Parts.design_of(build) if build.has("custom") else {}
	for i in range(chassis_page*5,mini(designs.size(),chassis_page*5+5)):
		var doc = designs[i]
		var active = fitted==doc
		var machine = Parts.required_machine(doc,profile.machines)
		var y = 282+i%5*86
		var stats = Parts.Structure.analyze(Parts.frame_draft(doc),Parts.options)
		panel(990,y,424,79,CARD,6,GOLD if active else LINE)
		label(doc.shape.name,1004,y+6,275,31,19,WHITE,heavy).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var details = "%s  /  %.2f kg  /  %d HP"%[Parts.MATERIALS[doc.base][0],stats.mass,stats.hp]
		if machine:
			details = "Requires "+machine
		elif build.frame in Parts.BODY:
			details = "Removes integrated spinner"
		label(details,1004,y+39,292,30,15,GOLD if machine or build.frame in Parts.BODY else GRAY)
		if active:
			label("Fitted",1291,y+16,108,46,17,MINT,heavy,1)
		elif machine:
			button("Machines",1287,y+16,112,46,page.bind(1),BG,GOLD,16,LINE)
		else:
			button("Use frame",1287,y+16,112,46,equip_chassis.bind(i),BG,BLUE,16,LINE)
	if pages>1:
		icon_button("left",990,719,54,44,turn_chassis.bind(-1),"Previous chassis")
		label("%d / %d"%[chassis_page+1,pages],1044,719,316,44,17,GRAY,mono,1)
		icon_button("right",1360,719,54,44,turn_chassis.bind(1),"Next chassis")

func turn_chassis(delta:int):
	chassis_page = posmod(chassis_page+delta,ceili(profile.designs.size()/5.0))
	redraw()

func equip_chassis(index:int):
	var doc = profile.designs[index]
	if Parts.required_machine(doc,profile.machines):
		return
	Parts.apply_design(build,doc)
	slot = ""
	stage.set_build(build)
	sfx.menu("fit")
	commit()

func tuning():
	var n = 0
	for key in Parts.TUNE:
		var y = 188+n*91
		var count = 3 if key in Parts.options else 5
		var v = build[key]
		var low = 0 if key in Parts.options else 1
		var value = Parts.options[key][v][0] if low==0 else str(v)+" / 5"
		label("Fallback AI" if key=="aim" and build.has("tactics") else Parts.TUNE[key],992,y,225,36,18,WHITE,heavy)
		icon_button("minus",1220,y,40,38,equip.bind(key,posmod(v-low-1,count)+low),"Previous")
		label(value,1260,y,112,38,18,GOLD,heavy,1)
		icon_button("plus",1372,y,40,38,equip.bind(key,posmod(v-low+1,count)+low),"Next")
		if low==1:
			meter(993,y+53,417,5,float(v)/5,GOLD)
		else:
			label(Parts.options.aim[v][2],992,y+42,424,30,16,GRAY)
		n += 1
	tactics_button(990,569,424,54)
	label("High output increases demand. Check the",992,666,425,30,17,GRAY)
	label("power budget after tuning.",992,695,425,30,17,GRAY)

func paint():
	for i in 3:
		var active = paint_tab==i
		button(["Colors","Patterns","Decals"][i],990+i*144,184,136,41,paint_page.bind(i),GOLD if active else CARD,INK if active else WHITE,17)
	match paint_tab:
		0: color_panel()
		1: paint_gallery(false)
		2:
			decal_index = clampi(decal_index,0,maxi(0,build.look.decals.size()-1))
			snapshot_decals()
			if gallery or build.look.decals.is_empty():
				paint_gallery(true)
			else:
				edit_decal()

func paint_page(i:int):
	if i!=paint_tab:
		art_page = 0
		art_status = 0
		art_mode = 0
		art_class = 0
	paint_tab = i
	gallery = false
	redraw()

func preview_paint():
	stage.repaint(stage.model,build)
	if is_instance_valid(decal_board):
		decal_board.queue_redraw()

func apply_paint():
	preview_paint()
	commit()

func set_finish(value:int):
	build.look.finish = value
	apply_paint()

func palette(i:int):
	sfx.menu("spray")
	var scheme = PALETTES[i]
	build.look.body = scheme[0]
	build.look.accent = scheme[1]
	build.look.ink = scheme[2]
	apply_paint()

func swatch(data:Dictionary,key:String,color:String,x:int,y:int,w:int,h:int):
	var picker = ColorPickerButton.new()
	picker.name = "Pick_"+key
	picker.edit_alpha = false
	picker.color = Color(color)
	picker.tooltip_text = "Pick a color or enter a hex value"
	picker.add_theme_stylebox_override("normal",style(INK,5,LINE))
	put(picker,x,y,w,h)
	picker.mouse_filter = Control.MOUSE_FILTER_STOP
	picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	picker.picker_created.connect(func():
		var background = style(BG,7,LINE)
		background.set_content_margin_all(10)
		picker.get_popup().add_theme_stylebox_override("panel",background)
		var wheel = picker.get_picker()
		wheel.edit_alpha = false
		wheel.picker_shape = ColorPicker.SHAPE_HSV_RECTANGLE)
	picker.pressed.connect(func():
		sfx.menu("click")
		color_popup = true)
	picker.color_changed.connect(func(c:Color):
		data[key] = c.to_html(false)
		preview_paint())
	picker.popup_closed.connect(func():
		color_popup = false
		if key=="color":
			record_decals()
		sfx.menu("spray")
		commit.call_deferred())

func color_panel():
	var look = build.look
	label("PAINT COLORS",992,247,214,26,16,GRAY,mono)
	label("Click a swatch to edit",1170,247,244,26,16,GRAY,regular,2)
	for i in 3:
		var y = 284+i*72
		var key = ["body","accent","ink"][i]
		var hex:String = [Parts.body_color(build),Parts.accent_color(build),look.ink][i]
		panel(990,y,424,64,CARD,6)
		swatch(look,key,hex,998,y+7,87,50)
		label(["Body","Accent","Pattern ink"][i],1104,y+7,165,49,19,WHITE,heavy)
		label("#"+hex.to_upper(),1254,y+7,141,49,18,GRAY,mono,2)
	label("FINISH",992,514,418,26,16,GRAY,mono)
	for i in 2:
		var active = look.finish==i
		button(["Matte","Glossy"][i],990+i*216,551,208,51,set_finish.bind(i),CARD,GOLD if active else WHITE,18,GOLD if active else LINE)
	label("COLOR PRESETS",992,630,420,26,16,GRAY,mono)
	for i in PALETTES.size():
		var x = 990+i*72
		button("",x,668,64,57,palette.bind(i),CARD,WHITE,16,LINE)
		panel(x+5,673,54,28,PALETTES[i][0],2)
		panel(x+5,703,26,17,PALETTES[i][1],2)
		panel(x+33,703,26,17,PALETTES[i][2],2)
	label("Blueprints save your complete paint design.",992,737,424,32,16,GRAY)

func choose_art(decal:bool,id:int):
	var catalog = Livery.DECALS if decal else Livery.PATTERNS
	if id<0 or id>=catalog.size() or not Livery.unlocked(catalog[id],profile.wins,profile.progress):
		return
	sfx.menu("click" if decal else "spray")
	if decal:
		var d = Livery.sticker(id)
		build.look.decals.append(d)
		decal_index = build.look.decals.size()-1
		gallery = false
		record_decals()
	else:
		build.look.pattern = id
	apply_paint()

func art_control(mode:String,id:int,x:int,y:int,w:int,h:int) -> Control:
	var art = Art.new()
	art.mode = mode
	art.item = id
	art.build = build
	art.font = title_font
	art.clip_contents = true
	put(art,x,y,w,h)
	return art

func gallery_filter(options:Array,key:String,x:int,y:int,width:int):
	var menu = OptionButton.new()
	menu.name = key
	menu.fit_to_longest_item = false
	menu.add_theme_font_override("font",heavy)
	menu.add_theme_font_size_override("font_size",15)
	menu.add_theme_color_override("font_color",Color(BLUE if get(key) else WHITE))
	for state in ["normal","hover","pressed"]:
		var box = style(CARD if state=="normal" else HOVER,5,LINE)
		box.content_margin_left = 8
		box.content_margin_right = 6
		menu.add_theme_stylebox_override(state,box)
	for option in options:
		menu.add_item(option)
	menu.select(get(key))
	menu.item_selected.connect(func(index):
		set(key,index)
		gallery_page(0)
	)
	put(menu,x,y,width,36)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func gallery_page(index:int):
	art_page = index
	redraw()

func paint_gallery(decal:bool):
	var items = Livery.DECALS if decal else Livery.PATTERNS
	var results = []
	var owned = 0
	for i in items.size():
		var item = items[i]
		var unlocked = Livery.unlocked(item,profile.wins,profile.progress)
		owned += int(unlocked)
		if art_mode and item[2]!=art_mode-2:
			continue
		if art_class and item[3]!=art_class-1:
			continue
		if (art_status==1 and not unlocked) or (art_status==2 and unlocked):
			continue
		results.append(i)
	gallery_filter(["All modes","Solo wins"]+Livery.MODES,"art_mode",990,236,139)
	gallery_filter(["All classes"]+Livery.CLASSES,"art_class",1135,236,126)
	var pages = maxi(1,ceili(results.size()/8.0))
	art_page = clampi(art_page,0,pages-1)
	if pages>1:
		icon_button("left",1268,236,38,36,gallery_page.bind(posmod(art_page-1,pages)),"Previous page")
		icon_button("right",1376,236,38,36,gallery_page.bind((art_page+1)%pages),"Next page")
	label("%d / %d"%[art_page+1,pages] if results else "—",1304,236,74,36,15,WHITE,mono,1)
	if results.is_empty():
		label("No matches. Try a different filter.",990,395,424,57,18,GRAY,heavy,1)
	for slot_index in mini(8,results.size()-8*art_page):
		var i = results[art_page*8+slot_index]
		var item = items[i]
		var x = 990+(slot_index%2)*216
		var y = 282+floori(slot_index/2.0)*79
		var active = not decal and i==build.look.pattern
		var locked = not Livery.unlocked(item,profile.wins,profile.progress)
		var tile = button("",x,y,208,71,choose_art.bind(decal,i),CARD,WHITE,16,GOLD if active else LINE)
		tile.disabled = locked
		tile.add_theme_stylebox_override("disabled",style("151e29",5,LINE))
		tile.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
		panel(x+8,y+8,56,55,INK,3)
		var art = art_control("decal" if decal else "pattern",i,x+9,y+9,54,53)
		art.modulate.a = 0.78 if locked else 1.0
		var group = Livery.group_name(item)
		label(item[0],x+72,y+2,134,25,16,WHITE,heavy)
		label(group,x+72,y+25,134,20,13,GRAY)
		var caption = "Applied" if active else ("Add" if decal else "Apply")
		if locked:
			icon("lock",x+72,y+49,14,GRAY)
			caption = Livery.condition(item,profile.wins,profile.progress)
			tile.tooltip_text = group+"   /   "+caption
			if item[4]==Livery.Goal.MASTERY:
				var missing = PackedStringArray()
				for division in Livery.CLASSES.size():
					if not profile.progress.get(Livery.key(item[2],division,Livery.Goal.WINS),0):
						missing.append(Livery.CLASSES[division])
				tile.tooltip_text = "Win in these remaining classes\n"+", ".join(missing)
		label(caption,x+72+(18 if locked else 0),y+44,115,23,14,GRAY if locked else (GOLD if active else MINT),heavy)
	var footer = 618 if decal else 727
	label("%d / %d unlocked"%[owned,items.size()],992,footer,251,36,16,MINT,mono)
	gallery_filter(["Show all","Unlocked","Locked"],"art_status",1264,footer,150)
	if decal:
		decal_undo_button(990,694,120,50)
		if build.look.decals:
			button("Back to layers",1120,694,294,50,paint_page.bind(2),CARD,WHITE,17,LINE)
	else:
		paint_slider("Scale",build.look,"scale",40,200,613,"%")
		paint_slider("Rotation",build.look,"angle",0,359,669,"°")

func paint_slider(title:String,data:Dictionary,key:String,low:int,high:int,y:int,suffix:String):
	label(title,992,y,104,39,17,WHITE,heavy)
	var value = label(str(data[key])+suffix,1335,y,78,39,17,GOLD,mono,2)
	var slider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 1
	slider.value = data[key]
	for track in ["slider","grabber_area","grabber_area_highlight"]:
		var rail = style("37485c" if track=="slider" else GOLD,3)
		rail.content_margin_top = 3
		rail.content_margin_bottom = 3
		slider.add_theme_stylebox_override(track,rail)
	put(slider,1100,y+9,230,23)
	slider.mouse_filter = Control.MOUSE_FILTER_STOP
	slider.drag_started.connect(func(): slider.set_meta("sliding",true))
	slider.value_changed.connect(func(v):
		data[key] = int(v)
		value.text = str(int(v))+suffix
		preview_paint()
		# A track click can emit value_changed before drag_started.
		if not slider.has_meta("sliding"):
			save_slider.call_deferred(slider))
	slider.drag_ended.connect(func(_changed):
		slider.remove_meta("sliding")
		save_slider(slider))

func save_slider(slider:HSlider):
	if is_instance_valid(slider) and slider.is_inside_tree() and not slider.has_meta("sliding"):
		if decal_board:
			record_decals()
		saved = profile.save()

func snapshot_decals():
	decal_before = {"layers":build.look.decals.duplicate(true),"index":decal_index}

func record_decals():
	# Snapshot once per completed gesture, ignoring clicks that did not edit a layer.
	if decal_before.is_empty() or (decal_before.layers==build.look.decals and decal_before.index==decal_index):
		return
	decal_history.append(decal_before)
	if decal_history.size()>DECAL_UNDO_LIMIT:
		decal_history.pop_front()
	snapshot_decals()
	if is_instance_valid(undo_button) and undo_button.disabled:
		set_decal_button(undo_button,true)

func undo_decal():
	if decal_history.is_empty() or not is_same(decal_owner,build):
		return
	var previous = decal_history.pop_back()
	build.look.decals = previous.layers
	decal_index = previous.index
	gallery = false
	apply_paint()

func set_decal_button(control:Button,enabled:bool):
	control.disabled = not enabled
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	control.add_theme_stylebox_override("disabled",style("141e2a",6,LINE))
	control.add_theme_color_override("font_disabled_color",Color("788698"))

func decal_undo_button(x:int,y:int,w:int,h:int):
	undo_button = button("Undo",x,y,w,h,undo_decal,CARD,WHITE,17,LINE)
	undo_button.tooltip_text = "Undo the last decal edit (Ctrl+Z)"
	set_decal_button(undo_button,not decal_history.is_empty())

func layer_action(action:String):
	var layers = build.look.decals
	match action:
		"add": gallery = true
		"prev": decal_index = posmod(decal_index-1,layers.size())
		"next": decal_index = posmod(decal_index+1,layers.size())
		"remove":
			layers.remove_at(decal_index)
			decal_index = maxi(0,decal_index-1)
		"copy":
			var d = layers[decal_index].duplicate()
			d.x = d.x+24 if d.x<76 else d.x-24
			layers.append(d)
			decal_index = layers.size()-1
		"raise":
			layers.append(layers.pop_at(decal_index))
			decal_index = layers.size()-1
		"lower":
			layers.push_front(layers.pop_at(decal_index))
			decal_index = 0
	if action in ["add","prev","next"]:
		redraw()
		return
	record_decals()
	apply_paint()

func edit_decal():
	var layers = build.look.decals
	var d = layers[decal_index]
	label("DECAL LAYERS",990,245,145,32,16,GRAY,mono)
	decal_undo_button(1140,238,104,44)
	button("+  Add decal",1254,238,160,44,layer_action.bind("add"),CARD,GOLD,17,LINE)
	panel(990,294,424,53,CARD,5)
	icon_button("left",996,300,40,41,layer_action.bind("prev"),"Previous layer")
	icon_button("right",1368,300,40,41,layer_action.bind("next"),"Next layer")
	label("%d / %d    %s"%[decal_index+1,layers.size(),Livery.DECALS[d.id][0]],1037,294,330,53,19,WHITE,heavy,1)
	decal_board = art_control("board",0,990,361,203,203)
	decal_board.selected = decal_index
	decal_board.mouse_filter = Control.MOUSE_FILTER_STOP
	decal_board.mouse_default_cursor_shape = Control.CURSOR_CROSS
	decal_board.changed.connect(preview_paint)
	decal_board.committed.connect(func():
		record_decals()
		saved = profile.save())
	label("Drag to position",1213,357,201,32,18,WHITE,heavy)
	label("Front edge is below.",1213,386,201,27,16,GRAY)
	swatch(d,"color",d.color,1213,422,72,44)
	label("#"+d.color.to_upper(),1295,422,120,44,18,WHITE,mono,2)
	var front = button("Bring to Front",1213,480,201,41,layer_action.bind("raise"),CARD,WHITE,16,LINE)
	var back = button("Send to Back",1213,525,201,41,layer_action.bind("lower"),CARD,WHITE,16,LINE)
	set_decal_button(front,decal_index<layers.size()-1)
	set_decal_button(back,decal_index>0)
	paint_slider("Size",d,"size",20,170,572,"%")
	paint_slider("Rotation",d,"angle",0,359,616,"°")
	if d.id==0:
		paint_slider("Number",d,"number",0,99,660,"")
	button("Duplicate",990,717,208,47,layer_action.bind("copy"),CARD,WHITE,17,LINE)
	button("Remove",1206,717,208,47,layer_action.bind("remove"),CARD,RED,17,LINE)

func go_back():
	if section==BOT_HUB:
		bot_hub.back()
	elif field:
		redraw()
	elif section==0 and slot:
		choose("")
	elif section in [1,2]:
		page(0)
	elif section==3 or section==4:
		page(5 if section==4 and friend_arena else PRACTICE)
	elif section==5 and friend_page>=0:
		online_menu()
	elif section!=MENU:
		page(MENU)

func heading(t:String):
	icon_button("left",990,106,42,41,go_back,"Back")
	label(t,1048,103,364,48,26,WHITE,heavy)
	panel(990,169,424,1,LINE)

func machines():
	heading("Machines")
	label("Buy a machine to unlock its parts permanently.",990,183,430,33,17,GRAY)
	for i in range(1,Parts.SHOPS.size()):
		var y = 222+(i-1)*112
		var shop = Parts.SHOPS[i]
		var owned = i in profile.machines
		panel(990,y,424,105,CARD,7,LINE)
		var title_size = 21
		while title_size>15 and heavy.get_string_size(shop[0],HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x>257:
			title_size -= 1
		label(shop[0],1007,y+9,257,37,title_size,WHITE,heavy)
		var desc = label(shop[2],1007,y+42,390,60,15,GRAY)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if owned:
			label("Installed",1254,y+10,143,35,17,MINT,heavy,2)
		elif profile.cash >= shop[1]:
			button("Buy  $%d"%shop[1],1274,y+11,123,37,purchase.bind(i),GOLD,INK)
		else:
			label("$%d"%shop[1],1263,y+10,134,35,18,GOLD,heavy,2)

func purchase(i:int):
	if profile.purchase(i):
		sfx.menu("buy")
		commit()

func plans():
	heading("Blueprints")
	if build in profile.blueprints or profile.blueprints.size()>=6:
		label("Build saved" if build in profile.blueprints else "All slots occupied",990,186,200,44,17,GRAY,heavy,1)
	else:
		button("+   Save current build",990,186,210,49,store_plan,GOLD,INK)
	if build not in profile.blueprints and profile.blueprints.size()>=6:
		label("Free a slot to start",1211,186,203,49,16,GOLD,heavy,1)
	else:
		button("New robot",1211,186,203,49,new_chassis,CARD,WHITE,17,LINE).tooltip_text = "Save this build and start with a bare frame."
	for i in 6:
		var y = 252+i*83
		if i>=profile.blueprints.size():
			panel(990,y,424,73,BG,6,LINE)
			label("Empty slot   /   0%d"%(i+1),1008,y,354,73,17,GRAY,mono)
			continue
		var b = profile.blueprints[i]
		button("",990,y,365,73,load_plan.bind(i))
		label(b.name,1008,y+5,182,33,20,WHITE,heavy).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var stats = Parts.stats(b)
		label("%s  /  %d HP"%[Parts.weapon_name(b),stats.hp],1008,y+36,307,27,15,GRAY).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label("Armor  "+armor_text(stats) if stats.plate_hp else "No armor",1181,y+5,157,33,15,GRAY,mono,2)
		icon("right",1317,y+26,19)
		icon_button("close",1364,y,50,73,confirm_delete.bind(i),"Remove blueprint",RED)

	button("Chassis Studio",990,746,424,39,open_designer,CARD,BLUE,17,LINE).tooltip_text = "Design and save a reusable frame"

func new_chassis():
	if build not in profile.blueprints:
		if profile.blueprints.size()>=6:
			return
		profile.store_build()
	profile.build = Parts.chassis()
	stage.set_build(build)
	section = 0
	tab = 0
	slot = "frame"
	chassis_page = 0
	family = 0 if profile.designs.is_empty() else Parts.GROUPS.frame.size()
	commit()

func store_plan():
	sfx.menu("save")
	profile.store_build()
	commit()

func load_plan(i:int):
	profile.build = profile.blueprints[i].duplicate(true)
	stage.set_build(build)
	section = 0
	commit()

func confirm_delete(i:int):
	var dialog = ConfirmationDialog.new()
	dialog.title = "Remove blueprint"
	dialog.dialog_text = "Remove %s from your saved builds?"%profile.blueprints[i].name
	dialog.ok_button_text = "Remove"
	dialog.confirmed.connect(delete_plan.bind(i))
	dialog.canceled.connect(dialog.queue_free)
	ui.add_child(dialog)
	dialog.popup_centered()

func delete_plan(i:int):
	profile.blueprints.remove_at(i)
	commit()

func reset_rival_picker():
	var division = Weight.of(build,skirmish_open)
	rival_group = Weight.original_class(enemy) if skirmish_open else division
	rival_refits = not skirmish_open and division==rival_division and Weight.original_class(enemy)!=division
	var ids = Weight.practice_ids(rival_group,rival_refits)
	rival_page = floori(maxi(0,ids.find(enemy))/float(RIVALS_PER_PAGE))

func filter_rivals(group:int,refits:=false):
	rival_group = group
	rival_refits = refits
	rival_page = 0
	redraw()

func rival_class(mass:float) -> String:
	var division = Weight.for_mass(mass)
	return Weight.NAMES[Weight.OPEN if division==Weight.OVER else division]

func rival_tools(b:Dictionary) -> String:
	var names = ["","Flipper","Net","Cage","EMP","Torch","Righting arm","Popper","Jack"]
	var tools = b.utilities.map(func(m):return names[m.id])
	return " + ".join(tools) if tools else "No utility"

func tactics_name(b:Dictionary) -> String:
	return Parts.Tactics.TITLES[b.tactics.tier] if b.has("tactics") else Parts.options.aim[b.aim][0]

func rival_loadout(b:Dictionary) -> String:
	var weapons = b.weapons.map(func(m):return Parts.options.weapon[m.id][0])
	var tools = b.utilities.map(func(m):return Parts.options.tool[m.id][0])
	var equipment = "Weapons   /   "+" + ".join(weapons)
	if tools:
		equipment += "\nUtilities   /   "+" + ".join(tools)
	return equipment+"\nDrive   /   "+Parts.options.drive[b.drive][0]+"\nTactics   /   "+tactics_name(b)

func rivals():
	heading("Choose rival")
	if rival_group==Weight.OVER:
		label("Over 100 kg. Choose Open to see rivals.",990,208,423,55,17,RED)
		return
	if skirmish_open:
		for d in 5:
			var selected = d==rival_group
			var caption = Weight.NAMES[d] if d!=Weight.OPEN else ">100 kg"
			button(caption,990+d*86,182,80,40,filter_rivals.bind(d),GOLD if selected else CARD,INK if selected else WHITE,15)
	else:
		for n in 2:
			var refit = n==1
			var selected = rival_refits==refit
			var count = Weight.practice_ids(rival_group,refit).size()
			var title = "Refits" if refit else Weight.NAMES[rival_group]+" originals"
			var btn = button("%s  (%d)"%[title,count],990+n*216,182,208,40,filter_rivals.bind(rival_group,refit),GOLD if selected else CARD,INK if selected else WHITE,16)
			btn.tooltip_text = "Other rivals rebuilt for your weight class" if refit else "Rivals built for your weight class"
	var ids = Weight.practice_ids(rival_group,rival_refits)
	var pages = maxi(1,ceili(ids.size()/float(RIVALS_PER_PAGE)))
	if pages>1:
		icon_button("left",1256,107,38,40,turn_rivals.bind(-1,pages),"Previous rivals")
		label("%d / %d"%[rival_page+1,pages],1295,107,79,40,17,GOLD,mono,1)
		icon_button("right",1376,107,38,40,turn_rivals.bind(1,pages),"Next rivals")
	var start = rival_page*RIVALS_PER_PAGE
	for row in mini(ids.size()-start,RIVALS_PER_PAGE):
		var i = ids[start+row]
		var y = 235+row*110
		var r = Parts.RIVALS[i]
		var b = skirmish_rival(i)
		var s = Parts.stats(b)
		var card = button("",990,y,424,102,select_rival.bind(i),CARD,WHITE,17,GOLD if i==enemy else LINE)
		card.tooltip_text = rival_loadout(b)
		if rival_refits:
			card.tooltip_text += "\nOriginal class   /   "+Weight.NAMES[Weight.original_class(i)]
		label(r[0],1004,y+3,215,35,21,GOLD if i==enemy else WHITE,heavy)
		label(rival_class(s.mass),1218,y+5,103,32,16,BLUE,heavy,2)
		label("$%d"%r[1],1323,y+5,76,32,18,MINT,heavy,2)
		var kit = "   /   ".join([Parts.frame_name(b),Parts.weapon_name(b),rival_tools(b)])
		label(kit,1005,y+37,396,27,16,GRAY).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label("%.2f kg / %d hull / %d armor / %.1f DPS"%[s.mass,s.hp,2*s.plate_hp,s.dps],1005,y+67,396,25,15,GOLD,mono)

func turn_rivals(delta:int,pages:int):
	rival_page = posmod(rival_page+delta,pages)
	redraw()

func select_rival(i:int):
	community_rival = {}
	rival_division = Weight.of(build,skirmish_open)
	enemy = i
	page(PRACTICE)

func arenas():
	heading("Choose arena")
	label("Floor area",992,180,410,32,16,GRAY,mono)
	for i in Arena.NAMES.size():
		var y = 223+i*183
		var chosen = i==arena_id
		var color:String = Arena.COLORS[i]
		button("",990,y,424,168,select_arena.bind(i),CARD,WHITE,17,GOLD if chosen else LINE)
		panel(1002,y+17,174,134,INK,5)
		var map = ArenaMap.new()
		map.layout = Arena.new(i)
		put(map,1009,y+22,160,124)
		label(Arena.NAMES[i],1193,y+15,208,34,23,WHITE,heavy)
		label(["1x   QUICK","2x   OPEN","4x   HAZARDS"][i],1193,y+56,200,25,16,color,mono)
		if chosen:
			icon("check",1381,y+22,20,GOLD)
		var info = ["Compact floor for\nquick battles.","Longer approaches\nand room to circle.","Two moving saws and\nsix twin shredders."]
		label(info[i],1193,y+87,208,60,17,GRAY)

func select_arena(i:int):
	arena_id = i
	page(5 if friend_arena else PRACTICE)

func skirmish_rival(id:int) -> Dictionary:
	return Weight.fit_rival(Parts.rival(id),id,Weight.of(build,skirmish_open))

func workshop_footer():
	panel(0,792,1440,108,INK)
	panel(0,792,1440,1,LINE)
	var needed = Parts.missing(build)
	icon("tool" if needed else "check",41,830,29,GOLD if needed else MINT)
	var status = "Build in progress" if needed else ("Practice only   /   Borrowed gear" if profile.borrowed(build) else "Battle ready")
	label(status,85,820,487,50,22,WHITE,heavy)
	button("Workshop bots",692,813,264,66,bot_hub.open,CARD,BLUE,19,LINE).tooltip_text = "Share a robot or download Steam Workshop bots"
	if not needed:
		button("Practice",988,813,426,66,page.bind(PRACTICE),GOLD,INK,21)
	else:
		fix_build_button(needed)

func workshop_rival() -> bool:
	return profile.bot_sharing and not community_rival.is_empty()

func can_face(robot:Dictionary) -> bool:
	return skirmish_open or (Weight.of(build)!=Weight.OVER and Weight.of(build)==Weight.of(robot))

func practice_info() -> Array:
	return [community_rival.name,BOT_PRIZE,"Workshop"] if workshop_rival() else Parts.RIVALS[enemy]

func practice_panel():
	var rival = community_rival if workshop_rival() else skirmish_rival(enemy)
	var info = practice_info()
	button("Workshop bots",699,105,231,47,bot_hub.open,CARD,BLUE,17,LINE)
	label("Opponent",990,103,236,48,25,WHITE,heavy)
	button("Change rival",1230,105,184,44,page.bind(3),CARD,BLUE,17,LINE)
	var card = panel(990,167,424,243,CARD,8,LINE)
	label(info[0],1010,176,252,43,25,WHITE,heavy)
	label(info[2].to_upper(),1265,179,129,39,17,GOLD,mono,2)
	if rival:
		var stats = Parts.stats(rival)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.tooltip_text = rival_loadout(rival)
		var division = rival_class(stats.mass)
		var category = "%s   /   %.2f kg"%[division,stats.mass]
		var original = Weight.NAMES[Weight.original_class(enemy)]
		if not workshop_rival() and original!=division:
			category += "   /   Refit from "+original
		label(category,1010,217,390,29,16,BLUE,heavy)
		label(Parts.frame_name(rival)+"   /   "+Parts.weapon_name(rival),1010,250,389,31,18,WHITE).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label(rival_tools(rival)+"   /   "+tactics_name(rival),1010,282,389,30,17,GRAY).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		panel(1010,322,384,1,LINE)
		var details = [["Hull","%d HP"%stats.hp],["Armor","%d HP"%(stats.plate_hp*2)],["Damage","%.1f /s"%stats.dps]]
		for i in details.size():
			var x = 1010+i*132
			label(details[i][0],x,330,120,26,15,GRAY)
			label(details[i][1],x,356,120,39,20,WHITE,heavy)
	else:
		label("Choose Open to fight above 100 kg.",1010,246,383,69,18,GOLD)
	label("Arena",990,437,221,46,25,WHITE,heavy)
	button("Change arena",1230,438,184,44,page.bind(4),CARD,BLUE,17,LINE)
	button("",990,499,424,264,page.bind(4),CARD,WHITE,18,LINE)
	var map = ArenaMap.new()
	map.layout = Arena.new(arena_id)
	put(map,1067,510,270,202)
	label(Arena.NAMES[arena_id],1006,713,392,41,22,WHITE,heavy,1)

func practice_footer():
	var needed = Parts.missing(build)
	panel(0,792,1440,108,INK)
	panel(0,792,1440,1,LINE)
	button("Workshop",40,820,180,51,page.bind(0),CARD,WHITE,18,LINE)
	label("LOCAL   /   FREE REPAIRS",255,808,310,31,16,GRAY,mono)
	var royale = section==ROYALE
	label("Battle Royale" if royale else practice_info()[0],255,836,233,41,23,WHITE,heavy)
	label("WIN PRIZE",506,808,148,31,16,GRAY,mono)
	icon("cash",506,843,25,MINT)
	label("$%d"%(Royale.PRIZE if royale else practice_info()[1]),539,834,159,43,24,MINT,heavy)
	label("ARENA",748,808,206,31,16,GRAY,mono)
	if royale:
		label(Arena.ACID_NAME,748,836,205,41,20,WHITE,heavy)
	else:
		button(Arena.NAMES[arena_id],748,836,205,41,page.bind(4),CARD,WHITE,17,LINE)
	if section not in [PRACTICE,ROYALE]:
		button("Back to practice",988,813,426,66,page.bind(PRACTICE),CARD,WHITE,21,LINE)
	elif needed:
		fix_build_button(needed)
	elif not royale and workshop_rival() and not can_face(community_rival):
		button("Choose Open for this rival",988,813,426,66,set_open.bind(true),GOLD,INK,20)
	elif Weight.of(build,skirmish_open)==Weight.OVER:
		label("Reduce mass or choose Open",988,813,426,66,21,RED,heavy,1)
	else:
		button("Enter arena",988,813,426,66,start_royale if royale else fight,GOLD,INK,22)
		icon("battle",1081,832,28,INK)

func fix_build_button(needed:String):
	if needed=="frame":
		button("Resolve component layout",988,813,426,66,open_layout,GOLD,INK,21)
	else:
		button("Review power systems" if needed=="power" else "Fit "+Parts.SLOTS[needed].to_lower(),988,813,426,66,finish_build.bind(needed),GOLD,INK,21)

func finish_build(key:String):
	section = 0
	tab = 0
	choose(key)

func battle_camera_input(event:InputEvent):
	if not sim or sim.result!=-1 or inspecting:
		return
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			stage.adjust_view(event.relative*Vector2(-0.008,0.006),1.0)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var steps = event.factor if event.factor>0 else 1.0
				if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
					steps = -steps
				stage.adjust_view(Vector2.ZERO,pow(1.12,steps))
			MOUSE_BUTTON_MIDDLE:
				stage.reset_battle_view()
	elif event is InputEventMagnifyGesture:
		stage.adjust_view(Vector2.ZERO,event.factor)

func battle_camera_keys(delta:float):
	var turn = Vector2(int(Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_UP))-int(Input.is_key_pressed(KEY_DOWN)))
	var zoom_in = Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_PLUS) or Input.is_key_pressed(KEY_KP_ADD)
	var zoom_out = Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT)
	var zoom_dir = int(zoom_in)-int(zoom_out)
	if turn!=Vector2.ZERO or zoom_dir:
		stage.adjust_view(turn*delta*1.8,exp(zoom_dir*delta*1.2))

func _input(event):
	if intro:
		if intro.can_skip and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			end_intro()
		return
	if not sim and section==TACTICS:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			tactics.back()
			get_viewport().set_input_as_handled()
		return
	if not sim and section==ACHIEVEMENTS:
		honors.navigate(event)
		return
	if not sim and section==MENU:
		menu.navigate(event)
		return
	if section==7 and not sim:
		if event is InputEventKey and event.pressed and not event.echo and designer.shortcut(event):
			get_viewport().set_input_as_handled()
			return
		if designer.modal():
			return
	if not sim and net.state:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			cancel_queue()
		return
	if color_popup:
		return
	if not sim and not field and is_instance_valid(undo_button) and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_Z and event.is_command_or_control_pressed() and not event.shift_pressed:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				undo_decal()
				get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if inspecting:
			close_diagnostics()
		elif sim:
			if sim.result==-1:
				pause_match()
		else:
			go_back()
	if sim or field or section==6:
		if sim and sim.result==-1 and not inspecting and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_D:
			toggle_debug()
			return
		if sim and sim.result==-1 and not inspecting and event is InputEventKey and event.pressed and event.keycode in [KEY_R,KEY_HOME]:
			stage.reset_battle_view()
		return
	if event is InputEventMouseButton:
		var inside:bool = view.get_rect().has_point(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed and inside
		elif inside and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			stage.zoom = clampf(stage.zoom+(-0.06 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.06),0.72,1.4)
			stage.orbit()
	if event is InputEventMouseMotion and dragging:
		stage.angle += event.relative.x*0.009
		stage.tilt = clampf(stage.tilt+event.relative.y*0.006,0.16,1.38)
		stage.orbit()

func setup_steam():
	if not Engine.has_singleton("Steam"):
		online_note = "Use the GodotSteam build for online play."
		return
	steam = Engine.get_singleton("Steam")
	var id = int(ProjectSettings.get_setting("steam/initialization/app_id",0))
	if id<=0:
		online_note = "Steam App ID is missing."
		return
	if not steam_online:
		if not steam.isSteamRunning():
			online_note = "Start Steam, sign in and retry."
			return
		var status = steam.steamInitEx(id,false)
		steam_online = status.get("status",-1)==0
		if not steam_online:
			online_note = "Start Steam, sign in and retry."
			return
		net.attach(steam)
		designer.steam.attach(steam)
		net.launch(OS.get_cmdline_args())
		if not net.invite_id:
			net.launch(steam.getLaunchCommandLine().split(" ",false))
	if net.available():
		platform = steam.getPersonaName()
		steam_awards.attach(steam,id,profile.achievements)
		online_note = ""
	else:
		online_note = "Sign in to Steam, then retry."

func retry_steam():
	setup_steam()
	redraw()

func on_invite():
	if not sim and not net.state and not color_popup and section not in [7,TACTICS,BOT_HUB]:
		online_menu()

func online_menu():
	friend_page = -1
	online_note = ""
	page(5)

func online_changed():
	if not sim and section==5:
		redraw()

func online_failed(message:String):
	online_note = message
	if online_side>=0 and sim and sim.result==-1:
		sim.result = 2
		sim.reason = "Match interrupted"
		finish()
	elif not sim:
		friend_page = -1
		page(5)

func cancel_queue():
	net.cancel()
	online_menu()

func dismiss_invite():
	net.invite_id = 0
	net.inviter = 0
	online_menu()

func friend_list(index:=0):
	friend_page = index
	redraw()

func begin_online(mode:String,friend:=0,joining:=0):
	if profile.borrowed(build):
		online_failed("Unlock or replace borrowed parts and paint first.")
		return
	if Parts.missing(build) or not Parts.valid(build,profile.machines,profile.wins,profile.progress):
		online_failed("Finish equipping your robot first.")
		return
	online_note = ""
	dragging = false
	net.begin(build,mode,arena_id,friend,joining,quick_open)

func online_panel():
	heading("Steam multiplayer")
	if not net.available():
		label("STEAM OFFLINE",991,204,408,35,18,RED,mono)
		label(online_note if online_note else "Start Steam and sign in to play online.",991,252,427,51,18,WHITE)
		button("Retry connection",990,327,424,58,retry_steam,GOLD,INK,19)
		label("Solo battles are still available.",991,409,420,42,17,GRAY)
		return
	if friend_page>=0 and not net.state:
		var people = net.friends()
		var pages = maxi(1,ceili(people.size()/6.0))
		friend_page = mini(friend_page,pages-1)
		label("Challenge Friend",991,184,234,42,20,WHITE,heavy)
		icon_button("left",1256,184,38,40,friend_list.bind(posmod(friend_page-1,pages)),"Previous friends")
		label("%d / %d"%[friend_page+1,pages],1295,184,79,40,17,GOLD,mono,1)
		icon_button("right",1376,184,38,40,friend_list.bind(posmod(friend_page+1,pages)),"Next friends")
		label("Arena   /   "+Arena.NAMES[arena_id],991,228,410,36,17,BLUE,mono)
		if people.is_empty():
			label("No Steam friends online.",991,288,417,40,18,GRAY)
		for i in range(friend_page*6,mini(people.size(),friend_page*6+6)):
			var person = people[i]
			var y = 274+i%6*72
			panel(990,y,424,62,CARD,6)
			label(person.name,1004,y,276,62,17,WHITE,heavy)
			button("Invite",1293,y+8,110,46,begin_online.bind(Net.FRIEND,person.id),GOLD,INK,17)
		button("Back",990,719,200,48,online_menu)
		button("Refresh",1203,719,211,48,friend_list.bind(friend_page))
		return
	label("ONLINE   /   "+net.api.getPersonaName(),991,184,419,40,16,MINT,mono)
	var division = Weight.of(build,quick_open)
	if division==Weight.OVER:
		label("Reduce mass or choose Open",990,239,424,65,21,RED,heavy,1)
	else:
		button("Quick Match",990,239,424,65,begin_online.bind(Net.QUICK),GOLD,INK,21)
	label("Quick Match   /   Over 100 kg" if division==Weight.OVER else Weight.description(division)+"   /   Random arena",992,310,420,36,17,GRAY)
	button("Challenge Friend",990,363,424,62,friend_list,CARD,BLUE,20,LINE)
	if net.invite_id and online_note:
		label(online_note,990,432,424,42,16,RED,heavy).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label("Invite a Steam friend to "+Arena.NAMES[arena_id],992,432,424,38,17,GRAY)
	if net.invite_id:
		panel(990,485,424,132,CARD,6,BLUE)
		var sender = net.api.getFriendPersonaName(net.inviter) if net.inviter else "Steam friend"
		label("Challenge from "+sender,1004,493,391,41,17,WHITE,heavy)
		button("Accept",1004,548,190,50,begin_online.bind(Net.FRIEND,net.inviter,net.invite_id),GOLD,INK,18)
		button("Dismiss",1208,548,191,50,dismiss_invite,BG,WHITE,18)
	elif online_note:
		label(online_note,990,487,426,81,16,RED,heavy).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label("UNRANKED   /   1 VS 1",991,632,420,35,16,GOLD,mono)
	label("Earn paint in both modes. Friend rewards use\nyour class or Open. Solo stats stay separate.",991,675,424,65,17,GRAY)
	if int(ProjectSettings.get_setting("steam/initialization/app_id",0))==480:
		label("Spacewar test  /  Start the game on both PCs",991,743,422,32,15,GRAY)
	if net.state:
		var blocker = panel(0,0,1440,900,"050a11d9")
		blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		panel(429,289,582,322,BG,12,LINE)
		label("STEAM   /   1 VS 1",449,318,542,37,17,MINT,mono,1)
		var text = "Connecting robots"
		if net.state in ["Searching","Creating","Waiting"]:
			text = "Finding an opponent" if net.mode==Net.QUICK else "Inviting your friend"
			if net.mode==Net.FRIEND and net.state=="Waiting":
				text = "Waiting for your friend"
		label(text,440,364,560,58,30,WHITE,heavy,1)
		var detail = ""
		if net.mode==Net.QUICK:
			detail = "Quick Match   /   "+Weight.description(net.division)
		if net.mode==Net.FRIEND:
			detail = "Private challenge"
			if net.friend_id:
				detail = net.api.getFriendPersonaName(net.friend_id)
			if net.state in ["Creating","Waiting"]:
				detail += "   /   "+Arena.NAMES[net.arena_id]
		label(detail,455,425,530,37,17,GRAY,mono,1)
		button("Cancel",595,507,250,56,cancel_queue,CARD,WHITE,18,LINE)

func online_start(duel,side:int):
	online_side = side
	online_name = net.api.getFriendPersonaName(net.peer)
	start_duel(duel)

func online_return():
	friend_page = -1
	garage(5)

func _exit_tree():
	net.cancel()

func career_repair(group:int):
	if section==6 and not sim and profile.career.repair(profile,group):
		sfx.menu("fit")
		commit()

func continue_open():
	var circuit = profile.career
	if section==6 and not sim and circuit.active() and circuit.division()==Weight.OVER:
		circuit.open_class = true
		commit()

func career_next():
	if sim or net.state or section!=6:
		return
	var circuit = profile.career
	if circuit.finished():
		circuit.advance()
		career_open = false
	elif circuit.active():
		var duel = circuit.bout()
		if duel:
			career_fight = true
			career_round = circuit.ROUNDS[circuit.grid.size()-1].to_upper()
			start_duel(duel)
		return
	else:
		circuit.register(profile,career_open)
	commit()

func career_return():
	garage(6)

func fight(bout_seed:=Match.RANDOM_SEED):
	if net.state or online_side>=0:
		return
	if Parts.missing(build) or not profile.practice_valid(build):
		return
	if workshop_rival() and not can_face(community_rival):
		return
	var rival = community_rival.duplicate(true) if workshop_rival() else skirmish_rival(enemy)
	if not rival.is_empty():
		start_duel(Match.new(build,rival,arena_id,bout_seed),workshop_rival())

func start_royale(bout_seed:=Match.RANDOM_SEED):
	if net.state or online_side>=0 or career_fight or Parts.missing(build):
		return
	var division = Weight.of(build,skirmish_open)
	if division!=Weight.OVER and profile.practice_valid(build):
		start_duel(Royale.new(build,division,bout_seed))

func start_duel(duel,shared:=false):
	workshop_duel = shared
	traced_fight = false
	clear_intro()
	recorded = false
	prizes.clear()
	reward_mode = Livery.PRACTICE
	if career_fight:
		reward_mode = Livery.CAREER
		match_class = profile.career.division()
	elif online_side>=0:
		reward_mode = Livery.QUICK if net.mode==Net.QUICK else Livery.FRIEND
		match_class = net.division
	else:
		match_class = Weight.of(build,skirmish_open)
	reward_class = match_class
	if reward_mode==Livery.FRIEND:
		# Private duels allow mismatched robots. Credit each local entrant.
		reward_class = mini(Weight.OPEN,Weight.of(duel.bots[online_side].build,quick_open))
	dragging = false
	paused = false
	speed = 1.0
	finishing = 0.0
	elapsed = -0.8
	sim = duel
	scene(true)
	stage.start_fight(sim)
	match_ui()
	sfx.stop_match()
	intro = FightIntro.new()
	put(intro,0,0,1440,900)
	intro.setup(self)

func clear_intro():
	if intro:
		ui.remove_child(intro)
		intro.queue_free()
		intro = null

func end_intro():
	if not intro:
		return
	clear_intro()
	sfx.menu("start")

func toggle_debug():
	debug_ai = not debug_ai
	if debug_ai and sim and sim.result==-1:
		traced_fight = true
	match_ui()

func setup_debug():
	debug_overlay = preload("res://tactics_debug.gd").new()
	debug_overlay.bind(self)

func match_ui():
	wipe()
	hud.clear()
	# Only the arena accepts orbit gestures. Godot captures a drag through
	# release, leaving button presses and the diagnostics screen independent.
	var arena_input = Control.new()
	put(arena_input,0,130 if sim is Royale else 164,1440,684 if sim is Royale else 650)
	arena_input.mouse_filter = Control.MOUSE_FILTER_STOP
	arena_input.mouse_default_cursor_shape = Control.CURSOR_DRAG
	arena_input.gui_input.connect(battle_camera_input)
	if sim is Royale:
		royale_hud.build(self)
		setup_debug()
		return
	panel(0,0,1440,164,"060b12d9")
	shade(0,164,1440,58,"060b12d9","060b1200")
	shade(0,753,1440,147,"060b1200","060b12fa")
	for i in 2:
		var x = 190+i*639
		var c = BLUE if i==0 else RED
		var b = sim.bots[i]
		var diagram = DamageMap.new()
		diagram.bot = b
		diagram.team = Color(c)
		diagram.font = mono
		diagram.right_side = i==1
		put(diagram,22+i*1244,4,152,154)
		label(b.build.name.to_upper(),x,3,261,42,23 if b.build.name.length()>12 else 28,c,title_font)
		var hp = label("",x+258,5,163,38,17,WHITE,mono,2)
		var hull = meter(x,47,BAR_WIDTH,12,1,c)
		var armor = []
		if b.panels.is_empty():
			label("UNARMORED",x,60,BAR_WIDTH,30,15,GRAY,mono,1)
		else:
			label("ARMOR",x+168,60,85,30,15,GRAY,mono,1)
			for side in 2:
				var slot_x = 1-side
				var value = label("",x+slot_x*357,60,64,30,15,MINT,mono,slot_x*2)
				var bar = meter(x+64+slot_x*192,71,101,8,1,MINT)
				armor.append([value,bar])
		var power = meter(x,92,BAR_WIDTH,6,1,GOLD)
		var status = label("",x,102,BAR_WIDTH,34,17,WHITE,mono)
		var systems = label("",x,131,BAR_WIDTH,27,15,MINT,mono)
		var snag_x = 383 if i==0 else 829
		var snag = panel(snag_x,167,228,29,"07101bf0")
		var caption = label("",snag_x,167,228,27,15,BLUE,mono,1)
		var remaining = panel(snag_x,194,228,2,BLUE)
		hud.append([hp,hull,power,status,systems,diagram,snag,caption,remaining,armor])
	panel(528,826,535,46,"09121deb",5,LINE)
	for i in 4:
		var x = 544+i*130
		var tint = [DamageMap.OK,DamageMap.WORN,DamageMap.CRITICAL,DamageMap.DOWN][i].to_html(false)
		if i==3:
			icon("close",x-2,840,18,RED)
		else:
			panel(x,843,12,12,tint,2)
		label(["Intact","Damaged","Critical","Offline"][i],x+21,829,104,39,16,WHITE,heavy)
	timer = label("",570,23,300,64,36,WHITE,title_font,1)
	label(Arena.NAMES[sim.arena.id].to_upper(),611,87,218,30,17,GOLD,mono,1)
	if match_class>=0:
		var text = Weight.NAMES[match_class].to_upper()
		if career_fight:
			text += " / "+career_round
		label(text,611,120,218,29,15,BLUE,mono,1)
	if online_side>=0:
		var color = BLUE if online_side==0 else RED
		label("YOU   /   "+("BLUE" if online_side==0 else "RED"),42,825,161,48,18,color,mono)
		label("vs   "+online_name,204,825,314,48,17,WHITE,heavy)
	else:
		pause_button = button("Resume" if paused else "Pause",42,825,134,48,pause_match)
		speed_button = button("%.1fx"%speed,187,825,114,48,cycle_speed)
		button("Diagnostics",315,825,167,48,open_diagnostics,CARD,BLUE)
	camera_hint = label("Drag to orbit     /     Scroll to zoom     /     R to reset",380,770,680,42,17,WHITE,heavy,1)
	camera_hint.add_theme_constant_override("outline_size",5)
	camera_hint.add_theme_color_override("font_outline_color",Color("08101be0"))
	button("     Reset view",1080,825,156,48,stage.reset_battle_view,CARD,WHITE,17).tooltip_text = "Drag or use arrow keys to orbit. Scroll or use + / - to zoom. R resets the camera."
	icon("rotate",1095,838,21,BLUE)
	button("Withdraw",1253,825,143,48,forfeit)
	setup_debug()
	update_hud()

func update_hud():
	if sim is Royale:
		royale_hud.refresh(self)
		return
	camera_hint.visible = paused or elapsed<0
	timer.text = "PAUSED" if paused else ("READY" if elapsed<0 else "%02d"%ceili(Match.LIMIT-sim.time))
	for i in 2:
		var b = sim.bots[i]
		hud[i][0].text = "%d / %d HULL"%[ceili(b.hp),b.s.hp]
		for side in b.panels.size():
			var plate = b.panels[side]
			var pair = hud[i][9][side]
			var value = str(ceili(plate.hp)) if plate.hp>0 else "OUT"
			pair[0].text = "L "+value if side==1 else value+" R"
			var tint = DamageMap.tint(plate)
			pair[0].add_theme_color_override("font_color",tint)
			pair[1].get_theme_stylebox("panel").bg_color = tint
			pair[1].size.x = 101*Match.Components.condition(plate)
		hud[i][5].sync(sim.time)
		for j in [6,7,8]:
			hud[i][j].visible = b.net>0
		if b.net>0:
			hud[i][7].text = "ENTANGLED   %.1f s"%(ceilf(b.net*10)/10)
			hud[i][8].size.x = 228*b.net/Match.NET_DURATION
		hud[i][1].size.x = BAR_WIDTH*b.hp/b.s.hp
		hud[i][2].size.x = BAR_WIDTH*b.battery/b.s.runtime
		var status = Parts.weapon_name(b.build)
		if b.arms.size()==1 and not b.arms[0].working:
			status = "WEAPON OFFLINE"
		if b.flip > 0:
			status = "AIRBORNE"
		elif b.down>0:
			status = "RIGHTING  %d%%"%int(b.righting*100) if b.righting>0 else "OVERTURNED   %.1f"%b.down
		elif b.held>0:
			status = "PINNED"
		elif b.inverted:
			status = "INVERTED"
		elif b.heat>=0.75:
			status = "OVERHEATING"
		elif b.stun > 0:
			status = "STUNNED"
		if b.rail>0.45:
			status = "SHOCK RAIL"
		elif b.slip>0:
			status = "TRACTION LOST"
		if b.lost>0 and status==Parts.weapon_name(b.build):
			status = "DRIVE  %d%%"%roundi(100*b.wheel)
		if b.fire>0:
			status = "ON FIRE  %.1f s"%b.fire
		if b.arms.size()==1 and b.arms[0].spinning and b.arms[0].working:
			status += "   %d RPM"%roundi(b.arms[0].spin*b.arms[0].omega*60/TAU)
		elif b.arms.size()>1:
			var count = 0
			for arm in b.arms:
				if arm.working and arm.cool<=0 and (not arm.spinning or arm.spin>=0.64):
					count += 1
			status += "   %d/%d ready"%[count,b.arms.size()]
		hud[i][3].text = "%.1f s   /   %s"%[b.battery,status]
		hud[i][3].add_theme_color_override("font_color",Color(RED if b.fire>0 else WHITE))
		var notice = "%d W available   /   %d offline"%[roundi(b.supply),b.offline]
		if b.power_ratio<1.0:
			notice += "   /   %d%% power"%roundi(100*b.power_ratio)
		hud[i][4].text = notice
		var tint = RED if b.power_ratio<1.0 or b.fire>0 else (GOLD if b.offline else MINT)
		hud[i][4].add_theme_color_override("font_color",Color(tint))

func open_diagnostics():
	clear_intro()
	was_paused = paused
	paused = true
	inspecting = true
	diagnostic_pair = 0
	damage_pages = [0,0]
	diagnostics()

func close_diagnostics():
	inspecting = false
	paused = was_paused
	if sim.result==-1:
		match_ui()
	else:
		report()

func damage_page(side:int,index:int):
	damage_pages[side] = index
	diagnostics()

func inspect_pair(pair:int):
	diagnostic_pair = posmod(pair,4)
	damage_pages = [0,0]
	diagnostics()

func diagnostics():
	wipe()
	panel(0,0,1440,900,"060b12e8")
	label("SYSTEM DIAGNOSTICS",42,25,670,56,32,WHITE,title_font)
	label("SEED  %d"%sim.match_seed,456 if sim is Royale else 517,29,285,48,16,GRAY,mono,1)
	var mode = "PAUSED" if sim.result==-1 else "MATCH REPORT"
	var timing = "%.1f s"%sim.time if sim is Royale else "%s    /    %.1f s"%[mode,sim.time]
	label(timing,698,29,440,48,18,GRAY,mono,2)
	var back = ("Back to match" if was_paused else "Resume") if sim.result==-1 else "Back to results"
	button(back,1176,28,222,49,close_diagnostics,GOLD,INK,18)
	if sim is Royale:
		icon_button("left",757,30,46,44,inspect_pair.bind(diagnostic_pair-1),"Previous robots")
		icon_button("right",903,30,46,44,inspect_pair.bind(diagnostic_pair+1),"Next robots")
		label("%02d / %02d"%[diagnostic_pair*2+1,diagnostic_pair*2+2],803,32,100,40,16,WHITE,mono,1)
	for i in 2:
		var index = diagnostic_pair*2+i if sim is Royale else i
		var b = sim.bots[index]
		var x = 42+686*i
		var color = Arena.BANDS[index] if sim is Royale else (BLUE if i==0 else RED)
		panel(x,105,670,742,BG,10,LINE)
		panel(x+16,105,638,3,color)
		label(b.build.name.to_upper(),x+24,122,420,44,26,color,title_font)
		label("%d / %d HULL"%[ceili(b.hp),b.s.hp],x+394,123,250,40,19,WHITE,mono,2)
		var load_label = "%d W supply     %d W demand"%[roundi(b.supply),b.demand]
		label(load_label,x+24,166,420,32,17,WHITE,mono)
		var state = "%d offline"%b.offline if b.offline else "All online"
		if b.fire>0:
			state = "FIRE   %.1f s"%b.fire
		label(state,x+440,166,204,32,17,RED if b.fire>0 else (GOLD if b.offline else MINT),mono,2)
		meter(x+24,206,620,5,b.power_ratio,RED if b.power_ratio<1 else MINT)
		label("COMPONENT",x+24,226,268,27,15,GRAY,mono)
		label("HEALTH",x+300,226,106,27,15,GRAY,mono)
		label("HP",x+405,226,90,27,15,GRAY,mono,2)
		label("STATUS",x+504,226,140,27,15,GRAY,mono,2)
		var pages = ceili(float(b.components.size())/ROWS)
		var start:int = damage_pages[i]*ROWS
		for j in mini(ROWS,b.components.size()-start):
			var part = b.components[start+j]
			var y = 262+j*46
			var ratio = Match.Components.condition(part)
			var health_color = RED if ratio<0.35 else (GOLD if ratio<1 else MINT)
			if j%2==0:
				panel(x+13,y,644,43,CARD,4)
			label(part.title,x+24,y,265,42,17,WHITE,heavy)
			meter(x+300,y+18,100,7,ratio,health_color)
			label("%d/%d"%[ceili(part.hp),ceili(part.max_hp)],x+403,y,92,42,16,WHITE,mono,2)
			var status = "Working" if part.working else part.fault
			if part.kind=="source" and part.working:
				status = "%d W"%roundi(part.watts)
			elif part.kind=="utility" and part.id in Parts.RIGHTERS and part.working:
				status = "Ready" if part.cool<=0 else "Reset %.1f s"%part.cool
				if b.right_tool>=0 and is_same(b.tools[b.right_tool],part):
					status = "Righting %d%%"%int(b.righting*100)
			if part.get("burn",0)>0:
				status = "On fire" if part.working else "Fire / offline"
			label(status,x+498,y,146,42,16,RED if not part.working or part.get("burn",0)>0 else health_color,mono,2)
		label("%d parts   /   Page %d of %d"%[b.components.size(),damage_pages[i]+1,pages],x+24,785,350,40,16,GRAY,mono)
		if pages>1:
			for k in 2:
				icon_button("left" if k==0 else "right",x+543+54*k,783,47,41,damage_page.bind(i,posmod(damage_pages[i]+2*k-1,pages)),"Change page")

func pause_match():
	if online_side>=0:
		return
	paused = not paused
	pause_button.text = "Resume" if paused else "Pause"
	update_hud()

func cycle_speed():
	if online_side>=0:
		return
	speed = 2.0 if speed==1.0 else (0.5 if speed==2.0 else 1.0)
	speed_button.text = "%.1fx"%speed

func forfeit():
	if sim is Royale and sim.result==-1:
		if sim.bots[0].out:
			# After elimination the player may skip the spectator time.
			# Resolve the same seeded fight to preserve the final placings.
			while sim.result==-1:
				sim.step()
			stage.animate(sim,0)
		else:
			sim.withdraw()
		finish()
		return
	if online_side>=0 and sim.result==-1:
		if net.peer:
			net.send("quit")
		if sim.result==-1:
			online_failed("You withdrew.")
			net.cancel()
		return
	if sim.result==-1:
		sim.result = 1
		sim.reason = "Withdrawal"
		finish()

func perspective() -> int:
	if online_side<0 or sim.result==2:
		return sim.result
	return int(sim.result!=online_side)

func finish():
	if recorded or sim.result<0:
		return
	clear_intro()
	var before = Livery.owned(profile.wins,profile.progress)
	var round_number = 0
	if career_fight:
		round_number = profile.career.grid.size()
		career_prize = profile.career.resolve(profile,sim)
		if career_prize<0:
			return
	elif sim is Royale:
		profile.award(sim.result,Royale.PRIZE)
	elif workshop_duel:
		profile.award(sim.result,BOT_PRIZE)
	elif online_side<0:
		profile.reward(sim.result,enemy)
	recorded = true
	var completed = sim.reason not in ["Withdrawal","Match interrupted"]
	if completed:
		profile.record_fight(reward_mode,reward_class,perspective()==0,round_number)
		profile.achievements.finish(self,round_number)
		for prize in Livery.owned(profile.wins,profile.progress):
			if prize not in before:
				prizes.append(prize)
	if online_side<0 or completed:
		saved = profile.save()
	sfx.stop_match(false)
	sfx.menu(["win","loss","toggle"][perspective()])
	report()

func report():
	wipe()
	if sim is Royale:
		RoyaleUI.report(self)
		return
	panel(0,0,1440,900,"060b1288")
	panel(411,237,618,426,BG,12,LINE)
	var mode = "ONLINE" if online_side>=0 else "PRACTICE"
	if career_fight:
		var league = "WORLD" if profile.career.league==profile.career.WORLD else profile.career.LEAGUES[profile.career.league].to_upper()
		mode = league+"   /   "+career_round
	label(Arena.NAMES[sim.arena.id].to_upper()+"   /   "+mode,430,262,580,40,18,GRAY,mono,1)
	var outcome = perspective()
	var title = "MATCH ENDED" if online_side>=0 and online_note else ["VICTORY","DEFEAT","DRAW"][outcome]
	if career_fight:
		title = "ELIMINATED" if outcome==1 else ("CUP WINNER" if profile.career.won() else "ADVANCED")
		if profile.career.won():
			if profile.career.league==profile.career.WORLD:
				title = "WORLD CHAMPION"
			panel(670,159,100,92,BG,14,LINE)
			icon("cup",688,172,64,GOLD)
	var winner = career_fight and profile.career.won()
	label(title,429,299,582,82,43 if title=="WORLD CHAMPION" else 55,GOLD if winner else [MINT,RED,WHITE][outcome],title_font,1)
	label("%s   /   %.1f s"%[sim.reason,sim.time],433,386,574,39,21,WHITE,heavy,1)
	label("%s  %d HP     vs     %s  %d HP"%[sim.bots[0].build.name,ceili(sim.bots[0].hp),sim.bots[1].build.name,ceili(sim.bots[1].hp)],432,432,576,36,18,GRAY,heavy,1)
	if prizes.size()>0:
		var lines = PackedStringArray()
		var line = "Unlocked   /   "
		for prize in prizes:
			var next = line+prize
			if heavy.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>570:
				lines.append(line.trim_suffix("   +   "))
				line = ""
			line += prize+"   +   "
		lines.append(line.trim_suffix("   +   "))
		label("\n".join(lines),423,511,594,44,15,MINT,heavy,1)
	if online_side>=0:
		var online_info = "Unranked   /   vs "+online_name if saved else "Could not save cosmetic progress"
		label(online_note if online_note else online_info,431,477,578,39,19,GOLD,heavy,1)
		button("Online menu",450,562,214,62,online_return,CARD,WHITE,19)
	else:
		var payout = career_prize if career_fight else (BOT_PRIZE if workshop_duel else Parts.RIVALS[enemy][1])
		var msg = "+$%d    /    Balance $%d"%[payout,profile.cash] if sim.result==0 else "No prize    /    Balance $%d"%profile.cash
		label(msg if saved else "Could not save match result",431,477,578,39,23,GOLD,heavy,1)
		if career_fight and prizes.is_empty():
			var cost = profile.career.quote().reduce(func(a,b): return a+b,0)
			var note = "Full repair   /   $%d"%cost if cost else "No repairs needed"
			label(note,423,526,594,30,17,GRAY,heavy,1)
		if not career_fight:
			button("Rematch",450,562,214,62,fight,CARD,WHITE,19)
	if career_fight:
		button("Return to career",566,562,308,62,career_return,GOLD,INK,19)
	elif online_side>=0:
		button("Workshop",683,562,307,62,garage,GOLD,INK,19)
	else:
		button("Return to practice",683,562,307,62,garage.bind(PRACTICE),GOLD,INK,19)
	button("View diagnostics",594,677,252,49,open_diagnostics,CARD,BLUE,18,LINE)

func _process(delta:float):
	if preview_pending and not sim:
		stage.set_build(build)
		preview_pending = false
	if steam_online and steam.has_method("run_callbacks"):
		steam.call("run_callbacks")
	net.poll(delta)
	steam_awards.poll(delta)
	if not sim:
		if section==MENU:
			stage.angle = wrapf(stage.angle+delta*0.12,-PI,PI)
			stage.orbit()
		return
	if intro:
		if not paused:
			intro.advance(minf(delta,0.1),sfx)
			if intro.time>=FightIntro.END:
				end_intro()
		return
	if sim.result==-1 and not inspecting:
		if debug_ai and is_instance_valid(debug_overlay):
			debug_overlay.queue_redraw()
		battle_camera_keys(minf(delta,0.1))
	if paused:
		return
	if finishing>0:
		var step = minf(delta,0.1)
		sfx.engines(sim,step)
		stage.animate(sim,step)
		finishing = maxf(0,finishing-step)
		if finishing==0:
			finish()
		return
	if sim.result!=-1:
		return
	sfx.begin_frame(sim,delta,speed,stage.yaw)
	var dt = minf(delta,0.1)*speed
	# Play confirmed ticks at display speed. Discard time spent waiting
	# for a packet, and ease back into sync if a backlog builds up.
	if online_side==1 and elapsed>=0 and net.confirmed-roundi(sim.time/Match.DT)>12:
		dt *= 1.2
	var start_time = sim.time
	elapsed += dt
	while elapsed>=Match.DT and sim.result==-1:
		if online_side>=0 and not net.can_step(sim):
			elapsed = 0.0
			break
		sim.step()
		if online_side>=0 and not net.after_step(sim):
			return
		elapsed -= Match.DT
		sfx.tick(sim)
		if sim is Royale:
			for index in sim.eliminated:
				stage.elimination(sim.bots[index])
		for action in sim.events:
			stage.burst(sim,action)
	sfx.engines(sim,delta)
	if online_side==1:
		dt = sim.time-start_time
	stage.animate(sim,dt if sim.time>0 else 0.0)
	update_hud()
	if sim.result!=-1:
		if sim is Royale:
			finishing = 1.0
			wipe()
			var banner = sim.bots[sim.winner].build.name.to_upper()+" WINS" if sim.winner>=0 else "NO SURVIVORS"
			label(banner,110,58,1220,96,56,GOLD,title_font,1).add_theme_constant_override("outline_size",9)
		elif sim.reason=="Knockout":
			finishing = 1.15
			wipe()
			stage.knockout(sim)
			shade(0,0,1440,220,"060b12ff","060b1200")
			label("KNOCKOUT",383,23,674,99,64,GOLD,title_font,1)
		else:
			finish()

func current_mounts() -> Array:
	return build.utilities if slot=="tool" else build.weapons

func change_arm(index:int):
	selected_arm = posmod(index,current_mounts().size())
	redraw()

func save_mount():
	preview_pending = false
	stage.set_build(build)
	commit()

func turn_arm(axis:String,delta:int):
	var m = current_mounts()[selected_arm]
	if axis=="yaw":
		m.yaw = posmod(m.yaw+delta,360)
	else:
		m.pitch = clampi(m.pitch+delta,-45,45)
	save_mount()

func remove_arm():
	sfx.menu("remove")
	if slot=="tool":
		build.utilities.remove_at(selected_arm)
	else:
		Parts.remove_weapon(build,selected_arm)
	selected_arm = maxi(0,mini(selected_arm,current_mounts().size()-1))
	save_mount()

func mount_panel():
	var utility = slot=="tool"
	icon_button("left",990,184,42,40,choose.bind(""),"Back to parts")
	label("Utilities" if utility else "Weapons",1045,180,208,48,24,WHITE,heavy)
	button("+  Add utility" if utility else "+  Add weapon",1245,184,169,40,choose.bind("gadgets" if utility else "catalog"),GOLD,INK)
	var count = current_mounts().size()
	if count==0:
		label("No utilities mounted." if utility else "No weapons mounted.",990,334,424,48,21,WHITE,heavy,1)
		label("Add one to choose its position and aim.",990,387,424,40,17,GRAY,regular,1)
		return
	selected_arm = clampi(selected_arm,0,count-1)
	var m = current_mounts()[selected_arm]
	var fixed = Parts.integrated(m.id)
	panel(990,239,424,67,CARD,6,LINE)
	icon_button("left",996,249,38,46,change_arm.bind(selected_arm-1),"Previous mount")
	icon_button("right",1370,249,38,46,change_arm.bind(selected_arm+1),"Next mount")
	label("%d / %d    %s"%[selected_arm+1,count,Parts.options[slot][m.id][0]],1036,241,333,34,18,WHITE,heavy,1)
	var rating:String
	var recovery_time = 0.0
	if utility:
		rating = Parts.tool_rating(m.id)
		if m.id in Parts.RIGHTERS:
			recovery_time = Parts.righting_time(m.id,Parts.stats(build).mass)
			rating += " / %.2f s"%recovery_time
	else:
		rating = Parts.requirements(m.id,build.output)
		var arm = Parts.stats(build).arms[selected_arm]
		if arm.spinning:
			rating += "  /  %d RPM"%roundi(arm.omega*60/TAU)
	label(rating,1035,271,334,28,15,GOLD,mono,1)
	var board = MountBoard.new()
	board.custom = build.get("custom",{})
	board.mounts = current_mounts()
	board.active = selected_arm
	board.others = build.weapons if utility else build.utilities
	board.font = mono
	put(board,990,315,424,231)
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.mouse_default_cursor_shape = Control.CURSOR_CROSS
	board.selected.connect(change_arm)
	board.preview.connect(func(): preview_pending = true)
	board.committed.connect(save_mount)
	if fixed:
		label("Integrated rotor   /   Fixed center",990,562,424,40,19,GOLD,heavy,1)
		label("Removing it restores a box frame.",990,605,424,38,17,GRAY,regular,1)
		label("Extra weapons stay on the chassis.",990,640,424,38,17,GRAY,regular,1)
	else:
		label("Drag to position. Right-drag to aim.",990,548,424,34,17,GRAY,regular,1)
		for n in 2:
			var key = ["yaw","pitch"][n]
			var x = 990+n*218
			var step = 15 if n==0 else 5
			label(["BEARING","ELEVATION"][n],x,589,206,27,15,GRAY,mono,1)
			icon_button("minus",x,620,42,39,turn_arm.bind(key,-step),"Decrease")
			label("%d°"%m[key],x+44,618,118,42,21,WHITE,heavy,1)
			icon_button("plus",x+164,620,42,39,turn_arm.bind(key,step),"Increase")
		var shared = (build.weapons+build.utilities).any(func(other): return not is_same(m,other) and not Parts.integrated(other.id) and absf(m.x-other.x)<28 and absf(m.z-other.z)<28)
		if recovery_time>3.0:
			label("Too heavy to recover within 3 seconds",990,670,424,31,16,RED,regular,1)
		else:
			label("Nearby mounts may overlap" if shared else "Front 0°    /    Right 90°    /    Rear 180°",990,670,424,31,16,GOLD if shared else GRAY,regular,1)
	button("Remove",990,716,156,48,remove_arm,CARD,RED,17,LINE)
	button("Power systems",1156,716,258,48,choose.bind("power"),CARD,WHITE,17,LINE)

func adjust_system(key:String,delta:int):
	if key=="sources" and build.power==Parts.EMPTY.power:
		choose("source")
		return
	build[key] = maxi(0,build[key]+delta)
	if key=="sources" and build.sources==0:
		build.power = Parts.EMPTY.power
	save_mount()

func power_panel():
	icon_button("left",990,184,42,40,choose.bind(""),"Back to parts")
	label("Power systems",1045,180,365,48,24,WHITE,heavy)
	var s = Parts.stats(build)
	var color = MINT if s.ready else RED
	panel(990,238,424,105,CARD,6,LINE)
	label("Ready" if s.ready else "Insufficient power",1006,245,239,33,19,color,heavy)
	label("%.1f kg fitted"%s.systems,1220,245,178,33,16,WHITE,mono,2)
	label("Drive %d W    /    Weapons %d W"%[s.drive,s.weapon_watts],1006,276,395,29,16,GRAY)
	label("Controls, utilities and pump   %d W"%s.auxiliary,1006,302,395,29,16,GRAY)
	button("Change source",1258,355,156,36,choose.bind("source"),CARD,WHITE,16,LINE)
	label("MAIN SUPPLY",990,354,244,39,16,GOLD,mono)
	var source = Parts.options.power[build.power]
	var rows = [["sources",source[0],source[3],s.draw,s.available],
		["air","Pneumatics",Parts.AIR_KG,s.air,Parts.AIR_CAP*build.air],
		["hydraulics","Hydraulics",Parts.HYD_KG,s.hydraulics,Parts.HYD_CAP*build.hydraulics]]
	for n in 3:
		var r = rows[n]
		var y = 400+n*108
		panel(990,y,424,100,CARD,6,LINE)
		label(r[1],1005,y+4,241,34,19,WHITE,heavy)
		label("%.1f kg per unit"%r[2],1005,y+35,208,24,15,GRAY)
		icon_button("minus",1244,y+12,41,39,adjust_system.bind(r[0],-1),"Remove unit",WHITE,BG)
		label(str(build[r[0]]),1286,y+11,70,39,19,WHITE,mono,1)
		icon_button("plus",1357,y+12,41,39,adjust_system.bind(r[0],1),"Install unit",WHITE,BG)
		var good:bool = r[3]<=r[4]
		var col = (MINT if r[3]>0 else GRAY) if good else RED
		label("%d / %d W"%[r[3],r[4]],1005,y+57,228,29,16,col,mono)
		label("Short %d W"%(r[3]-r[4]) if not good else ("Spare %d W"%(r[4]-r[3]) if r[4] else "Unused"),1224,y+57,174,29,15,col,mono,2)
		meter(1006,y+87,391,4,float(r[3])/maxi(1,r[4]),col)
	button("Edit weapons",990,733,424,39,choose.bind("weapon"),BG,WHITE,16,LINE)
