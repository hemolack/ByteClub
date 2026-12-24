extends SceneTree

const P = preload("res://parts.gd")
const Duel = preload("res://match.gd")
var g
var failures = 0
var checks = 0

func check(value:bool,title:String):
	checks += 1
	if not value:
		push_error(title)
		failures += 1

func mouse(at:Vector2,pressed:bool):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = at
	root.push_input(event,true)

func click(title:String):
	for control in g.ui.get_children():
		if control is Button and control.text.strip_edges()==title and control.is_visible_in_tree() and not control.disabled:
			var center = control.get_global_rect().get_center()
			mouse(center,true)
			mouse(center,false)
			return
	check(false,"Expected an enabled button for "+title)

func key(code:Key,ctrl:=false,shift:=false):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func drag(a:Vector2,q:Vector2):
	var center = g.designer.board.global_position+g.designer.board.size/2
	var cell = g.designer.Board.GRID
	mouse(center-cell*a,true)
	var event = InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = center-cell*q
	event.relative = (a-q)*cell
	root.push_input(event,true)
	mouse(center-cell*q,false)
	await process_frame

func _init():
	run.call_deferred()

func has_label(value:String) -> bool:
	return g.ui.get_children().any(func(n):return n is Label and n.text==value)

func select_card(index:int):
	var pos = Vector2(1100,268+index*(90 if g.slot=="armor" else 104))
	mouse(pos,true)
	mouse(pos,false)

func check_materials():
	var original = g.build.duplicate(true)
	g.choose("base")
	check(g.ui.get_children().any(func(n):return n is Label and n.text=="Equipped" and n.position.x>1200 and n.position.y<265),"equipped at top right")
	check(g.ui.get_children().any(func(n):return n is Label and n.text.contains("73 hull HP")),"equipped frame keeps stats")
	select_card(1)
	check(g.material_preview==1 and has_label("Requires 3D printer") and has_label("+11"),"compare locked ABS without equipping")
	check(not g.ui.get_children().any(func(n):return n is Button and n.text=="Apply"),"locked materials cannot be applied")
	click("Cancel")
	check(g.build==original and g.slot=="" and g.material_preview==-1,"cancel locked preview")
	g.profile.machines = [0,1,2,3,4]
	g.profile.save()
	g.choose("base")
	select_card(1)
	select_card(3)
	check(g.build==original and has_label("+50") and has_label("+10.40 kg"),"each preview compares against equipped frame")
	select_card(0)
	check(g.material_preview==-1 and not has_label("Change"),"reselect equipped to clear comparison")
	select_card(2)
	click("Tuning")
	check(g.slot=="" and g.material_preview==-1 and g.build==original,"leaving picker discards selection")
	click("Parts")
	g.choose("armor")
	select_card(3)
	check(has_label("+190") and has_label("+9.10 kg") and has_label("Middle"),"steel armor compares both plates and weight class")
	var saved = g.profile.get_script().new()
	saved.path = g.profile.path
	saved.load_data()
	check(g.build==original and saved.build==original,"preview leaves robot and save untouched")
	click("Cancel")
	check(g.build==original and g.slot=="","cancel armor change")
	g.choose("armor")
	select_card(P.EMPTY.armor)
	check(has_label("-98") and has_label("-4.90 kg"),"preview removal of armor")
	key(KEY_ESCAPE)
	check(g.build==original and g.slot=="","escape cancels armor removal")
	for slot in ["base","armor"]:
		g.choose(slot)
		select_card(1)
		click("Apply")
		saved = g.profile.get_script().new()
		saved.path = g.profile.path
		saved.load_data()
		check(g.build[slot]==1 and saved.build==g.build and g.slot=="","apply and persist "+slot)
		g.choose(slot)
		select_card(0)
		click("Apply")
	g.profile.machines = [0]
	g.profile.save()
	check(g.build==original,"restore original materials")

func run():
	g = load("res://main.tscn").instantiate()
	g.profile.path = "user://studio-ui-%d.cfg"%Time.get_ticks_usec()
	root.add_child(g)
	g.muted = true
	g.set_process(false)
	await process_frame
	check(g.section==g.MENU and g.menu.buttons.size()==4,"open at the main menu")
	check(g.view.position==g.MainMenu.ORIGIN and g.stage.model!=null,"main menu shows the active robot")
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(g.section==g.PRACTICE,"keyboard opens practice")
	check(has_label("Light   /   23.05 kg"),"existing rival class and mass in practice")
	click("Change rival")
	check(has_label("Scrapjack") and has_label("Light") and has_label("Peapod"),"original and new Light opponents")
	click("Refits  (35)")
	check(g.rival_refits and has_label("Bouncer"),"browse converted rivals")
	mouse(Vector2(1080,270),true)
	mouse(Vector2(1080,270),false)
	check(g.section==g.PRACTICE and g.skirmish_rival(g.enemy).name=="Bouncer" and g.Weight.of(g.skirmish_rival(g.enemy))==g.Weight.LIGHT,"selected refit fights in player's class")
	click("Change rival")
	check(g.rival_refits and g.rival_page==0,"reopen selected refit")
	click("Open")
	click(">100 kg")
	check(has_label("Scrap Press") and has_label("Freight Train") and has_label("Open"),"Open shows oversized originals")
	mouse(Vector2(1080,716),true)
	mouse(Vector2(1080,716),false)
	check(g.skirmish_open and g.skirmish_rival(g.enemy).name=="Scrap Press" and g.Weight.of(g.skirmish_rival(g.enemy))==g.Weight.OVER,"Open preserves full equipment")
	click("Light  /  35 kg max")
	check(not g.skirmish_open and g.Weight.of(g.skirmish_rival(g.enemy))==g.Weight.LIGHT,"switch back to capped class")
	click("Change rival")
	click("Light originals  (10)")
	mouse(Vector2(1080,270),true)
	mouse(Vector2(1080,270),false)
	check(g.enemy==0,"select original rival by stable ID")
	click("Change rival")
	key(KEY_ESCAPE)
	check(g.section==g.PRACTICE,"back from rivals goes to practice")
	click("Change arena")
	key(KEY_ESCAPE)
	check(g.section==g.PRACTICE,"back from arena goes to practice")
	click("Main menu")
	check(g.menu.selected==1,"return to the last mode for keyboard navigation")
	click("Online")
	check(g.section==5 and has_label("STEAM OFFLINE"),"online opens even when Steam is offline")
	key(KEY_ESCAPE)
	check(g.section==g.MENU,"escape from online returns home")
	click("Career")
	check(g.section==6,"open tournament circuit")
	click("Main menu")
	click("Workshop")
	check(g.section==0 and g.view.position==Vector2(0,82),"workshop restores builder camera")
	check(not g.ui.get_children().any(func(n):return n is Button and n.text in ["Change rival","Enter arena","Change arena","Quick Match"]),"no match controls in builder")
	click("Machines")
	check(g.section==1,"machine upgrades in workshop")
	click("Builder")
	check_materials()
	var original = g.build.duplicate(true)
	mouse(Vector2(1325,216),true)
	mouse(Vector2(1325,216),false)
	await process_frame
	check(g.section==7,"design button")
	var ed = g.designer
	check(not ed.layout_mode and not ed.draft.has("weapons") and not ed.draft.has("drive"),"standalone draft")
	check(P.Structure.hardware(ed.draft).is_empty() and not g.stage.model.has_meta("rigs"),"bare chassis preview")
	check(not g.ui.get_children().any(func(n):return n is Button and n.text.strip_edges() in ["Components","Fit to robot","Apply layout"]),"no assembly actions in studio")
	await drag(Vector2(10,11),Vector2(8,11))
	check([8,11] in ed.draft.custom.outline and [-8,11] in ed.draft.custom.outline,"mirrored drag")
	key(KEY_Z,true)
	check(ed.draft.custom.outline==P.Structure.blank().outline,"undo geometry")
	key(KEY_Z,true,true)
	check([8,11] in ed.draft.custom.outline,"redo keyboard shortcut")
	click("Builder")
	check(ed.leave_prompt and g.section==7,"unsaved edits trigger a prompt")
	key(KEY_ESCAPE)
	check(not ed.modal() and [8,11] in ed.draft.custom.outline,"escape preserves the draft")
	click("Undo")
	click("Draw from scratch")
	check(ed.sketch and not ed.mirror and ed.save_button.disabled,"empty sketch blocks saving")
	click("Undo")
	check(not ed.sketch and ed.mirror and not ed.problem,"restore sketch tool state")
	click("Armor")
	check(ed.tab==ed.ARMOR and ed.tool==ed.VIEW_ONLY,"armor settings have a dedicated panel")
	ed.choose_option(3,"skin",1)
	check(not ed.save_button.disabled and ed.clearance=="","materials do not block authoring")
	click("Undo")
	click("Frame")
	await drag(Vector2(10,0),Vector2(9,0))
	check(ed.draft.custom.outline.size()==6,"insert mirrored points")
	click("Cutouts")
	await drag(Vector2(12,-9),Vector2(9,-4))
	check(ed.draft.custom.cuts.size()==2,"paired wells")
	click("Structure")
	await drag(Vector2(-7,-9),Vector2(-6,1))
	check(ed.draft.custom.braces.size()==2,"braces")
	ed.mode = 1
	click("Hinges")
	await drag(Vector2(0,4),Vector2(0,4))
	check(ed.draft.custom.joints==[[4,1,20]],"hinge placement")
	ed.change("limit",1)
	check(ed.draft.custom.joints[0][2]==25,"adjust the selected hinge")
	click("Pose")
	check(g.stage.model.get_meta("hinges")[0].rotation.x<0,"pose preview")
	ed.name_field.text_changed.emit("")
	check(ed.save_button.disabled,"empty name blocks save")
	ed.name_field.text_changed.emit("UI test")
	key(KEY_S,true)
	click("Design library")
	check(ed.modal() and g.profile.designs.size()==1,"library")
	key(KEY_ESCAPE)
	check(ed.tab==ed.STRUCTURE and ed.tool==ed.HINGE,"library restores editing context")
	click("Design library")
	click("Open")
	check(ed.tab==ed.SHAPE and ed.draft.custom.name=="UI test","reopen saved frame")
	check(not ed.problem and not ed.clearance and g.build==original,"studio never changes the original robot")
	var doc = g.profile.designs[0].duplicate(true)
	click("New chassis")
	check(not ed.dirty() and ed.draft.custom.outline==P.Structure.blank().outline and ed.draft.custom.name!=doc.shape.name,"new chassis starts clean")
	click("Builder")
	check(g.section==0 and g.build==original and g.profile.blueprints.is_empty(),"save without consuming a robot slot")
	var path = g.profile.path
	g.queue_free()
	await process_frame
	g = load("res://main.tscn").instantiate()
	g.profile.path = path
	root.add_child(g)
	g.muted = true
	g.set_process(false)
	await process_frame
	ed = g.designer
	check(g.build==original and g.profile.designs==[doc],"standalone chassis and original robot survive restart")
	click("Workshop")
	click("Blueprints")
	click("New robot")
	check(g.profile.blueprints==[original] and g.build.weapons.is_empty(),"new robot preserves original")
	click("Use frame")
	check(g.section==0 and g.build.has("custom") and g.build.custom==doc.shape,"reuse a saved frame on a later robot")
	check(g.build.weapons.is_empty() and g.build.utilities.is_empty() and g.build.sources==0 and P.Structure.hardware(g.build).is_empty(),"no equipment transferred")
	g.choose("armor")
	select_card(P.EMPTY.armor)
	var skins = P.stats(g.build).design.skins
	check(has_label("-%d"%(skins[0].hp+skins[1].hp)) and g.profile.designs[0]==doc,"custom armor comparison preserves saved chassis")
	click("Cancel")
	g.equip("drive",0)
	g.equip("power",0)
	g.equip("weapon",0)
	g.equip("tool",1)
	g.choose("")
	click("Layout")
	check(ed.layout_mode and ed.tab==ed.COMPONENTS,"component placement is a separate builder screen")
	await drag(Vector2(0,-6),Vector2(-6,0))
	check(ed.conflicts.size()==2 and ed.save_button.disabled and ed.status_label.text.contains("P1"),"both overlapping parts highlighted")
	click("Undo")
	key(KEY_RIGHT)
	check(P.Structure.anchor(ed.draft.custom,2,0)==Vector2(-1,-6),"keyboard nudge")
	click("Undo")
	click("Redo")
	check(P.Structure.anchor(ed.draft.custom,2,0)==Vector2(-1,-6),"redo nudge")
	click("Undo")
	await drag(Vector2(0,-6),Vector2(1,-6))
	check(P.Structure.anchor(ed.draft.custom,2,0)==Vector2(1,-6),"move power source")
	click("Apply layout")
	check(g.section==0 and g.build.custom.slots.size()==1 and g.profile.designs[0]==doc,"layout changes only the active robot")
	check(P.design_of(g.build)==doc and g.profile.blueprints[0]==original,"component anchors excluded from standalone design")
	P.Structure.put(g.build.custom,2,0,Vector2(-6,0))
	g.redraw()
	check(P.missing(g.build)=="frame","builder detects overlapping components")
	click("Resolve component layout")
	check(ed.layout_mode and ed.conflicts.size()==2,"builder points to placement conflicts")
	click("Builder")
	var equipped = g.build.duplicate(true)
	click("Blueprints")
	click("Chassis Studio")
	check(not ed.layout_mode and not ed.clearance and ed.conflicts.is_empty() and not ed.save_button.disabled,"robot conflicts never block a new frame")
	check(ed.draft.custom.outline==P.Structure.blank().outline,"fresh studio even with custom robot equipped")
	click("Design library")
	click("Open")
	check(ed.draft.custom.slots.is_empty() and ed.clearance=="" and ed.conflicts.is_empty(),"no robot layout in reopened frame")
	ed.change("height",1)
	check(g.build==equipped and g.profile.designs[0]==doc,"edits are isolated")
	click("Blueprints")
	click("Discard edits")
	check(g.section==2 and g.build==equipped,"return to blueprints without changing active robot")
	click("Builder")
	click("Resolve component layout")
	await drag(Vector2(-6,0),Vector2(1,-6))
	click("Apply layout")
	check(P.Structure.clearance(g.build)=="" and g.profile.designs[0]==doc,"resolve placement without changing the saved frame")
	g.choose("weapon")
	await process_frame
	g.choose("")
	g.start_duel(Duel.new(g.build,P.starter(),0,302))
	await process_frame
	var sim = g.sim
	check(g.intro.names[0]==g.build.name.to_upper() and g.intro.specs[0].contains("UI TEST"),"custom chassis intro")
	for i in 5:
		g._process(0.1)
	check(not g.sfx.cooldown.has("slam"),"title card obeys mute")
	key(KEY_SPACE)
	check(g.intro==null and sim.time==0,"Space skips the local intro without starting the clock")
	var a = sim.bots[0]
	var mesh = g.stage.fighters[0]
	var hit = {"damage":200,"weapon":P.Weapon.HAMMER,"deflect":false,"hazard":"TEST","target":0,
		"fire":false,"strike":false,"tool":0,"strip":false,"contact":a.pos}
	Duel.Components.hit(a,hit,Vector2(-1,1))
	g.stage.burst(sim,hit)
	check(mesh.get_meta("plates")[0]==null,"armor detaches")
	Duel.Components.damage(a,a.supports[0],90,{})
	Duel.Components.damage(a,a.joints[0],90,{})
	g.stage.animate(sim,0.02)
	g.update_hud()
	check(not mesh.get_meta("hinges")[0].visible and mesh.get_meta("braces")[0]==null,"missing pod and brace")
	for i in 250:
		sim.step()
		for e in sim.events:
			g.stage.burst(sim,e)
		g.stage.animate(sim,Duel.DT)
		if i%60==0:
			g.update_hud()
			await process_frame
	check(not a.arms[0].working,"detached weapon remains offline")
	g.garage()
	g.equip("frame",0)
	check(not g.build.has("custom"),"back to stock frame")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.profile.path))
	g.queue_free()
	await process_frame
	print("Studio UI: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
