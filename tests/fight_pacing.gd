extends SceneTree

# Fixed builds and seeds for comparing combat changes. Count weapon contacts,
# not individual physics ticks or hazard damage, as hits.
const Parts = preload("res://parts.gd")
const Weight = preload("res://weight_class.gd")
const Match = preload("res://match.gd")
const Career = preload("res://career.gd")
var groups = {}
var reasons = {}

func run_bout(a:Dictionary,b:Dictionary,arena:int,seed_value:int,group:String):
	var duel = Match.new(a,b,arena,seed_value)
	var hits = 0
	var last = 0.0
	var plates = 0
	while duel.result==-1:
		duel.step()
		for e in duel.events:
			if e.strike:
				hits += 1
				last = duel.time
			if e.strip:
				plates += 1
	reasons[duel.reason] = reasons.get(duel.reason,0)+1
	for key in ["All",group]:
		if not groups.has(key):
			groups[key] = {"times":[],"early":0,"hits":0,"plates":0,"quiet":0,"timeouts":0}
		var g = groups[key]
		g.times.append(duel.time)
		g.early += int(duel.time<5.0)
		g.hits += hits
		g.plates += plates
		g.quiet += int(duel.time-last>5.0)
		g.timeouts += int(duel.time>=Match.LIMIT)

func _init():
	var c = Career.new()
	for arena in 3:
		for i in Parts.RIVALS.size():
			var seed_value = 4800+arena*100+i
			run_bout(Parts.starter(),Weight.fit_rival(Parts.rival(i),i,Weight.LIGHT),arena,seed_value,"Starter")
			for d in 4:
				var j = (i+3+arena)%Parts.RIVALS.size()
				var a = Weight.fit_rival(Parts.rival(i),i,d)
				var b = Weight.fit_rival(Parts.rival(j),j,d)
				run_bout(a,b,arena,seed_value,Weight.NAMES[d])
		for league in 4:
			c.league = league
			var pool = Career.POOLS[league]
			for i in pool.size():
				var d = (league+i)%4
				var j = pool[(i+1)%pool.size()]
				var a = Weight.fit_rival(c.opponent(pool[i]),pool[i],d)
				var b = Weight.fit_rival(c.opponent(j),j,d)
				run_bout(a,b,arena,8200+league*100+arena*10+i,"Circuit")
	for key in groups:
		var g = groups[key]
		g.times.sort()
		var n = g.times.size()
		var mid = (g.times[(n-1)/2]+g.times[n/2])*0.5
		print("%s n=%d median=%.2f mean=%.2f <5s=%d hits=%.1f plates=%.1f quiet_end=%d limit=%d"%[key,n,mid,g.times.reduce(func(a,b):return a+b,0.0)/n,g.early,float(g.hits)/n,float(g.plates)/n,g.quiet,g.timeouts])
	print(reasons)
	quit()
