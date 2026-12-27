extends SceneTree

# Capture actual gameplay in a temporary garage, with no Steam connection.
const P = preload("res://parts.gd")
const OUT = "res://steamworks/store-assets/"
var g
var contact: Image
var count = 0
func _init():
	run.call_deferred()

func hd():
	g.view.stretch = false
	g.view.get_child(0).size = Vector2i(g.view.size*16.0/9)
	g.view.scale = Vector2.ONE*9/16.0
	g.view.get_child(0).msaa_3d = Viewport.MSAA_4X

func capture(title:String):
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var shot = root.get_texture().get_image()
	# The project uses a 16:10 canvas. Frame the 16:9 play area above the footer.
	if title.begins_with("10-"):
		shot = shot.get_region(Rect2i(16,0,2528,1422))
		shot.resize(2560,1440,Image.INTERPOLATE_LANCZOS)
	else:
		shot = shot.get_region(Rect2i(0,0,2560,1440))
	shot.convert(Image.FORMAT_RGB8)
	var file = OUT+"Screenshots/"+title+".jpg"
	print(file," ",shot.save_jpg(file,0.974))
	shot.resize(720,405,Image.INTERPOLATE_LANCZOS)
	contact.blit_rect(shot,Rect2i(0,0,720,405),Vector2i((count%2)*720,(count/2)*405))
	count+=1

func fight(me:int,other:int,map:int,roll:int,ticks:int,yaw:float,pitch:float,zoom:float,clean:=false):
	g.ui.visible = not clean
	g.profile.build = P.rival(me)
	g.skirmish_open = true
	g.enemy = maxi(0,other)
	g.arena_id = map
	g.section = g.ROYALE if other<0 else g.PRACTICE
	if other<0: g.start_royale(roll)
	else: g.fight(roll)
	hd()
	g.clear_intro()
	g.elapsed = 0.0
	g.stage.yaw = yaw
	g.stage.pitch = pitch
	g.stage.magnification = zoom
	if clean: g.view.position.y = -45
	for i in ticks:
		g._process(1.0/60.0)
	g.stage.frame_battle()
	g.stage.flames.draw_batch(g.stage.camera.global_basis)

func build(b:Dictionary):
	g.ui.visible = true
	g.profile.build = b
	g.tab = 0
	g.garage(0)
	hd()

func run():
	seed(157)
	g = load("res://main.tscn").instantiate()
	g.profile.path = "user://store-shots-%d.cfg"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_process(false)
	g.muted = true
	g.profile.cash = 2850
	g.profile.wins = 42
	g.profile.losses = 13
	g.profile.machines = range(6)
	contact = Image.create(1440,2025,false,Image.FORMAT_RGB8)
	fight(14,3,0,41,36,0.06,0.55,1.52,true)
	await capture("01-Flame-and-Steel")
	fight(29,8,0,17,152,0.95,0.78,1.1)
	await capture("02-Split-End-vs-Cyclone")
	fight(25,-1,3,73,113,0.02,1.15,1.06)
	await capture("03-Battle-Royale")
	build(P.rival(39))
	g.choose("weapon")
	g.stage.angle = -0.18
	g.stage.orbit()
	await capture("04-Weapon-Mounts")
	fight(7,14,0,41,74,0.53,0.67,1.35,true)
	await capture("05-Catapult")
	var b = P.rival(29)
	b.name = "Live Wire"
	b.look.body = "6648e8"
	b.look.accent = "0e192a"
	b.look.ink = "6ff3dd"
	b.look.pattern = 6
	b.look.finish = 1
	build(b)
	g.change_tab(2)
	g.paint_page(1)
	g.stage.angle = -0.26
	g.stage.tilt = 0.85
	g.stage.orbit()
	await capture("06-Paint-Shop")
	fight(39,41,2,41,179,0.52,0.69,1.36)
	await capture("07-The-Foundry")
	build(P.rival(8))
	g.build.tactics = P.Tactics.preset()
	P.Tactics.upgrade(g.build.tactics)
	g.tactics.open(g)
	await capture("08-Combat-Tactics")
	fight(25,-1,3,73,185,0.78,0.83,1.72,true)
	var target = Vector3(1,0.8,3)
	var back = Vector3(sin(1.0)*cos(0.81),sin(0.81),cos(1.0)*cos(0.81))
	g.stage.camera.look_at_from_position(target+back*15,target)
	g.stage.flames.draw_batch(g.stage.camera.global_basis)
	await capture("09-The-Cauldron")
	build(P.rival(20))
	g.view.stretch = true
	g.view.scale = Vector2.ONE
	g.open_designer()
	var d = g.designer
	d.draft.custom.name = "Hornet"
	d.draft.custom.outline = [[-8,-11],[8,-11],[12,-7],[12,4],[7,12],[-7,12],[-12,4],[-12,-7]]
	d.draft.custom.braces = [[-6,-10,6,4],[6,-10,-6,4]]
	d.draft.custom.joints = [[6,1,25]]
	d.draft.custom.slope = 3
	d.draft.base = 2
	d.draft.armor = 3
	d.select_tab(d.STRUCTURE)
	g.view.size = d.VIEW.size
	hd()
	await capture("10-Chassis-Studio")
	contact.resize(1088,1530,Image.INTERPOLATE_LANCZOS)
	contact.save_jpg(OUT+"Review/Screenshots.jpg",0.96)
	g.queue_free()
	await process_frame
	quit()
