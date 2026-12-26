extends Node

# All sound variation uses a private RNG. The mix never feeds back into combat.
const Parts = preload("res://parts.gd")
const W = Parts.Weapon
const SURFACES = ["wood","plastic","alloy","steel","carbon"]
const LOOPS = ["drive","tracks","engine","rotor","roll","blade","burn"]
const VOICES = 18
const REV_REFERENCE = {"blade":58.0,"roll":43.0,"rotor":29.0}
# Sample, level in dB and relative playback pitch
const STRIKES = {
	W.SAW:["saw",-6,1.0], W.HAMMER:["hammer",-3,0.97], W.AXE:["axe",-4,1.0],
	W.TWIN:["bar",-5,1.13], W.FLAME:["torch",-8,1.0], W.DISK:["disk",-4,1.0],
	W.DRUM:["drum",-4,1.0], W.EGG:["drum",-5,1.27], W.UNDER:["disk",-5,0.84],
	W.MID:["bar",-4,0.91], W.OVER:["bar",-3,0.75], W.PLATTER:["disk",-5,0.78],
	W.SHELL:["bar",-4,0.70], W.RING:["bar",-4,0.85], W.AIR:["flip",-4,0.97],
	W.HYDRAULIC:["pump",-4,0.86], W.LIFT:["lift",-6,1.0], W.HAMMER_SAW:["saw",-5,0.86],
	W.CRUSH:["crush",-4,0.93], W.GRAB:["clamp",-5,0.83], W.CLAMP:["clamp",-5,1.15]
}
const TOOLS = {1:["flip",-6,1.16],2:["cast",-6,1.0],4:["emp",-6,1.0],Parts.TORCH:["torch",-9,1.19],
	Parts.Tool.RIGHT_ARM:["lift",-6,0.9],Parts.Tool.POPPER:["flip",-5,1.1],Parts.Tool.JACK:["pump",-5,0.84]}
const MENU = {"click":-10,"toggle":-11,"fit":-8,"remove":-9,"spray":-12,
	"save":-10,"buy":-8,"start":-8,"win":-8,"loss":-9}
var bank := {}
var rng := RandomNumberGenerator.new()
var voices:Array[AudioStreamPlayer2D] = []
var loops := {}
var previous := {}
var cooldown := {}
var clock := 0.0
var center := Vector2.ZERO
var screen_right := Vector2.RIGHT
var rate := 1.0
var quiet := false
var bus_name:String

func _ready():
	bus_name = "Robot SFX "+str(get_instance_id())
	AudioServer.add_bus()
	var bus = AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,bus_name)
	var limiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.8
	limiter.pre_gain_db = 6.5
	AudioServer.add_bus_effect(bus,limiter)
	for file in ResourceLoader.list_directory("res://audio/"):
		if file.ends_with(".wav"):
			bank[file.get_basename()] = load("res://audio/"+file)
	for i in VOICES:
		voices.append(make_voice())

func _exit_tree():
	var bus = AudioServer.get_bus_index(bus_name)
	if bus>0:
		AudioServer.remove_bus(bus)

func make_voice() -> AudioStreamPlayer2D:
	var v = AudioStreamPlayer2D.new()
	v.max_distance = 10000
	v.attenuation = 0.01
	v.panning_strength = 1.0
	v.bus = bus_name
	add_child(v)
	return v

func mute(value:bool):
	quiet = value
	if value:
		stop_match()
		for v in voices:
			v.stop()

func stop_match(cut_tails:=true):
	for v in loops.values():
		v.stop()
		v.queue_free()
	loops.clear()
	for v in voices:
		if v.has_meta("arena") and (cut_tails or v.stream_paused):
			v.stream_paused = false
			v.stop()
	cooldown.clear()
	rate = 1.0

func freeze(value:bool):
	for v in loops.values():
		v.stream_paused = value
		# A 2D voice queued this frame starts on the next physics tick.
		# Cancel a pending start and retrigger that loop on resume.
		if value and v.playing and not v.stream_paused:
			v.stop()
		elif not value and not v.playing:
			v.play()
	for v in voices:
		if v.has_meta("arena"):
			v.stream_paused = value
			if value and v.playing and not v.stream_paused:
				v.stop()

func variant(kind:String) -> String:
	var n:int = (previous.get(kind,0)+rng.randi_range(1,2))%3 if previous.has(kind) else rng.randi_range(0,2)
	previous[kind] = n
	return kind+str(n)

func menu(cue:String):
	if quiet:
		return
	var sample = variant(cue) if cue=="click" else cue
	one_shot(sample,MENU[cue],1.0,0.0,cue=="start")

func screen(x:float) -> Vector2:
	var size = get_viewport().get_visible_rect().size
	return size*0.5+Vector2(clampf(x/10.0,-0.37,0.37)*size.x,0)

func one_shot(cue:String,db:float,pitch:float,x:float,arena:=true):
	if quiet:
		return
	# A volley of identical mounts should sound like one powerful hit.
	if arena:
		if cooldown.get(cue,-1.0)>clock:
			return
		cooldown[cue] = clock+0.054
	var v:AudioStreamPlayer2D
	for item in voices:
		if not item.playing and not item.stream_paused:
			v = item
			break
		if (not arena or item.has_meta("arena")) and (not v or item.volume_db<v.volume_db):
			v = item
	if not v or (arena and v.playing and v.volume_db>db):
		return
	v.stop()
	v.stream_paused = false
	if arena:
		v.set_meta("arena",true)
	elif v.has_meta("arena"):
		v.remove_meta("arena")
	v.position = screen(x)
	v.volume_db = db
	v.pitch_scale = pitch*rng.randf_range(0.952,1.048)*(rate if arena else 1.0)
	v.stream = bank[cue]
	v.play()

func pan_offset(point:Vector2) -> float:
	return (point-center).dot(screen_right)

func begin_frame(sim,dt:float,speed:float,yaw:=0.0):
	clock += dt
	center = Vector2.ZERO
	var live = 0
	for bot in sim.bots:
		if not bot.out:
			center += bot.pos
			live += 1
	center /= maxi(1,live)
	screen_right = Vector2(cos(yaw),-sin(yaw))
	# Keep slow motion intelligible and accelerated playback out of chipmunk range.
	rate = pow(speed,0.32)

func strike(e:Dictionary):
	if e.get("hazard","")=="RAIL":
		# The rail contact already triggers the electrical impact sound.
		if e.strip:
			one_shot("rip",-6,1.0,pan_offset(e.contact))
		return
	var sample:Array
	if e.has("hazard"):
		sample = ["saw",-5,1.18] if e.hazard=="SAW" else ["drum",-4,0.78]
	else:
		sample = STRIKES[e.weapon] if e.strike else TOOLS[e.tool]
	var x:float = pan_offset(e.contact)
	var impact = e.get("armor_damage",e.damage)
	var strength = clampf(sqrt(maxf(impact/25.0,e.get("joules",0.0)/1200.0)),0.18,1.2)
	var dynamics = 0.0 if e.fire or not e.strike else (strength-1)*6
	one_shot(sample[0],sample[1]+dynamics,sample[2],x)
	if e.weapon==W.HAMMER_SAW:
		one_shot("hammer",-8,1.10,x)
	if e.has("rpm"):
		# Tooth scrape is shorter and higher on a faster rotor.
		var pitch = clampf(e.rpm/1800.0,0.75,1.35)
		if e.deflect or e.weapon in [W.SHELL,W.RING,W.EGG]:
			one_shot("disk",-12+dynamics,pitch,x)
	if not e.fire and impact>0:
		var surface:String = SURFACES[e.get("surface",3)]
		if cooldown.get(surface,-1.0)<=clock:
			cooldown[surface] = clock+0.047
			one_shot(variant(surface),-12+strength*5,1.15-strength*0.23,x)
	if e.strip:
		one_shot("rip",-6,1.0,x)
	if e.has("wheel"):
		one_shot("wheel",-5,1.0,x)
	if e.has("ignition"):
		one_shot("ignite",-4,1.0,x)
	elif e.has("failed") and not e.strip and not e.has("wheel"):
		one_shot("arc",-10,1.13,x)

func tick(sim):
	if quiet:
		return
	for event in sim.events:
		strike(event)
	for contact in sim.contacts:
		var x:float = pan_offset(contact[1])
		var level = clampf(contact[2]-10,-8,1)
		match contact[0]:
			"right":
				var sample = TOOLS[contact[2]]
				one_shot(sample[0],sample[1],sample[2],x)
			"acid": one_shot("ignite",-5,0.78,x)
			"exit": one_shot("ko",-6,1.0,x)
			"land": one_shot("land",-5+level,0.94,x)
			"snag": one_shot("snag",-8,1.0,x)
			"rail": one_shot("arc",-6,0.90,x)
			"wall": one_shot("bounce",-6+level,0.82,x)
			"bump": one_shot("bounce",-9+level,1.16,x)
	if sim.reason=="Knockout":
		var side = 0 if sim.bots[0].hp<=0 else 1
		one_shot("ko",-3,1.0,pan_offset(sim.bots[side].pos))

func sustain(key:String,sample:String,x:float,db:float,pitch:float,dt:float):
	var v:AudioStreamPlayer2D = loops.get(key)
	if not v:
		if db<=-55:
			return
		v = make_voice()
		loops[key] = v
		v.stream = bank[sample]
		v.volume_db = -58
		v.pitch_scale = pitch*rate
		v.play(rng.randf()*v.stream.get_length()*0.85)
	v.position = screen(x)
	v.pitch_scale = lerpf(v.pitch_scale,pitch*rate,1-exp(-12*dt))
	v.volume_db = move_toward(v.volume_db,db,dt*250)
	if v.volume_db<=-55 and db<=-55:
		v.stop()
		v.queue_free()
		loops.erase(key)

func engines(sim,dt:float):
	if quiet:
		return
	for i in sim.bots.size():
		var b = sim.bots[i]
		var x:float = pan_offset(b.pos)
		var speed = clampf(b.velocity.length()/b.s.speed,0,1.25)
		var powered = not sim.disabled(b) and b.power_ratio>0 and sim.time>0 and sim.result<0
		var moving = powered and speed>0.035
		var name_drive = "tracks" if b.build.drive==3 else "drive"
		sustain(str(i)+"drive",name_drive,x,-22+8*speed if moving else -60.0,0.59+0.65*speed,dt)
		if b.build.power==5:
			sustain(str(i)+"gas","engine",x,-23+5*speed if powered else -60.0,0.68+0.56*speed,dt)
		sustain(str(i)+"fire","burn",x,-16 if b.fire>0 and not b.out else -60,1.0,dt)
		# Share one continuous layer per rotor family per side, even on huge builds.
		var speeds = {"blade":0.0,"roll":0.0,"rotor":0.0}
		if sim.time>0 and sim.result<0 and not b.out:
			for arm in b.arms:
				if not arm.working:
					continue
				if arm.spinning:
					var kind = "roll" if arm.id in Parts.VERTICAL else "rotor"
					speeds[kind] = maxf(speeds[kind],arm.spin*arm.omega/TAU)
				elif arm.id in [W.SAW,W.HAMMER_SAW] and powered:
					speeds.blade = 58.0*sqrt(b.power_ratio)*(0.74 if arm.cool>0 else 1.0)
		for kind in speeds:
			var revs:float = speeds[kind]
			var fraction = clampf(revs/REV_REFERENCE[kind],0.0,1.7)
			var db = -20.5+minf(6,fraction*5) if revs>1.5 else -60.0
			sustain(str(i)+kind,kind,x,db,0.4+0.6*fraction,dt)
