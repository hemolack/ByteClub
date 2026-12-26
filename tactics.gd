extends RefCounted

# Programs are bounded data. Neither save files nor peers supply executable code.
const WORKSTATION = 5
const BASIC = 1
const ADVANCED = 2
const MAX_RULES = 6
const MAX_NODES = 16
const KG = [0.0,0.5,1.2]
const WATTS = [0,45,110]
const TITLES = ["Stock AI","Priority module","Advanced module"]
enum { DANGER, BEHIND, SPIN, READY, EXPOSED, DOWN, BATTERY, HULL, ENEMY_HP, RANGE, HOT, PIN, NEAR_WALL, CLOSING, DAMAGED_DRIVE }
const CONDITIONS = ["Hazard nearby","Enemy behind","Spinner below","Weapon ready","Enemy armor breached",
	"Enemy overturned","Battery below","Hull below","Enemy hull below","Enemy closer than","Overheating",
	"Enemy pinned","Near wall","Enemy closing","Drive damaged"]
enum { PURSUE, EVADE, FACE, BACK_OFF, KEEP_RANGE, FLANK, WEAK_SIDE, CHARGE, PUSH, INTERCEPT, WAIT, STOCK }
const ACTIONS = ["Pursue","Evade hazard","Face target","Retreat","Keep distance","Flank","Attack weak side",
	"Full attack","Push to hazard","Intercept","Hold position","Use stock AI"]
const TARGETS = ["Nearest","Weakest hull","Strongest hull","Most exposed"]
const PRESETS = ["Balanced","Berserker","Matador","Opportunist","Ringmaster","Surgeon"]
const ACTION = -1

static func unit(c:int) -> String:
	if c in [DANGER,RANGE,NEAR_WALL]:
		return "m"
	return "%" if c in [SPIN,BATTERY,HULL,ENEMY_HP] else ""

static func default_value(c:int) -> int:
	if c in [DANGER,NEAR_WALL]:
		return 1
	if c==RANGE:
		return 3
	return 75 if c==SPIN else 30

static func caption(c:int,v:int) -> String:
	return CONDITIONS[c]+(" %d%s"%[v,unit(c)] if unit(c) else "")

# Rule = condition, threshold, action, enabled. The fallback always runs last.
static func preset(id:=0) -> Dictionary:
	var rows = [[DANGER,1,EVADE,1],[BEHIND,30,FACE,1],[SPIN,75,KEEP_RANGE,1],[EXPOSED,30,WEAK_SIDE,1]]
	var fallback = PURSUE
	var target = 0
	match id:
		1:
			rows = [[BATTERY,20,CHARGE,1],[BEHIND,30,FACE,1]]
			fallback = CHARGE
		2:
			rows = [[DANGER,1,EVADE,1],[CLOSING,30,FLANK,1],[READY,30,INTERCEPT,1]]
			fallback = KEEP_RANGE
		3:
			rows = [[DANGER,1,EVADE,1],[ENEMY_HP,45,CHARGE,1],[HULL,35,BACK_OFF,1]]
			target = 1
			fallback = KEEP_RANGE
		4:
			rows = [[PIN,30,PUSH,1],[DANGER,1,EVADE,1],[RANGE,3,PUSH,1]]
			fallback = INTERCEPT
		5:
			rows = [[DANGER,1,EVADE,1],[EXPOSED,30,WEAK_SIDE,1],[SPIN,75,KEEP_RANGE,1]]
			target = 3
			fallback = FLANK
	return {"tier":BASIC,"target":target,"rules":rows,"fallback":fallback,"nodes":[]}

# Node = condition (-1 for action), threshold or action, yes, no, canvas x, y.
# Index 0 is the entry. Endpoints use -1 for unconnected ports during editing.
static func upgrade(p:Dictionary):
	var nodes = []
	for r in p.rules:
		if r[3]:
			var n = nodes.size()
			nodes.append([r[0],r[1],n+1,n+2,80,30+n*60])
			nodes.append([ACTION,r[2],-1,-1,495,30+n*60])
	nodes.append([ACTION,p.fallback,-1,-1,80,30+nodes.size()*60])
	p.nodes = nodes
	p.tier = ADVANCED

static func bounded(v,lo:int,hi:int) -> bool:
	return (v is int or v is float) and is_finite(v) and v>=lo and v<=hi and int(v)==v

static func valid_test(c:int,v:int) -> bool:
	return c>=0 and c<CONDITIONS.size() and v>=1 and v<=(12 if unit(c)=="m" else 100)

static func visit(nodes:Array,i:int,state:Array) -> String:
	if state[i]==1:
		return "Loop at node %d. Connect it to a later decision or action."%(i+1)
	if state[i]==2:
		return ""
	state[i] = 1
	if nodes[i][0]!=ACTION:
		for port in [2,3]:
			var dest = nodes[i][port]
			if dest<0 or dest>=nodes.size():
				return "Connect the %s branch of node %d."%["Yes" if port==2 else "No",i+1]
			var issue = visit(nodes,dest,state)
			if issue:
				return issue
	state[i] = 2
	return ""

static func issue(p:Dictionary) -> String:
	if p.tier==BASIC:
		return ""
	var state = []
	state.resize(p.nodes.size())
	state.fill(0)
	var error = visit(p.nodes,0,state)
	if error:
		return error
	var unused = state.find(0)
	return "Connect or remove unused node %d."%(unused+1) if unused>=0 else ""

static func decode(raw) -> Dictionary:
	if not raw is Dictionary or raw.size()!=5 or not bounded(raw.get("tier"),1,2) or not bounded(raw.get("target"),0,TARGETS.size()-1) or not bounded(raw.get("fallback"),0,ACTIONS.size()-1):
		return {}
	if not raw.get("rules") is Array or raw.rules.size()>MAX_RULES or not raw.get("nodes") is Array or raw.nodes.size()>MAX_NODES:
		return {}
	var p = {"tier":int(raw.tier),"target":int(raw.target),"fallback":int(raw.fallback),"rules":[],"nodes":[]}
	if (p.tier==BASIC)!=raw.nodes.is_empty():
		return {}
	for key in ["rules","nodes"]:
		for row in raw[key]:
			if not row is Array or row.size()!=(4 if key=="rules" else 6):
				return {}
			var a = []
			for v in row:
				if not bounded(v,-1,4096):
					return {}
				a.append(int(v))
			if key=="rules":
				if not valid_test(a[0],a[1]) or not bounded(a[2],0,ACTIONS.size()-1) or a[3] not in [0,1]:
					return {}
			elif a[0]==ACTION:
				if not bounded(a[1],0,ACTIONS.size()-1) or a[2]!=-1 or a[3]!=-1:
					return {}
			elif not valid_test(a[0],a[1]):
				return {}
			p[key].append(a)
	return p if issue(p).is_empty() else {}

static func tier(build:Dictionary) -> int:
	return build.tactics.tier if build.has("tactics") else 0

static func test(c:int,v:int,a:Dictionary,b:Dictionary,info:Dictionary) -> bool:
	match c:
		DANGER: return info.distance<v
		BEHIND: return info.behind
		SPIN: return a.arms.any(func(w):return w.spinning and w.working and 100*w.spin<v)
		READY: return a.arms.any(func(w):return w.working and w.cool<=0 and (not w.spinning or w.spin>=0.64))
		EXPOSED: return b.panels.is_empty() or b.plates>0
		DOWN: return b.down>0
		BATTERY: return 100*a.battery<a.s.runtime*v
		HULL: return 100*a.hp<a.s.hp*v
		ENEMY_HP: return 100*b.hp<b.s.hp*v
		RANGE: return info.range_m<v
		HOT: return a.heat>=0.75 or a.fire>0
		PIN: return b.held>0
		NEAR_WALL: return info.wall<v
		CLOSING: return b.velocity.dot(b.pos.direction_to(a.pos))>1.5
		DAMAGED_DRIVE: return a.wheel<0.99
	return false

static func evaluate(p:Dictionary,a:Dictionary,b:Dictionary,info:Dictionary) -> int:
	if p.tier==BASIC:
		for i in p.rules.size():
			var r = p.rules[i]
			if r[3] and test(r[0],r[1],a,b,info):
				info.rule = "Rule %d · "%(i+1)+caption(r[0],r[1])
				return r[2]
		info.rule = "Otherwise"
		return p.fallback
	var i = 0
	var path = PackedStringArray()
	for step in MAX_NODES:
		var n = p.nodes[i]
		if n[0]==ACTION:
			path.append(str(i+1))
			info.rule = "Path  "+" > ".join(path)
			return n[1]
		var yes = test(n[0],n[1],a,b,info)
		path.append(str(i+1)+("Y" if yes else "N"))
		info.branch = caption(n[0],n[1])+(" · Yes" if yes else " · No")
		i = n[2] if yes else n[3]
	return STOCK
