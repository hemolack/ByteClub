extends RefCounted

# Stable IDs and lifetime win milestones. Entry zero is always available.
const PATTERNS = [["Solid",0],["Hazard",1],["Checkers",3],["Hex grid",5],
	["Chevron",8],["Shards",12],["Circuit",16],["Tiger",22]]
const DECALS = [["Number",0],["Bolt",1],["Bullseye",2],["Star",4],
	["Skull",6],["Wings",9],["Crown",14],["Reactor",18]]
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
	for item in PATTERNS:
		if wins>0 and wins==item[1]:
			prizes.append(item[0]+" pattern")
	for item in DECALS:
		if wins>0 and wins==item[1]:
			prizes.append(item[0]+" decal")
	return "  +  ".join(prizes)

static func bounded(d:Dictionary,key:String,low:int,high:int) -> bool:
	return d.get(key) is int and d[key]>=low and d[key]<=high

static func rgb(v) -> bool:
	return v is String and v.length()==6 and v.is_valid_hex_number(false) and Color.html_is_valid(v)

static func valid(look,wins:int) -> bool:
	if not look is Dictionary or not look.get("decals") is Array:
		return false
	for key in ["body","accent","ink"]:
		if key!="ink" and look.get(key)=="":
			continue
		if not rgb(look.get(key)):
			return false
	if not bounded(look,"finish",0,1) or not bounded(look,"scale",40,200) or not bounded(look,"angle",0,359):
		return false
	if not bounded(look,"pattern",0,PATTERNS.size()-1) or PATTERNS[look.pattern][1]>wins:
		return false
	for d in look.decals:
		if not d is Dictionary or not bounded(d,"id",0,DECALS.size()-1) or DECALS[d.id][1]>wins:
			return false
		if not bounded(d,"x",-100,100) or not bounded(d,"z",-100,100) or not bounded(d,"angle",0,359):
			return false
		if not bounded(d,"size",20,170) or not bounded(d,"number",0,99) or not rgb(d.get("color")):
			return false
	return true
