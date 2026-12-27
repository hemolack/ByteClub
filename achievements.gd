extends RefCounted

const Catalog = preload("res://achievement_catalog.gd")
const Parts = preload("res://parts.gd")
const L = Parts.Livery
const Arena = preload("res://arena.gd")
const Royale = preload("res://royale.gd")
const DIVISIONS = ["LIGHT","MIDDLE","CRUISER","HEAVY","OPEN"]
const CUPS = ["CLUB","REGIONAL","PRO","WORLD"]
const WEAPONS = ["VERTICAL","HORIZONTAL","BODY","LIFT","OVERHEAD","CONTROL"]
const FORMATS = ["DUEL","CAREER","QUICK","FRIEND","ROYAL"]
# Counts are monotonic. Separate sets preserve distinct wins across restarts.
var counts := {}
var sets := {"VENUES":[],"ROSTER":[],"MATERIALS":[],"TOUR":[],"POWER":[]}

func value(id:String) -> int:
	return counts.get(id,0)

func earned(id:String) -> bool:
	return value(id)>=Catalog.GOALS.get(id,1)

func unlocked() -> Array:
	return counts.keys().filter(earned)

func advance(id:String,n:=1):
	if n>value(id):
		counts[id] = mini(n,Catalog.GOALS.get(id,1))

func collect(id:String,index:int):
	if not earned(id) and index not in sets[id]:
		sets[id].append(index)
		advance(id,sets[id].size())

func restore(raw):
	counts.clear()
	for group in sets:
		sets[group].clear()
	if not raw is Dictionary:
		return
	var saved = raw.get("counts")
	if saved is Dictionary:
		for row in Catalog.ROWS:
			if saved.get(row[0]) is int:
				advance(row[0],saved[row[0]])
	var keys = raw.get("sets")
	if keys is Dictionary:
		var limits = {"VENUES":Arena.NAMES.size(),"ROSTER":Parts.RIVALS.size(),"MATERIALS":Parts.MATERIALS.size(),"TOUR":FORMATS.size(),"POWER":Parts.options.power.size()}
		for group in sets:
			if keys.get(group) is Array and keys[group].size()<=limits[group]:
				for i in keys[group]:
					if i is int and i>=0 and i<limits[group] and i not in sets[group]:
						sets[group].append(i)

func data() -> Dictionary:
	return {"counts":counts,"sets":sets}

# Legacy cosmetic progress combines both Practice formats and credits lower
# leagues on promotion. Neither is evidence of a specific duel or lower cup.
func scan(p):
	if p.blueprints:
		advance("PLAN")
	if 1 in p.machines:
		advance("PRINT")
	advance("SHOP",p.machines.size()-1)
	if p.designs:
		advance("FRAME")
	if p.programs:
		advance("PROGRAM")
	advance("WINS",p.wins)
	var c = p.career
	if c.league==c.WORLD or c.titles:
		advance("QUALIFY")
	if c.titles:
		advance("WORLD")
		advance("REPEAT",c.titles)
	if c.cups or c.titles or c.league or c.points or (c.grid.size()>1 and c.grid[1][0]==c.PLAYER):
		advance("ROUND")
	if c.won():
		advance(CUPS[c.league])
	if not earned("PALETTE"):
		advance("PALETTE",L.owned(p.wins,p.progress).size())
	for division in DIVISIONS.size():
		for mode in L.MODES.size():
			var won = p.progress.get(L.key(mode,division,L.Goal.WINS),0)>0
			if won:
				advance(DIVISIONS[division])
				if mode!=L.PRACTICE:
					collect("TOUR",mode)
			if mode in [L.QUICK,L.FRIEND]:
				if won or p.progress.get(L.key(mode,division,L.Goal.FIGHTS),0)>0:
					advance(FORMATS[mode])
				if won:
					advance(FORMATS[mode]+"_WIN")
	advance("CLASSES",DIVISIONS.filter(earned).size())

# Called after Career judging, with the registered combatant and local side.
func finish(game,round_number:int):
	var sim = game.sim
	if sim.reason in ["Withdrawal","Match interrupted"] or sim.result<0:
		return
	var local = sim.bots[maxi(0,game.online_side)]
	var b = local.build
	var mode = game.reward_mode
	var royale = sim is Royale
	var duel = mode==L.PRACTICE and not royale
	if royale:
		advance("ROYAL")
	elif duel:
		advance("DUEL")
		if game.workshop_duel:
			advance("GUEST")
	if game.traced_fight:
		advance("TRACE")
	for id in ["NET","EMP","TORCH"]:
		if local.get(id,false):
			advance(id)
	if local.get("recovered",false):
		advance("RECOVER")
	if b.look.pattern and b.look.decals.size()>=2:
		advance("PAINT")
	if game.perspective()!=0:
		return
	collect("TOUR",4 if royale else mode)
	if royale:
		advance("SURVIVOR")
	if duel:
		collect("VENUES",sim.arena.id)
		if not game.workshop_duel:
			collect("ROSTER",game.enemy)
			if game.enemy==0:
				advance("SCRAP")
			if game.enemy==3:
				advance("KILN")
	if mode==L.CAREER:
		advance("ROUND")
		if round_number==3:
			advance(CUPS[game.profile.career.league])
	if not royale and sim.reason=="Ring-out":
		advance("RINGOUT")
	collect("MATERIALS",b.base)
	collect("POWER",b.power)
	if b.air>0 and b.hydraulics>0:
		advance("PRESSURE")
	if b.drive==3:
		advance("TRACKS")
	if local.plates>=2:
		advance("PLATES")
	if local.lost>0:
		advance("DRIVE")
	if b.has("custom"):
		advance("CUSTOM")
	match Parts.Tactics.tier(b):
		Parts.Tactics.BASIC: advance("PRIORITY")
		Parts.Tactics.ADVANCED: advance("ADVANCED")
	for i in WEAPONS.size():
		if Parts.has_weapon(b,Parts.GROUPS.weapon[i][1]):
			advance(WEAPONS[i])
