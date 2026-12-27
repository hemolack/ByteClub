extends SceneTree

const P = preload("res://parts.gd")
const L = P.Livery
const Match = preload("res://match.gd")
const Royale = preload("res://royale.gd")
const Profile = preload("res://profile.gd")
const Book = preload("res://achievements.gd")
const Catalog = Book.Catalog
const Bridge = preload("res://steam_achievements.gd")
const PATH = "res://steamworks/achievements/"
var checks := 0
var errors := 0

class Client:
	extends RefCounted
	signal user_stats_received(game_id,result,user_id)
	signal user_stats_stored(game_id,result)
	var app = 480
	var owner = 42
	var sets = []
	var stores = 0
	var requested = 0
	var online = true
	func getAppID(): return app
	func loggedOn(): return online
	func getSteamID(): return owner
	func requestUserStats(id): requested = id
	func getAchievement(key): return {"ret":true,"achieved":key=="BC_PRINT"}
	func setAchievement(key):
		sets.append(key)
		return true
	func storeStats():
		stores += 1
		return true

func check(ok:bool,note:String):
	checks += 1
	if not ok:
		errors += 1
		push_error(note)

func _init():
	run.call_deferred()

func assets():
	check(Catalog.ROWS.size()==Catalog.GROUPS.size()*8,"Full categories")
	var csv = FileAccess.open(PATH+"catalog.csv",FileAccess.READ)
	csv.get_csv_line()
	var names = []
	var ids = []
	var pictures = []
	var sheet = Image.new()
	check(sheet.load_png_from_buffer(FileAccess.get_file_as_bytes("res://achievement_icons.png"))==OK,"Load source atlas")
	for i in Catalog.ROWS.size():
		var row = Catalog.ROWS[i]
		var id = Catalog.api(row[0])
		check(id not in ids and row[1] not in names and row[2]!="" and row[3]!="",id+" unique and complete")
		names.append(row[1])
		ids.append(id)
		var record = csv.get_csv_line()
		check(record==PackedStringArray([id,row[1],row[2],row[3],Catalog.GROUPS[i/8],id+".png",id+"_locked.png"]),id+" manifest")
		for state in 2:
			var path = PATH+record[5+state]
			var img = Image.load_from_file(path)
			var tile = sheet.get_region(Rect2i((i%8)*256,(i/8+state*Catalog.GROUPS.size())*256,256,256))
			check(img.get_size()==Vector2i(256,256) and tile.get_data()==img.get_data(),id+" matches gallery")
			var signature = hash(img.get_data())
			check(signature not in pictures,id+" distinct render")
			pictures.append(signature)

func steam():
	var api = Client.new()
	var service = Bridge.new()
	var b = Book.new()
	b.advance("PLAN")
	service.attach(api,480,b)
	check(not api.requested and not api.sets,"No writes to Spacewar")
	api.app = 123456
	service.attach(api,999,b)
	check(not api.requested,"No writes to wrong app")
	service.attach(api,api.app,b)
	check(api.requested==42 and not api.sets,"Wait for local stats")
	api.user_stats_received.emit(api.app,1,99)
	api.user_stats_received.emit(480,1,42)
	check(not api.sets,"Ignore other users and games")
	api.user_stats_received.emit(api.app,1,42)
	check(b.earned("PRINT") and api.sets==["BC_PLAN"] and api.stores==1,"Restore remote, send offline unlock")
	api.user_stats_stored.emit(480,1)
	check(service.pending==["PLAN"],"Unrelated acknowledgement ignored")
	api.user_stats_stored.emit(api.app,2)
	service.poll(61)
	check(api.stores==2 and not service.confirmed.has("PLAN"),"Retry failed upload")
	b.advance("FRAME")
	service.sync()
	check(api.stores==2,"Never overlap stores")
	api.user_stats_stored.emit(api.app,1)
	check(api.stores==3 and api.sets.back()=="BC_FRAME","Flush new award after pending batch")
	api.user_stats_stored.emit(api.app,1)
	service.sync()
	check(api.stores==3 and service.confirmed.size()==3,"Skip confirmed achievements")
	api.online = false
	b.advance("PROGRAM")
	service.sync()
	api.online = true
	service.poll(61)
	check(api.stores==4 and api.sets.back()=="BC_PROGRAM","Reconnect retries local award")

func legacy():
	var p = Profile.new()
	p.credit_rounds(3,3)
	p.career.league = 3
	p.career.titles = 1
	p.record_fight(L.PRACTICE,2,true)
	p.achievements.scan(p)
	var book = p.achievements
	check(book.earned("CRUISER") and not book.earned("DUEL") and not book.earned("ROYAL"),"Legacy Practice lacks format")
	check(book.earned("WORLD") and book.earned("QUALIFY") and not book.earned("PRO") and not book.earned("CLUB"),"Promotion is not a cup")
	book.restore({"counts":{"GUEST":"no","WORLD":-1,"BOGUS":1},"sets":{"ROSTER":[1,1,999,"x"]}})
	check(not book.unlocked() and book.sets.ROSTER==[1],"Validate saved progress")

func record(g,mode,division,round_number:=0):
	g.reward_mode = mode
	g.profile.record_fight(mode,division,g.perspective()==0,round_number)
	g.profile.achievements.finish(g,round_number)
	g.profile.achievements.scan(g.profile)

func gameplay(g):
	var p = g.profile
	var b = p.achievements
	check(not b.unlocked(),"Fresh garage")
	g.page(g.ACHIEVEMENTS)
	for i in Catalog.GROUPS.size():
		g.honors.choose(i)
		check(g.honors.group==i and g.ui.get_child_count()>50,"Open gallery "+str(i))
	g.go_back()
	check(g.section==g.MENU,"Back to menu")
	g.page(g.PRACTICE)
	g.fight(77)
	g.end_intro()
	g.toggle_debug()
	g.sim.result = 0
	g.sim.reason = "Knockout"
	g.finish()
	check(b.earned("DUEL") and b.earned("SCRAP") and b.earned("TRACE") and b.earned("LIGHT"),"Real end-of-fight path")
	check(g.honors.notice!=null and b.value("WINS")==1,"Notification and one win")
	g.finish()
	check(b.value("WINS")==1,"No duplicate result")
	g.garage(0)
	p.store_build()
	p.machines = range(P.SHOPS.size())
	p.programs["New"] = P.Tactics.preset(0)
	p.designs.append(P.design_of(P.frame_draft()))
	p.cash = 1000
	check(p.career.register(p),"Registration")
	check(not p.career.repair(p) and not b.earned("REPAIR"),"No free repair award")
	var damaged = p.career.fresh()
	damaged.hp -= 9
	p.career.record_damage(damaged)
	check(p.career.repair(p) and b.earned("REPAIR"),"Paid repair")
	p.career = p.Career.new()
	g.sim = Match.new(P.starter(),P.rival(0),0,0)
	g.sim.result = 1
	g.sim.reason = "Withdrawal"
	g.workshop_duel = true
	b.finish(g,0)
	check(not b.earned("GUEST"),"Withdrawal ignored")
	g.sim.reason = "Knockout"
	record(g,L.PRACTICE,0)
	check(b.earned("GUEST") and b.value("ROSTER")==1,"Workshop duel distinct")
	g.workshop_duel = false
	for i in 10:
		g.enemy = i
		var robot = P.rival(i)
		robot.base = i%5
		robot.power = [0,1,2,3,5][i%5]
		robot.look.pattern = 1
		robot.look.decals.append(L.sticker(1))
		robot.tactics = P.Tactics.preset(0)
		if i%2:
			P.Tactics.upgrade(robot.tactics)
		P.provision(robot)
		g.sim = Match.new(robot,P.starter(),i%3,0)
		g.sim.result = 0
		g.sim.reason = "Ring-out"
		record(g,L.PRACTICE,i%5)
	check(b.earned("ROSTER") and b.earned("VENUES") and b.earned("CLASSES"),"Distinct rivals, arenas, divisions")
	var robot = P.starter()
	robot.custom = P.Structure.blank()
	g.sim = Match.new(robot,P.starter(),0,0)
	g.sim.result = 0
	record(g,L.PRACTICE,0)
	g.sim = Royale.new(P.starter(),0,99)
	g.sim.result = 0
	record(g,L.PRACTICE,0)
	for league in 4:
		p.career.league = league
		g.sim = Match.new(P.starter(),P.starter(),0,0)
		g.sim.result = 0
		record(g,L.CAREER,league,1)
		check(not b.earned(Book.CUPS[league]),"Quarterfinal not a title")
		record(g,L.CAREER,league,3)
		check(b.earned(Book.CUPS[league]),"Final wins exact league cup")
	p.career.titles = 2
	robot = P.starter()
	robot.utilities = [P.mount(P.Tool.TORCH,100,0,90),P.mount(P.Tool.NET,100,0,90),P.mount(P.Tool.EMP),P.mount(P.Tool.RIGHT_ARM)]
	robot.air = 1
	robot.hydraulics = 1
	robot.weapons = [P.mount(P.Weapon.DISK)]
	robot.sources = 4
	g.sim = Match.new(robot,P.starter(),0,0)
	var a = g.sim.bots[0]
	var target = g.sim.bots[1]
	a.angle = 0
	a.pos = Vector2.ZERO
	target.pos = Vector2(-3.6,0)
	target.held = 0.4
	for action in g.sim.attacks(0,a,target):
		g.sim.resolve(action)
	check(not a.has("NET"),"Net must land")
	for tick in 25:
		g.sim.tick(target)
	a.inverted = true
	a.down = 3.0
	for tick in 178:
		g.sim.recover(a)
		if a.get("recovered",false):
			break
	a.plates = 2
	a.lost = 1
	g.sim.result = 0
	record(g,L.PRACTICE,1)
	check(b.earned("NET") and b.earned("EMP") and b.earned("TORCH") and b.earned("RECOVER"),"Active tools credit the user")
	g.online_side = 1
	g.sim = Match.new(robot,P.starter(),0,0)
	g.sim.result = 0
	record(g,L.QUICK,1)
	check(b.earned("QUICK") and not b.earned("QUICK_WIN"),"Guest loss is not a win")
	g.sim.result = 1
	record(g,L.QUICK,1)
	record(g,L.FRIEND,2)
	g.online_side = -1
	p.wins = 25
	for mode in 4:
		for division in 5:
			p.record_fight(mode,division,true)
	check(p.save(),"Save progress")
	var other = Profile.new()
	other.path = p.path
	other.load_data()
	for row in Catalog.ROWS:
		check(b.earned(row[0]) and other.achievements.earned(row[0]),"Earn and restore "+row[0])
	print("Earned ",b.unlocked().size()," of ",Catalog.ROWS.size())
	g.sim = null

func run():
	assets()
	steam()
	legacy()
	var g = load("res://main.tscn").instantiate()
	g.profile.path = "user://achievements_%d.cfg"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_process(false)
	g.muted = true
	gameplay(g)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.profile.path))
	g.queue_free()
	await process_frame
	print("Achievements: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
