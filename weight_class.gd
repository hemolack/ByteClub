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

# Original divisions are based on the complete, powered build. A chassis
# over the limit is only available at its original mass in Open.
static var original_classes:Array[int] = []

static func original_class(id:int) -> int:
	if original_classes.is_empty():
		for i in Parts.RIVALS.size():
			var d = of(Parts.rival(i))
			original_classes.append(OPEN if d==OVER else d)
	return original_classes[id]

static func practice_ids(division:int,refits:=false) -> Array[int]:
	var ids:Array[int] = []
	for i in Parts.RIVALS.size():
		if (original_class(i)!=division)==refits:
			ids.append(i)
	ids.sort_custom(func(a,b):return Parts.RIVALS[a][1]<Parts.RIVALS[b][1])
	return ids

# Extra weapons for each named rival. Use real mounts, power and supporting
# equipment so the actual mass, damage, and movement obey the player's rules.
const SECONDARY = [W.AXE,W.SAW,W.MID,W.GRAB,W.DISK,W.UNDER,W.DRUM,W.LIFT,W.SAW,W.PLATTER,W.HAMMER]
const SUPPORT = [W.HAMMER,W.EGG,W.TWIN,W.FLAME,W.OVER,W.DISK,W.SAW,W.AXE,W.UNDER,W.MID,W.GRAB]

# New practice builds gain complementary weapons as they move up a class.
# Keep the original circuit opponents' upgrades stable across saved careers.
static func upgrades(id:int,primary:int) -> Array:
	if id<Parts.ORIGINAL_RIVALS:
		return [SECONDARY[id],SUPPORT[id]]
	if primary in Parts.GRAPPLES:
		return [W.FLAME,W.AXE]
	if primary in Parts.LAUNCHERS:
		return [W.HAMMER_SAW,W.DRUM]
	if primary in Parts.HORIZONTAL:
		return [W.LIFT,W.HAMMER]
	if primary in Parts.OVERHEAD:
		return [W.UNDER,W.EGG]
	if primary==W.FLAME:
		return [W.CLAMP,W.LIFT]
	return [W.AXE,W.MID]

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
		while of(b)>division and b.weapons.size()>1:
			b.weapons.pop_back()
			Parts.provision(b)
		while of(b)>division and b.utilities:
			b.utilities.pop_back()
			Parts.provision(b)
		if of(b)>division and b.output>3:
			# Lower the pump demand before changing the chassis.
			b.output = 3
			Parts.provision(b)
		if of(b)>division:
			Parts.fit(b,"frame",Parts.Frame.BOX)
			Parts.provision(b)
	if of(b)<division:
		# Add one upgrade at a time. This also handles light frames that
		# need more equipment than a bulwark to reach the same bracket.
		b.power = 2
		Parts.provision(b)
		for weapon in upgrades(id,b.weapons[0].id)+[W.SAW,W.DISK]:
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
