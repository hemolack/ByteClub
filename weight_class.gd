extends RefCounted

const Parts = preload("res://parts.gd")
const W = Parts.Weapon

enum { LIGHT, MIDDLE, CRUISER, HEAVY, OPEN, OVER }
const LIMITS = [35,50,70,100]
const NAMES = ["Light","Middle","Cruiser","Heavy","Open","Over limit"]

static func for_mass(kg:float) -> int:
	# The parts catalog uses fractional kilograms. Compare whole grams so
	# floating point noise cannot move an exact-limit build up one class.
	var grams = roundi(kg*1000.0)
	for i in LIMITS.size():
		if grams<=LIMITS[i]*1000:
			return i
	return OVER

static func of(build:Dictionary,open:=false) -> int:
	return OPEN if open else for_mass(Parts.stats(build).mass)

static func description(index:int) -> String:
	if index==OPEN:
		return "Open  /  Any weight"
	if index==OVER:
		return "Over 100 kg"
	return "%s  /  %d kg max"%[NAMES[index],LIMITS[index]]

# Extra weapons for each named rival. Use real mounts, power and supporting
# equipment so the actual mass, damage, and movement obey the player's rules.
const SECONDARY = [W.AXE,W.SAW,W.MID,W.GRAB,W.DISK,W.UNDER,W.DRUM,W.LIFT,W.SAW,W.PLATTER,W.HAMMER]
const SUPPORT = [W.HAMMER,W.EGG,W.TWIN,W.FLAME,W.OVER,W.DISK,W.SAW,W.AXE,W.UNDER,W.MID,W.GRAB]

static func fit_rival(b:Dictionary,id:int,division:int) -> Dictionary:
	if division==OPEN or division==of(b):
		return b
	if division==OVER:
		return {}
	# Reduce weight in stages while preserving the primary weapon.
	if of(b)>division:
		b.power = 2
		b.drive = 1
		if b.base==3:
			b.base = 4
		Parts.provision(b)
		while of(b)>division and b.thickness>1:
			b.thickness -= 1
			Parts.provision(b)
		if of(b)>division:
			b.armor = 1
			b.base = 4
			Parts.provision(b)
		if of(b)>division and b.weapons.size()>1:
			b.weapons.resize(1)
			Parts.provision(b)
		if of(b)>division and b.utilities:
			b.utilities.clear()
			Parts.provision(b)
		if of(b)>division:
			Parts.fit(b,"frame",Parts.Frame.BOX)
			Parts.provision(b)
	if of(b)<division:
		# Add one upgrade at a time. This also handles light frames that
		# need more equipment than a bulwark to reach the same bracket.
		b.power = 2
		Parts.provision(b)
		for weapon in [SECONDARY[id],SUPPORT[id],W.SAW,W.DISK]:
			if of(b)>=division:
				break
			Parts.add_weapon(b,weapon)
			Parts.provision(b)
			if of(b)<division and b.thickness<5:
				b.thickness += 1
				Parts.provision(b)
			if of(b)<division and b.armor!=3:
				b.armor = 2 if b.armor!=2 else 3
				Parts.provision(b)
		if of(b)<division:
			Parts.add_tool(b,3)
			Parts.provision(b)
	assert(of(b)==division,"Invalid class for "+b.name)
	return b
