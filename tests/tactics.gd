extends SceneTree

const Parts = preload("res://parts.gd")
const AI = Parts.Tactics
const Match = preload("res://match.gd")
const Profile = preload("res://profile.gd")
const Royale = preload("res://royale.gd")
const Wire = preload("res://match_wire.gd")
const Arena = Match.Arena
var checks = 0
var failed = 0

func check(ok:bool,why:String):
	checks += 1
	if not ok:
		failed += 1
		push_error(why)

func _init():
	run.call_deferred()

func programs():
	var robot = Parts.starter()
	var stock = Parts.stats(robot)
	for i in AI.PRESETS.size():
		var p = AI.preset(i)
		robot.tactics = p
		check(not Parts.valid(robot,[0]) and Parts.valid(robot,[0,AI.WORKSTATION]),"Machine gate")
		check(Parts.stats(robot).mass==stock.mass+AI.KG[1],"Module mass")
		var original = robot.duplicate(true)
		AI.upgrade(p)
		check(AI.decode(JSON.parse_string(JSON.stringify(p)))==p,"Program JSON")
		check(Wire.blueprint(JSON.parse_string(JSON.stringify(robot)))==robot,"Steam blueprint")
		var basic = Match.new(original,Parts.starter(),Arena.FOUNDRY,73)
		var advanced = Match.new(robot,Parts.starter(),Arena.FOUNDRY,73)
		var a = basic.bots[0]
		var b = advanced.bots[0]
		check(b.demand==b.s.draw and a.demand==a.s.draw,"Live demand includes controller")
		for step in 12:
			a.pos = Vector2(step-5,step*0.25)
			b.pos = a.pos
			basic.move_bot(a,basic.bots[1])
			advanced.move_bot(b,advanced.bots[1])
			check(a.driver.info.action==b.driver.info.action,"Upgrade preserves rule choices")
		Match.Components.damage(b,b.computer,90,{})
		advanced.move_bot(b,advanced.bots[1])
		check(not b.computer.working and b.driver.info.is_empty() and b.demand==b.s.draw-AI.WATTS[2],"Controller failure falls back to stock")
	var p = AI.preset()
	p.rules = [[AI.HULL,100,AI.WAIT,1],[AI.HULL,100,AI.CHARGE,1]]
	robot.tactics = p
	var sim = Match.new(robot,Parts.starter(),Arena.PIT,0)
	var a = sim.bots[0]
	var b = sim.bots[1]
	a.hp -= 1
	sim.move_bot(a,b)
	check(a.driver.info.action==AI.WAIT and a.driver.desired.is_zero_approx(),"First matching action")
	p.rules[0][3] = 0
	sim.move_bot(a,b)
	check(a.driver.info.action==AI.CHARGE and a.velocity.x>0,"Skip disabled rule")
	AI.upgrade(p)
	p.nodes[0][2] = 0
	check(AI.decode(p).is_empty() and Wire.blueprint(robot).is_empty(),"Reject cycle")
	p.nodes[0][2] = -1
	check(AI.decode(p).is_empty(),"Reject open branch")
	p.nodes[0][2] = 1
	p.nodes.append([-1,0,-1,-1,20,20])
	check(AI.decode(p).is_empty(),"Reject unreachable node")
	p.nodes.pop_back()
	p.nodes[0][1] = 1.5
	check(AI.decode(p).is_empty(),"Reject fractional threshold")
	p.nodes[0][1] = 90
	p.nodes[0][3] = 117
	check(Wire.blueprint(robot).is_empty(),"Reject invalid destination")

func behavior():
	var robot = Parts.starter()
	robot.tactics = AI.preset()
	var sim = Match.new(robot,Parts.starter(),Arena.FOUNDRY,0)
	var a = sim.bots[0]
	var b = sim.bots[1]
	a.pos = Arena.GRINDERS[0]+Vector2.RIGHT
	sim.move_bot(a,b)
	check(a.driver.info.hazard=="Shredder" and a.driver.info.action==AI.EVADE and a.driver.desired.x>0,"Escape shredder")
	a.pos = Arena.saw(1,0)+Vector2.LEFT
	sim.move_bot(a,b)
	check(a.driver.info.hazard=="Saw" and a.driver.desired.x<0,"Reverse away from saw")
	var battle = Royale.new(robot,0,82)
	a = battle.bots[0]
	a.pos = Vector2(Arena.ACID_RADIUS+1,0)
	a.angle = PI/2
	battle.time = 1.0
	battle.move_bot(a,battle.bots[1])
	check(a.driver.info.hazard=="Acid pit" and a.driver.desired.x>0,"Steer away from acid")
	robot.tactics.target = 1
	battle.bots[4].hp = 1.0
	check(battle.choose_target(a)==4,"Target weakest royale bot")
	for id in AI.ACTIONS.size():
		robot.tactics.rules = []
		robot.tactics.fallback = id
		var duel = Match.new(robot,Parts.starter(),Arena.YARD,91)
		for tick in 90:
			duel.step()
		var bot = duel.bots[0]
		check(bot.driver.info.action==id and bot.pos.is_finite(),"Action "+AI.ACTIONS[id])
	for c in AI.CONDITIONS.size():
		robot.tactics.rules = [[c,AI.default_value(c),AI.FACE,1]]
		var duel = Match.new(robot,Parts.starter(),Arena.PIT,0)
		duel.step()
		check(duel.bots[0].driver.info.has("rule"),AI.CONDITIONS[c])
	var p = AI.preset()
	AI.upgrade(p)
	robot.tactics = p
	var x = Match.new(robot,Parts.starter(),Arena.PIT,155)
	var y = Match.new(robot.duplicate(true),Parts.starter(),Arena.PIT,155)
	for tick in 3602:
		x.step()
		y.step()
		x.weapon_status(x.bots[0],x.bots[1],0)
		if x.result>=0:
			break
	check(x.result>=0 and Wire.snapshot(x)==Wire.snapshot(y),"Debugger is read-only and seeded combat repeats")

func click(x:float,y:float):
	for pressed in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func drag(start:Vector2,end:Vector2):
	for phase in 3:
		if phase==1:
			var move = InputEventMouseMotion.new()
			move.position = end
			move.relative = end-start
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(move,true)
		else:
			var event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = start if phase==0 else end
			event.pressed = phase==0
			root.push_input(event,true)
		await process_frame

func run():
	programs()
	behavior()
	var game = load("res://main.tscn").instantiate()
	var path = "user://tactic_test_%d.cfg"%Time.get_ticks_usec()
	game.profile.path = path
	root.add_child(game)
	game.muted = true
	game.page(0)
	await process_frame
	await click(810,130)
	check(game.section==1,"Locked editor leads to Machines")
	game.profile.cash = 450
	game.redraw()
	await click(1330,700)
	check(game.profile.cash==0 and AI.WORKSTATION in game.profile.machines,"Purchase Programming Workstation")
	game.page(0)
	await click(810,130)
	var ed = game.tactics
	check(game.section==game.TACTICS and ed.draft.tier==1,"Open editor")
	await click(931,269)
	check(ed.draft.rules[0][0]==AI.BEHIND,"Reorder rules")
	await drag(Vector2(66,268),Vector2(66,344))
	check(ed.draft.rules[0][0]==AI.DANGER,"Drag priority handle")
	await click(907,729)
	check(ed.draft.rules.size()==5,"Add rule")
	await click(391,132)
	check(ed.draft.nodes.size()==11 and ed.draft.tier==2,"Visual upgrade")
	var src = Vector2(31,249)+ed.pan+Vector2(348,72)*ed.zoom
	await click(src.x,src.y)
	check(ed.link==[0,2],"Select output pin")
	var dest = Vector2(31,249)+ed.pan+Vector2(566,183)*ed.zoom
	await click(dest.x,dest.y)
	check(ed.draft.nodes[0][2]==3 and not AI.issue(ed.draft).is_empty(),"Connect branch and flag disconnected node")
	await click(917,44)
	check(AI.issue(ed.draft).is_empty(),"Undo wiring")
	var origin = Vector2(31,249)+ed.pan+Vector2(620,72)*ed.zoom
	await drag(origin,origin+Vector2(45,0))
	check(ed.draft.nodes[1][4]>495,"Drag graph node")
	ed.insert_node(false)
	check(not AI.issue(ed.draft).is_empty(),"Unfinished decisions block apply")
	ed.remove_node()
	check(AI.issue(ed.draft).is_empty(),"Deleting unused decision restores flow")
	await click(1046,45)
	await click(1101,321)
	check(game.profile.programs.size()==1,"Save program")
	await click(93,36)
	await click(1353,48)
	check(game.build.has("tactics") and game.section==0,"Apply module")
	game.profile.store_build()
	check(game.profile.career.register(game.profile),"Enter tournament")
	game.profile.save()
	var saved = Profile.new()
	saved.path = path
	saved.load_data()
	check(saved.programs==game.profile.programs and saved.build==game.build and saved.blueprints==game.profile.blueprints,"Garage round trip")
	check(saved.career.bout().bots[0].build.tactics==game.build.tactics,"Career preserves program")
	game.page(game.PRACTICE)
	game.fight(93)
	game.end_intro()
	await click(110,782)
	check(game.debug_ai and game.debug_overlay.visible,"Enable live debugger")
	await click(248,784)
	check(game.debug_overlay.index==1,"Inspect other robot")
	game.garage()
	game.start_royale(75)
	game.end_intro()
	check(game.debug_overlay.visible and game.sim is Royale,"Royale debugger")
	game.garage()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Combat tactics: %d checks, %d failures"%[checks,failed])
	quit(int(failed>0))
