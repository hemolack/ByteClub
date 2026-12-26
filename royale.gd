extends "res://match.gd"

const Weight = preload("res://weight_class.gd")
const PRIZE = 600
const COUNT = 8
const PIT_LOSS = "Acid pit"
var alive:Array[int] = []
var eliminated:Array[int] = []
var winner := -1
var standings:Array[int] = []

# Sample without replacement. The roster and all driving decisions use
# the same recorded seed, independent of rendering and the global RNG.
static func lineup(division:int,seed_value:int) -> Array:
	var rolls = RandomNumberGenerator.new()
	rolls.seed = seed_value
	var pool = range(Parts.RIVALS.size())
	var rivals = []
	for i in COUNT-1:
		var id = pool.pop_at(rolls.randi_range(0,pool.size()-1))
		rivals.append(Weight.fit_rival(Parts.rival(id),id,division))
	return rivals

func _init(player:Dictionary,division:int,seed_value:=RANDOM_SEED):
	var seed_id = randi_range(1,2147483647) if seed_value==RANDOM_SEED else seed_value
	var rivals = lineup(division,seed_id)
	super(player,rivals[0],Arena.ACID,seed_id)
	for i in range(1,rivals.size()):
		add_bot(rivals[i])
	for i in COUNT:
		var b = bots[i]
		b.pos = Arena.PADS[i]
		if match_seed!=CONTROL_SEED:
			b.pos += Vector2(rng.randf_range(-0.48,0.48),rng.randf_range(-0.48,0.48))
		b.angle = atan2(-b.pos.x,-b.pos.y)
		b.driver.mark = -1
		b.driver.rethink = 0.0
		b.exit_time = -1.0
		b.place = 0
		alive.append(i)

func choose_target(a:Dictionary) -> int:
	var driver = a.driver
	if driver.mark in alive and not bots[driver.mark].out and time<driver.rethink:
		return driver.mark
	var best = INF
	var previous:int = driver.mark
	var preference = a.build.tactics.target if a.computer and a.computer.working else 0
	driver.mark = -1
	for i in alive:
		if i==a.slot_id or bots[i].out:
			continue
		var b = bots[i]
		var distance:float = a.pos.distance_to(b.pos)
		var score = distance*(0.81 if previous==i else 1.0)
		match preference:
			1: score = b.hp/b.s.hp*100.0+distance*0.05
			2: score = -b.hp/b.s.hp*100.0+distance*0.05
			3: score = (2-b.plates if b.panels else 0)*50.0+distance
			_:
				if b.down>0:
					score += 5.0
		if score<best:
			best = score
			driver.mark = i
	driver.rethink = time+0.45
	return driver.mark

# Drive around the rim when the direct route crosses the pit. This only
# changes the steering input. Momentum, grabs and recoil can defeat it.
func approach(a:Dictionary,b:Dictionary) -> Vector2:
	var direct:Vector2 = b.pos-a.pos
	var radius = Arena.ACID_RADIUS+1.22
	var closest = Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a.pos,b.pos)
	if closest.length()>=radius or direct.length()<4.2 or a.pos.dot(direct)>=0:
		return direct
	var outward:Vector2 = a.pos.normalized()
	var tangent = outward.orthogonal()
	if tangent.dot(direct)<0:
		tangent = -tangent
	var inward = clampf((a.pos.length()-radius-0.5)*0.33,-0.8,1.5)
	return (tangent-outward*inward)*6.0

func check_pit(b:Dictionary):
	if not b.out and b.height<=0 and b.pos.length_squared()<=Arena.ACID_RADIUS*Arena.ACID_RADIUS:
		b.out = PIT_LOSS

func retire():
	# Simultaneous exits share a place. No array index breaks a tie.
	for i in alive.duplicate():
		var b = bots[i]
		if not b.out:
			continue
		alive.erase(i)
		b.exit_time = time
		eliminated.append(i)
		standings.push_front(i)
		contacts.append(["acid" if b.out==PIT_LOSS else "exit",b.pos,1.0])
	for i in eliminated:
		bots[i].place = maxi(2,alive.size()+1)
	if alive.size()==1:
		winner = alive[0]
		bots[winner].place = 1
		standings.push_front(winner)
		result = 0 if winner==0 else 1
		reason = "Last bot standing"
	elif alive.is_empty():
		# No robot that went into the acid can be named the winner.
		result = 1
		reason = "No survivors"

func withdraw():
	if result!=-1:
		return
	if 0 in alive:
		bots[0].out = "Withdrawal"
		bots[0].place = alive.size()
		bots[0].exit_time = time
		alive.erase(0)
		standings.push_front(0)
	result = 1
	reason = "Withdrawal"

func step():
	events.clear()
	contacts.clear()
	eliminated.clear()
	if result!=-1:
		return
	time += DT
	for i in alive:
		var b = bots[i]
		tick(b)
		check_pit(b)
		if not b.out:
			check_failure(b)
	for i in alive:
		var b = bots[i]
		if not b.out:
			var target = choose_target(b)
			if target>=0:
				move_bot(b,bots[target])
	for i in alive:
		var b = bots[i]
		if b.out:
			continue
		if b.held>0 and b.holder>=0:
			var holder = bots[b.holder]
			if disabled(holder) or not holder.arms[b.held_by].working:
				b.held = 0.0
			else:
				b.velocity = holder.velocity
		b.pos += b.velocity*DT
		check_pit(b)
	# Resolve each distinct pair. Once a center crosses the lip the bot
	# can no longer be pushed back onto the floor by another contact.
	for index in alive.size():
		var a = bots[alive[index]]
		for j in range(index+1,alive.size()):
			var b = bots[alive[j]]
			if a.out or b.out:
				continue
			separate(a,b)
			check_pit(a)
			check_pit(b)
		if not a.out:
			boundary(a)
	var queued = []
	for i in alive:
		var a = bots[i]
		if a.out:
			continue
		# Each hinge advances once per tick. Independent side and rear
		# mounts can still strike a different opponent from the driver's mark.
		var nearby = []
		for j in alive:
			if j!=i and not bots[j].out:
				nearby.append(j)
		if nearby.is_empty():
			continue
		nearby.sort_custom(func(x,y): return a.pos.distance_squared_to(bots[x].pos)<a.pos.distance_squared_to(bots[y].pos))
		if a.computer and a.computer.working and a.driver.mark in nearby:
			# Give the selected opponent first refusal on every ready mount.
			nearby.erase(a.driver.mark)
			nearby.push_front(a.driver.mark)
		mechanisms(i,a,bots[nearby[0]],queued)
		if disabled(a):
			continue
		for j in nearby:
			var b = bots[j]
			if b.down>0:
				continue
			for k in a.arms.size():
				if a.arms[k].cool<=0:
					var hit = attack(i,a,b,k)
					if hit:
						queued.append(hit)
			for k in a.tools.size():
				var use = utility(i,a,b,k)
				if use:
					queued.append(use)
	for action in queued:
		resolve(action)
	for i in alive:
		var b = bots[i]
		if not b.out:
			floor_hazard(i)
			check_failure(b)
	retire()
