extends Control

# The matchup runs on presentation time. No simulation ticks or combat RNG
# are consumed while the two plates close, reveal the fighters and reopen.
const IMPACT = 0.38
const OPEN = 2.60
const END = 3.02
const TEAM = [Color("47d9ff"),Color("ff634e")]
const CENTER = Vector2(720,450)
const SIZE = Vector2(572,382)
const INK = Color("060b13")
var time := 0.0
var portraits:Array[Texture2D] = []
var names:Array[String] = []
var specs:Array[String] = []
var heading:String
var title:Font
var mono:Font
var can_skip:bool
var royale:bool

func setup(g):
	title = g.title_font
	royale = g.sim.bots.size()>2
	mono = g.mono
	can_skip = g.online_side<0
	heading = g.Arena.ACID_NAME.to_upper() if g.sim.bots.size()>2 else g.Arena.NAMES[g.sim.arena.id].to_upper()
	if g.career_fight:
		heading += "   /   "+g.career_round.to_upper()
	if g.match_class>=0:
		heading += "   /   "+g.Weight.NAMES[g.match_class].to_upper()
	for i in g.sim.bots.size():
		var bot = g.sim.bots[i]
		names.append(bot.build.name.to_upper())
		specs.append("%.2f KG   /   %s"%[bot.s.mass,g.Parts.frame_name(bot.build).to_upper()])
		portraits.append(portrait(g.stage.fighters[i],int(i%4>=2) if g.sim.bots.size()>2 else i))
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func portrait(fighter:Node3D,side:int) -> Texture2D:
	# Snapshot visible meshes only. This also preserves lost wheels, missing
	# armor, custom geometry and paint without running a second combat rig.
	var vp = SubViewport.new()
	vp.size = Vector2i(SIZE*(0.65 if royale else 1.5))
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var camera = Camera3D.new()
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.look_at_from_position(Vector3(-1 if side==0 else 1,0.75,1.2),Vector3.ZERO)
	var inverse = fighter.global_transform.affine_inverse()
	var bounds = AABB()
	var to_camera = Transform3D(camera.basis.inverse(),Vector3.ZERO)
	for part in fighter.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or not part.mesh:
			continue
		var copy = MeshInstance3D.new()
		copy.mesh = part.mesh
		copy.material_override = part.material_override
		copy.transform = inverse*part.global_transform
		vp.add_child(copy)
		var box = (to_camera*copy.transform)*copy.get_aabb()
		bounds = box if not bounds.has_volume() else bounds.merge(box)
	camera.position = camera.basis*(bounds.get_center()+Vector3(0,0,12))
	camera.size = maxf(bounds.size.y,bounds.size.x*SIZE.y/SIZE.x)*1.04
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c1d1ed")
	env.ambient_light_energy = 0.57
	camera.environment = env
	for i in 2:
		var light = DirectionalLight3D.new()
		vp.add_child(light)
		light.rotation_degrees = Vector3(-48 if i==0 else -23,(-28 if i==0 else 137)*(1 if side==0 else -1),0)
		light.light_color = Color("fff6e5") if i==0 else TEAM[side]
		light.light_energy = 1.1 if i==0 else 1.5
	return vp.get_texture()

func advance(dt:float,sfx):
	var before = time
	time += dt
	if before<IMPACT and time>=IMPACT:
		sfx.one_shot("slam",-7,1.0,0.0)
	queue_redraw()

func text_center(value:String,font:Font,px:int,center:Vector2,width:float,tint:Color,stroke:=0):
	var length = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if length>width:
		px = maxi(12,int(px*width/length))
		length = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var pos = center+Vector2(-length/2,(font.get_ascent(px)-font.get_descent(px))/2)
	if stroke:
		draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,stroke,Color(INK,tint.a))
	draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func plate(i:int,offset:float):
	var c = TEAM[i]
	# Mirror the plate and its trim, keeping portraits and lettering upright.
	draw_set_transform(Vector2(offset if i==0 else 1440-offset,0),0,Vector2(1 if i==0 else -1,1))
	var top = 810 if i==0 else 630
	var bottom = 1440-top
	var a = Vector2(top,0)
	var b = Vector2(bottom,900)
	var surface = PackedVector2Array([Vector2.ZERO,a,b,Vector2(0,900)])
	var lit = INK.lerp(c,0.22)
	draw_polygon(surface,PackedColorArray([INK,lit,INK,lit]))
	for n in 48:
		var h = n*20.0
		draw_line(Vector2(0,h),a.lerp(b,h/900.0),Color(c,0.045),1)
	for h in [0,852]:
		draw_rect(Rect2(0,h,630,48),INK)
		for j in 19:
			var x = 16+j*28
			draw_line(Vector2(x,h+31),Vector2(x+10,h+17),Color(c,0.28),9,true)
	for thickness in [36,18,7,2]:
		draw_line(a,b,Color(c,2.0/thickness),thickness,true)
	for d in [9,22]:
		draw_line(a-Vector2(d,0),b-Vector2(d,0),INK,4,true)
	draw_set_transform(Vector2.ZERO)

func fighter_side(i:int,amount:float):
	var dir = -1 if i==0 else 1
	var x = 720+dir*(384+50*(1-amount))
	var c = Color(TEAM[i],amount)
	var white = Color(Color.WHITE,amount)
	var scale_factor = 0.83+amount*0.12
	draw_set_transform(Vector2(x,555),0,Vector2(1,0.13))
	for n in 8:
		draw_circle(Vector2.ZERO,237-n*11,Color(INK,0.14*amount))
	draw_set_transform(Vector2.ZERO)
	var extent = SIZE*scale_factor
	draw_texture_rect(portraits[i],Rect2(Vector2(x,380)-extent*0.5,extent),false,white)
	draw_rect(Rect2(x-246,622,492,3),c)
	for j in [-1,1]:
		draw_rect(Rect2(x+242*j-4,618,8,11),c)
	text_center(names[i],title,65,Vector2(x,689),523,white,4)
	text_center(specs[i],mono,21,Vector2(x,764),481,c)

func sparks(since:float):
	# Fixed trajectories give both spectators the same burst without RNG.
	for n in 58:
		var life = 0.15+0.013*(n%19)
		if since>=life:
			continue
		var h = 18.0+(n*311)%866
		var velocity = Vector2((220+n*113%760)*(-1 if n%2 else 1),n*297%920-520)
		var head = Vector2(810-h*0.2,h)+velocity*since+Vector2.DOWN*540*since*since
		var tail = head-(velocity+Vector2.DOWN*1080*since)*minf(since,0.033)
		var alpha = 1-since/life
		draw_line(tail,head,Color(1,0.45,0.07,alpha*0.45),5,true)
		draw_line(tail,head,Color(1,0.87,0.53,alpha),2,true)

func _draw():
	var closing = clampf(time/IMPACT,0,1)
	var opening = clampf((time-OPEN)/(END-OPEN),0,1)
	var distance = 816*(1-closing*closing+opening*opening)
	var since = maxf(0,time-IMPACT)
	var reveal = smoothstep(0.035,0.31,since)*(1-smoothstep(0.0,0.19,opening))
	draw_rect(Rect2(0,0,1440,900),Color(INK,1-opening))
	for i in 2:
		plate(i,-distance)
	if time>=IMPACT:
		var hit = 1-smoothstep(0.0,0.21,since)
		if hit>0:
			draw_line(Vector2(810,0),Vector2(630,900),Color(1,0.9,0.7,hit),12*hit,true)
			draw_rect(Rect2(0,0,1440,900),Color(1,0.95,0.84,hit*0.45))
		if since<0.4:
			sparks(since)
		if reveal>0 and royale:
			text_center("BATTLE ROYALE",title,61,Vector2(720,84),980,Color("ffbd34",reveal),9)
			text_center(heading,mono,23,Vector2(720,146),960,Color(Color.WHITE,reveal),4)
			for i in 8:
				var location = Vector2(219+(i%4)*334,305+(i>>2)*308)
				var tint = Color(preload("res://arena.gd").BANDS[i],reveal)
				draw_rect(Rect2(location-Vector2(151,106),Vector2(302,271)),Color(INK,0.88*reveal))
				draw_rect(Rect2(location-Vector2(151,106),Vector2(302,4)),tint)
				draw_texture_rect(portraits[i],Rect2(location-Vector2(136,89),Vector2(272,182)),false,Color(Color.WHITE,reveal))
				text_center("%02d   %s"%[i+1,names[i]],title,24,location+Vector2(0,111),276,tint,3)
				text_center("YOUR BOT" if i==0 else specs[i],mono,14,location+Vector2(0,142),278,Color(Color.WHITE,reveal))
		elif reveal>0:
			for i in 2:
				fighter_side(i,reveal)
			var half = minf(432,mono.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x*0.5+24)
			draw_rect(Rect2(720-half,80,half*2,48),Color(INK,reveal))
			text_center(heading,mono,24,Vector2(720,104),820,Color(Color.WHITE,reveal),4)
			text_center("V/S",title,112+int(39*hit),CENTER,280,Color("ff2538",reveal),13)
	if can_skip and opening==0:
		text_center("SPACE  /  SKIP",mono,16,Vector2(720,872),198,Color("c5d0db"),3)
