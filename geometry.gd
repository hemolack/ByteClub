extends RefCounted
const Parts = preload("res://parts.gd")

const Art = preload("res://paint_art.gd")
const Coating = preload("res://coating.gdshader")
const BODY_PAINT = "@body"
const ACCENT = "@accent"
const F = Parts.Frame
const W = Parts.Weapon
const DARK = "161d26"
const RUBBER = "0b1016"
const EDGE = "405064"
const STEEL = "9bafbf"
const LIGHT = "92edff"
const X = Vector3(0,0,PI/2)
const Z = Vector3(PI/2,0,0)
var mats := {}
var meshes := {}

func material(color:String, glow:=0.0) -> StandardMaterial3D:
	var key = color+str(glow)
	if not mats.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.roughness = 0.46 if color != RUBBER else 0.96
		m.metallic = 0.52 if color in [STEEL,EDGE,DARK] else 0.13
		if glow:
			m.emission_enabled = true
			m.emission = Color(color)
			m.emission_energy_multiplier = glow
		mats[key] = m
	return mats[key]

func pivot(root:Node, pos:Vector3, rot:=Vector3.ZERO) -> Node3D:
	var node = Node3D.new()
	root.add_child(node)
	node.position = pos
	node.rotation = rot
	return node

func mesh(root:Node, shape:Mesh, pos:Vector3, color:String, rot:Vector3, glow:float) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = shape
	if color in [BODY_PAINT,ACCENT]:
		node.set_meta("coat",color)
	else:
		node.material_override = material(color,glow)
	root.add_child(node)
	node.position = pos
	node.rotation = rot
	return node

func box(root:Node, pos:Vector3, size:Vector3, color:String, rot:=Vector3.ZERO, glow:=0.0) -> MeshInstance3D:
	if not meshes.has(size):
		var shape = BoxMesh.new()
		shape.size = size
		meshes[size] = shape
	return mesh(root,meshes[size],pos,color,rot,glow)

func cyl(root:Node, pos:Vector3, radius:float, height:float, color:String, rot:=Vector3.ZERO, segments:=32, glow:=0.0) -> MeshInstance3D:
	var key = [radius,height,segments]
	if not meshes.has(key):
		var shape = CylinderMesh.new()
		shape.radial_segments = segments
		shape.top_radius = radius
		shape.bottom_radius = radius
		shape.height = height
		meshes[key] = shape
	return mesh(root,meshes[key],pos,color,rot,glow)

func ring(root:Node, pos:Vector3, radius:float, width:float, color:String, glow:=0.0, rot:=Vector3.ZERO):
	var shape = TorusMesh.new()
	shape.inner_radius = radius-width
	shape.outer_radius = radius+width
	shape.rings = 96
	shape.ring_segments = 8
	return mesh(root,shape,pos,color,rot,glow)

func stencil(root:Node, string:String, pos:Vector3, size:float, color:String, rot:=Vector3.ZERO):
	var label = Label3D.new()
	label.text = string
	label.font_size = 96
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Arial Black","Impact","DejaVu Sans"])
	font.font_weight = 900
	label.font = font
	label.pixel_size = size/96.0
	label.outline_size = 0
	label.modulate = Color(color)
	label.rotation = rot
	label.position = pos
	root.add_child(label)

func tire(root:Node, pos:Vector3, side:int, drive:int, paint:String):
	var wheel = pivot(root,pos)
	wheel.set_meta("hardware",true)
	var r = 0.36 if drive == 3 else 0.47
	cyl(wheel,Vector3.ZERO,r,0.42,RUBBER,X)
	if drive != 1 and drive != 3:
		for j in 18:
			var a = j*TAU/18
			box(wheel,Vector3(0,cos(a),sin(a))*r,Vector3(0.45,0.067,0.10),DARK if drive == 2 else "20252b",Vector3(a,0,0.35 if drive == 2 else 0))
	for x in [[0.211,r*0.86,DARK],[0.224,r*0.68,EDGE],[0.237,r*0.56,paint],[0.248,r*0.39,DARK],[0.265,r*0.21,STEEL]]:
		cyl(wheel,Vector3(x[0]*side,0,0),x[1],0.028,x[2],X,16)
	for j in 6:
		var a = j*TAU/6
		cyl(wheel,Vector3(0.26*side,cos(a)*r*0.49,sin(a)*r*0.49),0.022,0.03,RUBBER,X,6)
	return wheel

# Save each surface's original transform so the artwork and scratches stay
# on that part as it moves, spins, bends or detaches.
func coat_robot(bot:Node3D,hull:Node3D,b:Dictionary):
	var texture_view = SubViewport.new()
	texture_view.size = Vector2i(768,768)
	texture_view.transparent_bg = true
	texture_view.disable_3d = true
	texture_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	bot.add_child(texture_view)
	var art = Art.new()
	art.size = Vector2(768,768)
	art.build = b
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Arial Black","DejaVu Sans"])
	font.font_weight = 900
	art.font = font
	texture_view.add_child(art)
	bot.set_meta("art",art)
	var hardware = {}
	for key in [BODY_PAINT,ACCENT]:
		hardware[key] = StandardMaterial3D.new()
	bot.set_meta("hardware_coats",hardware)
	bot.set_meta("surfaces",[])
	for obj in hull.find_children("*","MeshInstance3D",true,false):
		if not obj.has_meta("coat"):
			continue
		var tag = obj.get_meta("coat")
		var local = obj.transform
		var parent = obj.get_parent()
		var plain = false
		while parent!=hull:
			plain = plain or parent.has_meta("hardware")
			local = parent.transform*local
			parent = parent.get_parent()
		if plain:
			obj.material_override = hardware[tag]
			continue
		var mat = ShaderMaterial.new()
		mat.shader = Coating
		mat.set_shader_parameter("artwork",texture_view.get_texture())
		mat.set_shader_parameter("to_body",local)
		obj.material_override = mat
		bot.get_meta("surfaces").append([tag,mat])
	repaint(bot,b)

func repaint(bot:Node3D,b:Dictionary):
	var art = bot.get_meta("art")
	art.build = b
	art.queue_redraw()
	art.get_parent().render_target_update_mode = SubViewport.UPDATE_ONCE
	var colors = {BODY_PAINT:Color(Parts.body_color(b)),ACCENT:Color(Parts.accent_color(b))}
	for key in colors:
		var mat = bot.get_meta("hardware_coats")[key]
		mat.albedo_color = colors[key]
		mat.roughness = 0.19 if b.look.finish else 0.9
		mat.metallic = 0.15
	for entry in bot.get_meta("surfaces"):
		entry[1].set_shader_parameter("enamel",colors[entry[0]])
		entry[1].set_shader_parameter("gloss",float(b.look.finish))
