extends SceneTree

const Profile = preload("res://profile.gd")
const Weight = preload("res://weight_class.gd")
const C = preload("res://career.gd")
const Parts = preload("res://parts.gd")
const Components = preload("res://components.gd")
var checks = 0
var errors = 0
var path = "user://career-test-%d.cfg"%Time.get_ticks_usec()

func _init():
	run.call_deferred()

func check(test:bool,description:String):
	checks += 1
	if not test:
		errors += 1
		push_error(description)

func press(game,title:String):
	for button in game.ui.get_children():
		if button is Button and button.text==title:
			button.pressed.emit()
			return
	check(false,"Missing button "+title)

func return_to_career(game):
	check(not game.ui.get_children().any(func(node): return node is Button and node.text=="Return to builder"),"Tournament result has no builder shortcut")
	press(game,"Return to career")
	check(game.section==6 and game.sim==null and not game.career_fight,"Return directly to career after a tournament fight")

func complete(p,result:int):
	var duel = p.career.bout()
	duel.result = result
	return p.career.resolve(p,duel)

func loadout(extra:int) -> Dictionary:
	var b = Parts.starter()
	for n in extra:
		Parts.add_weapon(b,Parts.Weapon.SAW)
	Parts.provision(b)
	return b

func practice_roster():
	var seen = {}
	var weapons = {}
	var tools = {}
	var names = {}
	for d in range(Weight.OPEN+1):
		var ids = Weight.practice_ids(d)
		check(ids.size()>= (5 if d==Weight.OPEN else 10),"Original opponents in "+Weight.NAMES[d])
		var frames = {}
		for id in ids:
			var b = Parts.rival(id)
			var stats = Parts.stats(b)
			var actual = Weight.of(b)
			check(not seen.has(id) and not names.has(b.name),"Distinct practice bot "+b.name)
			seen[id] = true
			names[b.name] = true
			check(actual==(Weight.OVER if d==Weight.OPEN else d),"Original division by mass "+b.name)
			check(Weight.fit_rival(Parts.rival(id),id,Weight.OPEN)==b and stats.ready,"Original loadout in Open "+b.name)
			frames[b.frame] = true
			for m in b.weapons:
				weapons[m.id] = true
			for m in b.utilities:
				tools[m.id] = true
		check(frames.size()>=5,"Chassis variety in "+Weight.NAMES[d])
		if d!=Weight.OPEN:
			var combined = ids + Weight.practice_ids(d,true)
			combined.sort()
			check(combined==range(Parts.RIVALS.size()),"Originals and refits cover roster exactly once")
	check(seen.size()==Parts.RIVALS.size(),"Open includes the complete roster")
	check(weapons.size()==Parts.options.weapon.size()-1 and tools.size()==Parts.options.tool.size()-1,"Every weapon and utility represented")

func weight_classes():
	for d in Weight.LIMITS.size():
		var limit = Weight.LIMITS[d]
		check(Weight.for_mass(limit)==d and Weight.for_mass(limit+0.00000001)==d,"Inclusive upper bound")
		check(Weight.for_mass(limit+0.01)==(d+1 if d<3 else Weight.OVER),"Class above limit")
		for id in Parts.RIVALS.size():
			var cpu = Weight.fit_rival(Parts.rival(id),id,d)
			check(Weight.of(cpu)==d and Parts.valid(cpu,[0,1,2,3,4],100) and not Parts.missing(cpu),"Legal skirmish rival %s in %s"%[cpu.name,d])
		for league in 4:
			var p = Profile.new()
			p.build = loadout([0,2,5,13][d])
			var c = p.career
			c.league = league
			check(c.register(p) and c.division()==d,"Weigh in at registration")
			for id in C.POOLS[league]:
				var bot = c.opponent(id)
				check(Weight.of(bot)==d and Parts.valid(bot,[0,1,2,3,4],100) and not Parts.missing(bot),"Career rival equipped within class %d"%d)
			for slot in range(0,8,2):
				var duel = c.make_bout(slot)
				check(duel.bots.all(func(b):return Weight.of(b.build)==d),"Every first-round pairing matches by mass")
	var p = Profile.new()
	p.path = path
	var c = p.career
	p.build = loadout(17)
	check(Weight.of(p.build)==Weight.OVER and not c.register(p) and c.entry.is_empty(),"Overweight never selects Open")
	check(c.register(p,true) and c.division()==Weight.OPEN,"Deliberate Open entry")
	var sim = c.bout()
	check(Weight.of(sim.bots[1].build)!=Weight.OVER,"Open accepts mixed weights")
	sim.result = 0
	c.resolve(p,sim)
	p.save()
	var q = Profile.new()
	q.path = path
	q.load_data()
	check(q.career.division()==Weight.OPEN and q.career.bout()!=null,"Open stays locked through save")
	var old = c.data().duplicate(true)
	old.erase("open_class")
	var legacy = C.new()
	check(legacy.restore(old,p.machines,0) and legacy.division()==Weight.OVER and legacy.bout()==null,"Legacy overweight entry waits for consent")
	complete(p,1)
	c.advance()
	check(not c.open_class and not c.register(p),"Next tournament requires fresh consent")
	p.build = Parts.starter()
	p.build.sources += 1
	check(c.register(p) and c.division()==Weight.MIDDLE,"Extra battery changes class")
	var damaged = c.bout()
	Components.damage(damaged.bots[0],damaged.bots[0].wheels[0],100,{})
	damaged.result = 0
	c.resolve(p,damaged)
	p.build = Parts.starter()
	var resumed = c.bout()
	check(Weight.for_mass(resumed.bots[0].mass)==Weight.LIGHT and c.division()==Weight.MIDDLE and Weight.of(resumed.bots[1].build)==Weight.MIDDLE,"Damage and edits cannot reclassify an entry")
	var data = c.data().duplicate(true)
	data.erase("open_class")
	legacy = C.new()
	check(legacy.restore(data,p.machines,0) and legacy.division()==Weight.MIDDLE,"Existing career saves default to intact mass")

func circuit():
	var p = Profile.new()
	var c = p.career
	p.path = path
	for tier in 4:
		check(c.league==tier,"League promotion")
		for id in C.POOLS[tier]:
			var bot = c.opponent(id)
			check(Parts.valid(bot,[0,1,2,3,4],100) and not Parts.missing(bot),"Legal entrant "+bot.name)
		for event in (1 if tier==3 else 3):
			check(c.event==event and c.register(p),"Tournament entry")
			check(c.grid.front().size()==8 and c.grid.front().count(-1)==1,"Exactly eight entrants")
			var unique = {}
			for id in c.grid[0]:
				unique[id] = true
			check(unique.size()==8,"Seven distinct opponents")
			for r in 3:
				check(c.active() and c.grid.back().size()==(8>>r),"Single elimination")
				var match_before = c.bout()
				check(complete(p,0)==C.PAY[tier]*[1,2,4][r],"Prize follows league and round")
				match_before.result = 0
				check(c.resolve(p,match_before)==-1,"Prevent duplicate payout")
			check(c.won() and c.bout()==null,"Tournament ends after final")
			check(c.points==(event+1)*4 if tier!=3 else c.points==0,"Points include championship bonus")
			if tier<3 and event==2:
				check(c.qualified(),"Enough points to move up")
			c.advance()
	check(c.titles==1 and c.cups==10 and p.wins==30 and c.league==3,"World title and defense")
	check(p.save(),"Save title")
	var q = Profile.new()
	q.path = path
	q.load_data()
	check(q.career.titles==1 and q.career.cups==10,"Titles persist")
	p = Profile.new()
	c = p.career
	for event in 3:
		check(c.register(p),"Enter after elimination")
		complete(p,1)
		check(c.finished() and not c.won() and c.grid.back()[0]!=-1,"Simulate remaining bracket after elimination")
		c.advance()
	check(p.losses==3 and c.league==0 and c.event==0 and c.points==0,"Repeat missed qualification")
	for event in 3:
		c.register(p)
		complete(p,0)
		complete(p,1)
		c.advance()
	check(c.league==1 and c.points==0,"Qualify exactly at cutoff")
	c.register(p)
	var draw = c.bout()
	draw.result = 2
	Components.damage(draw.bots[1],draw.bots[1].frame,5,{})
	c.resolve(p,draw)
	check(draw.result==0 and c.active() and draw.reason=="Judges' decision","Tie decided by component condition")
	check(not C.new().restore({"grid":[9]},[0],0),"Ignore malformed career")
	var invalid = c.data().duplicate(true)
	invalid.grid[1][0] = 100
	check(not C.new().restore(invalid,[0],0),"Reject fabricated qualifier")

func armor_saves():
	var p = Profile.new()
	var c = p.career
	c.register(p)
	var sim = c.bout()
	var b = sim.bots[0]
	var strike = {"weapon":Parts.Weapon.CRUSH,"deflect":false,"fire":false,"damage":120.0}
	Components.hit(b,strike,Vector2(-1,0))
	sim.result = 0
	c.resolve(p,sim)
	var quote = c.quote()
	check(quote.slice(0,4)==[0,0,0,0] and quote[4]>0,"Only armor repairs billed after a protected hit")
	var legacy = c.data().duplicate(true)
	legacy.erase("ablative")
	# Old starter hull was 103 HP, with 27.04 HP on each plate.
	legacy.wear[0] = 82.4
	legacy.wear[1+b.components.find(b.panels[0])] = 27.04
	legacy.wear[1+b.components.find(b.panels[1])] = 13.52
	var loaded = C.new()
	check(loaded.restore(legacy,p.machines,p.wins),"Pre-ablative career loads with existing bracket")
	var migrated = loaded.bout().bots[0]
	check(is_equal_approx(migrated.hp/migrated.s.hp,0.2) and migrated.plates==1 and is_equal_approx(Components.condition(migrated.panels[1]),0.5),"Legacy hull and plate proportions preserved")
	var reloaded = C.new()
	check(reloaded.restore(loaded.data().duplicate(true),p.machines,p.wins) and reloaded.wear==loaded.wear,"Migration runs only once")
	check(c.repair(p,4) and c.bout().bots[0].plates==0,"Armor repairs restore protection")

func wear():
	var p = Profile.new()
	p.path = path
	var c = p.career
	c.register(p)
	var sim = c.bout()
	var b = sim.bots[0]
	b.hp -= 15.5
	for part in [b.wheels[0],b.panels[1],b.tools[0]]:
		Components.damage(b,part,1000,{})
	Components.damage(b,b.packs[0],12,{})
	sim.result = 0
	c.resolve(p,sim)
	var costs = c.quote()
	check(costs.all(func(n):return n>0),"Five repair categories")
	check(p.build==Parts.starter(),"No blueprint damage")
	var next = c.bout().bots[0]
	check(next.hp==b.hp and next.lost==1 and next.plates==1 and next.mass==b.mass,"Hull, wheel and plate carry over")
	check(not next.tools[0].working and next.supply==b.supply and next.battery<next.s.runtime,"Working state and pack damage carry over")
	p.build.name = "Another build"
	check(c.bout().bots[0].build.name=="Rivet","Entry is independent of builder")
	p.cash = 0
	check(not c.repair(p) and c.quote()==costs,"No free repair or overdraft")
	p.cash = 500
	check(c.repair(p,1) and p.cash==500-costs[1] and c.bout().bots[0].lost==0,"Pay just for drive")
	check(not c.repair(p,1) and c.bout().bots[0].hp==b.hp,"No charge twice")
	p.save()
	var q = Profile.new()
	q.path = path
	q.load_data()
	check(q.career.grid==c.grid and q.career.quote()==c.quote() and q.career.entry==c.entry,"Save bracket and damage")
	check(q.career.bout().bots[0].plates==1 and q.career.bout().match_seed==c.bout().match_seed,"Restore same opponent and missing armor")
	var total = costs.reduce(func(a,v):return a+v,0)
	check(q.career.repair(q) and q.cash==500-total and q.career.wear.is_empty(),"Full repair only charges outstanding cost")
	check(q.career.bout().bots[0].offline==0,"Restore components")
	var defeat = c.bout()
	defeat.bots[0].hp = 0
	defeat.result = 1
	c.resolve(p,defeat)
	c.advance()
	check(not c.register(p) and c.blocked()!="","Knocked out hull must be repaired before re-entry")
	check(c.repair(p) and c.register(p) and c.entry.name=="Another build","Change entry after settling damage")

func ui_flow():
	var game = load("res://main.tscn").instantiate()
	game.profile.path = path+"-ui"
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	var p = game.profile
	var c = p.career
	p.build = loadout(17)
	press(game,"Practice")
	game.fight()
	check(game.sim==null,"Skirmish blocks overweight builds")
	press(game,"Open")
	game.fight()
	check(game.match_class==Weight.OPEN and game.sim.bots[1].build==Parts.rival(0),"Skirmish Open keeps original rival")
	game.garage(game.MENU)
	press(game,"Career")
	game.career_next()
	check(c.grid.is_empty() and not game.career_open,"Open choice is mode-specific")
	press(game,"Open")
	check(game.career_open,"Choose tournament Open")
	press(game,"Over 100 kg")
	p.build = Parts.starter()
	game.redraw()
	press(game,"Enter tournament")
	game.set_open(true)
	check(not game.career_open and c.division()==Weight.LIGHT,"Cannot change tournament class mid-event")
	press(game,"Start quarterfinal")
	check(game.career_fight and game.sim and game.online_side==-1,"Offline career bout")
	var b = game.sim.bots[0]
	Components.damage(b,b.wheels[1],50,{})
	b.hp -= 10
	game.sim.result = 0
	game.finish()
	game.finish()
	check(game.prizes.size()==5 and "Rookie decal" in game.prizes and "Pinwheel pattern" in game.prizes,"First Club win includes legacy, class and league paint")
	var after_win = p.progress.duplicate()
	check(after_win.get(Parts.Livery.key(Parts.Livery.CAREER,Weight.LIGHT,Parts.Livery.Goal.FIGHTS))==1,"Only one player bout counts")
	press(game,"View diagnostics")
	game.close_diagnostics()
	check(p.cash==100 and p.wins==1 and c.points==1,"Result screen does not pay twice")
	return_to_career(game)
	press(game,"Start semifinal")
	check(not game.stage.fighters[0].get_meta("wheels")[1].visible,"Missing wheel stays missing in 3D")
	game.forfeit()
	return_to_career(game)
	check(c.finished() and p.losses==1,"Withdrawal eliminates player")
	var bill = c.quote()
	press(game,"Workshop")
	press(game,"Practice")
	press(game,"Enter arena")
	check(not game.career_fight and game.sim.bots[0].lost==0,"Skirmish starts pristine")
	game.sim.bots[0].hp = 0
	game.forfeit()
	press(game,"Return to practice")
	check(game.section==game.PRACTICE and game.sim==null,"Practice result returns to local match setup")
	check(c.quote()==bill and p.cash==100,"Free skirmish repairs preserve the career bill")
	check(p.progress==after_win,"Career and Practice withdrawals do not count for paint")
	press(game,"Main menu")
	press(game,"Career")
	press(game,"Repair all    /    $%d"%bill.reduce(func(a,v):return a+v,0))
	check(c.wear.is_empty() and p.cash<100,"Repair from pit")
	press(game,"Next tournament")
	press(game,"Enter tournament")
	press(game,"Start quarterfinal")
	game.speed = 2.0
	for i in 400:
		game._process(0.1)
		if game.sim.result!=-1 and game.finishing==0:
			break
	check(game.sim.result in [0,1] and c.grid.size()>1,"End-to-end autonomous round")
	return_to_career(game)
	game.queue_free()
	await process_frame

func run():
	practice_roster()
	weight_classes()
	circuit()
	armor_saves()
	wear()
	await ui_flow()
	for file in [path,path+"-ui"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Career: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
