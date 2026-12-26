extends SceneTree

const Workshop = preload("res://chassis_workshop.gd")
const Fake = preload("res://tests/custom.gd").FakeUGC
const Profile = preload("res://profile.gd")
const Parts = preload("res://parts.gd")
const Wire = preload("res://match_wire.gd")
var checks = 0
var errors = 0

func _init():
	run.call_deferred()

func check(value:bool,note:String):
	checks += 1
	if not value:
		push_error(note)
		errors += 1

func click(x,y):
	for down in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func sample():
	var bot = Parts.starter()
	bot.name = "Cobra"
	bot.custom = Parts.Structure.blank()
	bot.custom.name = "Cobra frame"
	bot.tactics = Parts.Tactics.preset(2)
	Parts.Tactics.upgrade(bot.tactics)
	bot.look.pattern = 1
	bot.look.body = "aabbcc"
	bot.base = 3
	bot.armor = 3
	return bot

func run():
	var bot = sample()
	var path = "user://bot_workshop_%d.cfg"%Time.get_ticks_usec()
	var game = load("res://main.tscn").instantiate()
	game.profile.path = path
	root.add_child(game)
	game.muted = true
	game.set_process(false)
	var hub = game.bot_hub
	var w = hub.steam
	var api = Fake.new()
	api.tag = "Robot"
	w.attach(api)
	var preview = Image.create(128,128,false,Image.FORMAT_RGB8)
	var player = game.build.duplicate(true)
	var p = game.profile
	check(not p.bot_sharing and not w.bot_sharing,"Default private")
	w.sync_bots()
	w.browse_bots()
	w.publish_bot(bot,preview)
	check(not api.downloading and not api.submitted and api.overlay=="","Block all bot actions until opt-in")
	game.page(0)
	await process_frame
	await click(800,843)
	check(game.section==game.BOT_HUB and not w.bot_sharing,"Open consent page")
	await click(1140,850)
	check(p.bot_sharing and w.bot_sharing and not api.submitted,"Opt in without publishing")
	var reload = Profile.new()
	reload.path = path
	reload.load_data()
	check(reload.bot_sharing,"Remember consent")
	await click(1130,845)
	check(hub.confirm=="publish" and not api.submitted,"Explicit public confirmation")
	await click(1025,845)
	check(hub.confirm=="" and not api.submitted,"Cancel without uploading")
	w.browse_bots()
	check("Robot" in api.overlay,"Robot-specific browse")
	var dirty = bot.duplicate(true)
	dirty.cash = 99999
	dirty.workshop_copy = true
	dirty.weapons[0].code = "ignored"
	w.publish_bot(dirty,preview)
	check(api.submitted and w.pending.id==123 and FileAccess.file_exists(api.preview),"Complete bot upload and preview")
	var json_path = api.path.path_join(Workshop.BOT_FILE)
	var blob = FileAccess.get_file_as_string(json_path)
	check(DirAccess.get_files_at(api.path)==PackedStringArray([Workshop.BOT_FILE]),"No profile or preview in download")
	check(not blob.contains("cash") and not blob.contains("ignored") and not blob.contains("workshop_copy"),"No private data")
	var payload = JSON.parse_string(blob)
	check(Workshop.bot_doc(payload).robot==bot,"Custom frame, gear, finish and program round trip")
	var bad = payload.duplicate(true)
	bad.robot.tactics.nodes[0][2] = 0
	check(Workshop.bot_doc(bad).is_empty(),"Invalid program rejected")
	bad = payload.duplicate(true)
	bad.robot.sources = 0
	check(Workshop.bot_doc(bad).is_empty(),"Unpowered build rejected")
	bad = payload.duplicate(true)
	bad.robot.weapons[0].id = 500
	check(Workshop.bot_doc(bad).is_empty(),"Invalid part rejected")
	check(Workshop.bot_doc({"format":"unexpected","robot":bot}).is_empty(),"Unknown format rejected")
	await click(1300,122)
	check(api.downloading and w.bots.is_empty(),"Request subscribed content")
	api.ready = true
	api.item_downloaded.emit(1,123,999)
	check(w.bots.is_empty(),"Ignore unrelated Steam callback")
	api.item_downloaded.emit(1,123,480)
	check(w.bots.size()==1 and hub.current()==bot and p.build==player,"Preview without changing current robot")
	check(game.Weight.of(player)!=game.Weight.of(bot),"Cross-class fixture")
	hub.choose_rival(false)
	check(not game.workshop_rival(),"Do not silently widen a class")
	await click(1270,846)
	check(game.section==game.PRACTICE and game.skirmish_open and game.community_rival==bot,"Choose Open explicitly")
	game.set_open(false)
	game.fight(78)
	check(not game.sim,"Prevent cross-class duel after switching back")
	game.set_open(true)
	game.fight(78)
	check(game.workshop_duel and game.sim.bots[1].build==bot and game.sim.bots[0].build==player,"Fight exact subscribed build")
	game.sim.result = 0
	game.sim.reason = "Knockout"
	game.finish()
	check(p.cash==game.BOT_PRIZE and game.practice_info()[0]==bot.name,"Workshop prize is local")
	game.garage(game.PRACTICE)
	game.select_rival(0)
	check(not game.workshop_rival(),"Switch to built-in roster")
	await click(810,128)
	check(hub.current()==bot,"Reopen from Practice")
	game.set_open(false)
	var rival = player.duplicate(true)
	rival.name = "Mirror"
	w.bots.append({"id":124,"robot":rival})
	hub.select(124)
	await click(1270,846)
	check(game.section==game.PRACTICE and not game.skirmish_open and game.community_rival==rival,"Same class stays in division")
	game.fight(82)
	check(game.workshop_duel and game.sim.bots[1].build==rival,"Duel without Open or refitting")
	game.garage(game.PRACTICE)
	game.select_rival(0)
	hub.open()
	for i in 6:
		p.blueprints.append(Parts.chassis())
	hub.copy_bot()
	check(p.build==player and not hub.can_copy(),"Protect full garage")
	p.blueprints.clear()
	game.redraw()
	await click(1053,845)
	check(game.section==0 and p.build.name=="Cobra" and p.blueprints==[player],"Save original and open editable copy")
	check(p.borrowed(p.build) and not p.career.register(p),"Borrowed items do not unlock Career")
	p.build.name = "My copy"
	p.build.tactics.nodes[0][1] = 2
	check(w.bots[0].robot==bot and p.machines==[0],"Copy edits isolated")
	game.fight(92)
	check(game.sim and game.sim.bots[0].build.name=="My copy","Borrowed hardware available for Practice")
	game.garage(0)
	var file = FileAccess.open(json_path,FileAccess.WRITE)
	file.store_string("x".repeat(Wire.MAX_PACKET+1))
	file.close()
	w.sync_bots()
	check(w.bots.is_empty() and w.bot_status.contains("skipped"),"Oversized download skipped")
	api.item_updated.emit(1,false,123)
	check(w.pending.is_empty() and not DirAccess.dir_exists_absolute(api.path),"Clean staging files")
	api.ready = false
	w.sync_bots()
	check(w.bot_downloads.has(123),"Download pending before opting out")
	game.community_rival = bot
	hub.open()
	await click(1325,43)
	await click(1250,846)
	check(not p.bot_sharing and not w.bot_sharing and not game.community_rival and w.bots.is_empty(),"Opt out clears subscribed selections")
	api.item_downloaded.emit(1,123,480)
	check(w.bot_downloads.is_empty() and w.bots.is_empty() and w.bot_status=="","Late download ignored after opt-out")
	var local = p.build.duplicate(true)
	local.workshop_copy = false
	check(not p.practice_valid(local),"An ordinary build cannot borrow locked equipment")
	reload = Profile.new()
	reload.path = path
	reload.load_data()
	check(not reload.bot_sharing and reload.build==p.build and reload.blueprints==[player],"Local changes survive opt-out and restart")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Bot Workshop: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
