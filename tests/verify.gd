extends SceneTree
const Parts = preload("res://parts.gd")
const Components = preload("res://components.gd")
const Match = preload("res://match.gd")
const Profile = preload("res://profile.gd")
const ALL = [0,1,2,3,4]
var failures := 0
var checks := 0

func check(ok:bool, note:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func _init():
	run.call_deferred()

# Precision tests use a centered, immediate start and the reference AI.
func fixed_match(a:Dictionary,b:Dictionary,arena_id:=Arena.PIT):
	return Match.new(a,b,arena_id,Match.CONTROL_SEED)

func verify_variation():
	var stock = Parts.starter()
	var rival = Parts.rival(1)
	var saved = stock.duplicate(true)
	for id in Arena.NAMES.size():
		var endings = {}
		var durations = {}
		var approaches = {}
		var safe = true
		var replay_ok = true
		for trial in range(1,9):
			var sim = Match.new(stock,rival,id,trial)
			# The second simulation runs interleaved to catch shared RNG state.
			var again = Match.new(stock,rival,id,sim.match_seed)
			for i in 2:
				var bot = sim.bots[i]
				var offset = (bot.pos-sim.arena.spawn*(1-2*i)).abs()
				safe = safe and offset.x<=Match.START_SPREAD.x and offset.y<=Match.START_SPREAD.y
				safe = safe and sim.arena.contact(bot,0).is_empty()
			approaches[signf(sim.bots[1].driver.flank)] = true
			for tick in 3602:
				sim.step()
				again.step()
				for i in 2:
					var bot = sim.bots[i]
					var copy = again.bots[i]
					if bot.pos!=copy.pos or bot.angle!=copy.angle or bot.hp!=copy.hp or bot.battery!=copy.battery:
						replay_ok = false
				if sim.result!=-1:
					break
			replay_ok = replay_ok and sim.result!=-1 and sim.result==again.result and sim.time==again.time and sim.reason==again.reason
			endings[sim.bots[0].pos.snapped(Vector2(0.1,0.1))] = true
			durations[roundi(sim.time/Match.DT)] = true
		check(safe,"Varied starts stay inside the starting grids on arena %d"%id)
		check(replay_ok,"Replaying a seed reproduces movement and result on arena %d"%id)
		check(approaches.size()==2,"Flank can use either side")
		check(endings.size()>3 and durations.size()>3,"Varied trajectories and timing on arena %d"%id)
	check(stock==saved,"Driver decisions do not change the saved robot")

func simulate(a:Dictionary,b:Dictionary):
	var sim = fixed_match(a,b)
	for i in 3602:
		sim.step()
		if sim.result!=-1:
			break
	check(sim.result in [0,1,2] and sim.time<=60.05,"Unresolved bout")
	return sim

func run():
	verify_armor()
	verify_combat()
	verify_arenas()
	verify_variation()
	verify_overheating()
	verify_motion()
	verify_components()
	verify_livery()
	verify_utilities()
	verify_righting()
	verify_systems()
	var stock = Parts.starter()
	check(Parts.valid(stock,[0]),"Starter parts should be available")
	var abs_build = stock.duplicate(true)
	abs_build.armor = 1
	check(not Parts.valid(abs_build,[0]),"ABS requires a printer")
	check(Parts.valid(abs_build,[0,1]),"Printer unlocks ABS")
	check(Parts.stats(abs_build).plate_hp>Parts.stats(stock).plate_hp and Parts.stats(abs_build).hp==Parts.stats(stock).hp and Parts.stats(abs_build).mass<Parts.stats(stock).mass,"ABS upgrade")
	check(Parts.missing(Parts.chassis())=="power","Bare chassis must be completed")
	var broken = stock.duplicate(true)
	broken.weapons[0].id = 50
	check(not Parts.valid(broken,ALL),"Invalid equipment slot")
	var p = Profile.new()
	check(not p.purchase(1),"Purchase without funds")
	p.reward(0,0)
	p.reward(0,0)
	p.reward(1,1)
	p.reward(2,2)
	check(p.cash==200 and p.wins==2 and p.losses==1,"Rewards and record")
	check(p.purchase(1) and p.cash==20 and not p.purchase(1),"Printer price and ownership")
	p.build = abs_build
	p.store_build()
	p.build.name = "Other"
	check(p.blueprints[0].name=="Rivet","Blueprint is independent")
	p.path = "user://verify-%s.cfg"%Time.get_ticks_usec()
	check(p.save(),"Save test profile")
	var q = Profile.new()
	q.path = p.path
	q.load_data()
	check(q.cash==p.cash and q.machines==p.machines and q.build==p.build and q.blueprints==p.blueprints,"Profile round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path))
	for i in Parts.RIVALS.size():
		var rival = Parts.rival(i)
		check(Parts.valid(rival,ALL) and Parts.missing(rival).is_empty(),"Opponent %d"%i)
		for w in 4:
			for aim in 3:
				var b = stock.duplicate(true)
				b.weapons[0].id = w
				b.aim = aim
				b.drive = (w+aim)%4
				b.utilities = Parts.legacy_tool((i+aim)%5)
				var sim = simulate(b,rival)
				for bot in sim.bots:
					check(bot.pos.is_finite() and bot.hp>=0 and bot.battery>=0,"Invalid simulation state")
	check(simulate(stock,Parts.rival(0)).result==0,"Starter can earn cash")
	var exhaustion = fixed_match(stock,stock)
	exhaustion.bots[0].battery = 0.001
	exhaustion.step()
	check(exhaustion.result==1 and exhaustion.reason=="Battery depleted","Battery incapacitation")
	var tie = fixed_match(stock,stock)
	tie.bots[0].battery = 0.001
	tie.bots[1].battery = 0.001
	tie.step()
	check(tie.result==2,"Simultaneous incapacitation")
	var scene = load("res://main.tscn").instantiate()
	scene.profile.path = "user://verify-ui-%s.cfg"%Time.get_ticks_usec()
	root.add_child(scene)
	scene.set_process(false)
	scene.muted = true
	scene.page(0)
	scene.new_chassis()
	check(scene.profile.blueprints.size()==1 and scene.slot=="frame","New chassis backs up existing robot")
	scene.fight(Match.CONTROL_SEED)
	check(scene.sim==null,"Block unfinished builds")
	scene.equip("armor",1)
	check(scene.build.armor==Parts.EMPTY.armor,"Locked part blocked")
	scene.load_plan(0)
	for j in 2:
		scene.fight(Match.CONTROL_SEED)
		scene.pause_match()
		scene._process(0.1)
		check(scene.sim.time==0,"Pause")
		scene.pause_match()
		for frame in 630+ceili(scene.FightIntro.END*10):
			scene._process(0.1)
			if scene.sim.result!=-1 and scene.finishing==0:
				break
		check(scene.sim.result==0,"Workshop to victory")
		var earned = scene.profile.cash
		await click(711,698)
		check(scene.inspecting,"Post-match diagnostics")
		await click(1250,55)
		check(not scene.inspecting and scene.profile.cash==earned,"Viewing results again does not repeat payment")
		scene.garage()
		await process_frame
	scene.purchase(1)
	scene.equip("armor",1)
	check(scene.build.armor==1 and scene.profile.cash==20,"Prize to printer to ABS")
	scene.profile.machines = ALL.duplicate()
	for key in Parts.options:
		if key=="weapon":
			continue
		if key=="tool":
			for id in range(1,Parts.options.tool.size()):
				scene.equip("tool",id)
				check(scene.build.utilities.back().id==id and scene.stage.model.get_meta("utilities").size()==scene.build.utilities.size(),"Render utility %d"%id)
				scene.remove_arm()
			continue
		for index in Parts.options[key].size():
			scene.equip(key,index)
			check(scene.build[key]==index and scene.stage.model!=null,"Render %s %d"%[key,index])
		scene.equip(key,0)
		await process_frame
	for i in 4:
		scene.page(i)
	for i in 3:
		scene.change_tab(i)
	# Use the real menu hit targets and check every animation rig in combat.
	scene.page(0)
	scene.change_tab(0)
	await click(1095,634)
	check(scene.slot=="weapon","Open weapon picker")
	await click(1350,201)
	check(scene.slot=="catalog","Open add picker")
	await click(1337,252)
	check(scene.family==2,"Select full-body group")
	await click(1120,455)
	check(scene.build.weapons[0].id==W.RING and scene.build.frame==F.RING,"Ring selected by mouse")
	scene.store_plan()
	var reloaded = Profile.new()
	reloaded.path = scene.profile.path
	reloaded.load_data()
	check(reloaded.build==scene.build and scene.build in reloaded.blueprints,"Paired blueprint persists")
	await verify_editor(scene)
	scene.page(3)
	await click(1394,125)
	check(scene.rival_page==1,"Opponent page")
	await click(548,637)
	await click(1116,201)
	await click(1394,125)
	await click(1072,388)
	check(scene.enemy==8 and scene.section==scene.PRACTICE,"Choose Cyclone from the second page of Middle originals")
	scene.set_open(false)
	for w in Parts.options.weapon.size():
		if w==W.EMPTY_MOUNT:
			continue
		scene.profile.build = Parts.starter()
		Parts.fit(scene.build,"frame",[F.WEDGE,F.INVERTIBLE,F.JOINT,F.BOX][w%4])
		scene.build.weapons.clear()
		Parts.add_weapon(scene.build,w)
		scene.build.utilities = Parts.legacy_tool(Parts.TORCH)
		Parts.provision(scene.build)
		scene.fight(Match.CONTROL_SEED)
		for j in 34+ceili(scene.FightIntro.END*10):
			scene._process(0.1)
		check(scene.sim.time>1 and scene.stage.fighters.size()==2,"Animated weapon %d"%w)
		await process_frame
	scene.profile.build=Parts.starter()
	for n in 12:
		Parts.add_weapon(scene.build,W.SAW)
	Parts.provision(scene.build)
	scene.fight(Match.CONTROL_SEED)
	scene.end_intro()
	await click(393,850)
	check(scene.inspecting and scene.paused,"Live diagnostics freeze the simulation")
	await click(661,808)
	check(scene.damage_pages==[1,0],"Page through a large build independently")
	await click(1266,56)
	check(not scene.paused and not scene.inspecting,"Return to live match")
	scene.pause_match()
	scene.open_diagnostics()
	scene.close_diagnostics()
	check(scene.paused,"Preserve manual pause")
	scene.pause_match()
	scene.forfeit()
	check(scene.profile.losses==1 and scene.profile.cash==20,"Withdrawal")
	await verify_paint_ui(scene)
	await verify_decal_undo(scene)
	await verify_live_hud(scene)
	await verify_net(scene)
	await verify_sound(scene)
	await verify_battle_camera(scene)
	await verify_arena_selection(scene)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.profile.path))
	scene.queue_free()
	await process_frame
	print("Byte Club: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

const W = Parts.Weapon
const F = Parts.Frame

func contact(weapon:int,frame:=F.BOX,gadget:=0,armor:=0):
	var a = Parts.starter()
	a.utilities = Parts.legacy_tool(gadget)
	a.weapons.clear()
	Parts.add_weapon(a,weapon)
	Parts.provision(a)
	var target = Parts.starter()
	target.armor = armor
	target.utilities.clear()
	target.weapons.clear()
	Parts.fit(target,"frame",frame)
	if not target.weapons:
		Parts.add_weapon(target,W.SAW)
	Parts.provision(target)
	var sim = fixed_match(a,target)
	sim.bots[0].pos = Vector2(-1.8,0)
	sim.bots[1].pos = Vector2(1.8,0)
	sim.bots[0].arms[0].spin = 1.0

	sim.bots[1].arms[0].cool = 8.0
	return sim

func verify_overheating():
	# Hold the range fixed and use the normal firing cadence of both jets.
	var sim = contact(W.FLAME,F.BOX,Parts.TORCH)
	var a = sim.bots[0]
	var b = sim.bots[1]
	b.heat = 0.95
	b.arms[0].cool = 0.0
	var bursts = sim.attacks(0,a,b)
	check(bursts.size()==2,"Primary and auxiliary flames both reach the target")
	for event in bursts:
		sim.resolve(event)
	check(sim.disabled(b) and b.stun<=0.45,"Overheat briefly disables the target")
	var recovered = false
	var locked_again = false
	var hp = b.panels[0].hp+b.panels[1].hp
	for tick in 80:
		sim.tick(a)
		sim.tick(b)
		for event in sim.attacks(0,a,b):
			sim.resolve(event)
		if recovered and sim.disabled(b):
			locked_again = true
		if tick==30:
			recovered = not sim.attacks(1,b,a).is_empty()
	check(recovered and not locked_again,"Robot can retaliate under overlapping fire")
	check(b.panels[0].hp+b.panels[1].hp<hp and b.hp==b.s.hp and b.heat>0.9 and b.heat<=1.0,"Heat and damage persist during recovery")
	for tick in 12:
		sim.tick(a)
		sim.tick(b)
		for event in sim.attacks(0,a,b):
			sim.resolve(event)
	check(b.stun>0,"Sustained fire can overheat the robot again after recovery")

	# A held target can cross the heat threshold twice in a single volley.
	sim = contact(W.FLAME,F.BOX,Parts.TORCH)
	a = sim.bots[0]
	b = sim.bots[1]
	b.held = 1.0
	b.heat = 0.95
	b.stun = 1.25
	bursts = sim.attacks(0,a,b)
	for event in bursts:
		sim.resolve(event)
	check(is_equal_approx(bursts[0].armor_damage,a.arms[0].damage/b.s.heat+4.0),"First jet triggers overheat damage")
	check(is_equal_approx(bursts[1].armor_damage,2.5/b.s.heat),"Pinned torch bonus without a second overheat")
	check(b.stun==1.25,"Overheating preserves a longer EMP stun")

func verify_armor():
	var build = Parts.starter()
	var hull = Parts.stats(build).hp
	for material in Parts.options.armor.size():
		build.armor = material
		var previous = 0
		for thickness in range(1,6):
			build.thickness = thickness
			var stats = Parts.stats(build)
			check(stats.hp==hull,"Armor never inflates hull HP")
			check(stats.plate_hp==0 if material==Parts.EMPTY.armor else stats.plate_hp>previous,"Plate thickness controls only its own durability")
			previous = stats.plate_hp
	var sim = fixed_match(Parts.starter(),Parts.starter())
	var b = sim.bots[0]
	var strike = {"weapon":W.CRUSH,"deflect":false,"damage":200.0,"fire":false}
	var breach = strike.duplicate()
	Components.hit(b,breach,Vector2(-1,-1))
	check(breach.strip and breach.plate==0 and breach.damage==0 and breach.armor_damage==b.s.plate_hp,"Ablation consumes the entire breaking blow")
	check(b.hp==hull and b.packs[0].hp==b.packs[0].max_hp and b.plates==1,"No overkill reaches internals")
	var chip = strike.duplicate()
	chip.damage = 6.0
	Components.hit(b,chip,Vector2(1,-1))
	check(b.hp==hull and b.panels[1].hp==b.s.plate_hp-6,"Far plate protects independently")
	var follow = strike.duplicate()
	follow.damage = 9.0
	Components.hit(b,follow,Vector2(-1,-1))
	check(b.hp==hull-9 and b.frame.hp<b.frame.max_hp and b.packs[0].hp<b.packs[0].max_hp and b.plates==1,"Next strike breaches only the exposed side")
	var rail = fixed_match(Parts.starter(),Parts.starter())
	var victim = rail.bots[0]
	for i in 5:
		victim.rail = 0
		victim.pos = Vector2(rail.arena.limit.x+0.1,0)
		victim.velocity = Vector2(8,0)
		rail.boundary(victim)
		check(victim.hp==(victim.s.hp if i<4 else victim.s.hp-15),"Rail follows plate then hull order")

func verify_combat():
	for key in Parts.GROUPS:
		var ids = []
		for group in Parts.GROUPS[key]:
			ids.append_array(group[1])
		ids.sort()
		var expected = range(Parts.options[key].size())
		if key=="weapon":
			expected.erase(W.EMPTY_MOUNT)
		elif key=="tool":
			expected.erase(Parts.Tool.NONE)
		check(ids==expected,"Every %s appears once"%key)
	var assembly = Parts.starter()
	assembly.weapons.clear()
	Parts.add_weapon(assembly,W.SHELL)
	check(assembly.frame==F.SHELL and assembly.weapons[0]==Parts.mount(W.SHELL,0,0),"Shell auto-fit")
	check(not Parts.valid(assembly,[0]),"No unlock bypass through paired weapon")
	Parts.fit(assembly,"frame",F.RING)
	check(assembly.weapons[0].id==W.RING and Parts.valid(assembly,ALL),"Ring auto-fit")
	Parts.fit(assembly,"frame",F.JOINT)
	check(Parts.missing(assembly)=="weapon","Integrated weapon removed")
	assembly.weapons.append(Parts.mount(W.SHELL,0,0))
	check(not Parts.valid(assembly,ALL),"Reject mismatched spinner")
	for w in Parts.options.weapon.size():
		if w==W.EMPTY_MOUNT:
			continue
		var match_up = contact(w)
		match_up.step()
		check(match_up.bots[1].hit>0,"Weapon hit %s"%Parts.options.weapon[w][0])
		var target = match_up.bots[1]
		check(target.hp==target.s.hp and target.components.all(func(p):return p.kind=="armor" or p.hp==p.max_hp),"Intact armor shields all parts from "+Parts.options.weapon[w][0])
		if w in Parts.VERTICAL:
			check(match_up.bots[1].flip>0,"Upward impact")
		if w in Parts.HORIZONTAL or w in Parts.VERTICAL:
			var e = match_up.events[0]
			check(e.joules>0 and match_up.bots[0].arms[0].spin<0.5,"Rotor energy transfer")
			check(match_up.bots[1].panels.any(func(plate): return plate.hp<plate.max_hp),"Armor wear")
		if w in Parts.GRAPPLES:
			check(match_up.bots[1].held>0,"Control hold")
		if w==W.UNDER:
			check(match_up.bots[1].wheel==1,"Undercutter must cut through the plate first")
		if w==W.CRUSH:
			check(match_up.bots[1].battery>match_up.bots[1].s.runtime-1,"Armor protects charge from crusher")
		if w==W.HAMMER_SAW:
			check(match_up.bots[1].stun>0,"Saw disrupts electronics")
		var bot = match_up.bots[0].build
		for rival in Parts.RIVALS.size():
			simulate(bot,Parts.rival(rival))
	var sim = contact(W.MID,F.WEDGE)
	sim.step()
	check(sim.events[0].deflect and sim.bots[1].plates==0 and sim.bots[0].slip>0,"Frontal deflection")
	sim = contact(W.OVER,F.WEDGE)
	sim.step()
	check(not sim.events[0].deflect,"Overhead bypasses wedge")
	sim = contact(W.SHELL)
	sim.bots[0].angle = -PI/2
	sim.bots[0].arms[0].spin = 0
	sim.step()
	check(sim.events.is_empty(),"Cold spinner")
	sim.bots[0].arms[0].spin = 1
	sim.step()
	check(sim.bots[1].hit>0,"Full body rear strike")
	for frame in [F.INVERTIBLE,F.RING,F.BOX]:
		sim = contact(W.LIFT,frame)
		for n in 82:
			sim.step()
		check(sim.bots[1].inverted,"Lifter turns rival over")
		if frame==F.BOX:
			for n in 190:
				sim.step()
			check(sim.reason=="Unable to self-right","Overturn countdown")
		else:
			check(not sim.disabled(sim.bots[1]) and sim.bots[1].velocity.length()>0.0,"Inverted drive")
	sim = contact(W.AIR)
	sim.bots[0].pos.x = 3.98
	sim.bots[1].pos.x = 7.58
	for n in 60:
		sim.step()
	check(sim.result==0 and sim.reason=="Ring-out","Launch over rail")
	sim = contact(W.CLAMP,F.BOX,Parts.TORCH)
	sim.step()
	check(sim.events.any(func(e): return e.fire) and sim.bots[1].heat>0.5,"Combined clamp and flame")
	sim = contact(W.GRAB)
	sim.bots[0].pos.x = 3.98
	sim.bots[1].pos.x = 7.58
	for n in 45:
		sim.step()
	check(sim.bots[1].rail>0,"Grab and push into shock rail")
	sim = contact(W.SAW,F.JOINT)
	sim.bots[1].pos = Vector2(2,0)
	sim.step()
	check(absf(sim.bots[1].hinge)>0.01,"Joint follows seam")


func click(x:float,y:float):
	for pressed in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func verify_systems():
	var old = Parts.starter()
	for key in ["weapons","sources","air","hydraulics"]:
		old.erase(key)
	old.erase("utilities")
	old.tool = 1
	old.weapon = W.AIR
	old.mount = 0
	var upgraded = Parts.migrate(old,[0])
	check(upgraded.weapons==[Parts.mount(W.AIR,-39)] and upgraded.air==1,"Legacy air mount")
	check(Parts.missing(upgraded).is_empty(),"Provision legacy build")
	old.weapon = W.CRUSH
	check(Parts.migrate(old,[0]).is_empty(),"Legacy unlock validation")
	var legacy_file = ConfigFile.new()
	var profile = Profile.new()
	profile.path = "user://legacy-%s.cfg"%Time.get_ticks_usec()
	legacy_file.set_value("garage","build",old)
	legacy_file.set_value("garage","machines",[0,3])
	legacy_file.set_value("garage","blueprints",[old])
	check(legacy_file.save(profile.path)==OK,"Prepare legacy save")
	profile.load_data()
	check(profile.build.hydraulics==1 and profile.blueprints[0]==profile.build,"Migrate active build and blueprint")
	profile.build.weapons[0].yaw=75
	check(profile.blueprints[0].weapons[0].yaw==0,"Migration deep copy")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))
	var b = Parts.starter()
	var initial = Parts.stats(b)
	b.air = 1
	b.hydraulics = 1
	var extra = Parts.stats(b)
	check(is_equal_approx(extra.mass-initial.mass,Parts.AIR_KG+Parts.HYD_KG),"System mass")
	check(extra.drive>initial.drive and extra.speed<initial.speed and extra.runtime<initial.runtime,"Heavy drive demand")
	Parts.fit(b,"power",5)
	check(Parts.stats(b).available==6500 and Parts.stats(b).mass>extra.mass,"Gas engine capacity")
	Parts.add_weapon(b,W.AIR)
	Parts.add_weapon(b,W.CRUSH)
	Parts.add_weapon(b,W.HAMMER_SAW)
	check(Parts.stats(b).air==1950 and Parts.stats(b).hydraulics==1750,"Combined air and hydraulic loads")
	check(Parts.missing(b)=="power","Air capacity enforced")
	b.air+=1
	check(Parts.missing(b)=="","Powered mixed assembly")
	b.hydraulics=0
	check(Parts.missing(b)=="power","Hydraulic capacity enforced")
	b.hydraulics=1
	b.output=5
	check(Parts.stats(b).hydraulics>Parts.HYD_CAP and Parts.missing(b)=="power","Tuning affects requirements")
	var large = Parts.starter()
	for n in 24:
		Parts.add_weapon(large,W.SAW)
	check(large.weapons.size()==25 and Parts.missing(large)=="power","Large draft has no slot limit")
	Parts.provision(large)
	check(Parts.valid(large,[0]) and Parts.missing(large)=="" and large.sources>1,"Scaled source bank")
	var save = Profile.new()
	save.build = large
	save.store_build()
	large.weapons[0].pitch=30
	check(save.blueprints[0].weapons[0].pitch==0,"No weapon alias after saving")
	large.weapons[0].pitch=95
	check(not Parts.valid(large,[0]),"Reject invalid angle")
	b = Parts.starter()
	b.utilities.clear()
	b.weapons=[Parts.mount(W.SAW,-60),Parts.mount(W.HAMMER,60),Parts.mount(W.SAW,0,-100,180)]
	Parts.provision(b)
	var sim = fixed_match(b,Parts.starter())
	var a = sim.bots[0]
	var target = sim.bots[1]
	a.pos=Vector2.ZERO
	a.angle=0
	target.pos=Vector2(0,3.78)
	target.angle=PI
	var volley = sim.attacks(0,a,target)
	check(volley.size()==2 and volley[0].weapon!=volley[1].weapon,"Two front weapons fire together")
	check(a.arms[0].cool!=a.arms[1].cool and a.arms[2].cool==0,"Individual cooldowns")
	target.pos=Vector2(0,-3.6)
	volley = sim.attacks(0,a,target)
	check(volley.size()==1 and volley[0].arm==2,"Rear arc fires independently")
	for direction in [0,90,180,270]:
		b.weapons=[Parts.mount(W.SAW,roundi(100*sin(deg_to_rad(direction))),roundi(100*cos(deg_to_rad(direction))),direction)]
		var duel = simulate(b,Parts.rival(0))
		check(duel.bots[1].hp<duel.bots[1].s.hp,"AI presents bearing %d"%direction)
	var full = Parts.starter()
	Parts.add_weapon(full,W.SHELL)
	check(full.weapons.size()==2 and full.weapons[1].id==W.SAW,"Integrated and auxiliary mount coexist")
	Parts.remove_weapon(full,0)
	check(full.frame==F.BOX and full.weapons[0].id==W.SAW,"Removing shell preserves other arms")

func drag_mount(button:int,start:Vector2,end:Vector2):
	for phase in 3:
		if phase==1:
			var motion = InputEventMouseMotion.new()
			motion.position=end
			motion.relative=end-start
			motion.button_mask=1 if button==1 else 2
			root.push_input(motion,true)
		else:
			var event = InputEventMouseButton.new()
			event.button_index=button
			event.position=start if phase==0 else end
			event.pressed=phase==0
			root.push_input(event,true)
		await process_frame

func verify_editor(scene):
	scene.profile.build=Parts.starter()
	scene.stage.set_build(scene.build)
	scene.choose("weapon")
	await click(1352,202)
	await click(1041,294)
	await click(1054,353)
	check(scene.build.weapons.size()==2 and scene.build.weapons[1].id==W.AIR,"Add a second mount")
	check(scene.build.air==0,"Adding a weapon does not install its air system")
	scene.fight(Match.CONTROL_SEED)
	check(scene.sim==null,"Reject unsupported build")
	await drag_mount(1,Vector2(1134,355),Vector2(1202,509))
	await drag_mount(2,Vector2(1202,509),Vector2(1202,540))
	await click(1390,635)
	var m = scene.build.weapons[1]
	check(m.z==-100 and m.x==0 and m.yaw==180 and m.pitch==5,"Drag, aim and elevate")
	await click(1210,840)
	check(scene.slot=="power","Deficit button opens systems")
	await click(1377,539)
	check(scene.build.air==1 and Parts.missing(scene.build)=="","Fit air from power panel")
	await click(1312,373)
	await click(1096,724)
	check(scene.build.power==5 and scene.slot=="power","Change to gas")
	await click(1379,434)
	check(scene.build.sources==2,"Add another engine")
	var p=Profile.new()
	p.path=scene.profile.path
	p.load_data()
	check(p.build==scene.build,"Positions, angles and power survive reload")
	scene.fight(Match.CONTROL_SEED)
	check(scene.sim!=null and scene.stage.fighters[0].get_meta("rigs").size()==2,"Two independent animation rigs")
	for n in 25:
		scene._process(0.1)
	scene.garage()
	scene.choose("weapon")
	scene.change_arm(1)
	await click(1057,734)
	check(scene.build.weapons==[Parts.mount(W.SAW)],"Remove individual weapon")

	await click(1009,202)
	await click(1105,720)
	check(scene.slot=="tool","Open utilities editor")
	await click(1333,205)
	check(scene.slot=="gadgets","Open utility catalog")
	await click(1312,252)
	check(scene.family==1,"Open self-righting tab")
	await click(1112,312)
	check(scene.slot=="tool" and scene.build.utilities.back().id==Parts.Tool.RIGHT_ARM,"Fit electric arm")
	await click(1049,736)
	await click(1333,205)
	await click(1122,685)
	check(scene.build.utilities.size()==2 and scene.build.utilities.back().id==Parts.TORCH,"Fit second utility")
	await drag_mount(1,Vector2(1270,355),Vector2(1202,509))
	await drag_mount(2,Vector2(1202,509),Vector2(1202,539))
	await click(1392,636)
	check(scene.build.utilities[1]==Parts.mount(Parts.TORCH,0,-100,180,5),"Position, aim and elevate auxiliary torch")
	p.load_data()
	check(p.build.utilities==scene.build.utilities,"Reload utility mounts")
	await click(1049,736)
	check(scene.build.utilities==Parts.starter().utilities,"Remove one utility")
	# Trigger actual detachment, then run past the debris lifetime.
	scene.profile.build = Parts.starter()
	scene.build.weapons=[Parts.mount(W.UNDER,85)]
	scene.build.utilities.clear()
	scene.enemy=0
	scene.fight(Match.CONTROL_SEED)
	var duel = scene.sim
	duel.bots[0].pos=Vector2(-1.85,0)
	duel.bots[1].pos=Vector2(1.85,0)
	duel.bots[0].arms[0].spin=1.0
	duel.bots[1].arms[0].cool=8.0
	for panel in duel.bots[1].panels:
		Components.damage(duel.bots[1],panel,panel.hp,{})
	scene.stage.animate(duel,0.0)
	duel.step()
	for e in duel.events:
		scene.stage.burst(duel,e)
	var wheels = scene.stage.fighters[1].get_meta("wheels")
	check(null in wheels,"Struck wheel separates from model")
	for i in 35:
		scene.stage.animate(duel,0.1)
	check(scene.stage.sparks.is_empty(),"Debris expires cleanly")
	scene.garage()

func impact(w:int,spin:float,offset:=0,armor:=0,thickness:=2,sources:=1):
	var a = Parts.starter()
	var b = Parts.starter()
	a.weapons = [Parts.mount(w,offset)]
	a.utilities.clear()
	b.utilities.clear()
	b.armor=armor
	b.thickness=thickness
	b.sources=sources
	var sim=fixed_match(a,b)
	var src=sim.bots[0]
	var dst=sim.bots[1]
	src.pos=Vector2.ZERO
	src.angle=0.0
	dst.pos=Vector2(0,3.72)
	dst.angle=PI
	src.arms[0].spin=spin
	var e=sim.attack(0,src,dst,0)
	check(not e.is_empty(),"Test rotor in reach %s"%w)
	sim.resolve(e)
	return sim

func verify_motion():
	var slow = impact(W.MID,0.65,0,0,1)
	var fast = impact(W.MID,1.0,0,0,1)
	var heavy = impact(W.MID,1.0,0,0,1,10)
	var hp_loss:float = fast.bots[1].s.hp-fast.bots[1].hp
	check(fast.events[0].rpm>slow.events[0].rpm and fast.events[0].joules>slow.events[0].joules*2.0,"Kinetic energy follows squared speed")
	check(hp_loss==0 and fast.events[0].armor_damage>slow.events[0].armor_damage,"Speed increases plate damage without bleeding through")
	var bare_fast = impact(W.MID,1.0,0,Parts.EMPTY.armor)
	var bare_slow = impact(W.MID,0.65,0,Parts.EMPTY.armor)
	check(bare_fast.bots[1].hp<bare_slow.bots[1].hp,"Speed increases exposed hull damage")
	check(fast.bots[1].velocity.length()>slow.bots[1].velocity.length(),"Faster rotor hits harder")
	check(fast.bots[1].velocity.length()>heavy.bots[1].velocity.length(),"Same rotor moves a heavy target less")
	check(fast.bots[1].plates==1 and slow.bots[1].plates==0,"High energy tears off plywood")
	var steel=impact(W.MID,1.0,0,3)
	var thick=impact(W.MID,1.0,0,0,5)
	check(steel.bots[1].plates==0 and thick.bots[1].plates==0,"Steel and thicker armor resist tearing")
	var momentum:Vector2 = steel.bots[0].mass*steel.bots[0].velocity+steel.bots[1].mass*steel.bots[1].velocity
	check(momentum.length()<0.001,"Balanced horizontal momentum")
	var spent:float = steel.events[0].joules
	var arm=steel.bots[0].arms[0]
	check(is_equal_approx(spent+arm.capacity*arm.spin*arm.spin,arm.capacity),"Rotor loses transferred energy")
	var kinetic=0.0
	for b in steel.bots:
		kinetic+=0.5*(b.mass*b.velocity.length_squared()+Match.Motion.yaw_inertia(b)*b.yaw_rate*b.yaw_rate)*Parts.METERS*Parts.METERS
	check(kinetic>0 and kinetic<=spent,"Energy bounds motion")
	var centered=impact(W.DISK,1.0)
	var left=impact(W.DISK,1.0,-55)
	var right=impact(W.DISK,1.0,55)
	check(absf(centered.bots[1].yaw_rate)<0.001 and left.bots[1].yaw_rate*right.bots[1].yaw_rate<0,"Offset strikes twist opposite ways")
	check(left.events[0].plate!=right.events[0].plate,"Strike location chooses armor panel")
	var target = centered.bots[1]
	var vz:float=target.vz
	var v:Vector2=target.velocity
	centered.step()
	check(target.height>0 and is_equal_approx(vz-target.vz,Match.Motion.GRAVITY*Match.DT),"Ballistic launch")
	check(target.pitch_roll.length()>0.01 and target.velocity.is_equal_approx(v),"Lurch and no steering in flight")
	for n in 55:
		centered.step()
	check(target.height==0 and target.flip==0,"Touchdown")
	var tire=impact(W.UNDER,1.0,85,Parts.EMPTY.armor)
	var other=impact(W.UNDER,1.0,-85,Parts.EMPTY.armor)
	check(tire.bots[1].lost==1 and tire.bots[1].wheel==0.75 and tire.bots[1].mass<tire.bots[1].s.mass,"Wheel detachment, mass and traction")
	check(tire.events[0].wheel!=other.events[0].wheel and tire.bots[1].pull*other.bots[1].pull<0,"Wheel damage affects correct side")
	var wall=fast.bots[0]
	wall.pos=Vector2(Match.WALL.x+0.05,0.0)
	wall.velocity=Vector2(8,0)
	fast.boundary(wall)
	check(wall.velocity.x<0 and wall.velocity.length()<8,"Rail absorbs momentum")
	var moving=contact(W.DISK)
	moving.bots[0].pos=Vector2(-2.3,0)
	moving.bots[1].pos=Vector2(2.3,0)
	moving.step()
	check(moving.events.is_empty(),"No rotor contact beyond tooth radius")

func verify_righting():
	const Wire = preload("res://match_wire.gd")
	const T = Parts.Tool
	for id in [T.RIGHT_ARM,T.POPPER,T.JACK]:
		var build = Parts.starter()
		build.utilities.clear()
		Parts.add_tool(build,id)
		check(Parts.stats(build).ready==(id==T.RIGHT_ARM),"Pressure required for "+Parts.options.tool[id][0])
		Parts.provision(build)
		var sim = fixed_match(build,Parts.starter())
		var b = sim.bots[0]
		check(b.demand==b.s.draw and b.tools[0].working,"Utility load matches live bus")
		check(Wire.blueprint(build)==build,"Recovery device survives blueprint exchange")
		check(sim.utility(0,b,sim.bots[1],0).is_empty(),"Righting device never targets opponents")
		Match.Motion.launch(b,7.6,true)
		for n in 60:
			if b.inverted:
				break
			sim.tick(b)
		check(b.inverted and b.down==3 and sim.disabled(b),"Righting waits for overturned landing")
		for n in 12:
			sim.tick(b)
		var guest = fixed_match(build,Parts.starter()).bots[0]
		var row = Wire.snapshot(sim).bots[0]
		check(Wire.correct(guest,row) and guest.right_tool==0 and guest.righting==b.righting and guest.righting>0,"Replicate partial stroke")
		row[Wire.VECTORS.size()*2+Wire.VALUES.find("right_tool")] = 22
		check(not Wire.correct(guest,row),"Reject invalid recovery index")
		for n in 168:
			if b.down<=0:
				break
			sim.tick(b)
		check(not b.inverted and not sim.disabled(b) and b.tools[0].cool>0,"Recover before count with cooldown")
		b.inverted = true
		b.down = 3.0
		for n in 180:
			sim.tick(b)
		check(b.out=="Unable to self-right","Repeat flip during recharge loses")
		var lifter = contact(W.LIFT).bots[0].build
		var duel = fixed_match(lifter,build)
		duel.bots[0].pos = Vector2(-1.8,0)
		duel.bots[1].pos = Vector2(1.8,0)
		duel.bots[1].arms[0].cool = 8.0
		var deployed = false
		for tick in 210:
			duel.step()
			deployed = deployed or duel.bots[1].righting>0
			if deployed and not duel.bots[1].inverted:
				break
		check(deployed and not duel.disabled(duel.bots[1]),"Return to combat after a lifter attack")
		var fault = fixed_match(build,Parts.starter()).bots[0]
		var supply = fault.packs if id==T.RIGHT_ARM else (fault.air_units if id==T.POPPER else fault.hyd_units)
		Components.damage(fault,supply[0],100,{})
		fault.inverted = true
		fault.down = 3.0
		sim.tick(fault)
		check(not fault.tools[0].working and fault.righting==0,"Fault prevents righting")
	var dual = Parts.starter()
	dual.utilities = [Parts.mount(T.RIGHT_ARM,50,0),Parts.mount(T.POPPER,-50,0)]
	Parts.provision(dual)
	var sim = fixed_match(dual,Parts.starter())
	var bot = sim.bots[0]
	bot.inverted = true
	bot.down = 3.0
	for n in 15:
		sim.tick(bot)
	check(bot.right_tool==0,"First available device deploys")
	Components.damage(bot,bot.tools[0],100,{})
	sim.tick(bot)
	check(bot.right_tool==1 and bot.righting<0.05 and bot.down<2.8,"Backup starts fresh within the original count")
	for n in 55:
		sim.tick(bot)
	check(not bot.inverted and bot.tools[1].cool>0,"Backup completes recovery")
	Parts.fit(dual,"frame",F.INVERTIBLE)
	bot = fixed_match(dual,Parts.starter()).bots[0]
	Match.Motion.launch(bot,6,true)
	for n in 55:
		sim.tick(bot)
	check(bot.inverted and bot.down==0 and bot.right_tool<0 and bot.tools[0].cool==0,"Invertible drive saves actuators")

func verify_utilities():
	var legacy=Parts.starter()
	legacy.erase("utilities")
	legacy.tool=Parts.TORCH
	var upgraded=Parts.migrate(legacy,ALL)
	check(upgraded.utilities.size()==1 and upgraded.utilities[0].id==Parts.TORCH and not upgraded.has("tool"),"Migrate single utility")
	check(Parts.migrate(legacy,[0]).is_empty(),"Preserve tool locks on migration")
	var b=Parts.starter()
	b.utilities.clear()
	var base=Parts.stats(b)
	b.utilities=[Parts.mount(1,0,-100,180),Parts.mount(Parts.TORCH,100,0,90),Parts.mount(2,100,0,90)]
	var s=Parts.stats(b)
	check(s.mass==base.mass+8 and s.auxiliary==base.auxiliary+650 and s.drive>base.drive,"Each utility adds weight and demand")
	var sim=fixed_match(b,Parts.starter())
	var a=sim.bots[0]
	var target=sim.bots[1]
	a.angle=0.0
	a.pos=Vector2.ZERO
	a.arms[0].cool=10.0
	target.pos=Vector2(0,3.6)
	check(sim.attacks(0,a,target).is_empty(),"No rear or side activation through chassis")
	target.pos=Vector2(-3.6,0)
	var actions=sim.attacks(0,a,target)
	check(actions.size()==2 and actions[0].fire and actions[1].tool==2,"Side torch and net fire independently")
	for e in actions:
		sim.resolve(e)
	check(target.net==0 and target.incoming_nets.size()==1 and target.heat>0 and a.tools[1].cool!=a.tools[2].cool,"Immediate torch effect, separate net flight and cooldown")
	var flight=actions[1].flight
	for i in flight.ticks-1:
		sim.tick(target)
	check(target.net==0 and flight.left==1,"Drive free while net is in flight")
	sim.tick(target)
	check(target.net==Match.NET_DURATION and target.incoming_nets.is_empty(),"Net catches on landing")
	target.pos=Vector2(0,-3.4)
	actions=sim.attacks(0,a,target)
	check(actions.size()==1 and actions[0].tool==1,"Rear flipper reaches rear only")
	sim.resolve(actions[0])
	check(target.vz>0 and target.velocity.y<0,"Rear flipper launches away from mount")
	b.utilities[0].pitch=45
	a.tools[0].cool=0
	target.flip=0.0
	check(sim.attacks(0,a,target).is_empty(),"Raised fork misses floor")
	b.utilities[0].pitch=50
	check(not Parts.valid(b,ALL),"Validate utility pitch")

	for frame in [F.BOX,F.WEDGE,F.JOINT,F.SHELL,F.RING]:
		var build=Parts.starter()
		Parts.fit(build,"frame",frame)
		build.utilities=[Parts.mount(1,0,0)]
		var duel=fixed_match(build,Parts.starter())
		var bot=duel.bots[0]
		var foe=duel.bots[1]
		foe.pos=bot.pos+duel.forward(bot)*duel.separation(bot,foe)
		check(not duel.utility(0,bot,foe,0).is_empty(),"Roof flipper reaches from frame %d"%frame)

func verify_components():
	var build=Parts.starter()
	build.weapons=[Parts.mount(W.DISK,-70),Parts.mount(W.DISK,70),Parts.mount(W.AIR),Parts.mount(W.HYDRAULIC)]
	build.utilities=[Parts.mount(3,0,0),Parts.mount(Parts.TORCH,0,-100,180)]
	Parts.provision(build)
	var pristine=build.duplicate(true)
	var sim=fixed_match(build,build)
	var a=sim.bots[0]
	var b=sim.bots[1]
	check(a.supply==a.s.available and a.demand==a.s.draw,"Initial bus agrees with build")
	for component in a.components:
		check(component.hp==component.max_hp and component.working,"Independent health at spawn")
	Components.damage(a,a.arms[0],100,{})
	check(not a.arms[0].working and a.arms[1].working and b.arms[0].working and a.hp==a.s.hp,"Duplicate weapons and hull remain independent")
	check(is_same(sim.lead_weapon(a),a.arms[1]),"AI selects surviving mount")
	a.arms[0].spin=1.0
	b.pos=a.pos+sim.forward(a)*3.75
	check(sim.attack(0,a,b,0).is_empty(),"Broken weapon cannot fire")
	sim.tick(a)
	check(a.arms[0].spin==0 and a.arms[1].spin>0,"Only working rotor spools up")
	Components.damage(a,a.air_units[0],100,{})
	check(a.arms[2].fault=="No air" and a.arms[2].hp==a.arms[2].max_hp and a.arms[3].working,"Pressure fault is separate from physical HP")
	Components.damage(a,a.hyd_units[0],100,{})
	check(a.arms[3].fault=="No pressure" and a.arms[1].working,"Hydraulic dependency isolated")
	Components.damage(a,a.tools[0],100,{})
	check(not a.cage and b.cage,"Broken roll cage loses passive protection")
	Components.damage(a,a.tools[1],100,{})
	b.pos=a.pos-sim.forward(a)*3.5
	check(sim.utility(0,a,b,1).is_empty(),"Failed utility stays offline")
	check(build==pristine and fixed_match(build,build).bots[0].offline==0,"Healthy rematch, no damage in blueprints")
	var frame=contact(W.SAW)
	Components.damage(frame.bots[1],frame.bots[1].frame,999,{})
	frame.step()
	check(frame.reason=="Frame collapsed" and frame.bots[1].hp>0,"Structural loss before hull failure")
	var puncture=contact(W.CRUSH,F.BOX,0,Parts.EMPTY.armor)
	puncture.step()
	check(puncture.bots[1].battery<puncture.bots[1].s.runtime-4 and puncture.bots[1].packs[0].hp<puncture.bots[1].packs[0].max_hp,"Crusher actually damages source")
	Components.damage(puncture.bots[0],puncture.bots[0].arms[0],100,{})
	puncture.step()
	check(puncture.bots[1].held==0,"Broken jaws release target")
	var vulnerable=Parts.starter()
	vulnerable.armor=Parts.EMPTY.armor
	vulnerable.utilities=[Parts.mount(Parts.TORCH,100,0,90)]
	vulnerable.weapons=[Parts.mount(W.SAW,0,100)]
	var victim=fixed_match(vulnerable,vulnerable).bots[0]
	var hit={"damage":16.0,"weapon":W.SAW,"deflect":false,"fire":false}
	Components.hit(victim,hit,Vector2(-1.35,0.0))
	check(victim.tools[0].hp<victim.tools[0].max_hp and victim.arms[0].hp==victim.arms[0].max_hp,"Side hit finds side utility")
	Components.hit(victim,hit,Vector2(0,-1.35))
	check(victim.packs[0].hp<victim.packs[0].max_hp,"Rear hit reaches power bay")
	var battery=Parts.starter()
	battery.sources=2
	var bank=fixed_match(battery,Parts.starter())
	var bot=bank.bots[0]
	Components.damage(bot,bot.packs[0],100,{})
	check(bot.supply==Parts.OUTPUT[0] and is_equal_approx(bot.battery,bot.s.runtime*0.5),"Lost pack removes its own share of energy and output")
	bank.step()
	check(bank.result<0 and bot.arms[0].working and bot.packs[1].working,"Reserve supply maintains operation")
	Components.damage(bot,bot.packs[1],100,{})
	bank.step()
	check(bank.reason=="Power system destroyed" and bot.hp==bot.s.hp and not bot.arms[0].working,"Loss of last pack disables robot independently")
	for kind in [0,1,2,3,5]:
		var spec=Parts.starter()
		spec.power=kind
		var unit=fixed_match(spec,spec).bots[0]
		var pack=unit.packs[0]
		Components.damage(unit,pack,pack.max_hp*0.5,{})
		check(pack.working and unit.supply<unit.s.available and unit.battery<unit.s.runtime,"Damaged source %d derates"%kind)
		check(unit.fire==0,"Cold half-health supply %d without fire"%kind)
		if kind==1:
			check(unit.supply>unit.s.available*0.5,"Lead-acid tolerates damage")
		if kind==3:
			check(is_equal_approx(unit.battery,unit.s.runtime*0.25),"Capacitor loses charge quickly")
		Components.damage(unit,pack,0.5,{"fire":true})
		check((unit.fire>0)==(kind in [2,5]),"Heat-sensitive source %d"%kind)
	var lithium=Parts.starter()
	lithium.power=2
	var fire=fixed_match(lithium,Parts.starter())
	var burning=fire.bots[0]
	Components.damage(burning,burning.packs[0],22.0,{})
	check(burning.fire>0 and burning.power_ratio<1.0,"Severe Li-ion puncture ignites")
	var before:float=burning.supply
	for j in 60:
		Components.tick_fire(burning,Match.DT)
	check(burning.supply<before and burning.hp<burning.s.hp and burning.heat>0,"Sustained fire damages hull and pack")
	for j in 125:
		Components.tick_fire(burning,Match.DT)
	check(burning.fire==0 and burning.packs[0].burn==0,"Fire extinguishes")
	var identical=Parts.starter()
	identical.weapons=[Parts.mount(W.DISK)]
	var power=fixed_match(identical,identical)
	var healthy=power.bots[0]
	var damaged=power.bots[1]
	Components.damage(damaged,damaged.packs[0],30,{})
	power.step()
	check(damaged.velocity.length()<healthy.velocity.length() and damaged.arms[0].spin<healthy.arms[0].spin,"Brownout slows drive and rotor charge")

func verify_livery():
	var b = Parts.starter()
	var old = b.duplicate(true)
	old.paint = 6
	old.trim = 2
	old.erase("look")
	var restored = Parts.migrate(old,[0])
	check(Parts.body_color(restored)==Parts.COLORS[6] and Parts.accent_color(restored)==Parts.STRIPES[2],"Legacy palette colors preserved")
	check(not old.has("look"),"Legacy conversion leaves original untouched")
	check(Parts.Livery.reward(1).contains("Hazard") and Parts.Livery.reward(1).contains("Bolt"),"First win awards pattern and decal")
	for i in range(1,Parts.Livery.BASE_PATTERNS.size()):
		var threshold=Parts.Livery.PATTERNS[i][1]
		b.look.pattern=i
		check(not Parts.valid(b,ALL,threshold-1) and Parts.valid(b,ALL,threshold),"Pattern unlock %d"%i)
	b.look.pattern=0
	for i in range(1,Parts.Livery.BASE_DECALS.size()):
		var threshold=Parts.Livery.DECALS[i][1]
		b.look.decals=[Parts.Livery.sticker(i)]
		check(not Parts.valid(b,ALL,threshold-1) and Parts.valid(b,ALL,threshold),"Decal unlock %d"%i)
	b.look.decals=[Parts.Livery.sticker(0)]
	b.look.decals[0].size=-1
	check(not Parts.valid(b,ALL,50),"Invalid decal size")
	b.look.decals=[]
	b.look.body="broken"
	check(not Parts.valid(b,ALL,50),"Reject invalid color")
	b.look.body="000000"
	b.look.finish=1
	b.look.pattern=6
	b.look.angle=18
	b.look.scale=145
	b.look.decals=[Parts.Livery.sticker(3),Parts.Livery.sticker(4)]
	var profile=Profile.new()
	profile.path="user://paint-test-%s.cfg"%Time.get_ticks_usec()
	profile.wins=17
	profile.build=b
	profile.store_build()
	b.look.decals[0].color="ccaa55"
	check(profile.blueprints[0].look.decals[0].color=="ffffff","Blueprint has private layers")
	check(profile.save(),"Save painted profile")
	var restored_profile=Profile.new()
	restored_profile.path=profile.path
	restored_profile.load_data()
	check(restored_profile.build==b and restored_profile.blueprints==profile.blueprints,"Load wins before validating unlocked paint")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))
	var sim=fixed_match(b,Parts.rival(0))
	var reference=fixed_match(Parts.starter(),Parts.rival(0))
	for n in 300:
		sim.step()
		reference.step()
	check(sim.bots[0].pos==reference.bots[0].pos and sim.bots[1].hp==reference.bots[1].hp,"Paint is cosmetic")

func verify_paint_ui(scene):
	scene.profile.build=Parts.starter()
	scene.profile.wins=0
	scene.garage()
	scene.change_tab(2)
	scene.paint_page(0)
	await click(1032,319)
	var picker=scene.ui.get_node("Pick_body")
	check(picker.get_popup().visible and not picker.edit_alpha,"Open opaque body color picker")
	picker.color_changed.emit(Color("2c81c2"))
	picker.get_popup().hide()
	await process_frame
	check(scene.build.look.body=="2c81c2" and not scene.color_popup,"Picker applies hex color")
	await click(1300,573)
	check(scene.build.look.finish==1 and scene.stage.model.get_meta("surfaces")[0][1].get_shader_parameter("gloss")==1.0,"Gloss coat applied")
	await click(1077,575)
	check(scene.build.look.finish==0,"Matte coat applied")
	await click(1203,205)
	await click(1320,310)
	check(scene.build.look.pattern==0,"Locked pattern cannot be selected")
	scene.profile.wins=25
	scene.redraw()
	await click(1320,310)
	check(scene.build.look.pattern==1,"Choose earned pattern")
	await click(1250,635)
	check(scene.build.look.scale!=100,"Change pattern scale")
	await click(1352,205)
	await click(1340,258)
	await click(1304,311)
	check(scene.build.look.decals.size()==2 and scene.build.look.decals[1].id==1,"Add earned decal")
	await drag_mount(1,Vector2(1091,483),Vector2(1141,419))
	var logo=scene.build.look.decals[1]
	check(logo.x>40 and logo.z<0,"Position decal with mouse")
	await click(1042,736)
	check(scene.build.look.decals.size()==3 and scene.build.look.decals.back().x!=logo.x,"Independent duplicate")
	await click(1014,318)
	await click(1314,519)
	check(is_same(logo,scene.build.look.decals.back()),"Reorder decal layers")
	await click(1308,741)
	check(scene.build.look.decals.size()==2,"Remove selected layer")
	var saved=Profile.new()
	saved.path=scene.profile.path
	saved.load_data()
	check(saved.build==scene.build,"Paint controls persist")
	for frame in Parts.options.frame.size():
		Parts.fit(scene.build,"frame",frame)
		scene.stage.set_build(scene.build)
		check(scene.stage.model.get_meta("surfaces").size()>0,"Coated surfaces for frame %d"%frame)
		await process_frame
	Parts.fit(scene.build,"frame",F.BOX)
	scene.enemy=0
	scene.fight(Match.CONTROL_SEED)
	var sim=scene.sim
	var b=sim.bots[0]
	var node=scene.stage.fighters[0]
	Components.damage(b,b.panels[0],b.panels[0].max_hp*0.7,{})
	Components.damage(b,b.wheels[1],14.0,{})
	Components.damage(b,b.packs[0],14.0,{})
	Components.damage(b,b.arms[0],100.0,{})
	scene.stage.animate(sim,0.1)
	var wear=node.get_meta("surfaces")[0][1].get_shader_parameter("damage")
	check(wear.x>0.5 and wear.y==0 and node.get_meta("plates")[0].rotation.z!=0,"Wear and deformation follow armor HP")
	check(node.get_meta("wheels")[1].has_meta("torn"),"Tire tears before detachment")
	check(node.get_meta("rigs")[0].get_meta("bent")==2,"Broken weapon bends and loses pieces")
	check(scene.stage.sparks.any(func(p): return p.has("smoke")) and b.fire==0,"Smoking pack before ignition")
	check(not scene.stage.fighters[1].get_meta("wheels")[1].has_meta("torn"),"Wear isolated to damaged robot")
	scene.garage()
	check(not scene.stage.model.get_meta("wheels")[1].has_meta("torn"),"Cosmetic damage resets in garage")

const DamageMap = preload("res://damage_map.gd")

func verify_live_hud(scene):
	scene.profile.build = Parts.starter()
	scene.profile.machines = ALL.duplicate()
	scene.build.weapons = [Parts.mount(W.FLAME)]
	scene.build.utilities = [Parts.mount(Parts.TORCH,65)]
	scene.build.power = 2
	Parts.provision(scene.build)
	scene.enemy = 0
	scene.fight(Match.CONTROL_SEED)
	var sim = scene.sim
	var b = sim.bots[0]
	var other = sim.bots[1]
	var map = scene.hud[0][5]
	check(is_same(map.bot,b) and is_same(scene.hud[1][5].bot,other),"One live diagram per fighter")
	var pos = DamageMap.mount_offset(b.tools[0].mount,Vector2(43,50))
	check(pos.x>0 and pos.y<0,"Front-right utility matches the builder")
	var wheel = b.wheels[1]
	check(DamageMap.tint(wheel)==DamageMap.OK and map.last.is_empty(),"Healthy start")
	var hull_text = scene.hud[0][0].text
	Components.damage(b,b.panels[1],b.s.plate_hp,{})
	scene.update_hud()
	check(scene.hud[0][0].text==hull_text and scene.hud[0][9][1][0].text=="L OUT" and scene.hud[0][9][0][1].size.x==101,"Separate live armor meters leave hull untouched")
	Components.damage(b,wheel,wheel.max_hp*0.25,{})
	scene.update_hud()
	check(is_same(map.last,wheel) and DamageMap.tint(wheel)==DamageMap.WORN,"Identify the damaged wheel")
	Components.damage(b,wheel,wheel.max_hp*0.45,{})
	scene.update_hud()
	check(DamageMap.tint(wheel)==DamageMap.CRITICAL and scene.hud[1][5].last.is_empty(),"Critical condition is local to one robot")
	await process_frame
	Components.damage(b,wheel,100,{})
	scene.update_hud()
	check(DamageMap.tint(wheel)==DamageMap.DOWN and not map.last.working,"Disabled component cross")
	map.sync(2.0)
	check(map.until<0 and DamageMap.tint(wheel)==DamageMap.DOWN,"Offline persists beyond hit flash")
	b.pos = Vector2(-1.85,0)
	other.pos = Vector2(1.85,0)
	scene.stage.animate(sim,0)
	var fx = scene.stage.flames
	for e in sim.attacks(0,b,other):
		sim.resolve(e)
		scene.stage.burst(sim,e)
	scene.stage.animate(sim,0.06)
	scene.update_hud()
	check(fx.jets.size()==2 and fx.particles.size()>0 and fx.lights[0].visible,"Simultaneous main and utility jets")
	check(fx.batch.visible_instance_count==fx.particles.size(),"Rendered particle count matches simulation")
	var before = fx.particles.duplicate(true)
	scene.pause_match()
	scene._process(0.1)
	scene.cycle_speed()
	check(sim.time==0 and fx.particles==before and is_same(scene.hud[0][5],map),"Pause and speed controls preserve particles and hit details")
	scene.pause_match()
	Components.damage(b,b.tools[0],100,{})
	scene.stage.animate(sim,0.05)
	check(fx.jets.size()==1 and is_same(fx.jets.values()[0].mount,b.arms[0]),"Only the destroyed nozzle stops")
	scene.stage.animate(sim,0.95)
	check(fx.jets.is_empty() and fx.particles.is_empty() and not fx.lights[0].visible,"Jets fade after burst")
	Components.damage(b,b.packs[0],22.0,{})
	scene.stage.animate(sim,0.08)
	scene.update_hud()
	check(map.last_fire and is_same(map.last,b.packs[0]) and DamageMap.tint(map.last)==DamageMap.FIRE,"Battery ignition takes priority")
	check(fx.particles.any(func(p): return not p.jet and not p.ember) and fx.lights[0].visible,"Burning part emits its own plume")
	await process_frame
	Components.tick_fire(b,3.1)
	scene.stage.animate(sim,0.7)
	scene.update_hud()
	check(not map.last_fire and fx.batch.visible_instance_count==0 and not fx.lights[0].visible,"Fire and warning both clear")
	scene.garage()
	for frame in Parts.options.frame.size():
		scene.profile.build = Parts.starter()
		Parts.fit(scene.build,"frame",frame)
		Parts.provision(scene.build)
		scene.fight(Match.CONTROL_SEED)
		check(scene.hud[0][5].bot.build.frame==frame and scene.hud[0][5].last.is_empty(),"Fresh damage map on frame %d"%frame)
		await process_frame
	scene.garage()

func verify_net(scene):
	var kit = Parts.starter()
	kit.utilities = [Parts.mount(2,65)]
	kit.power = 2
	scene.profile.build = kit
	scene.enemy = 2
	scene.fight(Match.CONTROL_SEED)
	var sim = scene.sim
	var src = sim.bots[0]
	var dst = sim.bots[1]
	src.pos = Vector2(-3.2,0)
	dst.pos = Vector2(3.2,0)
	scene.stage.animate(sim,0)
	var cast = sim.utility(0,src,dst,0)
	var hp = dst.hp
	sim.resolve(cast)
	scene.stage.burst(sim,cast)
	scene.stage.animate(sim,0)
	var net = scene.stage.nets[0]
	var muzzle = scene.stage.fighters[0].get_meta("utilities")[0].get_meta("muzzle")
	check(net.launch.origin.is_equal_approx(muzzle.global_position),"Net starts at the mounted launcher")
	var folded = net.points[0].distance_to(net.points[-1])
	for i in 7:
		sim.tick(dst)
	scene.stage.animate(sim,7*Match.DT)
	scene.update_hud()
	check(net.points[0].distance_to(net.points[-1])>folded*4 and not scene.hud[1][7].visible,"Net opens in flight before entanglement")
	var shape = net.points.duplicate()
	var ticks = cast.flight.left
	scene.pause_match()
	scene._process(0.1)
	check(net.points==shape and cast.flight.left==ticks,"Pause holds the net in midair")
	scene.pause_match()
	Components.damage(src,src.tools[0],100.0,{})
	for i in ticks:
		sim.tick(dst)
	scene.stage.animate(sim,Match.DT)
	scene.update_hud()
	check(dst.net==Match.NET_DURATION and dst.hp==hp and not sim.disabled(dst),"A fired net survives launcher loss, with no hull damage or stun")
	check(scene.hud[1][7].visible and scene.hud[1][7].text.contains("2.7") and not scene.hud[0][7].visible,"Only the caught robot has a countdown")
	for i in 24:
		sim.tick(dst)
		scene.stage.animate(sim,Match.DT)
	var center = net.uv.find(Vector2.ZERO)
	check(net.sinkers.size()==8 and net.points[center].y-net.points[0].y>0.8,"Weighted edges hang over the wheel wells")
	await process_frame
	var free = dst.duplicate(true)
	free.net = 0.0
	free.angle = 0
	var caught = free.duplicate(true)
	caught.net = dst.net
	sim.move_bot(free,src)
	sim.move_bot(caught,src)
	check(is_equal_approx(caught.angle/free.angle,0.28),"Net reduces steering to 28 percent")
	caught.angle = -PI/2
	free.angle = -PI/2
	for i in 90:
		sim.move_bot(free,src)
		sim.move_bot(caught,src)
	check(is_equal_approx(caught.velocity.length()/free.velocity.length(),0.12),"Net reduces sustained drive speed to 12 percent on level ground")
	for i in roundi(Match.NET_DURATION/Match.DT)-25:
		sim.tick(dst)
	check(dst.net>0,"Net holds for the full duration")
	sim.tick(dst)
	scene.stage.animate(sim,Match.DT)
	scene.update_hud()
	check(dst.net==0 and net.releasing and not scene.hud[1][7].visible,"Drive recovers when mesh breaks away")
	scene.stage.animate(sim,0.5)
	check(scene.stage.nets.is_empty(),"Shed net leaves the arena")
	await process_frame
	scene.garage()

	# Two simultaneous shots at each frame share one visible wrap on landing.
	for f in Parts.options.frame.size():
		scene.profile.build = Parts.starter()
		Parts.fit(scene.build,"frame",f)
		Parts.provision(scene.build)
		scene.enemy = 1
		scene.fight(Match.CONTROL_SEED)
		sim = scene.sim
		src = sim.bots[1]
		dst = sim.bots[0]
		src.pos = Vector2(2.5,0)
		dst.pos = Vector2(-2.5,0)
		dst.inverted = f==F.INVERTIBLE
		scene.stage.animate(sim,0)
		for shot in 2:
			src.tools[0].cool = 0
			var action = sim.utility(1,src,dst,0)
			sim.resolve(action)
			scene.stage.burst(sim,action)
		scene.stage.animate(sim,Match.DT)
		check(scene.stage.nets.size()==2,"Independent volleys on frame %d"%f)
		for i in 24:
			sim.tick(dst)
		scene.stage.animate(sim,0.3)
		check(scene.stage.nets.size()==1 and dst.net>0 and dst.net<=Match.NET_DURATION,"Overlapping shots share one penalty on frame %d"%f)
		await process_frame
		scene.garage()

func verify_sound(scene):
	var mix = scene.sfx
	check(mix.bank.size()>=56,"Sound bank loads on import")
	for key in mix.bank:
		var wave = mix.bank[key]
		check(wave.mix_rate==48000 and wave.format==AudioStreamWAV.FORMAT_16_BITS and wave.get_length()>0.025,"PCM sample "+key)
		check((wave.loop_mode==AudioStreamWAV.LOOP_FORWARD)==(key in mix.LOOPS),"Loop flag "+key)
	for kind in mix.SURFACES+["click"]:
		var a = mix.variant(kind)
		var b = mix.variant(kind)
		check(a!=b and mix.bank.has(a) and mix.bank.has(b),"Non-repeating "+kind)
	scene.muted = false
	for cue in mix.MENU:
		mix.menu(cue)
	for w in Parts.options.weapon.size():
		if w==W.EMPTY_MOUNT:
			continue
		var sim = contact(w)
		sim.step()
		mix.begin_frame(sim,0.12,1.0)
		mix.tick(sim)
		check(mix.cooldown.get(mix.STRIKES[w][0],-1)>mix.clock,"Weapon sound "+Parts.options.weapon[w][0])
		if w!=W.FLAME:
			check(sim.events[0].surface==sim.bots[1].build.armor,"Impact uses armor material")
	for id in [1,2,4,Parts.TORCH]:
		var sim = contact(W.SAW,F.BOX,id)
		sim.bots[0].arms[0].cool = 10
		sim.step()
		mix.begin_frame(sim,0.12,1.0)
		mix.tick(sim)
		check(mix.cooldown.get(mix.TOOLS[id][0],-1)>mix.clock,"Utility sound "+Parts.options.tool[id][0])
	for saw in [true,false]:
		var sim = fixed_match(Parts.starter(),Parts.rival(0),Arena.FOUNDRY)
		sim.bots[0].pos = Arena.saw(1,0) if saw else Arena.GRINDERS[0]
		sim.floor_hazard(0)
		mix.begin_frame(sim,0.2,1.0)
		mix.tick(sim)
		check(mix.cooldown.get("saw" if saw else "drum",-1)>mix.clock,"Arena machinery plays on contact")
	check(mix.voices.size()==mix.VOICES,"Overlapping attacks use a bounded voice pool")
	mix.stop_match()
	var duel = contact(W.DRUM)
	duel.time = 1.0
	var b = duel.bots[0]
	b.velocity = Vector2.RIGHT*3
	b.fire = 1.0
	b.arms[0].spin = 0.4
	mix.engines(duel,0.1)
	check(mix.loops.has("0drive") and mix.loops.has("0fire") and mix.loops.has("0roll"),"Drive, fire and drum run together")
	var pitch = mix.loops["0roll"].pitch_scale
	b.arms[0].spin = 1.0
	mix.engines(duel,0.1)
	check(mix.loops["0roll"].pitch_scale>pitch,"Rotor pitch follows RPM")
	mix.freeze(true)
	check(not mix.loops["0roll"].playing,"Pause cancels a pending loop start")
	mix.freeze(false)
	await physics_frame
	await physics_frame
	mix.freeze(true)
	check(mix.loops["0roll"].stream_paused,"Match loops pause")
	mix.freeze(false)
	check(not mix.loops["0roll"].stream_paused,"Match loops resume")
	b.arms[0].working = false
	b.fire = 0.0
	mix.engines(duel,0.25)
	check(not mix.loops.has("0roll") and not mix.loops.has("0fire"),"Destroyed weapons and extinguished fires fall silent")
	scene.muted = true
	mix.menu("click")
	mix.engines(duel,0.1)
	check(mix.loops.is_empty() and not mix.voices.any(func(v): return v.playing),"Mute immediately silences all voices")
	# The dummy audio driver retires stopped WAV playbacks asynchronously.
	await create_timer(0.25).timeout

func scroll_battle(direction:int,where:=Vector2(730,421)):
	for pressed in [true,false]:
		var wheel = InputEventMouseButton.new()
		wheel.button_index = direction
		wheel.pressed = pressed
		wheel.position = where
		root.push_input(wheel,true)

func verify_battle_camera(scene):
	scene.profile.build = Parts.starter()
	scene.enemy = 0
	scene.fight(Match.CONTROL_SEED)
	await process_frame
	check(scene.intro.names==["RIVET","SCRAPJACK"] and scene.intro.portraits.size()==2,"Two actual match portraits and names")
	scene.muted = false
	for i in 3:
		scene._process(0.1)
	check(not scene.sfx.cooldown.has("slam") and scene.sim.time==0,"Approach before impact")
	scene._process(0.1)
	check(scene.sfx.cooldown.has("slam") and scene.sfx.voices.any(func(v): return v.stream==scene.sfx.bank.slam),"Impact plays on contact")
	scene.muted = true
	for i in 26:
		scene._process(0.1)
	check(scene.intro!=null and scene.sim.time==0,"Title card holds simulation")
	scene._process(0.1)
	check(scene.intro==null and scene.sim.time==0 and scene.timer.text=="READY","Intro releases to ready countdown")
	await process_frame
	var stage = scene.stage
	var sim = scene.sim
	var original = stage.camera.transform
	var initial_distance = stage.camera.position.distance_to(stage.focus)
	var start = Vector2(520,430)
	scroll_battle(MOUSE_BUTTON_WHEEL_UP,Vector2(75,850))
	check(stage.magnification==1.0,"Wheel on a HUD button leaves the view alone")
	scroll_battle(MOUSE_BUTTON_WHEEL_UP)
	check(stage.camera.position.distance_to(stage.focus)<initial_distance,"Wheel zooms into the fight")
	scroll_battle(MOUSE_BUTTON_WHEEL_DOWN)
	check(stage.camera.transform.is_equal_approx(original),"Opposite wheel steps restore framing")
	await drag_mount(1,start,start+Vector2(130,60))
	check(stage.yaw<0 and stage.pitch>stage.DEFAULT_PITCH,"Drag orbits horizontally and vertically")
	var held = stage.yaw
	for i in 15:
		scene._process(0.1)
	check(sim.time>0 and stage.yaw==held and not scene.camera_hint.visible,"Chosen view survives tracking")
	check(stage.camera.global_basis.z.dot(stage.camera.position.direction_to(stage.focus))<-0.999,"Tracks midpoint during engagement")
	scene.pause_match()
	var at_pause = sim.time
	var before = sim.bots[0].pos
	await drag_mount(2,start,start+Vector2(-110,-50))
	scroll_battle(MOUSE_BUTTON_WHEEL_UP)
	check(stage.yaw!=held and stage.magnification>1.0 and sim.time==at_pause and sim.bots[0].pos==before,"Right-drag and zoom inspect frozen action")
	var paused_view = stage.camera.transform
	scene.open_diagnostics()
	await process_frame
	await drag_mount(1,start,start+Vector2(50,40))
	scroll_battle(MOUSE_BUTTON_WHEEL_UP)
	scene.close_diagnostics()
	await process_frame
	check(stage.camera.transform.is_equal_approx(paused_view) and scene.paused,"Diagnostics protects and preserves the paused camera")
	await click(1157,847)
	check(stage.yaw==0 and stage.pitch==stage.DEFAULT_PITCH and stage.magnification==1.0 and scene.paused,"Reset view button leaves match paused")
	for i in 12:
		stage.adjust_view(Vector2(PI/6,0.0),1.0)
		for bot in sim.bots:
			var pos = Vector3(bot.pos.x,bot.height+Match.floor_height(bot.pos)+0.70,bot.pos.y)
			var pixel = stage.camera.unproject_position(pos)
			check(Rect2(0,164,1440,650).has_point(pixel),"Both robots visible through full orbit")
	stage.adjust_view(Vector2(0,-10),0.01)
	check(stage.pitch==stage.MIN_PITCH and stage.magnification==stage.MIN_ZOOM,"Low tilt and wide zoom limits")
	stage.adjust_view(Vector2(PI,10),50)
	check(stage.pitch==stage.MAX_PITCH and stage.magnification==stage.MAX_ZOOM and stage.camera.transform.is_finite(),"Overhead and close zoom limits")
	scene.sfx.begin_frame(sim,0.016,1.0,stage.yaw)
	check(scene.sfx.pan_offset(scene.sfx.center+Vector2.RIGHT)<0,"Sound follows reversed view")
	var reset = InputEventKey.new()
	reset.keycode = KEY_R
	reset.pressed = true
	root.push_input(reset,true)
	reset.pressed = false
	root.push_input(reset,true)
	check(stage.yaw==0 and stage.magnification==1.0 and scene.paused,"Keyboard reset works while paused")
	stage.adjust_view(Vector2(1,-0.2),1.4)
	scene.pause_match()
	scene._process(0.1)
	check(stage.yaw==1.0 and stage.magnification==1.4 and sim.time>at_pause,"Resume preserves manual framing")
	scene.garage()
	scene.fight(Match.CONTROL_SEED)
	check(scene.stage.camera.transform.is_equal_approx(original),"New bouts start from the default view")
	scene.garage()

func verify_decal_undo(scene):
	scene.profile.build = Parts.starter()
	scene.profile.wins = 25
	scene.garage()
	scene.change_tab(2)
	scene.paint_page(2)
	var look = scene.build.look
	var initial = look.decals.duplicate(true)
	check(scene.undo_button.disabled,"Fresh build has no decal history")
	await drag_mount(1,Vector2(1090,454),Vector2(1140,406))
	check(look.decals!=initial and scene.decal_history.size()==1 and not scene.undo_button.disabled,"Full decal drag is one edit")
	await click(1190,261)
	check(look.decals==initial and scene.undo_button.disabled,"Undo drag restores original coordinates")
	for y in [592,636,680]:
		await drag_mount(1,Vector2(1160,y),Vector2(1280,y))
		check(scene.decal_history.size()==1 and look.decals!=initial,"Slider gesture is one edit at %d"%y)
		await click(1190,261)
		check(look.decals==initial,"Undo restores slider at %d"%y)
	await click(1240,440)
	var picker = scene.ui.get_node("Pick_color")
	picker.color_changed.emit(Color("cc4411"))
	picker.color_changed.emit(Color("9900cc"))
	picker.get_popup().hide()
	await process_frame
	check(scene.decal_history.size()==1 and look.decals[0].color=="9900cc","Entire color selection is one edit")
	await click(1190,261)
	check(look.decals==initial,"Undo decal color")
	await click(1340,258)
	await click(1304,311)
	await click(1042,736)
	var stacked = look.decals.duplicate(true)
	await click(1014,318)
	check(scene.decal_index==1 and scene.decal_history.size()==2,"Layer navigation does not consume history")
	await click(1312,546)
	check(look.decals==[stacked[1],stacked[0],stacked[2]] and scene.decal_index==0,"Send to Back preserves the order of other layers")
	await click(1312,546)
	check(scene.decal_history.size()==3,"Already at back is a no-op")
	var saved = Profile.new()
	saved.path = scene.profile.path
	saved.load_data()
	check(saved.build==scene.build,"Save back-layer order")
	await click(1190,261)
	check(look.decals==stacked and scene.decal_index==1,"Undo restores layer selection and stacking order")
	await click(1312,500)
	check(look.decals.back()==stacked[1],"Bring to Front still works")
	var key = InputEventKey.new()
	key.keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	root.push_input(key,true)
	key.pressed = false
	root.push_input(key,true)
	await process_frame
	check(look.decals==stacked and scene.decal_index==1,"Ctrl+Z undoes Bring to Front")
	await click(1190,261)
	await click(1190,261)
	check(look.decals==initial and scene.undo_button.disabled,"Undo duplicate and add")
	await click(1310,740)
	check(look.decals.is_empty() and not scene.undo_button.disabled,"Undo available after removing last layer")
	await click(1040,719)
	saved.load_data()
	check(look.decals==initial and saved.build==scene.build,"Restored final layer persists")
	scene.layer_action("copy")
	scene.load_plan(0)
	scene.change_tab(2)
	scene.paint_page(2)
	check(scene.undo_button.disabled and scene.decal_history.is_empty(),"Loading a blueprint clears decal history")
	scene.garage()


const Arena = preload("res://arena.gd")

func verify_arenas():
	var stock = Parts.starter()
	var rival = Parts.rival(0)
	var original = fixed_match(stock,rival)
	check(original.arena.id==Arena.PIT and original.arena.limit==Match.WALL,"Original arena is the default")
	for id in Arena.NAMES.size():
		var sim = fixed_match(stock,rival,id)
		var bounds = sim.arena.limit
		check(is_equal_approx(bounds.x*bounds.y,Match.WALL.x*Match.WALL.y*Arena.AREA[id]),"Playable area %d"%id)
		check(sim.bots[0].pos==-sim.bots[1].pos and sim.bots[0].pos.abs().x<bounds.x,"Safe mirrored starting positions")
		for bot in sim.bots:
			check(sim.arena.contact(bot,0).is_empty(),"No spawn hazards")
		var bot = sim.bots[0]
		if id!=Arena.PIT:
			bot.pos = (bounds+Match.WALL)*0.5
			var before = bot.pos
			sim.boundary(bot)
			check(bot.pos==before,"Can drive beyond old rails")
		bot.pos = Vector2(bounds.x+0.03,0)
		bot.velocity = Vector2(7,0)
		sim.boundary(bot)
		check(bot.pos.x==bounds.x and bot.velocity.x<0 and bot.hp==bot.s.hp and sim.events.back().armor_damage==15,"Scaled shock rail strikes armor")
		bot.height = 1.0
		bot.pos = Vector2(0,-sim.arena.rail.y-0.1)
		sim.boundary(bot)
		check(bot.out=="Ring-out","Scaled airborne exit")
		sim = fixed_match(stock,rival,id)
		var engaged = false
		var cut = false
		for tick in 3602:
			sim.step()
			for e in sim.events:
				engaged = engaged or e.strike
				cut = cut or e.has("hazard")
			if sim.result!=-1:
				break
		check(engaged and sim.result!=-1,"Autonomous fight resolves on floor %d"%id)
		check(cut==(id==Arena.FOUNDRY),"Only Foundry has cutters")
	for saw in [true,false]:
		var sim = fixed_match(stock,rival,Arena.FOUNDRY)
		var bot = sim.bots[0]
		bot.pos = Arena.saw(1,0) if saw else Arena.GRINDERS[0]
		bot.height = 1.1
		sim.floor_hazard(0)
		check(bot.hp==bot.s.hp and sim.events.is_empty(),"Flight clears the machinery")
		bot.height = 0
		if saw:
			check(sim.arena.contact(bot,Arena.PERIOD/4).is_empty(),"Vacated saw track is safe")
		sim.floor_hazard(0)
		check(bot.hp==bot.s.hp and bot.wheel==1 and sim.events.size()==1 and sim.events[0].armor_damage>0,"Hazard caught by armor")
		check(bot.flip>0 and bot.velocity.length()>0 if saw else bot.slip>0,"Saw launches and shredder reduces traction")
		var hp = bot.hp
		var plate = bot.panels[sim.events[0].plate]
		var health = plate.hp
		sim.floor_hazard(0)
		check(plate.hp==health,"No repeated damage during cutter cooldown")
		Components.damage(bot,plate,health,{})
		for tick in 60:
			sim.tick(bot)
		bot.pos = Arena.saw(1,sim.time) if saw else Arena.GRINDERS[0]
		sim.floor_hazard(0)
		check(bot.hp<hp and bot.wheel<1,"Cutter can hit exposed hull and drive after recovery")

func verify_arena_selection(scene):
	scene.profile.build = Parts.starter()
	scene.enemy = 0
	scene.garage(scene.PRACTICE)
	for id in [Arena.YARD,Arena.FOUNDRY,Arena.PIT]:
		await click(840,855)
		check(scene.section==4,"Arena chooser opens from footer")
		await click(1100,306+183*id)
		check(scene.arena_id==id and scene.section==scene.PRACTICE,"Select arena from map")
		await click(1180,841)
		check(scene.sim.arena.id==id and scene.sim.bots[0].pos.distance_to(scene.sim.arena.spawn)<=Match.START_SPREAD.length(),"Fight uses chosen floor")
		check(scene.sim.match_seed>0,"Entering an arena starts a seeded fight")
		var deck = scene.stage.deck
		check(deck.saws.size()==(2 if id==Arena.FOUNDRY else 0) and deck.drums.size()==(12 if id==Arena.FOUNDRY else 0),"Correct floor machines")
		for i in 4:
			scene.stage.adjust_view(Vector2(PI/2,0),1.0)
			for bot in scene.sim.bots:
				var pos = Vector3(bot.pos.x,0.70,bot.pos.y)
				check(Rect2(0,164,1440,650).has_point(scene.stage.camera.unproject_position(pos)),"Opening orbit fits both fighters")
		if id==Arena.FOUNDRY:
			scene.end_intro()
			scene.elapsed = 0
			scene._process(0.1)
			var saw = deck.saws[0]
			var point = Arena.saw(-1,scene.sim.time)
			check(Vector2(saw.position.x,saw.position.z).is_equal_approx(point),"Rendered saw follows collision path")
			var before = saw.transform
			scene.pause_match()
			scene._process(0.1)
			check(before==saw.transform,"Pausing freezes the saw")
			scene.pause_match()
			scene.sim.bots[0].pos = point
			scene._process(Match.DT)
			check(scene.sim.bots[0].cutter>0 and not scene.stage.sparks.is_empty(),"Live saw impact emits sparks")
			var prior_seed = scene.sim.match_seed
			scene.forfeit()
			await process_frame
			await click(543,594)
			check(scene.sim.match_seed>0 and scene.sim.match_seed!=prior_seed,"Rematch chooses a fresh seed")
			check(scene.sim.arena.id==id and scene.sim.bots[0].cutter==0,"Rematch resets hazards on the selected floor")
		scene.garage(scene.PRACTICE)
		await process_frame
