extends RefCounted

const Parts = preload("res://parts.gd")
const Workshop = preload("res://chassis_workshop.gd")
const PER_PAGE = 4
var g
var steam
var origin = 0
var subscribed = false
var selected = 0
var page = 0
var confirm = ""
var message = ""

func setup(game):
	g = game
	steam = g.designer.steam
	steam.enable_bots(g.profile.bot_sharing)
	steam.changed.connect(changed)

func open():
	origin = g.section
	subscribed = origin==g.PRACTICE
	confirm = ""
	message = ""
	selected = 0
	page = 0
	g.page(g.BOT_HUB)
	if subscribed and g.profile.bot_sharing:
		sync()

func back():
	if confirm:
		confirm = ""
		g.redraw()
	else:
		g.page(origin)

func enable(value:bool):
	if not value and steam.pending.get("tag")=="Robot":
		return
	var old = g.profile.bot_sharing
	g.profile.bot_sharing = value
	g.saved = g.profile.save()
	if not g.saved:
		g.profile.bot_sharing = old
		message = "Could not save sharing preference."
	else:
		steam.enable_bots(value)
		message = ""
		if not value:
			g.community_rival = {}
			selected = 0
			g.stage.set_build(g.build)
	confirm = ""
	if value and g.saved and subscribed:
		sync()
	else:
		g.redraw()

func changed():
	if g.section!=g.BOT_HUB or g.sim or not g.profile.bot_sharing or confirm:
		return
	if subscribed:
		show_selection()
	else:
		g.redraw()

func current() -> Dictionary:
	if g.profile.bot_sharing and subscribed:
		for item in steam.bots:
			if item.id==selected:
				return item.robot
	return {}

func show_selection():
	page = clampi(page,0,maxi(0,ceili(steam.bots.size()/float(PER_PAGE))-1))
	var index = steam.bots.find_custom(func(item): return item.id==selected)
	if index>=0:
		page = floori(index/float(PER_PAGE))
	else:
		selected = steam.bots[page*PER_PAGE].id if steam.bots else 0
	var bot = current()
	g.stage.set_build(bot if bot else g.build)
	g.redraw()

func sync():
	if not g.profile.bot_sharing:
		return
	message = ""
	subscribed = true
	if not steam.available():
		g.setup_steam()
	steam.sync_bots()
	show_selection()

func mine():
	subscribed = false
	confirm = ""
	message = ""
	g.stage.set_build(g.build)
	g.redraw()

func select(id:int):
	message = ""
	selected = id
	show_selection()

func turn(delta:int):
	page += delta
	selected = 0
	show_selection()

func ask(action:String):
	confirm = action
	message = ""
	g.redraw()

func publish():
	if not g.profile.bot_sharing or confirm!="publish" or subscribed or g.section!=g.BOT_HUB:
		return
	confirm = ""
	# The 3D workshop viewport excludes all account and garage UI.
	var preview = g.view.get_child(0).get_texture().get_image()
	if preview and not preview.is_empty():
		preview.resize(640,roundi(640.0*preview.get_height()/preview.get_width()),Image.INTERPOLATE_LANCZOS)
	steam.publish_bot(g.build,preview)
	g.redraw()

func can_copy() -> bool:
	return g.build in g.profile.blueprints or g.profile.blueprints.size()<6

func copy_bot():
	var bot = current()
	if not bot or not can_copy():
		return
	var previous = g.build
	var slots = g.profile.blueprints.size()
	g.profile.store_build()
	g.profile.build = bot.duplicate(true)
	g.build.workshop_copy = true
	g.saved = g.profile.save()
	if not g.saved:
		g.profile.build = previous
		g.profile.blueprints.resize(slots)
		message = "Could not save the copy. Your build is unchanged."
		g.redraw()
		return
	g.tab = 0
	g.page(0)

func choose_rival(open_class:bool):
	var bot = current()
	if not bot:
		return
	if not open_class and not g.can_face(bot):
		return
	if open_class:
		g.skirmish_open = true
	g.community_rival = bot.duplicate(true)
	g.page(g.PRACTICE)

func paragraph(text:String,y:int,height:int,color:String):
	var label = g.label(text,1002,y,399,height,17,color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP

func draw():
	var active = current()
	var robot = active if active else g.build
	var stats = Parts.stats(robot)
	g.panel(0,0,1440,82,g.INK)
	g.button("Back",30,18,118,46,back,g.CARD,g.WHITE,17,g.LINE)
	g.icon("logo",166,10,60,g.GOLD)
	g.label("WORKSHOP BOTS",244,9,480,62,30,g.WHITE,g.title_font)
	g.label("STEAM WORKSHOP",994,19,248,44,17,g.BLUE,g.mono)
	if g.profile.bot_sharing:
		g.button("Opt out",1263,19,149,43,ask.bind("out"),g.CARD,g.GRAY,16,g.LINE).disabled = steam.pending.get("tag")=="Robot"
	g.shade(0,82,964,164,"080e16ff","080e1600")
	g.shade(0,598,964,194,"080e1600","080e16ff")
	g.label("SUBSCRIBED ROBOT" if active else "YOUR CURRENT ROBOT",39,105,710,30,16,g.GOLD,g.mono)
	g.label(robot.name.to_upper(),36,131,873,72,48,g.WHITE,g.title_font)
	g.label("Drag to orbit   /   Scroll to zoom",42,654,700,32,16,g.GRAY)
	g.label("%s    /    %.2f kg    /    %s"%[Parts.frame_name(robot),stats.mass,g.rival_class(stats.mass)],42,695,870,36,21,g.WHITE,g.heavy)
	g.label("%s   ·   %d HP   ·   %.1f DPS   ·   %s"%[Parts.weapon_name(robot),stats.hp,stats.dps,Parts.Tactics.TITLES[Parts.Tactics.tier(robot)]],42,736,890,34,17,g.BLUE,g.mono)
	g.panel(964,82,476,710,g.BG)
	g.panel(0,792,1440,108,g.INK)
	if not g.profile.bot_sharing:
		g.label("Robot sharing is off",1002,128,403,56,28,g.WHITE,g.heavy)
		paragraph("Opt in to share your robots and download bots from the Steam Workshop.",218,104,g.WHITE)
		paragraph("Fight subscribed bots in Practice or edit a private copy. You choose each robot to publish. Opting in never posts your build.",333,154,g.GRAY)
		paragraph("Opting out disables sharing here. Existing Steam posts, subscriptions and local copies remain.",512,140,g.GRAY)
		g.label(message,43,822,890,49,18,g.RED)
		g.button("Opt in to robot sharing",989,815,423,59,enable.bind(true),g.GOLD,g.INK,20)
		return
	if confirm:
		dialog()
		return
	g.button("My robot",989,103,182,47,mine,g.CARD if subscribed else g.GOLD,g.WHITE if subscribed else g.INK)
	g.button("Subscriptions",1182,103,230,47,sync,g.GOLD if subscribed else g.CARD,g.INK if subscribed else g.WHITE)
	var status = message if message else steam.bot_status
	if not steam.available() and not message:
		status = "Steam offline. Sign in to publish or sync."
	g.label(status,42,820,839,51,17,g.GOLD if message else g.GRAY,g.mono)
	if subscribed:
		draw_subscriptions(active)
	else:
		g.label("Share a robot",1002,194,400,44,25,g.WHITE,g.heavy)
		paragraph("The robot on the left is your active build. Load another blueprint in the Builder to change it.",261,111,g.GRAY)
		paragraph("A public post includes the robot name, custom frame, parts, paint, tactics and a rendered preview. Other players can copy, modify and fight it.",390,149,g.WHITE)
		paragraph("Your garage, cash, unlock history and career records stay private.",560,92,g.GRAY)
		var ready = not Workshop.bot_doc({"format":Workshop.BOT_FORMAT,"robot":robot}).is_empty()
		if not ready:
			paragraph("Use a battle-ready build within the online parts and decal limits.",664,103,g.RED)
		if not steam.available():
			g.button("Retry Steam",989,815,423,59,g.retry_steam,g.CARD,g.BLUE,19)
		else:
			g.button("Review public post",989,815,423,59,ask.bind("publish"),g.GOLD,g.INK,20).disabled = not ready or not steam.pending.is_empty()

func dialog():
	var post = confirm=="publish"
	g.label("Publish this robot?" if post else "Turn off robot sharing?",1002,138,409,54,27,g.WHITE,g.heavy)
	if post:
		paragraph("Publish “%s” as a new public Steam Workshop item? Other players can download its complete build, including your paint and tactics."%g.build.name,231,157,g.WHITE)
		if steam.available() and steam.api.getAppID()==480:
			paragraph("Spacewar (480) is a shared test app. Other Steam users may see this robot.",413,107,g.GOLD)
		paragraph("By publishing, you agree to the Steam Workshop terms of service.",542,91,g.GRAY)
		g.button("Read Workshop terms",1002,655,395,50,func(): OS.shell_open(Workshop.TERMS),g.CARD,g.BLUE)
	else:
		paragraph("This removes the subscribed list and selected rival from the game. Your edited copies stay in your garage.",238,135,g.WHITE)
		paragraph("Manage existing posts and subscriptions on Steam. Opting out here leaves them in place.",402,120,g.GRAY)
	g.button("Cancel",988,815,148,59,back,g.CARD,g.WHITE)
	if post:
		g.button("Publish publicly",1149,815,264,59,publish,g.GOLD,g.INK,18).disabled = not steam.available() or not steam.pending.is_empty()
	else:
		g.button("Opt out",1149,815,264,59,enable.bind(false),g.CARD,g.RED,18)

func draw_subscriptions(active:Dictionary):
	g.button("Browse Workshop",989,167,263,44,steam.browse_bots,g.CARD,g.BLUE,16,g.LINE).disabled = not steam.available()
	g.button("Sync",1262,167,150,44,sync,g.CARD,g.BLUE,16,g.LINE)
	if not active:
		g.label("No robots to show",1002,272,401,48,23,g.WHITE,g.heavy)
		paragraph("Browse Steam Workshop and subscribe to a Byte Club robot. Return here and select Sync to download it.",345,158,g.GRAY)
		return
	for i in range(page*PER_PAGE,mini((page+1)*PER_PAGE,steam.bots.size())):
		var entry = steam.bots[i]
		var bot = entry.robot
		var y = 228+i%PER_PAGE*88
		var color = g.GOLD if entry.id==selected else g.WHITE
		var card = g.button("",989,y,423,79,select.bind(entry.id),g.CARD,g.WHITE,17,g.GOLD if entry.id==selected else g.LINE)
		card.tooltip_text = g.rival_loadout(bot)+"\nWorkshop item "+str(entry.id)
		g.label(bot.name,1005,y+4,247,34,20,color,g.heavy)
		var kg = Parts.stats(bot).mass
		g.label("%.2f kg"%kg,1254,y+4,140,34,16,g.BLUE,g.mono,2)
		g.label(g.rival_class(kg)+"   /   "+Parts.frame_name(bot)+"   /   "+Parts.weapon_name(bot),1005,y+40,391,29,15,g.GRAY).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var pages = ceili(steam.bots.size()/float(PER_PAGE))
	g.button("Previous",990,585,127,39,turn.bind(-1)).disabled = page==0
	g.label("%d / %d"%[page+1,pages],1120,585,162,39,17,g.WHITE,g.mono,1)
	g.button("Next",1284,585,128,39,turn.bind(1)).disabled = page+1>=pages
	var borrowed = not Parts.valid(active,g.profile.machines,g.profile.wins,g.profile.progress)
	var note = "Your current build is saved before editing a separate copy."
	if borrowed:
		note = "Your build is saved first. Borrowed gear works in Practice. Unlock it for Career or Online."
	if not can_copy():
		note = "Save your current build or free a blueprint slot to edit a copy."
	paragraph(note,643,82,g.GRAY)
	var use_open = not g.can_face(active)
	if use_open:
		g.label("Different classes require Open.",1002,730,397,36,16,g.GOLD)
	g.button("Edit a copy",961,815,194,59,copy_bot,g.CARD,g.BLUE,18,g.LINE).disabled = not can_copy()
	g.button("Rival in Open" if use_open else "Set as rival",1165,815,247,59,choose_rival.bind(use_open),g.GOLD,g.INK,18)
