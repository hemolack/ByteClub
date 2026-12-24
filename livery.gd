extends RefCounted

# Stable IDs and lifetime win milestones. Entry zero is always available.
const BASE_PATTERNS = [["Solid",0],["Hazard",1],["Checkers",3],["Hex grid",5],
	["Chevron",8],["Shards",12],["Circuit",16],["Tiger",22]]
const BASE_DECALS = [["Number",0],["Bolt",1],["Bullseye",2],["Star",4],
	["Skull",6],["Wings",9],["Crown",14],["Reactor",18]]
const BadgeArt = preload("res://badge_art.gd")
enum { PRACTICE, CAREER, QUICK, FRIEND }
const WIN_TARGET = 5
const FIGHT_TARGET = 8
const MODES = ["Practice","Career","Quick Match","Friend"]
const CLASSES = ["Light","Middle","Cruiser","Heavy","Open"]
const LEAGUES = ["Club","Regional","Pro","World"]
const ROUNDS = ["Quarterfinal","Semifinal","Final"]
const DESIGNS = [
	"Rally","Dash","Herringbone","Basket weave","Scales","Tides","Rivets","Diamond plate","Halftone","Ripples",
	"Pinwheel","Spokes","Chain mail","Brickwork","Harlequin","Argyle","Cogs","Treads","Starfield","Sunburst",
	"Pixels","Plus grid","Barcode","Equalizer","Pulse","Echo","Lattice","Tri mesh","Glitch","Maze",
	"Paw prints","Bloom","Fans","Shells","Bolts","Zigzag","Ramparts","Iron cross","Orbit","Constellation",
	"Vortex","Laurels","Live wire","Supernova"
]
# Catalog indices are saved on builds and sent to opponents. Append new
# designs without reordering the existing mode and division blocks.
enum Goal { SOLO, WINS, FIGHTS, MASTERY, ROUND }
static var PATTERNS = catalog(false)
static var DECALS = catalog(true)

static func catalog(decal:bool) -> Array:
	var items = []
	for old in (BASE_DECALS if decal else BASE_PATTERNS):
		items.append([old[0],old[1],-1,-1,Goal.SOLO])
	for mode in MODES.size():
		for division in CLASSES.size():
			var group = mode*CLASSES.size()+division
			if decal:
				for i in 4:
					var goal = Goal.FIGHTS if i in [0,3] else Goal.WINS
					items.append([BadgeArt.ART[group*4+i][0],[1,2,3,FIGHT_TARGET][i],mode,division,goal])
			else:
				for i in 2:
					items.append([DESIGNS[group*2+i],[1,WIN_TARGET][i],mode,division,Goal.WINS])
	if decal:
		for league in LEAGUES.size():
			for r in ROUNDS.size():
				items.append([BadgeArt.ART[80+league*3+r][0],r+1,CAREER,-1,Goal.ROUND,league])
	else:
		for mode in MODES.size():
			items.append([DESIGNS[40+mode],CLASSES.size(),mode,-1,Goal.MASTERY])
	return items

static func key(mode:int,division:int,goal:int) -> String:
	return "%d/%d/%s"%[mode,division,"wins" if goal==Goal.WINS else "fights"]

static func progress_for(item:Array,wins:int,progress:Dictionary) -> int:
	match item[4]:
		Goal.SOLO: return wins
		Goal.ROUND: return progress.get("league%d"%item[5],0)
		Goal.MASTERY:
			var count = 0
			for division in CLASSES.size():
				if progress.get(key(item[2],division,Goal.WINS),0)>0:
					count += 1
			return count
	return progress.get(key(item[2],item[3],item[4]),0)

static func unlocked(item:Array,wins:int,progress:Dictionary) -> bool:
	return progress_for(item,wins,progress)>=item[1]

static func group_name(item:Array) -> String:
	match item[4]:
		Goal.SOLO: return "Solo wins" if item[1] else "Starter"
		Goal.ROUND: return "Career · "+LEAGUES[item[5]]+("+" if item[5]<LEAGUES.size()-1 else "")
		Goal.MASTERY: return MODES[item[2]]+" · Win in"
	return MODES[item[2]]+" · "+CLASSES[item[3]]

static func condition(item:Array,wins:int,progress:Dictionary) -> String:
	if item[4]==Goal.ROUND:
		return "Win "+ROUNDS[item[1]-1].to_lower()
	var unit = "classes" if item[4]==Goal.MASTERY else ("fights" if item[4]==Goal.FIGHTS else "wins")
	if item[1]==1:
		unit = unit.trim_suffix("s")
	return "%d/%d %s"%[mini(progress_for(item,wins,progress),item[1]),item[1],unit]

static func owned(wins:int,progress:Dictionary) -> PackedStringArray:
	var names = PackedStringArray()
	for item in PATTERNS:
		if unlocked(item,wins,progress):
			names.append(item[0]+" pattern")
	for item in DECALS:
		if unlocked(item,wins,progress):
			names.append(item[0]+" decal")
	return names

const DEFAULT = {"body":"","accent":"","ink":"ffde52","finish":0,"pattern":0,
	"scale":100,"angle":0,"decals":[]}

static func sticker(id:int) -> Dictionary:
	return {"id":id,"x":0,"z":24,"angle":0,"size":80,"color":"ffffff","number":1}

static func legacy() -> Dictionary:
	var look = DEFAULT.duplicate(true)
	var number = sticker(0)
	number.merge({"x":40,"z":20,"size":44,"color":"202834"},true)
	look.decals.append(number)
	return look

static func reward(wins:int) -> String:
	var prizes = PackedStringArray()
	for item in BASE_PATTERNS:
		if wins>0 and wins==item[1]:
			prizes.append(item[0]+" pattern")
	for item in BASE_DECALS:
		if wins>0 and wins==item[1]:
			prizes.append(item[0]+" decal")
	return "  +  ".join(prizes)

static func bounded(d:Dictionary,key:String,low:int,high:int) -> bool:
	return d.get(key) is int and d[key]>=low and d[key]<=high

static func rgb(v) -> bool:
	return v is String and v.length()==6 and v.is_valid_hex_number(false) and Color.html_is_valid(v)

static func valid(look,wins:int,progress:Dictionary={},check_unlocks:=true) -> bool:
	if not look is Dictionary or not look.get("decals") is Array:
		return false
	for key in ["body","accent","ink"]:
		if key!="ink" and look.get(key)=="":
			continue
		if not rgb(look.get(key)):
			return false
	if not bounded(look,"finish",0,1) or not bounded(look,"scale",40,200) or not bounded(look,"angle",0,359):
		return false
	if not bounded(look,"pattern",0,PATTERNS.size()-1) or (check_unlocks and not unlocked(PATTERNS[look.pattern],wins,progress)):
		return false
	for d in look.decals:
		if not d is Dictionary or not bounded(d,"id",0,DECALS.size()-1) or (check_unlocks and not unlocked(DECALS[d.id],wins,progress)):
			return false
		if not bounded(d,"x",-100,100) or not bounded(d,"z",-100,100) or not bounded(d,"angle",0,359):
			return false
		if not bounded(d,"size",20,170) or not bounded(d,"number",0,99) or not rgb(d.get("color")):
			return false
	return true
