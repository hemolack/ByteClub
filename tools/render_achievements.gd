extends SceneTree

# Run with a GPU renderer. The only subjects are the game's own assets.
const Catalog = preload("res://achievement_catalog.gd")
const Parts = preload("res://parts.gd")
const Forge = preload("res://forge.gd")
const Art = preload("res://paint_art.gd")
const OUT = "res://steamworks/achievements/"
const SIZE = 256
const PX = SIZE*3

class Backplate extends Control:
	var tint:Color
	func _draw():
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*3)
		var center = Vector2(128,128)
		draw_rect(Rect2(0,0,256,256),Color("080e19"))
		var edge = PackedVector2Array([Vector2(5,26),Vector2(26,5),Vector2(251,5),Vector2(251,230),Vector2(230,251),Vector2(5,251),Vector2(5,26)])
		draw_colored_polygon(edge,Color("15202c"))
		for r in range(121,0,-2):
			draw_circle(center,r,Color("101926").lerp(tint,0.49*pow(1-r/123.0,1.25)))
		for i in range(-180,245,9):
			draw_line(Vector2(maxi(10,i),maxi(10,10-i)),Vector2(mini(246,246+i),mini(246,246-i)),Color(tint,0.045),1.0,true)
		draw_arc(center,108,0,TAU,128,Color(tint,0.36),1.4,true)
		for i in 60:
			var v = Vector2.UP.rotated(i*TAU/60)
			draw_line(center+v*111,center+v*(119 if i%5==0 else 115),Color(tint,0.66 if i%5==0 else 0.3),1.7,true)
		draw_polyline(edge,Color(tint,0.6),2.3,true)
		for i in 2:
			draw_set_transform(Vector2(384,384),PI*i,Vector2.ONE*3)
			draw_polyline(PackedVector2Array([Vector2(-123,-74),Vector2(-123,-102),Vector2(-102,-123),Vector2(-47,-123)]),tint,5.0,true)
			for n in 3:
				var x = 82+n*12
				draw_line(Vector2(x,-113),Vector2(x+6,-121),tint,6,true)

func _init():
	run.call_deferred()

func model(vp,row,index):
	var b = Parts.starter() if row[5]<0 or row[4]=="weapon" else Parts.rival(row[5])
	if row[0]=="TORCH":
		b.utilities = [Parts.mount(Parts.Tool.TORCH)]
	if row[0]=="CUSTOM":
		b.frame = 0
		b.custom = Parts.Structure.blank()
		b.custom.outline = [[-9,-12],[9,-12],[13,-5],[13,5],[6,12],[-6,12],[-13,5],[-13,-5]]
		b.custom.braces = [[-7,-9,7,7],[7,-9,-7,7]]
		b.custom.slope = 4
	if row[4]=="weapon":
		b.weapons = [Parts.mount(row[5])]
		b.look.body = "ff692e"
		b.look.accent = "ffcd4c"
	elif row[4]=="skin":
		b.look.body = "0c747f" if row[5]==16 else "482698"
		b.look.ink = "ffd640" if row[5]==16 else "ff6bba"
		b.look.pattern = 4 if row[5]==16 else 7
		b.look.finish = 1
		b.look.decals = [Parts.Livery.sticker(4)]
		b.look.decals[0].size = 126
	var bot = Forge.new().robot(vp,b)
	var subject = bot
	var camera = Camera3D.new()
	vp.add_child(camera)
	var offset = Vector3(1.12 if index%2 else -1.12,1.12,1.36)
	if row[4]=="weapon":
		subject = bot.get_meta("utilities" if row[0]=="TORCH" else "rigs")[0]
		subject.reparent(vp)
		bot.visible = false
		offset = Vector3(1.8,0.83,0.97)
	elif row[4]=="skin":
		offset = Vector3(-0.45,2.1,0.84)
	camera.look_at_from_position(offset,Vector3.ZERO)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	var bounds = AABB()
	for node in subject.find_children("*","MeshInstance3D",true,false):
		if node.mesh and node.is_visible_in_tree():
			var box = Transform3D(camera.basis.inverse(),Vector3.ZERO)*node.global_transform*node.get_aabb()
			bounds = bounds.merge(box) if bounds.has_volume() else box
	camera.position = camera.basis*(bounds.get_center()+Vector3(0,0,12))
	camera.size = maxf(bounds.size.x,bounds.size.y)*1.09
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c5dbff")
	env.ambient_light_energy = 0.68
	camera.environment = env
	for i in 3:
		var lamp = DirectionalLight3D.new()
		vp.add_child(lamp)
		lamp.rotation_degrees = Vector3([-52,-19,-30][i],[-32,146,67][i],0)
		lamp.light_color = Color(["fff2d8","65daff","ffbb88"][i])
		lamp.light_energy = [1.35,2.25,0.54][i]

func render(row,index):
	var vp = SubViewport.new()
	vp.size = Vector2i(PX,PX)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg = Backplate.new()
	bg.size = vp.size
	bg.tint = Color(Catalog.COLORS[index/8])
	vp.add_child(bg)
	if row[4]=="decal":
		var art = Art.new()
		art.build = Parts.starter()
		art.size = vp.size*0.92
		art.position = Vector2(vp.size)*0.04
		art.mode = "decal"
		art.item = row[5]
		vp.add_child(art)
	else:
		var rig = SubViewport.new()
		rig.size = vp.size
		rig.transparent_bg = true
		rig.own_world_3d = true
		rig.msaa_3d = Viewport.MSAA_4X
		rig.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.add_child(rig)
		model(rig,row,index)
		var portrait = TextureRect.new()
		portrait.texture = rig.get_texture()
		portrait.size = vp.size
		vp.add_child(portrait)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img = vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGB8)
	img.resize(SIZE,SIZE,Image.INTERPOLATE_LANCZOS)
	return img

func run():
	if DisplayServer.get_name()=="headless":
		push_error("Use a graphical renderer for achievement art.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	FileAccess.open("res://steamworks/.gdignore",FileAccess.WRITE).close()
	var csv = FileAccess.open(OUT+"catalog.csv",FileAccess.WRITE)
	csv.store_csv_line(["API Name","Name","Description","Flavor text","Category","Icon","Locked icon"])
	var atlas = Image.create(SIZE*8,SIZE*Catalog.GROUPS.size()*2,false,Image.FORMAT_RGB8)
	for i in Catalog.ROWS.size():
		var row = Catalog.ROWS[i]
		var id = Catalog.api(row[0])
		var img = await render(row,i)
		var file = id+".png"
		var locked = id+"_locked.png"
		csv.store_csv_line([id,row[1],row[2],row[3],Catalog.GROUPS[i/8],file,locked])
		for state in 2:
			if state:
				for x in SIZE:
					for y in SIZE:
						var value = img.get_pixel(x,y).get_luminance()*0.83
						img.set_pixel(x,y,Color(value,value,value))
			if img.save_png(OUT+(locked if state else file))!=OK:
				quit(1)
				return
			atlas.blit_rect(img,Rect2i(0,0,SIZE,SIZE),Vector2i(i%8,i/8+state*Catalog.GROUPS.size())*SIZE)
	csv.close()
	var result = atlas.save_png("res://achievement_icons.png")
	atlas.resize(960,240*Catalog.GROUPS.size(),Image.INTERPOLATE_LANCZOS)
	atlas.get_region(Rect2i(0,0,960,120*Catalog.GROUPS.size())).save_png(OUT+"preview.png")
	print("Rendered ",Catalog.ROWS.size()," achievement pairs. Atlas status ",result)
	quit(int(result!=OK))
