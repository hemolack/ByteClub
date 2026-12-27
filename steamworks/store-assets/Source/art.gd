extends SceneTree

# Run from the Byte Club project root. All models come from the in-game forge.
const P = preload("res://parts.gd")
const Forge = preload("res://forge.gd")
const Stage = preload("res://stage.gd")
const OUT = "res://steamworks/store-assets/"
var assets = {}

func _init():
	run.call_deferred()

func viewport(dim:Vector2i):
	var vp = SubViewport.new()
	vp.size = dim
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	return vp

func snapshot(vp):
	for i in 4:
		await RenderingServer.frame_post_draw
	var img = vp.get_texture().get_image()
	vp.queue_free()
	return img

func portrait(key,blue,angle):
	var vp = viewport(Vector2i(2400,2400))
	var b = P.rival(14) if blue else P.starter()
	b.look.decals = []
	b.look.body = "009cfa" if blue else "ff6507"
	b.look.ink = "112348" if blue else "202332"
	b.look.accent = "65efff" if blue else "ffb515"
	b.look.pattern = 1
	b.look.finish = 0
	Forge.new().robot(vp,b)
	var camera = Camera3D.new()
	vp.add_child(camera)
	camera.fov = 30
	var target = Vector3(0,0.67,0.42)
	camera.look_at_from_position(target+angle.normalized()*10.2,target)
	camera.current = true
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c5dbff")
	env.ambient_light_energy = 0.55
	camera.environment = env
	for i in 4:
		var lamp = DirectionalLight3D.new()
		vp.add_child(lamp)
		var sign_x = -1 if blue else 1
		lamp.rotation_degrees = Vector3([-55,-23,-20,12][i],[29,-145,102,-16][i]*sign_x,0)
		lamp.light_color = Color(["fff5eb","39cdff" if blue else "ff8916","7acaff","ff872a"][i])
		lamp.light_energy = [1.26,2.9,0.63,0.96][i]
		if i==0:
			lamp.shadow_enabled = true
			lamp.shadow_bias = 0.025
	var img = await snapshot(vp)
	print(key," ",img.get_used_rect())
	img = img.get_region(img.get_used_rect())
	img.fix_alpha_edges()
	assets[key] = ImageTexture.create_from_image(img)


func backdrop():
	var vp = viewport(Vector2i(2304,1350))
	vp.transparent_bg = false
	var s = Stage.new()
	var world = Node3D.new()
	vp.add_child(world)
	s.setup(world,false)
	s.tilt = 0.35
	s.zoom = 1.17
	s.orbit()
	var img = await snapshot(vp)
	img.resize(384,225,Image.INTERPOLATE_LANCZOS)
	assets.room = ImageTexture.create_from_image(img)


func run():
	await portrait("orange",false,Vector3(1.4,0.75,0.87))
	await portrait("blue",true,Vector3(-1.55,0.82,1.05))
	await portrait("close",false,Vector3(0.8,0.87,1.4))
	await backdrop()
	var gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.15,0.38,0.64,1.0])
	gradient.colors = PackedColorArray([Color.WHITE,Color("ffffffb0"),Color("ffffff56"),Color("ffffff19"),Color("ffffff00")])
	var halo = GradientTexture2D.new()
	halo.width = 512
	halo.height = 512
	halo.gradient = gradient
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5,0.5)
	halo.fill_to = Vector2(1.0,0.5)
	assets.glow = halo
	var mark = Image.new()
	mark.load_svg_from_string(FileAccess.get_file_as_string("res://byte-club.svg"),3.0)
	mark = mark.get_region(mark.get_used_rect())
	mark.fix_alpha_edges()
	assets.mark = ImageTexture.create_from_image(mark)
	await poster("Store/Main",1232,706)
	await poster("Store/Small",462,174)
	await poster("Store/Header",920,430)
	await poster("Store/Vertical",748,896)
	await poster("Store/Page-Background",1438,810)
	await poster("Library/Hero",3840,1240,1)
	await poster("Library/Capsule",600,900)
	await poster("Library/Header",920,430)
	await poster("Library/Logo",1280,720)
	await poster("Icons/Shortcut",256,256,4)
	await poster("Icons/Community",184,184,4)
	var sheet = viewport(Vector2i(1440,1910))
	sheet.disable_3d = true
	var layout = Review.new()
	sheet.add_child(layout)
	var img = await snapshot(sheet)
	img.convert(Image.FORMAT_RGB8)
	print("Review ",img.save_jpg(OUT+"Review/Artwork.jpg",0.97))
	quit()

func poster(kind,w,h,aa=2):
	var vp = viewport(Vector2i(w,h)*aa)
	vp.disable_3d = true
	var card = Poster.new()
	card.assets = assets
	card.kind = kind
	card.size = Vector2(w,h)
	card.scale = Vector2.ONE*aa
	vp.add_child(card)
	var img = await snapshot(vp)
	img.resize(w,h,Image.INTERPOLATE_LANCZOS)
	var file = OUT+kind+"-%dx%d"%[w,h]
	if kind in ["Library/Logo","Icons/Shortcut"]:
		img.fix_alpha_edges()
	else:
		img.convert(Image.FORMAT_RGB8)
	var result = img.save_jpg(file+".jpg",0.99) if kind=="Icons/Community" else img.save_png(file+".png")
	assert(result == OK)
	print(file," ",result," ",img.get_used_rect())
	Review.pics[kind] = img

class Poster extends Control:
	var assets
	var kind
	var rng = RandomNumberGenerator.new()
	const INK = Color("06101f")
	const LETTERS = {
		"B":[0,0,68,0,83,15,83,40,73,49,85,58,85,84,69,100,0,100],
		"Y":[0,0,31,0,46,34,62,0,92,0,60,61,60,100,32,100,32,61],
		"T":[0,0,88,0,88,24,58,24,58,100,30,100,30,24,0,24],
		"E":[0,0,79,0,79,23,28,23,28,39,71,39,71,60,28,60,28,77,80,77,80,100,0,100],
		"C":[16,0,69,0,85,16,85,38,57,38,57,27,53,23,32,23,28,27,28,73,32,77,53,77,57,73,57,62,85,62,85,84,69,100,16,100,0,84,0,16],
		"L":[0,0,28,0,28,76,75,76,75,100,0,100],
		"U":[0,0,28,0,28,73,32,77,53,77,57,73,57,0,85,0,85,84,69,100,16,100,0,84],
		"b1":[28,22,52,22,56,26,56,36,52,40,28,40],
		"b2":[28,60,53,60,57,64,57,74,53,78,28,78]
	}
	func path(data,origin,s):
		var pts = PackedVector2Array()
		for i in range(0,data.size(),2):
			pts.append(origin+s*Vector2(data[i]+0.20*(100-data[i+1]),data[i+1]))
		return pts

	func title(center,width,stack):
		var s = width/(397.0 if stack else 781.0)
		var start = center-s*Vector2(197,106) if stack else center-s*Vector2(390,50)
		for layer in 3:
			for i in 8:
				var is_gold = i>=4
				var advance = [0,91,188,282,0,93,175,268][i]
				var shift = Vector2(11,0) if stack else Vector2.ZERO
				if is_gold: shift = Vector2(-2,110) if stack else Vector2(399,0)
				var pos = start+(shift+Vector2(advance,0))*s
				var ch = "BYTECLUB"[i]
				var pts = path(LETTERS[ch],pos,s)
				if layer==0:
					pts.append(pts[0])
					draw_polyline(pts,INK,15*s,true)
					draw_colored_polygon(path(LETTERS[ch],pos+Vector2(0,10*s),s),INK)
				elif layer==1:
					for j in range(6,0,-1):
						draw_colored_polygon(path(LETTERS[ch],pos+s*Vector2(-0.15*j,j),s),Color("b1420b" if is_gold else "526682"))
				else:
					var colors = PackedColorArray()
					for v in pts:
						var t = (v.y-pos.y)/(100*s)
						colors.append(Color("ffdf58").lerp(Color("ff9300"),t) if is_gold else Color.WHITE.lerp(Color("c4e3fb"),t))
					draw_polygon(pts,colors)
					for j in pts.size():
						var a = pts[j]
						var b = pts[(j+1)%pts.size()]
						if b.x>a.x and b.y==a.y: draw_line(a,b,Color("ffffff99"),s*2.2,true)
					if ch=="B":
						for hole in ["b1","b2"]:
							draw_colored_polygon(path(LETTERS[hole],pos,s),INK)

	func glow(c,extent,tint):
		draw_texture_rect(assets.glow,Rect2(c-extent,extent*2),false,tint)

	func robot(key,c,width,rot,anchor=Vector2(0.5,0.5)):
		var tex = assets[key]
		var dim = tex.get_size()*width/tex.get_width()
		draw_set_transform(c,rot)
		draw_texture_rect(tex,Rect2(-dim*anchor,dim),false)
		draw_set_transform(Vector2.ZERO)

	func room():
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		var dim = assets.room.get_size()*maxf(size.x/384,size.y/225)
		draw_texture_rect(assets.room,Rect2((size-dim)*0.5,dim),false,Color("879fcb"))
		draw_rect(Rect2(Vector2.ZERO,size),Color("0208178c"))

	func rays(c,r,amount):
		for i in amount:
			var dir = Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
			var a = dir*r*rng.randf_range(0.2,1.9)
			var b = a*rng.randf_range(1.1,2.5)
			var col = Color("019fee" if dir.x<0 else "ff5800")
			col.a = rng.randf_range(0.05,0.37)
			draw_line(c+a,c+b,col,rng.randf_range(0.001,0.011)*r,true)

	func burst(c,r):
		glow(c,Vector2.ONE*r*0.54,Color("ff39008c"))
		glow(c,Vector2.ONE*r*0.23,Color("ff9400"))
		for i in 175:
			var dir = Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
			dir.x *= 0.72
			var d = pow(rng.randf(),2.1)*1.56
			var a = c+dir*d*r
			var thick = rng.randf_range(0.001,0.008)*r
			var b = a+dir*r*rng.randf_range(0.012,0.24)*pow(1.0-d/1.9,2.0)
			var col = Color("fff6a0").lerp(Color("ff5300"),minf(1,d+rng.randf_range(-0.28,0.24)))
			draw_line(a,b,Color(1,0.23,0.02,0.35),thick*2.2,true)
			draw_line(a,b,col,thick,true)
			if i%4==0: glow(b,Vector2.ONE*thick*7,Color("ffad086d"))
		glow(c,Vector2(0.55,0.022)*r,Color("fff699"))
		glow(c,Vector2.ONE*r*0.14,Color("ffffce"))
		glow(c,Vector2.ONE*r*0.082,Color.WHITE)

	func atmosphere(c,r):
		glow(c+Vector2(-0.73,0.02)*r,Vector2(1.22,1.09)*r,Color("009cfff0"))
		glow(c+Vector2(0.78,-0.04)*r,Vector2(1.21,1.19)*r,Color("ff5805ea"))
		glow(c,Vector2(0.85,0.94)*r,Color("ffa442bb"))
		rays(c,r,250)
		for i in 85:
			var pos = c+Vector2(rng.randf_range(-1.45,1.45),rng.randf_range(-0.9,0.68))*r
			var delta = Vector2(rng.randf_range(-1,1),-1)*rng.randf_range(0.002,0.017)*r
			var hue = Color("ff9945" if pos.x>c.x or i%4==0 else "62dfff")
			glow(pos,Vector2.ONE*delta.length()*2.7,Color(hue,0.42))
			draw_line(pos,pos+delta,Color(hue,0.74),0.003*r,true)
		glow(c+Vector2(0,0.43)*r,Vector2(1.5,0.16)*r,Color("030817ee"))

	func shadow(c,r):
		glow(c,Vector2(0.69,0.163)*r,Color("010615fb"))
		glow(c,Vector2(0.51,0.08)*r,Color("040814f0"))

	func duel(c,r):
		atmosphere(c,r)
		shadow(c+Vector2(-0.5,0.14)*r,r)
		shadow(c+Vector2(0.53,0.226)*r,r)
		robot("blue",c,r,0.11,Vector2(0.954,0.68))
		robot("orange",c,r,-0.13,Vector2(0.025,0.49))
		burst(c,r*0.68)

	func _draw():
		rng.seed = 6532
		var w = size.x
		var h = size.y
		if kind=="Library/Logo":
			title(size*Vector2(0.502,0.498),w*0.94,true)
			return
		if kind.begins_with("Icons"):
			if kind=="Icons/Community":
				draw_rect(Rect2(Vector2.ZERO,size),INK)
				glow(size*0.5,size*0.77,Color("276588"))
			robot("mark",size*0.5,w*0.97,0.0)
			return
		room()
		match kind:
			"Library/Hero":
				duel(size*Vector2(0.523,0.575),w*0.373)
			"Store/Main":
				duel(size*Vector2(0.499,0.667),w*0.501)
				title(size*Vector2(0.505,0.171),w*0.865,false)
			"Store/Page-Background":
				duel(size*Vector2(0.5,0.45),w*0.56)
				draw_rect(Rect2(Vector2.ZERO,size),Color("031020a3"))
				glow(size*Vector2(0.50,0.98),size*Vector2(1.6,0.84),Color("06101f"))
			"Store/Vertical","Library/Capsule":
				var c = size*Vector2(0.44,0.679)
				atmosphere(c,w*0.77)
				shadow(c+Vector2(-0.32,0.06)*w,w*0.72)
				shadow(c+Vector2(0.4,0.254)*w,w)
				robot("blue",c,w*0.71,0.22,Vector2(0.95,0.65))
				robot("orange",c,w*0.91,-0.055,Vector2(0.036,0.41))
				burst(c,w*0.51)
				title(size*Vector2(0.51,0.243),w*0.835,true)
			"Store/Small","Store/Header":
				var c = size*Vector2(0.512,0.598)
				atmosphere(c,w*0.52)
				shadow(c+Vector2(0.27,0.10)*w,w*0.6)
				robot("orange",c,w*0.498,-0.20,Vector2(0.045,0.49))
				burst(c,w*0.26)
				title(size*Vector2(0.266,0.494),w*0.47,true)
			"Library/Header":
				var c = size*Vector2(0.531,0.531)
				atmosphere(c,w*0.56)
				shadow(c+Vector2(0.21,0.142)*w,w*0.5)
				robot("close",c,w*0.49,-0.104,Vector2(0.15,0.50))
				burst(c,w*0.26)
				title(size*Vector2(0.267,0.49),w*0.464,true)

# Preview only. No review labels are included in the Steam uploads.
class Review extends Control:
	static var pics = {}
	var textures = []
	func item(key,x,y,width,label):
		var img = pics[key].duplicate()
		img.resize(width,roundi(float(width)*img.get_height()/img.get_width()),Image.INTERPOLATE_LANCZOS)
		var tex = ImageTexture.create_from_image(img)
		textures.append(tex)
		draw_texture(tex,Vector2(x,y))
		if label.is_empty(): return
		draw_string(ThemeDB.fallback_font,Vector2(x,y-13),label,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("d6e8fc"))

	func _draw():
		draw_rect(Rect2(0,0,1440,1910),Color("0c131e"))
		draw_rect(Rect2(40,34,8,31),Color("ffae15"))
		draw_string(ThemeDB.fallback_font,Vector2(64,61),"BYTE CLUB    /    STEAM ARTWORK",HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("ffb522"))
		item("Store/Main",40,129,904,"Main capsule")
		item("Store/Vertical",968,129,432,"Vertical capsule")
		item("Store/Header",40,710,668,"Store header")
		item("Library/Header",732,710,668,"Library header")
		item("Library/Capsule",40,1084,360,"Library capsule")
		item("Library/Hero",424,1084,976,"Library hero")
		item("Library/Logo",424,1460,304,"Library logo")
		item("Store/Small",758,1460,462,"Small capsule")
		item("Store/Small",1256,1460,120,"At 120 × 45")
		item("Store/Page-Background",40,1692,323,"Page background")
		item("Icons/Community",424,1692,184,"App icon")
		item("Icons/Shortcut",665,1692,184,"Shortcut icon")
		item("Library/Hero",881,1692,519,"Library layout preview")
		item("Library/Logo",892,1789,109,"")
