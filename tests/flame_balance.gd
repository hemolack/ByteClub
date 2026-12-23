extends SceneTree

# Use the reference starting positions and steering, swapping sides once per pair.
const Parts = preload("res://parts.gd")
const Fight = preload("res://match.gd")
const W = Parts.Weapon
var totals := {}
var failed := false

func duel(a:Dictionary, b:Dictionary, groups:Array):
	for bot in [a,b]:
		if not Parts.valid(bot,[0,1,2,3,4]) or not Parts.missing(bot).is_empty():
			push_error("Invalid test build")
			failed = true
			return
	for side in 2:
		var sim = Fight.new(a if side==0 else b,b if side==0 else a,Fight.Arena.PIT,Fight.CONTROL_SEED)
		for tick in 3602:
			sim.step()
			if sim.result!=-1:
				break
		if sim.result==-1:
			push_error("Unresolved bout")
			failed = true
			return
		var outcome = 2 if sim.result==2 else int(sim.result!=side)
		for key in groups:
			if not totals.has(key):
				totals[key] = [0,0,0]
			totals[key][outcome] += 1

func equipped(build:Dictionary, weapon:int, count:=1) -> Dictionary:
	var bot = build.duplicate(true)
	bot.weapons = [Parts.mount(weapon)] if count==1 else [Parts.mount(weapon,-40),Parts.mount(weapon,40)]
	Parts.provision(bot)
	return bot

func _init():
	var base = Parts.starter()
	base.utilities = []
	base.base = 2
	base.power = 2
	for armor in 5:
		base.armor = armor
		for aim in 3:
			base.aim = aim
			var fire = equipped(base,W.FLAME)
			var double_fire = equipped(base,W.FLAME,2)
			for w in Parts.options.weapon.size():
				if w in [W.FLAME,W.EMPTY_MOUNT] or Parts.integrated(w):
					continue
				duel(fire,equipped(base,w),["Single",Parts.MATERIALS[armor][0],Parts.options.aim[aim][0],"vs "+Parts.options.weapon[w][0]])
				duel(double_fire,equipped(base,w,2),["Double"])
			for w in [W.SAW,W.CLAMP]:
				var torch = equipped(base,w)
				torch.utilities = [Parts.mount(Parts.TORCH,65)]
				Parts.provision(torch)
				for gadget in [1,2,3,4]:
					var control = equipped(base,w)
					control.utilities = [Parts.mount(gadget,65)]
					Parts.provision(control)
					duel(torch,control,[Parts.options.weapon[w][0]+" + torch vs other utilities"])
	for w in [W.FLAME,W.DISK,W.HAMMER_SAW,W.TWIN,W.AIR,W.SAW,W.CRUSH]:
		var kiln = equipped(Parts.rival(3),w)
		for i in Parts.RIVALS.size():
			if i!=3:
				duel(kiln,Parts.rival(i),["Kiln with "+Parts.options.weapon[w][0]])
	# Compare each utility against the same career opponents independently.
	for w in [W.SAW,W.CLAMP]:
		for gadget in range(1,Parts.options.tool.size()):
			for armor in [1,2,3]:
				base.armor = armor
				base.aim = 0
				base.utilities = Parts.legacy_tool(gadget)
				var bot = equipped(base,w)
				for i in Parts.RIVALS.size():
					duel(bot,Parts.rival(i),["Roster / "+Parts.options.weapon[w][0]+" + "+Parts.options.tool[gadget][0]])
	print("Build / wins, losses, draws")
	for key in totals:
		print(key," ",totals[key])
	quit(int(failed))
