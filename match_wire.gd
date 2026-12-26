extends RefCounted

const Parts = preload("res://parts.gd")
const Match = preload("res://match.gd")
const Components = preload("res://components.gd")
const MAX_PACKET = 32768
const INTERVAL = 6
const REASONS = ["","Knockout","Ring-out","Drive destroyed","Frame collapsed",
	"Unable to self-right","Power system destroyed","Battery depleted","Out of fuel",
	"Time limit / hull remaining"]

# JSON has no integer type. Reconstruct only the small, known blueprint schema.
# Never deserialize objects, resource paths, computed stats or remote profiles.
static func number(v,lo:float,hi:float) -> bool:
	return (v is float or v is int) and is_finite(v) and v>=lo and v<=hi

static func integer(v,lo:int,hi:int) -> bool:
	return number(v,lo,hi) and int(v)==v

static func fields(data,template:Dictionary) -> Dictionary:
	var result = {}
	if not data is Dictionary:
		return {}
	for key in template:
		var value = data.get(key)
		if template[key] is int:
			if not integer(value,-360,360):
				return {}
			result[key] = int(value)
		elif template[key] is String:
			if not value is String or value.length()>32 or value!=value.strip_escapes():
				return {}
			result[key] = value
	return result

static func blueprint(data) -> Dictionary:
	var b = fields(data,Parts.DEFAULT)
	if b.is_empty() or b.name.length()>15 or b.sources>32 or b.air>32 or b.hydraulics>32:
		return {}
	for key in ["weapons","utilities"]:
		var mounts = data.get(key)
		if not mounts is Array or mounts.size()>32:
			return {}
		b[key] = []
		for m in mounts:
			var mount = fields(m,Parts.mount(0))
			if mount.is_empty():
				return {}
			b[key].append(mount)
	if data.has("tactics"):
		b.tactics = Parts.Tactics.decode(data.tactics)
		if b.tactics.is_empty():
			return {}
	if data.has("custom"):
		b.custom = Parts.Structure.decode(data.custom)
		if b.custom.is_empty():
			return {}
	b.look = fields(data.get("look"),Parts.Livery.DEFAULT)
	if b.look.is_empty() or not data.look.get("decals") is Array or data.look.decals.size()>64:
		return {}
	b.look.decals = []
	for d in data.look.decals:
		var decal = fields(d,Parts.Livery.sticker(0))
		if decal.is_empty():
			return {}
		b.look.decals.append(decal)
	# A peer supplies artwork IDs, never its private achievement history.
	if not Parts.valid(b,range(Parts.SHOPS.size()),0,{},false) or not Parts.missing(b).is_empty():
		return {}
	return b

# Both clients step the same fixed-clock fight. The owner confirms six ticks
# at a time, including the actual damage and motion at the end of the block.
const VECTORS = ["pos","velocity","pitch_roll","rock_rate"]
const VALUES = ["angle","yaw_rate","height","vz","flip","phase","turn_progress","heat",
	"hp","battery","hit","held","stun","slip","down","net","fire","rail","cutter","thermal_recovery","mass","righting","right_tool"]
const FLAGS = ["inverted","turn_over","grabbing"]

static func snapshot(sim) -> Dictionary:
	var bots = []
	for b in sim.bots:
		var row = []
		for key in VECTORS:
			row.append(b[key].x)
			row.append(b[key].y)
		for key in VALUES:
			row.append(b[key])
		for key in FLAGS:
			row.append(int(b[key]))
		for part in b.components:
			row.append(part.hp)
		for arm in b.arms:
			row.append(arm.spin)
			row.append(arm.cool)
		for tool in b.tools:
			row.append(tool.cool)
		for pack in b.packs:
			row.append(pack.burn)
			row.append(int(pack.ignited))
		for joint in b.joints:
			row.append(joint.angle)
			row.append(joint.cool)
		bots.append(row)
	return {"tick":roundi(sim.time/Match.DT),"bots":bots,"result":sim.result,"reason":sim.reason}

static func valid_frame(frame,previous:int) -> bool:
	if not frame is Dictionary or not integer(frame.get("tick"),previous+1,previous+INTERVAL):
		return false
	if not integer(frame.get("result"),-1,2) or not frame.get("reason") in REASONS:
		return false
	if (frame.result==-1)!=(frame.reason=="") or (frame.result==-1 and frame.tick!=previous+INTERVAL):
		return false
	if frame.tick>ceili(Match.LIMIT/Match.DT)+1 or not frame.get("bots") is Array or frame.bots.size()!=2:
		return false
	for row in frame.bots:
		if not row is Array or row.size()>512:
			return false
		for v in row:
			if not number(v,-100000,100000):
				return false
	return true

static func correct(b:Dictionary,row:Array) -> bool:
	var count = VECTORS.size()*2+VALUES.size()+FLAGS.size()+b.components.size()
	count += b.joints.size()*2+b.arms.size()*2+b.tools.size()+b.packs.size()*2
	if row.size()!=count:
		return false
	# Check the whole row before mutating anything displayed by diagnostics.
	var offset = VECTORS.size()*2
	var hp = row[offset+VALUES.find("hp")]
	var battery = row[offset+VALUES.find("battery")]
	if hp<0 or hp>b.s.hp or battery<0 or battery>b.s.runtime+0.01:
		return false
	if row[offset+VALUES.find("mass")]<1 or row[offset+VALUES.find("height")]<0:
		return false
	if row[offset+VALUES.find("flip")]>0 and row[offset+VALUES.find("phase")]<=0:
		return false
	var active = row[offset+VALUES.find("right_tool")]
	var stroke = row[offset+VALUES.find("righting")]
	if not integer(active,-1,b.tools.size()-1) or not number(stroke,0,1):
		return false
	if active>=0 and b.tools[int(active)].id not in Parts.RIGHTERS:
		return false
	if (active<0)!=(stroke==0):
		return false
	offset += VALUES.size()
	for key in FLAGS:
		if row[offset]!=0 and row[offset]!=1:
			return false
		offset += 1
	for part in b.components:
		if row[offset]<0 or row[offset]>part.max_hp+1e-9:
			return false
		offset += 1
	var i = 0
	for key in VECTORS:
		b[key] = Vector2(row[i],row[i+1])
		i += 2
	for key in VALUES:
		b[key] = int(row[i]) if key=="right_tool" else float(row[i])
		i += 1
	for key in FLAGS:
		b[key] = bool(row[i])
		i += 1
	var changed = false
	for part in b.components:
		changed = changed or absf(part.hp-row[i])>1e-9 or (part.hp>0)!=(row[i]>0)
		part.hp = float(row[i])
		i += 1
	for arm in b.arms:
		arm.spin = clampf(row[i],0,1)
		arm.cool = maxf(0,row[i+1])
		i += 2
	for tool in b.tools:
		tool.cool = maxf(0,row[i])
		i += 1
	for pack in b.packs:
		pack.burn = maxf(0,row[i])
		pack.ignited = bool(row[i+1])
		i += 2
	for joint in b.joints:
		joint.angle = clampf(row[i],-joint.limit,joint.limit)
		joint.cool = clampf(row[i+1],0,4)
		i += 2
	if changed:
		b.damage_revision += 1
		b.lost = b.wheels.filter(func(w): return w.hp<=0).size()
		b.plates = b.panels.filter(func(p): return p.hp<=0).size()
		Components.update_drive(b)
		# The host already accounted for charge lost during component damage.
		b.storage = 0.0
		Components.refresh(b)
	return true
