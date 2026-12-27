extends RefCounted

const Parts = preload("res://parts.gd")
const Weight = preload("res://weight_class.gd")
const Match = preload("res://match.gd")
const Components = preload("res://components.gd")
const Arena = preload("res://arena.gd")

const PLAYER = -1
const LEAGUES = ["Club","Regional","Pro","World Championship"]
const WORLD = 3
const TARGET = [3,5,7]
const ROUNDS = ["Quarterfinal","Semifinal","Final"]
const POINTS = [1,1,2]
const PAY = [100,170,260,400]
const POOLS = [[0,1,5,6,7,2,8,10],[1,5,6,7,2,8,3,9,10],[2,6,7,8,3,9,10,4],[4,3,8,9,10,6,2]]
const SYSTEMS = ["Hull & frame","Drive","Power & pressure","Weapons & tools","Armor"]
const GROUP = {"controller":3,"brace":0,"joint":0,"motor":1,"frame":0,"drive":1,"source":2,"air":2,"hydraulic":2,"weapon":3,"utility":3,"armor":4}
# Larger ablative HP pools should not double the price of replacing a plate.
const RATES = [0.65,0.65,0.85,0.85,0.25]
const KEYS = ["league","event","points","titles","cups","draw_seed","grid","entry","wear"]
var league := 0
var event := 0
var points := 0
var titles := 0
var cups := 0
var draw_seed := randi_range(1,2000000000)
# Each row contains the entrants still standing. The player starts in slot 0.
var grid := []
var open_class := false
var entry := {}
# Missing HP, not live combat objects. Slot 0 is hull, followed by components.
var wear := []

func data() -> Dictionary:
	var values = {"open_class":open_class,"ablative":true}
	for key in KEYS:
		values[key] = get(key)
	return values

func restore(values,machines:Array,wins:int,progress:Dictionary={}) -> bool:
	if not values is Dictionary:
		return false
	# Previous saves have no class flag. Weigh the registered build, never
	# silently convert an existing tournament to Open.
	var saved_open = values.get("open_class",false)
	if not saved_open is bool:
		return false
	open_class = saved_open
	for key in KEYS:
		if typeof(values.get(key))!=typeof(get(key)):
			return false
		if values[key] is int and (values[key]<0 or values[key]>2000000000):
			return false
		set(key,values[key])
	if league>WORLD or event>2 or points>12 or draw_seed==0 or (league==WORLD and (event or points)):
		return false
	if grid.size()>4 or (open_class and grid.is_empty()):
		return false
	for r in grid.size():
		var row = grid[r]
		if not row is Array or row.size()!=(8>>r):
			return false
		if r==0 and row!=lineup():
			return false
		for i in row.size():
			if not row[i] is int or (r and row[i] not in [grid[r-1][2*i],grid[r-1][2*i+1]]):
				return false
	if grid.size() in [2,3] and grid.back()[0]!=PLAYER:
		return false
	if entry.is_empty():
		return grid.is_empty() and wear.is_empty()
	if not Parts.valid(entry,machines,wins,progress) or Parts.missing(entry):
		return false
	if wear.is_empty():
		return not grid.is_empty()
	var bot = fresh()
	if wear.size()!=bot.components.size()+1:
		return false
	for i in wear.size():
		var cap = bot.s.hp if i==0 else bot.components[i-1].max_hp
		if not (wear[i] is float or wear[i] is int) or not is_finite(wear[i]) or wear[i]<0:
			return false
		# Preserve the fraction lost in pre-ablative saves. A broken plate
		# must stay broken, and a damaged hull must not become a fresh KO.
		var old_cap:float = cap
		if not values.get("ablative",false):
			var rating:float = Parts.options.armor[entry.armor][4]*entry.thickness
			if i==0:
				old_cap = roundi(cap+rating*0.57)
			elif bot.components[i-1].kind=="armor":
				old_cap = rating*0.52
		if wear[i]>old_cap+0.0001:
			return false
		if old_cap!=cap:
			wear[i] = cap if is_equal_approx(wear[i],old_cap) else wear[i]*cap/old_cap
		wear[i] = minf(wear[i],cap)
	return true

func arena() -> int:
	return Arena.FOUNDRY if league==WORLD else (event+league)%Arena.NAMES.size()

func lineup() -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = draw_seed
	var pool = POOLS[league].duplicate()
	var row = [PLAYER]
	while row.size()<8:
		row.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return row

func opponent(id:int) -> Dictionary:
	var b = Parts.rival(id)
	if league==0:
		b.output = mini(b.output,2)
		b.thickness = 1
		b.armor = 0
		b.base = 0
		b.power = 0
		b.weapons.resize(1)
		b.utilities = []
	elif league>=2:
		b.output = maxi(b.output,league+2)
		b.thickness = maxi(b.thickness,league+1)
		b.base = maxi(b.base,league)
		b.armor = maxi(b.armor,league)
		b.power = 2 if league==2 else 3
	Parts.provision(b)
	# Give world finalists enough charge to survive a long approach.
	if league==WORLD and Parts.stats(b).runtime<18.0:
		b.sources += 1
	return b if grid.is_empty() else Weight.fit_rival(b,id,division())

func division() -> int:
	# Use the intact registration, even after parts break off in combat.
	return Weight.of(entry,open_class)

func finished() -> bool:
	return grid.size()==4

func active() -> bool:
	return not grid.is_empty() and not finished()

func won() -> bool:
	return finished() and grid.back()[0]==PLAYER

func qualified() -> bool:
	return league<WORLD and points>=TARGET[league]

func advance():
	if not finished():
		return
	if league<WORLD:
		if event<2:
			event += 1
		else:
			if qualified():
				league += 1
			event = 0
			points = 0
	grid.clear()
	open_class = false
	draw_seed = randi_range(1,2000000000)
	if wear.is_empty():
		entry = {}

func register(profile,choose_open:=false) -> bool:
	if not grid.is_empty():
		return false
	var robot = profile.build if wear.is_empty() else entry
	if not Parts.valid(robot,profile.machines,profile.wins,profile.progress) or Parts.missing(robot) or blocked():
		return false
	if Weight.of(robot,choose_open)==Weight.OVER:
		return false
	entry = robot.duplicate(true)
	open_class = choose_open
	grid.append(lineup())
	return true

func fresh() -> Dictionary:
	return Match.new(entry,Parts.starter(),arena(),draw_seed).bots[0]

func apply_wear(b:Dictionary):
	if wear.is_empty():
		return
	b.hp = maxf(0,b.hp-wear[0])
	for i in b.components.size():
		if wear[i+1]>0:
			Components.damage(b,b.components[i],wear[i+1],{})
	# The pit crew extinguishes fires and recharges surviving packs.
	for pack in b.packs:
		pack.burn = 0.0
		pack.ignited = false
	b.fire = 0.0
	Components.refresh(b)

func blocked() -> String:
	if wear.is_empty():
		return ""
	var b = fresh()
	apply_wear(b)
	if b.hp<=0 or b.frame.hp<=0 or b.joints.any(func(j): return j.hp<=0):
		return "Repair hull & frame"
	if b.lost>=3 or b.wheel<=0:
		return "Repair drive"
	if b.supply<=0 or b.battery<=0:
		return "Repair power"
	if not b.arms.any(func(a): return a.working):
		return "Repair weapons" if b.arms.all(func(a): return a.hp<=0) else "Repair pressure"
	return ""

func record_damage(b:Dictionary):
	wear = [maxf(0,b.s.hp-b.hp)]
	for part in b.components:
		wear.append(maxf(0,part.max_hp-part.hp))
	if not wear.any(func(hp): return hp>0):
		wear.clear()

func quote() -> Array:
	var costs = [0,0,0,0,0]
	if not wear.is_empty():
		var b = fresh()
		for i in wear.size():
			var group = 0 if i==0 else GROUP[b.components[i-1].kind]
			costs[group] += ceili(wear[i]*RATES[group])
	return costs

func repair(profile,group:=-1) -> bool:
	if group< -1 or group>=SYSTEMS.size() or wear.is_empty():
		return false
	var costs = quote()
	var price = costs.reduce(func(a,b): return a+b,0) if group==-1 else costs[group]
	if price<=0 or profile.cash<price:
		return false
	profile.cash -= price
	profile.achievements.advance("REPAIR")
	var b = fresh()
	for i in wear.size():
		if group==-1 or group==(0 if i==0 else GROUP[b.components[i-1].kind]):
			wear[i] = 0.0
	if not wear.any(func(hp): return hp>0):
		wear.clear()
		if grid.is_empty():
			entry = {}
	return true

func bout():
	if not active() or blocked() or division()==Weight.OVER:
		return null
	return make_bout(0)

func make_bout(slot:int):
	var row = grid.back()
	var a = entry if slot==0 and row[0]==PLAYER else opponent(row[slot])
	var b = opponent(row[slot+1])
	var duel = Match.new(a,b,arena(),draw_seed+grid.size()*10+slot)
	if row[slot]==PLAYER:
		apply_wear(duel.bots[0])
	return duel

# A draw goes to the robot with the highest average component condition.
# The saved draw seed breaks exact ties, including simultaneous knockouts.
func decide(duel) -> int:
	if duel.result!=2:
		return duel.result
	var scores = []
	for b in duel.bots:
		var total = 0.0
		for part in b.components:
			total += Components.condition(part)
		scores.append(total/b.components.size())
	if is_equal_approx(scores[0],scores[1]):
		return (duel.match_seed>>4)%2
	return int(scores[1]>scores[0])

func resolve(profile,duel) -> int:
	if not active() or duel.result==-1 or duel.match_seed!=draw_seed+grid.size()*10:
		return -1
	var round_index = grid.size()-1
	record_damage(duel.bots[0])
	if duel.result==2:
		duel.result = decide(duel)
		duel.reason = "Judges' decision"
	var prize = 0
	if duel.result==0:
		profile.wins += 1
		prize = PAY[league]*[1,2,4][round_index]
		profile.cash += prize
		if league<WORLD:
			points += POINTS[round_index]
		if round_index==2:
			cups += 1
			if league==WORLD:
				titles += 1
	else:
		profile.losses += 1
	# Finish the rest of the draw even after the player is eliminated.
	while not finished():
		var row = grid.back()
		var winners = []
		for slot in range(0,row.size(),2):
			var match_result = duel.result
			if row[slot]!=PLAYER:
				var ai = make_bout(slot)
				while ai.result==-1:
					ai.step()
				match_result = decide(ai)
			winners.append(row[slot+match_result])
		grid.append(winners)
		if winners[0]==PLAYER:
			break
	return prize
