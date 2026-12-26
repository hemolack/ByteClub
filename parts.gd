extends RefCounted

# Persisted IDs. Append to the lists to keep previously saved designs valid.
enum Frame { BOX, SPRINT, BULWARK, WEDGE, INVERTIBLE, SHELL, RING, JOINT }
enum Weapon { SAW, HAMMER, TWIN, FLAME, EMPTY_MOUNT, DISK, DRUM, EGG, UNDER, MID,
	OVER, SHELL, RING, AIR, HYDRAULIC, LIFT, HAMMER_SAW, AXE, CRUSH, GRAB, CLAMP, PLATTER }
const Tactics = preload("res://tactics.gd")
const Structure = preload("res://structure.gd")
const Livery = preload("res://livery.gd")
const BODY = {Frame.SHELL:Weapon.SHELL, Frame.RING:Weapon.RING}
const VERTICAL = [Weapon.DISK,Weapon.DRUM,Weapon.EGG]
const HORIZONTAL = [Weapon.TWIN,Weapon.UNDER,Weapon.MID,Weapon.OVER,Weapon.PLATTER,Weapon.SHELL,Weapon.RING]
const LAUNCHERS = [Weapon.AIR,Weapon.HYDRAULIC,Weapon.LIFT]
const OVERHEAD = [Weapon.HAMMER,Weapon.AXE,Weapon.HAMMER_SAW]
const GRAPPLES = [Weapon.CRUSH,Weapon.GRAB,Weapon.CLAMP]
enum Tool { NONE, FLIP, NET, CAGE, EMP, TORCH, RIGHT_ARM, POPPER, JACK }
const TORCH = Tool.TORCH
# Rated loads use the same main / air / hydraulic buses as weapons.
const TOOL_LOAD = [Vector3i.ZERO,Vector3i(240,0,0),Vector3i(120,0,0),Vector3i.ZERO,
	Vector3i(380,0,0),Vector3i(290,0,0),Vector3i(220,0,0),Vector3i(0,900,0),Vector3i(0,0,1000)]
# Stroke time at rated mass, mass in kg and recharge after landing.
const RIGHTERS = {
	Tool.RIGHT_ARM: {"seconds":1.5,"kg":35.0,"reset":4.0},
	Tool.POPPER: {"seconds":0.65,"kg":45.0,"reset":7.0},
	Tool.JACK: {"seconds":1.1,"kg":100.0,"reset":5.0}
}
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
	["CNC mill",430,"Aluminum, lithium, twin blade, overhead bar, hammer-saw, shell, ring and popper"],
	["Welding rig",750,"Steel, tracks, both flamethrowers, hydraulic flipper, crusher and jack"],
	["Composite oven",1200,"Carbon fiber, supercapacitor and EMP"],
	["Programming Workstation",450,"Program your robot with priority rules or a visual flowchart."]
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
		["Roll cage",0,"Passive flip protection. Takes 12% less damage.",5],
		["EMP pulse",4,"Stun nearby electronics and drain power.",4],
		["Auxiliary flamethrower",3,"Automatic bursts. Extra heat on held targets.",3],
		["Electric righting arm",0,"Motorized arm. Best for lighter robots.",3],
		["Pneumatic popper",2,"Fast air burst with a long recharge.",2],
		["Hydraulic jack",3,"High torque for heavy robots.",5]],
	"aim":[["Rush",0,"Charge head-on and keep pressure on."],["Flank",0,"Circle for a side or rear hit."],["Skirmish",0,"Back off while recharging between attacks."]]
}
# Ordered groups double as pages in the parts picker.
const GROUPS = {
	"tool":[["Gadgets",[Tool.FLIP,Tool.NET,Tool.CAGE,Tool.EMP,Tool.TORCH]],
		["Self-righting",[Tool.RIGHT_ARM,Tool.POPPER,Tool.JACK]]],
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
const ORIGINAL_RIVALS = 11
const RIVALS = [
	["Scrapjack",100,"Rookie",{"paint":1,"weapon":1,"drive":1,"frame":1,"tool":0,"output":2,"thickness":1}],
	["Spider",150,"Club",{"paint":4,"weapon":0,"drive":2,"tool":2,"aim":1,"armor":1,"frame":1}],
	["Crosscut",220,"Regional",{"paint":2,"weapon":2,"base":1,"armor":2,"power":2,"tool":1,"output":4}],
	["Kiln",325,"Pro",{"paint":1,"trim":1,"frame":2,"weapon":3,"armor":3,"base":2,"tool":3,"aim":2,"power":2,"drive":3}],
	["Blackout",500,"Elite",{"paint":6,"weapon":2,"armor":4,"base":4,"power":3,"drive":2,"tool":4,"thickness":4,"motor":4,"output":5,"aim":1}],
	["Skidplate",135,"Club",{"frame":Frame.WEDGE,"weapon":Weapon.UNDER,"tool":0,"paint":2}],
	["Switchback",170,"Club",{"frame":Frame.INVERTIBLE,"weapon":[[Weapon.DRUM],[Weapon.SAW,0,-100,180]],"armor":1,"tool":2,"paint":5}],
	["Catapult",200,"Regional",{"frame":Frame.JOINT,"weapon":Weapon.AIR,"armor":1,"base":1,"tool":0,"paint":7}],
	["Cyclone",280,"Regional",{"frame":Frame.SHELL,"weapon":Weapon.SHELL,"armor":2,"base":2,"tool":0,"paint":3}],
	["Orbit",350,"Pro",{"frame":Frame.RING,"weapon":Weapon.RING,"armor":3,"power":2,"tool":4,"paint":4}],
	["Vice",375,"Pro",{"frame":Frame.BULWARK,"weapon":[[Weapon.GRAB],[Weapon.CLAMP,0,50]],"tool":TORCH,"armor":3,"drive":3,"paint":1}],

	# New practice builds. A single ID uses the default position. Each grouped
	# mount supplies [id, x, z, yaw, pitch] with trailing defaults from mount().
	# Light
	["Peapod",110,"Rookie",{"frame":Frame.SPRINT,"weapon":Weapon.EGG,"tool":Tool.NONE,"armor":1,"power":0,"aim":2,"output":2,"paint":5,"trim":1}],
	["Jackknife",160,"Club",{"frame":Frame.WEDGE,"weapon":Weapon.LIFT,"tool":Tool.TORCH,"base":1,"armor":1,"drive":1,"paint":0,"trim":1}],
	["Hatchet",185,"Club",{"frame":Frame.JOINT,"weapon":Weapon.AXE,"tool":Tool.NET,"base":4,"armor":2,"drive":2,"power":2,"aim":1,"paint":6,"trim":2}],
	["Gyro",245,"Regional",{"frame":Frame.INVERTIBLE,"weapon":Weapon.DISK,"tool":Tool.FLIP,"armor":4,"base":4,"drive":1,"power":2,"motor":4,"paint":3,"trim":3}],
	# Middle
	["Bouncer",130,"Rookie",{"frame":Frame.BOX,"weapon":Weapon.MID,"tool":Tool.RIGHT_ARM,"armor":1,"thickness":3,"motor":2,"paint":2,"trim":1}],
	["Overhang",155,"Club",{"frame":Frame.SPRINT,"weapon":Weapon.OVER,"tool":Tool.NET,"armor":2,"base":2,"aim":1,"paint":7,"trim":3}],
	["Mantis",190,"Club",{"frame":Frame.JOINT,"weapon":Weapon.HAMMER_SAW,"tool":Tool.CAGE,"armor":2,"power":2,"drive":2,"aim":2,"paint":5,"trim":2}],
	["Sidewinder",210,"Regional",{"frame":Frame.INVERTIBLE,"weapon":[[Weapon.PLATTER,100,0,90],[Weapon.SAW,-100,0,270]],"tool":Tool.EMP,"armor":1,"power":2,"drive":2,"aim":1,"paint":6,"trim":3}],
	["Scald",255,"Regional",{"frame":Frame.BOX,"weapon":Weapon.CLAMP,"tool":[[Tool.TORCH,-74,96,15],[Tool.NET,74,96,345]],"armor":2,"base":2,"power":2,"output":4,"paint":1,"trim":1}],
	["Springheel",285,"Regional",{"frame":Frame.WEDGE,"weapon":Weapon.HYDRAULIC,"tool":Tool.NET,"armor":4,"base":4,"power":2,"drive":0,"motor":4,"paint":4,"trim":4}],
	["Ripcord",360,"Pro",{"frame":Frame.BULWARK,"weapon":[[Weapon.DRUM],[Weapon.AXE,0,-100,180]],"tool":Tool.FLIP,"armor":4,"base":1,"power":2,"aim":1,"paint":0,"trim":2}],
	# Cruiser
	["Tow Truck",140,"Rookie",{"frame":Frame.BULWARK,"weapon":Weapon.LIFT,"tool":Tool.CAGE,"base":2,"armor":2,"power":1,"drive":3,"motor":2,"paint":0,"trim":0}],
	["Cold Snap",200,"Club",{"frame":Frame.BOX,"weapon":Weapon.CRUSH,"tool":Tool.EMP,"armor":2,"power":2,"drive":3,"thickness":3,"paint":4,"trim":3}],
	["Kickback",235,"Regional",{"frame":Frame.WEDGE,"weapon":[[Weapon.AIR],[Weapon.UNDER,0,-100,180]],"tool":Tool.POPPER,"armor":2,"power":5,"drive":0,"aim":2,"paint":3,"trim":2}],
	["Crossfire",270,"Regional",{"frame":Frame.INVERTIBLE,"weapon":[[Weapon.FLAME,-74,100,15],[Weapon.FLAME,74,100,345]],"tool":[[Tool.FLIP,0,100],[Tool.NET,0,-100,180]],"base":2,"armor":2,"power":5,"aim":2,"paint":1,"trim":0}],
	["Flywheel",300,"Regional",{"frame":Frame.RING,"weapon":Weapon.RING,"tool":Tool.NONE,"armor":3,"power":5,"thickness":3,"drive":1,"aim":1,"paint":2,"trim":4}],
	["Sundial",345,"Pro",{"frame":Frame.SHELL,"weapon":Weapon.SHELL,"tool":Tool.EMP,"armor":2,"base":2,"power":2,"drive":3,"thickness":4,"motor":4,"paint":7,"trim":1}],
	["Tripwire",390,"Pro",{"frame":Frame.JOINT,"weapon":[[Weapon.EGG],[Weapon.HAMMER,0,45]],"tool":[[Tool.NET,76,100,345],[Tool.TORCH,-76,100,15]],"armor":3,"base":2,"power":2,"drive":2,"aim":1,"paint":5,"trim":3}],
	["Split End",465,"Elite",{"frame":Frame.SPRINT,"weapon":[[Weapon.DISK,-62,100],[Weapon.DISK,62,100]],"tool":Tool.CAGE,"base":2,"armor":3,"power":2,"output":5,"thickness":3,"motor":4,"paint":6,"trim":1}],
	# Heavy
	["Roadblock",165,"Rookie",{"frame":Frame.BULWARK,"weapon":Weapon.HAMMER,"tool":Tool.CAGE,"armor":3,"base":2,"power":1,"drive":3,"thickness":3,"motor":2,"paint":2,"trim":2}],
	["Tugboat",210,"Club",{"frame":Frame.WEDGE,"weapon":Weapon.GRAB,"tool":[[Tool.FLIP,-70,100],[Tool.CAGE,0,0]],"armor":3,"base":3,"power":5,"drive":3,"thickness":3,"paint":4,"trim":2}],
	["Sawtooth",245,"Regional",{"frame":Frame.JOINT,"weapon":[[Weapon.SAW,-66,100],[Weapon.SAW,66,100]],"tool":Tool.NET,"armor":3,"base":3,"power":5,"drive":0,"thickness":4,"aim":1,"paint":1,"trim":3}],
	["Bedrock",280,"Regional",{"frame":Frame.BOX,"weapon":Weapon.HYDRAULIC,"tool":Tool.JACK,"armor":3,"base":2,"power":5,"drive":3,"thickness":3,"paint":3,"trim":0}],
	["Backdraft",315,"Pro",{"frame":Frame.INVERTIBLE,"weapon":[[Weapon.MID],[Weapon.FLAME,0,-100,180]],"tool":Tool.EMP,"armor":3,"base":3,"power":5,"thickness":4,"aim":2,"paint":6,"trim":2}],
	["Night Shift",335,"Pro",{"frame":Frame.SHELL,"weapon":Weapon.SHELL,"tool":Tool.NONE,"armor":3,"base":3,"power":5,"drive":3,"thickness":4,"paint":6,"trim":4}],
	["Turnstile",360,"Pro",{"frame":Frame.RING,"weapon":Weapon.RING,"tool":Tool.EMP,"armor":3,"base":3,"power":2,"thickness":5,"drive":0,"motor":4,"paint":5,"trim":0}],
	["Deadbolt",400,"Pro",{"frame":Frame.BULWARK,"weapon":Weapon.CRUSH,"tool":[[Tool.TORCH,76,100,345],[Tool.CAGE,0,0]],"armor":3,"base":2,"power":5,"drive":3,"thickness":3,"paint":7,"trim":2}],
	["High Noon",455,"Elite",{"frame":Frame.WEDGE,"weapon":[[Weapon.OVER,0,20],[Weapon.LIFT]],"tool":Tool.NET,"armor":3,"base":3,"power":2,"drive":2,"thickness":5,"output":4,"aim":1,"paint":0,"trim":3}],
	["Iron Choir",495,"Elite",{"frame":Frame.JOINT,"weapon":[[Weapon.DRUM],[Weapon.HAMMER_SAW,0,45],[Weapon.AXE,0,-100,180]],"tool":Tool.CAGE,"armor":3,"base":2,"power":2,"drive":3,"thickness":4,"output":4,"paint":4,"trim":1}],
	# Open originals exceed 100 kg. Only their legal refits enter capped classes.
	["Freight Train",300,"Regional",{"frame":Frame.BULWARK,"weapon":[[Weapon.HYDRAULIC],[Weapon.HAMMER,0,45]],"tool":Tool.CAGE,"armor":3,"base":3,"power":5,"drive":3,"thickness":5,"paint":3,"trim":1}],
	["Coal Fire",365,"Pro",{"frame":Frame.BOX,"weapon":[[Weapon.GRAB],[Weapon.FLAME,-80,90,15],[Weapon.FLAME,80,90,345]],"tool":[[Tool.NET,0,-100,180],[Tool.CAGE,0,0],[Tool.FLIP,70,-100,180]],"armor":3,"base":3,"power":5,"drive":3,"thickness":5,"aim":2,"paint":1,"trim":2}],
	["Aftershock",420,"Pro",{"frame":Frame.WEDGE,"weapon":[[Weapon.DISK],[Weapon.AIR,0,-100,180],[Weapon.AXE,-100,0,270]],"tool":Tool.EMP,"armor":3,"base":3,"power":5,"drive":3,"thickness":5,"output":4,"paint":5,"trim":4}],
	["Four Corners",500,"Elite",{"frame":Frame.INVERTIBLE,"weapon":[[Weapon.MID],[Weapon.DRUM,0,-100,180],[Weapon.SAW,100,0,90],[Weapon.SAW,-100,0,270]],"tool":Tool.EMP,"armor":3,"base":3,"power":5,"drive":0,"thickness":5,"aim":1,"paint":7,"trim":3}],
	["Scrap Press",550,"Elite",{"frame":Frame.JOINT,"weapon":[[Weapon.CRUSH],[Weapon.HAMMER_SAW,0,50],[Weapon.UNDER,0,-100,180]],"tool":[[Tool.TORCH,-75,95,15],[Tool.CAGE,0,0]],"armor":3,"base":3,"power":5,"drive":3,"thickness":5,"output":5,"paint":6,"trim":0}]
]

const EMPTY = {"armor":5, "drive":Structure.EMPTY_DRIVE, "power":4}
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
		b.erase("custom")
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
	if id in RIGHTERS:
		for x in [50,-50,0,75,-75]:
			if not (b.weapons+b.utilities).any(func(m): return m.x==x and m.z==0):
				b.utilities.append(mount(id,x,0))
				return b.utilities.size()-1
	if id==Tool.CAGE:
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
	if b.has("custom") and Structure.clearance(b)!="":
		return "frame"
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

static func migrate(saved:Dictionary,machines:Array,wins:=0,progress:Dictionary={}) -> Dictionary:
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
		return saved if valid(saved,machines,wins,progress) else {}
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
	if not valid(b,machines,wins,progress):
		return {}
	provision(b)
	return b

static func legacy_tool(id:int) -> Array:
	if id==0:
		return []
	if id in RIGHTERS:
		return [mount(id,50,0)]
	return [mount(id,0,0) if id in [3,4] else mount(id,-65)]

static func rival(i:int) -> Dictionary:
	var b = starter()
	var spec = RIVALS[i][3].duplicate()
	var weapons = spec.weapon
	var tools = spec.tool
	spec.erase("weapon")
	spec.erase("tool")
	b.merge(spec,true)
	b.name = RIVALS[i][0]
	if weapons is Array:
		b.weapons = weapons.map(func(row):return mount.callv(row))
	else:
		b.weapons = [mount(weapons,0,0 if integrated(weapons) else 100)]
	b.utilities = tools.map(func(row):return mount.callv(row)) if tools is Array else legacy_tool(tools)
	if i>=ORIGINAL_RIVALS:
		b.look.decals[0].number = i+1
		b.look.finish = i%2
	provision(b)
	return b

static func valid(b:Dictionary,machines:Array,wins:=0,progress:Dictionary={},check_unlocks:=true) -> bool:
	if b.has("tactics") and (Tactics.WORKSTATION not in machines or Tactics.decode(b.tactics).is_empty()):
		return false
	if not Livery.valid(b.get("look"),wins,progress,check_unlocks):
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
	if b.has("custom"):
		if b.frame!=0 or Structure.decode(b.custom).is_empty():
			return false
		for pair in b.custom.skins:
			if pair[0]>=0 and pair[0] not in machines:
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
static func fork_support(frame:int,m:Dictionary,b:Dictionary={}) -> Vector2:
	var pos = mount_pos(frame,m) if b.is_empty() else position(b,m)
	var yaw = deg_to_rad(m.yaw)
	var d = Vector2(-sin(yaw),cos(yaw))
	var p = Vector2(pos.x,pos.z)
	var length = 0.21
	if b.has("custom"):
		while length<4 and Structure.inside(b.custom,(p+d*length)/Structure.STEP):
			length += 0.1
	elif frame in BODY:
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
	return load_text(demand(id,output))

# A heavier chassis takes more work to roll past its balance point.
static func righting_time(id:int,mass:float) -> float:
	var spec = RIGHTERS[id]
	return spec.seconds*maxf(0.8,0.5+0.5*mass/spec.kg)

static func tool_rating(id:int) -> String:
	return "%d kg   /   %s"%[options.tool[id][3],load_text(TOOL_LOAD[id])]

static func load_text(watts:Vector3i) -> String:
	if watts==Vector3i.ZERO:
		return "Passive"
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
	var total = Vector3i.ZERO
	var cage = false
	for m in b.utilities:
		mass += options.tool[m.id][3]
		total += TOOL_LOAD[m.id]
		cage = cage or m.id==Tool.CAGE
		var interval = 0.77 if m.id==TORCH else 6.0
		if m.id in RIGHTERS:
			interval = RIGHTERS[m.id].reset
		tools.append({"id":m.id,"mount":m,"cool":0.0,"interval":interval,"load_watts":TOOL_LOAD[m.id]})
	var tool_load = total.x
	total.x = 0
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
	var design = {}
	if b.has("custom"):
		design = Structure.analyze(b,options)
		mass = design.mass
		hp = design.hp
		plate_hp = (design.skins[0].hp+design.skins[1].hp)*0.5
		tool_load += design.watts
	mass += Tactics.KG[Tactics.tier(b)]
	tool_load += Tactics.WATTS[Tactics.tier(b)]
	var speed:float = 5.3*d[4]*sqrt(31.0/mass)*(0.64+0.12*b.motor)*sqrt(p[5])
	var drive = ceili(mass*(12+1.55*b.motor*b.motor)*(1.12 if b.drive==3 else 1.0)) if b.drive!=EMPTY.drive else 0
	var auxiliary = 95+tool_load+ceili(total.z*0.3)
	var draw:int = drive+total.x+auxiliary
	var available:int = OUTPUT[b.power]*b.sources
	var ready:bool = draw<=available and total.y<=AIR_CAP*b.air and total.z<=HYD_CAP*b.hydraulics
	var runtime:float = p[4]*b.sources*1000.0/draw
	var result = {"mass":mass,"hp":hp,"plate_hp":plate_hp,"speed":speed,"turn":d[5]*3.15*sqrt(33.0/mass),
		"grip":d[6]*mass/32.0,"dps":dps,"arms":arms,"tools":tools,"cage":cage,"heat":base[5] if b.armor==EMPTY.armor else a[5],"runtime":runtime,
		"radius":1.86 if b.frame in BODY else 1.35+0.54*(f[3]-1),"width":f[3],"length":f[4],
		"body":b.frame in BODY,"invertible":b.frame in [Frame.INVERTIBLE,Frame.RING],
		"systems":systems,"draw":draw,"available":available,"drive":drive,"auxiliary":auxiliary,
		"weapon_watts":total.x,"air":total.y,"hydraulics":total.z,"ready":ready}

	if not design.is_empty():
		result.design = design
		result.grip *= design.balance
		result.turn *= clampf(sqrt(1.34/design.yaw)*design.balance,0.55,1.25)
		result.radius = sqrt(design.area/PI)*Structure.STEP
	return result

static func frame_name(b:Dictionary) -> String:
	return b.custom.name if b.has("custom") else options.frame[b.frame][0]

# Standalone chassis have no robot loadout. Slots belong to the robot or
# its complete blueprint, even when the frame came from an older design.
static func frame_draft(doc:Dictionary={}) -> Dictionary:
	if doc.is_empty():
		return {"custom":Structure.blank(),"base":0,"armor":0,"thickness":2}
	var shape = doc.shape.duplicate(true)
	shape.slots = []
	return {"custom":shape,"base":doc.base,"armor":doc.armor,"thickness":doc.thickness}

static func design_of(b:Dictionary) -> Dictionary:
	var shape = b.custom.duplicate(true)
	shape.slots = []
	return {"format":"robot_fighters_chassis_1","shape":shape,
		"base":b.base,"armor":b.armor,"thickness":b.thickness}

static func required_machine(doc:Dictionary,machines:Array) -> String:
	for id in [doc.base,doc.armor,doc.shape.skins[0][0],doc.shape.skins[1][0]]:
		if id>=0 and id<MATERIALS.size() and MATERIALS[id][1] not in machines:
			return SHOPS[MATERIALS[id][1]][0]
	return ""

static func read_design(raw) -> Dictionary:
	if not raw is Dictionary or raw.get("format")!="robot_fighters_chassis_1":
		return {}
	if not Structure.integer(raw.get("base"),0,4) or not Structure.integer(raw.get("armor"),0,5) or not Structure.integer(raw.get("thickness"),1,5):
		return {}
	var shape = Structure.decode(raw.get("shape"))
	if shape.is_empty():
		return {}
	shape.slots = []
	return {"format":raw.format,"shape":shape,"base":int(raw.base),"armor":int(raw.armor),"thickness":int(raw.thickness)}

static func apply_design(b:Dictionary,doc:Dictionary):
	fit(b,"frame",0)
	b.merge(frame_draft(doc),true)

static func position(b:Dictionary,m:Dictionary) -> Vector3:
	if not b.has("custom"):
		return mount_pos(b.frame,m)
	var q = Structure.mount(m)
	return Vector3(q.x*Structure.STEP,Structure.top(b.custom,q.y)+0.12,q.y*Structure.STEP)
