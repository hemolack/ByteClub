extends RefCounted

# Persisted IDs. Append to the lists to keep previously saved designs valid.
enum Frame { BOX, SPRINT, BULWARK, WEDGE, INVERTIBLE, SHELL, RING, JOINT }
enum Weapon { SAW, HAMMER, TWIN, FLAME, EMPTY_MOUNT, DISK, DRUM, EGG, UNDER, MID,
	OVER, SHELL, RING, AIR, HYDRAULIC, LIFT, HAMMER_SAW, AXE, CRUSH, GRAB, CLAMP, PLATTER }
const Livery = preload("res://livery.gd")
const BODY = {Frame.SHELL:Weapon.SHELL, Frame.RING:Weapon.RING}
const VERTICAL = [Weapon.DISK,Weapon.DRUM,Weapon.EGG]
const HORIZONTAL = [Weapon.TWIN,Weapon.UNDER,Weapon.MID,Weapon.OVER,Weapon.PLATTER,Weapon.SHELL,Weapon.RING]
const LAUNCHERS = [Weapon.AIR,Weapon.HYDRAULIC,Weapon.LIFT]
const OVERHEAD = [Weapon.HAMMER,Weapon.AXE,Weapon.HAMMER_SAW]
const GRAPPLES = [Weapon.CRUSH,Weapon.GRAB,Weapon.CLAMP]
const TORCH = 5
const TOOL_WATTS = [0,240,120,0,380,290]
const METERS = 0.33
const DEFAULT = {
	"name":"Rivet", "frame":0, "base":0, "armor":0, "power":0, "drive":0, "weapons":[{"id":0,"x":0,"z":100,"yaw":0,"pitch":0}], "utilities":[{"id":1,"x":-65,"z":100,"yaw":0,"pitch":0}],
	"aim":0, "paint":0, "trim":0, "thickness":2, "motor":3, "output":3, "sources":1, "air":0, "hydraulics":0
}
const COLORS = ["ef8211","ef4430","1cc8b1","4093ff","9265f8","ddedee","c5e82f","e74888"]
const STRIPES = ["202834","e5e9ef","ff701a","33e1de","adfa53"]
const SHOPS = [
	["Hand tools",0,"Plywood, basic drives and steel cutting tools"],
	["3D printer",180,"ABS, net launcher, omni wheels, eggbeater, midcutter disk and clamper"],
	["CNC mill",430,"Aluminum, lithium, twin blade, overhead bar, hammer-saw, shell and ring"],
	["Welding rig",750,"Steel, tracks, both flamethrowers, hydraulic flipper and crusher"],
	["Composite oven",1200,"Carbon fiber, supercapacitor and EMP"]
]
const SLOTS = {"frame":"Chassis frame","base":"Frame material","armor":"Armor plates",
	"power":"Power systems","drive":"Mobility","weapon":"Weapons","tool":"Utilities"}
# Each entry starts with display name, required machine and description.
# Materials: mass, strength, heat resistance, exposed edge color.
const MATERIALS = [
	["Plywood",0,"Light and easy to shape. Vulnerable to fire.",3.5,26,0.63,"bc8250"],
	["ABS plastic",1,"Lighter than plywood with better impact strength.",2.8,37,0.78,"68798c"],
	["Aluminum",2,"Good heat resistance at moderate weight.",5.2,53,1.25,"bac6d0"],
	["Steel",3,"Heavy plating. High strength and heat resistance.",10.0,76,1.65,"778899"],
	["Carbon fiber",4,"Exceptional strength for its weight. Sensitive to heat.",2.4,64,0.95,"303947"]
]
static var options = {
	"frame":[ # width, length, hull, kg
		["Box frame",0,"Balanced platform with a wide stance.",1.0,1.0,47,6],
		["Sprint frame",0,"Narrow and light. Trades hull strength for speed.",0.82,1.07,30,2],
		["Bulwark",0,"Broad, heavy platform with a reinforced core.",1.16,0.93,70,13],
		["Wedge",0,"Low ramp breaks grip and deflects side spinners.",1.06,1.03,51,7],
		["Invertible",0,"Oversized wheels keep driving upside down.",1.0,1.0,43,6],
		["Shell spinner",2,"Includes a spinning dome with all-around strikes.",1.0,1.0,54,9],
		["Ring spinner",2,"Includes an outer rotor and invertible core.",1.0,1.0,44,8],
		["Articulated",0,"Hinged weapon pod follows uneven floor plates.",1.0,1.06,48,7]],
	"base":MATERIALS, "armor":MATERIALS+[["Unarmored",0,"Leave the chassis exposed to save weight.",0,0,0.6,"11161d"]],
	"power":[ # kg, capacity, output
		["NiMH pack",0,"Damage reduces output and usable charge.",4,62,1.0],
		["Lead-acid pack",0,"Heavy, durable and slow to lose output.",9,89,0.93],
		["Li-ion pack",2,"Light and powerful. Can ignite when damaged.",3,84,1.12],
		["Supercapacitor",4,"High output. Damage drains charge rapidly.",3,39,1.42],
		["No source",0,"Empty power bay.",0,0,0.0],
		["Gas engine",0,"High endurance. Hot fuel leaks can ignite.",11,155,1.07]],
	"drive":[ # kg, speed, turn, traction
		["All-terrain wheels",0,"Four treaded tires. Balanced handling.",4,1.0,1.0,1.0],
		["Race slicks",0,"Quick in a straight line. Easier to push.",2,1.18,0.84,0.8],
		["Omni wheels",1,"Fast steering for outmaneuvering an opponent.",3,1.06,1.55,0.93],
		["Tank tracks",3,"Slow, grippy and resistant to flips.",9,0.84,1.13,1.55],
		["No drive",0,"Bare axles. Fit a drive before entering.",0,0,0,1]],
	"weapon":[ # kg, damage, interval, reach beyond hull, knockback
		["Circular saw",0,"Rapid cuts at close range.",4,8.5,0.58,0.64,1.1],
		["Hammer",0,"Slow, crushing impacts with heavy knockback.",7,25,1.85,0.49,5.6],
		["Twin blade",2,"Sweeping strikes with extra reach.",5,16,0.94,0.85,2.7],
		["Flamethrower",3,"Ranged heat attack. Strong against wood.",5,4.0,0.28,2.45,0.25],
		["Empty mount",0,"Fit a weapon before entering.",0,0.0,1.0,0,0],
		["Vertical disk",0,"Deep upward hits launch rivals and tear armor.",7,27,1.55,0.98,4.8],
		["Toothed drum",0,"Wide, fast hits with short, frequent launches.",6,14,0.86,0.54,3.4],
		["Eggbeater",1,"A light, open rotor catches rivals from the sides.",5,18,1.05,0.68,3.9],
		["Undercutter disk",0,"Low strikes damage wheels and wedge lips.",6,17,1.13,0.80,3.5],
		["Midcutter bar",0,"Heavy lateral blows drive rivals toward the rails.",8,24,1.47,0.93,6.9],
		["Overhead bar",2,"A long top bar clears low wedges.",9,28,1.76,1.04,5.7],
		["Shell spinner",2,"Fits a domed chassis. Hits from any direction.",10,36,2.05,0.36,7.2],
		["Ring spinner",2,"Fits an invertible chassis. Hits all around.",8,26,1.48,0.39,6.2],
		["Pneumatic flipper",0,"Rear hinge launches rivals over the rails.",7,12,2.5,0.54,9.4],
		["Hydraulic flipper",3,"Front hinge tips even heavy tracked robots.",10,16,2.3,0.48,7.3],
		["Electric lifter",0,"Four-bar forks tip rivals and shove them back.",5,9,2.1,0.65,5.3],
		["Hammer-saw",2,"An overhead saw cuts roof panels and wiring.",7,23,1.38,0.76,2.1],
		["Axe",0,"A pointed overhead strike pierces top plating.",5,19,1.22,0.63,2.8],
		["Hydraulic crusher",3,"Piercing pincers squeeze and drain batteries.",11,32,2.53,0.49,0.3],
		["Grabber",0,"Seize and carry a rival into the shock rails.",6,10,2.1,0.62,0.2],
		["Clamper",1,"Pin rivals under a powered arm for follow-up fire.",7,13,2.3,0.58,0.1],
		["Midcutter disk",1,"A broad disk strips side armor at chassis height.",7,21,1.32,0.81,4.9]],
	"tool":[ # kg
		["None",0,"Save weight and power.",0],
		["Flipper",0,"Launch and briefly disable nearby rivals.",3],
		["Net launcher",1,"Cut traction by 88% and steering by 72% for 2.7 s.",2],
		["Roll cage",0,"Self-rights after flips. Absorbs 12% of damage.",5],
		["EMP pulse",4,"Stun nearby electronics and drain power.",4],
		["Auxiliary flamethrower",3,"Automatic bursts. Extra heat on held targets.",3]],
	"aim":[["Rush",0,"Charge head-on and keep pressure on."],["Flank",0,"Circle for a side or rear hit."],["Skirmish",0,"Back off while recharging between attacks."]]
}
# Ordered groups double as pages in the parts picker.
const GROUPS = {
	"frame":[["Basic frames",[Frame.BOX,Frame.SPRINT,Frame.BULWARK,Frame.WEDGE]],
		["Specialized",[Frame.INVERTIBLE,Frame.SHELL,Frame.RING,Frame.JOINT]]],
	"weapon":[["Vertical",[Weapon.SAW,Weapon.DISK,Weapon.DRUM,Weapon.EGG]],
		["Horizontal",[Weapon.TWIN,Weapon.UNDER,Weapon.MID,Weapon.PLATTER,Weapon.OVER]],
		["Full body",[Weapon.SHELL,Weapon.RING]],
		["Lifting",[Weapon.AIR,Weapon.HYDRAULIC,Weapon.LIFT]],
		["Overhead",[Weapon.HAMMER,Weapon.HAMMER_SAW,Weapon.AXE]],
		["Control",[Weapon.CRUSH,Weapon.GRAB,Weapon.CLAMP,Weapon.FLAME]]]
}
const TUNE = {"thickness":"Plate thickness","motor":"Drive power","output":"Weapon power","aim":"AI tactics"}
const RIVALS = [
	["Scrapjack",100,"Rookie",{"paint":1,"weapon":1,"drive":1,"frame":1,"tool":0,"output":2,"thickness":1}],
	["Spider",150,"Club",{"paint":4,"weapon":0,"drive":2,"tool":2,"aim":1,"armor":1,"frame":1}],
	["Crosscut",220,"Regional",{"paint":2,"weapon":2,"base":1,"armor":2,"power":2,"tool":1,"output":4}],
	["Kiln",325,"Pro",{"paint":1,"trim":1,"frame":2,"weapon":3,"armor":3,"base":2,"tool":3,"aim":2,"power":2,"drive":3}],
	["Blackout",500,"Elite",{"paint":6,"weapon":2,"armor":4,"base":4,"power":3,"drive":2,"tool":4,"thickness":4,"motor":4,"output":5,"aim":1}],
	["Skidplate",135,"Club",{"frame":Frame.WEDGE,"weapon":Weapon.UNDER,"tool":0,"paint":2}],
	["Switchback",170,"Club",{"frame":Frame.INVERTIBLE,"weapon":Weapon.DRUM,"armor":1,"tool":2,"paint":5}],
	["Catapult",200,"Regional",{"frame":Frame.JOINT,"weapon":Weapon.AIR,"armor":1,"base":1,"tool":0,"paint":7}],
	["Cyclone",280,"Regional",{"frame":Frame.SHELL,"weapon":Weapon.SHELL,"armor":2,"base":2,"tool":0,"paint":3}],
	["Orbit",350,"Pro",{"frame":Frame.RING,"weapon":Weapon.RING,"armor":3,"power":2,"tool":4,"paint":4}],
	["Vice",375,"Pro",{"frame":Frame.BULWARK,"weapon":Weapon.GRAB,"tool":TORCH,"armor":3,"drive":3,"paint":1} ]
]

const EMPTY = {"armor":5, "drive":4, "power":4}
# Peak output in game watts, matching the source catalog above.
const OUTPUT = [3200,2800,5300,7200,0,6500]
const AIR_CAP = 1500
const HYD_CAP = 2000
const AIR_KG = 3.5
const HYD_KG = 5.5
# Main bus, compressed air and hydraulic load at the middle power setting.
const LOAD = [
	[700,0,0],[900,0,0],[1150,0,0],[420,0,0],[0,0,0],
	[1350,0,0],[1050,0,0],[920,0,0],[950,0,0],[1250,0,0],
	[1450,0,0],[1650,0,0],[1450,0,0],[0,1200,0],[0,0,1500],
	[850,0,0],[760,750,0],[650,0,0],[100,0,1750],[680,0,0],[190,850,0],[1100,0,0]
]

static func starter() -> Dictionary:
	var b = DEFAULT.duplicate(true)
	b.look = Livery.legacy()
	return b

static func body_color(b:Dictionary) -> String:
	return b.look.body if b.look.body else COLORS[b.paint]

static func accent_color(b:Dictionary) -> String:
	return b.look.accent if b.look.accent else STRIPES[b.trim]

static func chassis() -> Dictionary:
	var b = starter()
	b.merge(EMPTY,true)
	b.weapons.clear()
	b.sources = 0
	b.utilities.clear()
	b.name = "Prototype"
	return b

static func mount(id:int,x:=0,z:=100,yaw:=0,pitch:=0) -> Dictionary:
	return {"id":id,"x":x,"z":z,"yaw":yaw,"pitch":pitch}

static func integrated(id:int) -> bool:
	return id==Weapon.SHELL or id==Weapon.RING

static func has_weapon(b:Dictionary,ids:Array) -> bool:
	for m in b.weapons:
		if m.id in ids:
			return true
	return false

static func fit(b:Dictionary,key:String,index:int):
	if key=="frame":
		if b.frame==index:
			return
		b.weapons = b.weapons.filter(func(m): return not integrated(m.id))
		if index in BODY:
			b.weapons.push_front(mount(BODY[index],0,0))
	elif key=="power":
		b.sources = 0 if index==EMPTY.power else maxi(1,b.sources)
	b[key] = index

static func add_weapon(b:Dictionary,id:int) -> int:
	if integrated(id):
		fit(b,"frame",BODY.find_key(id))
		return 0
	return add_mount(b,id,b.weapons)

static func add_tool(b:Dictionary,id:int) -> int:
	if id==3:
		b.utilities.append(mount(id,0,0))
		return b.utilities.size()-1
	return add_mount(b,id,b.utilities)

static func add_mount(b:Dictionary,id:int,mounts:Array) -> int:
	var positions = [mount(id),mount(id,-65),mount(id,65),mount(id,0,-100,180),
		mount(id,-100,0,270),mount(id,100,0,90)]
	for candidate in positions:
		if not (b.weapons+b.utilities).any(func(m): return m.x==candidate.x and m.z==candidate.z):
			mounts.append(candidate)
			return mounts.size()-1
	mounts.append(mount(id,0,0))
	return mounts.size()-1

static func remove_weapon(b:Dictionary,index:int):
	if integrated(b.weapons[index].id):
		fit(b,"frame",Frame.BOX)
	else:
		b.weapons.remove_at(index)

static func weapon_name(b:Dictionary) -> String:
	if b.weapons.is_empty():
		return "No weapons"
	var title:String = options.weapon[b.weapons[0].id][0]
	return title if b.weapons.size()==1 else title+"  +%d"%(b.weapons.size()-1)

static func missing(b:Dictionary) -> String:
	if b.power==EMPTY.power or b.sources==0:
		return "power"
	if b.drive==EMPTY.drive:
		return "drive"
	if b.weapons.is_empty():
		return "weapon"
	return "power" if not stats(b).ready else ""

# Only legacy profiles and CPU templates get automatic provisioning.
static func provision(b:Dictionary):
	var s = stats(b)
	b.air = ceili(float(s.air)/AIR_CAP)
	b.hydraulics = ceili(float(s.hydraulics)/HYD_CAP)
	if b.power==EMPTY.power:
		b.sources = 0
		return
	b.sources = 1
	s = stats(b)
	while not s.ready:
		b.sources += 1
		s = stats(b)

static func migrate(saved:Dictionary,machines:Array,wins:=0) -> Dictionary:
	if not saved.has("look"):
		saved = saved.duplicate(true)
		saved.look = Livery.legacy()
	if not saved.has("utilities"):
		var tool = saved.get("tool")
		if not tool is int or tool<0 or tool>=options.tool.size():
			return {}
		saved = saved.duplicate(true)
		saved.erase("tool")
		saved.utilities = legacy_tool(tool)
	if saved.has("weapons"):
		return saved if valid(saved,machines,wins) else {}
	var id = saved.get("weapon")
	var side = saved.get("mount")
	if not id is int or not side is int or side<0 or side>2:
		return {}
	var b = saved.duplicate(true)
	b.erase("weapon")
	b.erase("mount")
	b.weapons = []
	if id!=Weapon.EMPTY_MOUNT:
		b.weapons.append(mount(id,(side-1)*39,0 if integrated(id) else 100))
	b.sources = 0 if b.get("power")==EMPTY.power else 1
	b.air = 0
	b.hydraulics = 0
	if not valid(b,machines,wins):
		return {}
	provision(b)
	return b

static func legacy_tool(id:int) -> Array:
	if id==0:
		return []
	return [mount(id,0,0) if id in [3,4] else mount(id,-65)]

static func rival(i:int) -> Dictionary:
	var b = starter()
	var spec = RIVALS[i][3].duplicate()
	var id = spec.weapon
	spec.erase("weapon")
	b.utilities = legacy_tool(spec.tool)
	spec.erase("tool")
	b.merge(spec,true)
	b.weapons = [mount(id,0,0 if integrated(id) else 100)]
	b.name = RIVALS[i][0]
	if b.name=="Switchback":
		b.weapons.append(mount(Weapon.SAW,0,-100,180))
	if b.name=="Vice":
		b.weapons.append(mount(Weapon.CLAMP,0,50))
	provision(b)
	return b

static func valid(b:Dictionary,machines:Array,wins:=0) -> bool:
	if not Livery.valid(b.get("look"),wins):
		return false
	if typeof(b.get("name"))!=TYPE_STRING or b.name.strip_edges().is_empty():
		return false
	for key in DEFAULT:
		if key in ["name","weapons","utilities"]:
			continue
		var i = b.get(key)
		if typeof(i)!=TYPE_INT or i<0:
			return false
		if key in options:
			if i>=options[key].size() or options[key][i][1] not in machines:
				return false
		elif key=="paint" or key=="trim":
			if i >= (COLORS.size() if key=="paint" else STRIPES.size()):
				return false
		elif key in TUNE and (i<1 or i>5):
			return false
	if not b.get("utilities") is Array or not b.get("weapons") is Array or (b.power==EMPTY.power)!=(b.sources==0):
		return false
	for m in b.utilities:
		if not valid_mount(m,"tool",machines) or m.id==0:
			return false
	var bodies = 0
	for m in b.weapons:
		if not valid_mount(m,"weapon",machines) or m.id==Weapon.EMPTY_MOUNT:
			return false
		if integrated(m.id):
			if BODY.get(b.frame)!=m.id or m!=mount(m.id,0,0):
				return false
			bodies += 1
	return bodies==(1 if b.frame in BODY else 0)

static func valid_mount(m,key:String,machines:Array) -> bool:
	if not m is Dictionary:
		return false
	for field in ["id","x","z","yaw","pitch"]:
		if not m.get(field) is int:
			return false
	if m.id<0 or m.id>=options[key].size() or options[key][m.id][1] not in machines:
		return false
	return absf(m.x)<=100 and absf(m.z)<=100 and m.yaw>=0 and m.yaw<360 and absf(m.pitch)<=45

# Shared by the mesh builder and combat contact calculations.
static func mount_pos(frame:int,m:Dictionary) -> Vector3:
	var pos = Vector3(-m.x*0.0123,0.74,m.z*0.0123)
	if frame==Frame.WEDGE and m.z>40:
		pos.z += 0.22
	if maxf(absf(m.x),absf(m.z))<82 or frame in BODY:
		pos.y = 1.81 if frame==Frame.SHELL else 1.54
	elif absf(m.x)>81 and absf(m.z)<82:
		pos.x *= 1.23
		pos.y = 1.04
	return pos

# Length and drop of the utility fork's support. Interior mounts run
# along the roof to the selected edge before descending to floor level.
static func fork_support(frame:int,m:Dictionary) -> Vector2:
	var pos = mount_pos(frame,m)
	var yaw = deg_to_rad(m.yaw)
	var d = Vector2(-sin(yaw),cos(yaw))
	var p = Vector2(pos.x,pos.z)
	var length = 0.21
	if frame in BODY:
		var along = p.dot(d)
		length += sqrt(maxf(0.0,1.9*1.9-p.length_squared()+along*along))-along
	elif pos.y>=1.5:
		var edge = Vector2(1.52,1.63 if frame==Frame.WEDGE else 1.3)
		var exit_distance = INF
		for i in 2:
			if absf(d[i])>0.0001:
				exit_distance = minf(exit_distance,(signf(d[i])*edge[i]-p[i])/d[i])
		length += maxf(0.0,exit_distance)
	return Vector2(length,pos.y-0.28)

static func demand(id:int,output:int) -> Vector3i:
	var load_spec = LOAD[id]
	var scale = 0.55+0.15*output
	return Vector3i(roundi(load_spec[0]*scale),roundi(load_spec[1]*scale),roundi(load_spec[2]*scale))

static func requirements(id:int,output:int) -> String:
	var watts = demand(id,output)
	var parts = PackedStringArray()
	if watts.x:
		parts.append("%d W main"%watts.x)
	if watts.y:
		parts.append("%d W air"%watts.y)
	if watts.z:
		parts.append("%d W hydraulic"%watts.z)
	return " + ".join(parts)

static func stats(b:Dictionary) -> Dictionary:
	var f = options.frame[b.frame]
	var base = MATERIALS[b.base]
	var a = options.armor[b.armor]
	var p = options.power[b.power]
	var d = options.drive[b.drive]
	var systems:float = p[3]*b.sources+AIR_KG*b.air+HYD_KG*b.hydraulics
	var mass:float = f[6]+base[3]*1.6+a[3]*b.thickness*0.7+systems+d[3]
	var tools = []
	var tool_load = 0
	var cage = false
	for m in b.utilities:
		mass += options.tool[m.id][3]
		tool_load += TOOL_WATTS[m.id]
		cage = cage or m.id==3
		tools.append({"id":m.id,"mount":m,"cool":0.0,"interval":0.77 if m.id==TORCH else 6.0})
	var total = Vector3i.ZERO
	var dps := 0.0
	var arms = []
	for m in b.weapons:
		var w = options.weapon[m.id]
		mass += w[3]
		total += demand(m.id,b.output)
		var hit:float = w[4]*(0.61+0.13*b.output)*(p[5] if LOAD[m.id][0]>0 else 1.0)
		dps += hit/w[5]
		arms.append({"id":m.id,"mount":m,"damage":hit,"interval":w[5],"reach":w[6],"push":w[7],
			"spinning":m.id in VERTICAL or m.id in HORIZONTAL,"cool":0.0,"spin":0.0})
		if arms.back().spinning:
			# Effective rotating mass and radius, with a larger moment for rim-heavy designs.
			var radius:float = {Weapon.DISK:0.71,Weapon.DRUM:0.46,Weapon.EGG:0.46,Weapon.UNDER:1.06,
				Weapon.MID:1.6,Weapon.TWIN:1.14,Weapon.OVER:2.59,Weapon.PLATTER:1.06,
				Weapon.SHELL:1.91,Weapon.RING:1.91}[m.id]*METERS
			var k = 0.74 if integrated(m.id) else (0.23 if m.id in [Weapon.MID,Weapon.OVER,Weapon.TWIN] else 0.34)
			var inertia:float = w[3]*radius*radius*k
			var watts:float = demand(m.id,b.output).x*0.8
			var joules:float = watts*w[5]*0.93
			var hub:float = {Weapon.DISK:0.74,Weapon.DRUM:0.81,Weapon.EGG:0.81,
				Weapon.TWIN:0.62,Weapon.OVER:-1.21}.get(m.id,0.91)
			arms.back().merge({"watts":watts,"inertia":inertia,"radius":radius,
				"hub":hub,"omega":sqrt(2.0*joules/inertia),"capacity":joules})
	var hp = f[5]+base[4]
	var plate_hp = roundi(a[4]*b.thickness*0.95)
	var speed:float = 5.3*d[4]*sqrt(31.0/mass)*(0.64+0.12*b.motor)*sqrt(p[5])
	var drive = ceili(mass*(12+1.55*b.motor*b.motor)*(1.12 if b.drive==3 else 1.0)) if b.drive!=EMPTY.drive else 0
	var auxiliary = 95+tool_load+ceili(total.z*0.3)
	var draw:int = drive+total.x+auxiliary
	var available:int = OUTPUT[b.power]*b.sources
	var ready:bool = draw<=available and total.y<=AIR_CAP*b.air and total.z<=HYD_CAP*b.hydraulics
	var runtime:float = p[4]*b.sources*1000.0/draw
	return {"mass":mass,"hp":hp,"plate_hp":plate_hp,"speed":speed,"turn":d[5]*3.15*sqrt(33.0/mass),
		"grip":d[6]*mass/32.0,"dps":dps,"arms":arms,"tools":tools,"cage":cage,"heat":base[5] if b.armor==EMPTY.armor else a[5],"runtime":runtime,
		"radius":1.86 if b.frame in BODY else 1.35+0.54*(f[3]-1),"width":f[3],"length":f[4],
		"body":b.frame in BODY,"invertible":b.frame in [Frame.INVERTIBLE,Frame.RING],
		"systems":systems,"draw":draw,"available":available,"drive":drive,"auxiliary":auxiliary,
		"weapon_watts":total.x,"air":total.y,"hydraulics":total.z,"ready":ready}
