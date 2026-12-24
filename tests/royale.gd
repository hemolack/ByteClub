extends SceneTree
const Royale = preload("res://royale.gd")
const Arena = Royale.Arena
const Parts = Royale.Parts
const Weight = Royale.Weight
const Profile = preload("res://profile.gd")
var checks := 0
var errors := 0

func _init():
	run.call_deferred()

func check(value:bool,why:String):
	checks += 1
	if not value:
		errors += 1
		push_error(why)

func press(game,title:String):
	for control in game.ui.get_children():
		if control is Button and control.text==title:
			control.pressed.emit()
			return
	check(false,"Missing button "+title)

func play(sim):
	var changed_targets = false
	var hit_rival = false
	var valid_events = true
	var initial = []
	for tick in 12000:
		sim.step()
		for event in sim.events:
			if event.has("source"):
				hit_rival = hit_rival or (event.target>=2 and event.source>=2)
				valid_events = valid_events and event.target!=event.source and event.target in range(8)
		if tick==0:
			for b in sim.bots:
				initial.append(b.driver.mark)
		for i in sim.alive:
			changed_targets = changed_targets or sim.bots[i].driver.mark!=initial[i]
		if sim.result!=-1:
			break
	check(sim.result!=-1 and sim.standings.size()==8,"All entrants placed")
	check(sim.alive.size()<=1,"Last bot standing")
	check(valid_events and hit_rival and changed_targets,"Rivals fight each other and retarget")
	for i in 8:
		check(sim.standings.count(i)==1,"No repeat eliminations")
	if sim.winner>=0:
		check(sim.bots[sim.winner].place==1 and sim.bots[sim.winner].out=="","Winner still active")
		check((sim.result==0)==(sim.winner==0),"Player perspective")
	return [sim.result,sim.time,sim.standings,sim.bots.map(func(b):return [b.pos,b.hp,b.out])]

func fields():
	for division in range(Weight.OPEN+1):
		var player = Weight.fit_rival(Parts.rival(0),0,division)
		var sim = Royale.new(player,division,89+division)
		var names = []
		for i in 8:
			var b = sim.bots[i]
			check(b.pos.abs().x<sim.arena.limit.x and b.pos.abs().y<sim.arena.limit.y and sim.arena.contact(b,0).is_empty(),"Safe spawn")
			check(division==Weight.OPEN or Weight.of(b.build)==division,"Selected weight")
			if i>0:
				check(b.build.name not in names and not Parts.missing(b.build),"Distinct powered rivals")
				names.append(b.build.name)
		play(sim)
	var original = Parts.starter()
	var first = play(Royale.new(original,Weight.LIGHT,3))
	var replay = play(Royale.new(original,Weight.LIGHT,3))
	check(first==replay and original==Parts.starter(),"Reproducible simulation and untouched build")

func hazards():
	var sim = Royale.new(Parts.starter(),Weight.LIGHT,0)
	var victim = sim.bots[6]
	var attacker = sim.bots[4]
	victim.pos = Vector2(Arena.ACID_RADIUS+0.12,0)
	attacker.pos = victim.pos+Vector2(1,0)
	attacker.velocity = Vector2(-8,0)
	sim.step()
	check(victim.out==Royale.PIT_LOSS and victim.hp==victim.s.hp,"Collision pushes a full-health rival over the lip")
	check(6 not in sim.alive and sim.result==-1 and victim.place==8,"Individual loss only")
	var pos = victim.pos
	var power = victim.battery
	for i in 60:
		sim.step()
	check(victim.pos==pos and victim.battery==power and 6 not in sim.eliminated,"Removed robot stays inactive")
	sim = Royale.new(Parts.starter(),Weight.LIGHT,0)
	var airborne = sim.bots[5]
	airborne.pos = Vector2.ZERO
	airborne.height = 1.2
	airborne.flip = 0.3
	airborne.phase = 0.3
	sim.step()
	check(airborne.out=="","Can pass above the acid")
	for i in 45:
		sim.step()
	check(airborne.out==Royale.PIT_LOSS,"Landing in acid eliminates")
	for i in [3,7]:
		sim = Royale.new(Parts.starter(),Weight.LIGHT,0)
		var b = sim.bots[i]
		b.pos = sim.arena.saw_position(-1,0) if i==3 else Arena.ACID_GRINDERS[0]
		sim.step()
		check(sim.events.any(func(e):return e.target==i and e.get("hazard","")==("SAW" if i==3 else "SHREDDER")),"Working floor machinery")
		b.pos = Vector2(sim.arena.limit.x+0.1,0)
		b.height = 0
		b.vz = 0
		b.velocity = Vector2(8,0)
		sim.boundary(b)
		check(sim.events.back().target==i and sim.events.back().hazard=="RAIL","Correct rail victim")
	sim = Royale.new(Parts.starter(),Weight.LIGHT,0)
	for b in sim.bots:
		b.pos = Vector2.ZERO
	sim.step()
	check(sim.result==1 and sim.winner==-1 and sim.alive.is_empty() and sim.bots[0].place!=1,"Simultaneous acid losses cannot win")
	sim = Royale.new(Parts.starter(),Weight.LIGHT,0)
	for i in range(1,8):
		sim.bots[i].pos = Vector2.ZERO
	sim.step()
	check(sim.winner==0 and sim.result==0 and sim.bots[2].place==sim.bots[7].place,"Last survivor wins and simultaneous exits tie")

func flow():
	var g = load("res://main.tscn").instantiate()
	g.profile.path = "user://royale-test-%d.cfg"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_process(false)
	g.muted = true
	press(g,"Practice")
	press(g,"Battle Royale")
	press(g,"Open")
	press(g,"Enter arena")
	check(g.sim is Royale and g.match_class==Weight.OPEN and g.stage.fighters.size()==8,"Enter Open eight-bot mode")
	check(g.intro.portraits.size()==8 and g.intro.names.size()==8,"Eight portraits")
	check(g.stage.deck.saws.size()==2 and g.stage.deck.drums.size()==8 and g.stage.deck.acid!=null,"Cauldron machinery")
	g.end_intro()
	g.pause_match()
	g._process(0.1)
	check(g.sim.time==0 and g.royale_hud.rows.size()==8,"Paused eight-bot HUD")
	g.pause_match()
	press(g,"Diagnostics")
	g.inspect_pair(3)
	check(g.diagnostic_pair==3 and g.paused,"Inspect last fighters")
	g.close_diagnostics()
	for i in range(1,8):
		g.sim.bots[i].pos = Vector2.ZERO
	for i in 25:
		g._process(0.1)
	g.finish()
	check(g.recorded and g.profile.wins==1 and g.profile.cash==Royale.PRIZE,"One payout on victory")
	var profile = Profile.new()
	profile.path = g.profile.path
	profile.load_data()
	check(profile.cash==Royale.PRIZE and profile.progress.get("0/4/wins")==1,"Saved Practice Open progress")
	press(g,"Fight again")
	g.end_intro()
	g.sim.bots[0].pos = Vector2.ZERO
	for i in 11:
		g._process(0.1)
	check(g.sim.result==-1 and g.sim.bots[0].out==Royale.PIT_LOSS,"Spectate after elimination")
	press(g,"Finish now")
	check(g.sim.standings.size()==8 and g.profile.losses==1 and g.profile.cash==Royale.PRIZE,"Resolve spectator finish")
	press(g,"Return to practice")
	check(g.section==g.ROYALE and g.sim==null,"Back to Royale setup")
	press(g,"Enter arena")
	g.end_intro()
	press(g,"Withdraw")
	check(g.sim.reason=="Withdrawal" and g.profile.progress.get("0/4/fights")==2,"Withdrawal cannot farm rewards")
	press(g,"Return to practice")
	press(g,"Duel")
	press(g,"Enter arena")
	check(g.sim.bots.size()==2 and g.sim.arena.id==Arena.PIT,"Duel remains separate")
	DirAccess.remove_absolute(g.profile.path)
	g.queue_free()
	await process_frame

func run():
	hazards()
	fields()
	await flow()
	print("Battle Royale: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
