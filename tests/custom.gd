extends SceneTree

const P = preload("res://parts.gd")
const S = P.Structure
const Profile = preload("res://profile.gd")
const Duel = preload("res://match.gd")
const Wire = preload("res://match_wire.gd")
const Components = Duel.Components
const Workshop = preload("res://chassis_workshop.gd")
const ALL = [0,1,2,3,4]
var checks = 0
var failed = 0

class FakeUGC:
	extends RefCounted
	signal item_created(result,id,terms)
	signal item_updated(result,terms,id)
	signal item_downloaded(result,id,app)
	var path = ""
	var preview = ""
	var submitted = false
	var ready = false
	var overlay = ""
	var tag = "Chassis"
	var downloading = false
	func loggedOn(): return true
	func getAppID(): return 480
	func createItem(_app,_type): item_created.emit(1,123,false)
	func startItemUpdate(app,id): return 77 if app==480 and id==123 else -1
	func setItemTitle(handle,title): return handle==77 and title.begins_with("Byte Club") and title.contains("Cobra")
	func setItemDescription(_h,description): return "Byte Club" in description
	func setItemTags(_h,tags,_admin): return tag in tags and "Byte Club" in tags
	func setItemContent(_h,folder):
		path = folder
		return path.is_absolute_path()
	func setItemPreview(_h,file):
		preview = file
		return FileAccess.file_exists(file)
	func setItemVisibility(_h,visibility): return visibility==0
	func submitItemUpdate(_h,_note): submitted = true
	func activateGameOverlayToWebPage(url,_mode): overlay = url
	func getSubscribedItems(_disabled): return [123]
	func getItemState(_id): return 4 if ready else 0
	func getItemInstallInfo(_id): return {"folder":path,"ret":true}
	func downloadItem(_id,_now):
		downloading = true
		return true

func check(condition:bool,why:String):
	checks += 1
	if not condition:
		failed += 1
		push_error(why)

func sample():
	var b = P.starter()
	var d = S.blank()
	d.name = "Cobra"
	d.cuts = [[-12,-8,-9,-4],[9,-8,12,-4]]
	d.joints = [[4,1,25],[8,2,15]]
	d.braces = [[-8,-7,-8,1],[8,-7,8,1]]
	d.slope = 4
	d.skins[0] = [2,2]
	b.custom = d
	return b

func geometry():
	var b = sample()
	var d = b.custom
	check(S.problem(d)=="","valid geometry "+S.problem(d))
	check(not S.inside(d,Vector2(-9.5,-6)) and S.inside(d,Vector2(0,-6)),"wheel wells")
	check(P.valid(b,ALL) and not P.valid(b,[0]),"material unlocks")
	check(P.missing(b)=="","ready for combat "+P.missing(b))
	var s = P.stats(b)
	check(is_equal_approx(s.design.area,432.0),"mesh area minus wells")
	check(s.design.skins[0].hp>s.design.skins[1].hp,"asymmetric armor")
	var balanced = b.duplicate(true)
	balanced.custom.skins[0] = [-1,0]
	check(s.design.watts==720 and s.design.com.x<P.stats(balanced).design.com.x,"servo draw and asymmetric balance")
	var heavy = b.duplicate(true)
	heavy.custom.height = 12
	check(P.stats(heavy).mass>s.mass and P.stats(heavy).drive>s.drive,"volume changes mass and demand")
	var old = b.duplicate(true)
	P.fit(old,"frame",0)
	check(not old.has("custom") and old.weapons==b.weapons,"switch to stock")
	var remote = JSON.parse_string(JSON.stringify(b))
	check(Wire.blueprint(remote)==b,"network blueprint round trip")
	remote.custom.outline[0][1] = 12345
	check(Wire.blueprint(remote).is_empty(),"reject out-of-range vertices")
	for invalid in [{"joints":[[0,0,5]]},{"outline":[[-8,-8],[8,8],[-8,8],[8,-8]]},{"name":""},{"slots":[[1,0,0,0],[1,0,3,0]]},{"braces":[[0,2,0,9]]},{"cuts":[[-12,-2,12,1]]},{"height":INF},{"skins":[[0,99],[0,1]]},{"slope":"bad"}]:
		var shape = d.duplicate(true)
		shape.merge(invalid,true)
		check(S.decode(shape).is_empty(),"reject "+str(invalid))
	S.put(d,2,0,Vector2(-6,0))
	check(P.missing(b)=="frame" and S.clearance(b).contains("overlaps"),"source and motor collision")
	S.put(d,2,0,Vector2(0,-5))
	check(not S.clearance(b),"move battery")
	b.utilities[0].x = b.weapons[0].x
	check(S.clearance(b).contains("overlaps"),"mount collision")
	var internal = S.blank()
	internal.cuts = [[3,3,6,6]]
	check(S.decode(internal)!= {} and not S.inside(internal,Vector2(4,4)),"internal opening")

func storage():
	var profile = Profile.new()
	profile.path = "user://studio-test-%d.cfg"%Time.get_ticks_usec()
	profile.machines = ALL.duplicate()
	profile.build = sample()
	S.put(profile.build.custom,2,0,Vector2(1,-6))
	var frame = P.design_of(profile.build)
	check(frame.shape.slots.is_empty() and not profile.build.custom.slots.is_empty(),"standalone frame omits robot positions")
	# Simulate a pre-separation library entry alongside a complete robot.
	profile.designs = [frame.duplicate(true)]
	profile.designs[0].shape.slots = profile.build.custom.slots.duplicate(true)
	profile.store_build()
	check(profile.career.register(profile),"career registration")
	var b = profile.career.fresh()
	Components.damage(b,b.motors[1],12,{})
	Components.damage(b,b.supports[0],9,{})
	profile.career.record_damage(b)
	check(profile.career.quote()[0]>0 and profile.career.quote()[1]>0,"repair groups")
	check(profile.save(),"save custom profile")
	var loaded = Profile.new()
	loaded.path = profile.path
	loaded.load_data()
	check(loaded.designs==[frame],"legacy frame loads without robot positions")
	check(loaded.build==profile.build and loaded.blueprints==profile.blueprints,"garage retains robot and blueprint positions")
	check(loaded.career.entry==profile.build and loaded.career.wear==profile.career.wear,"career restored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))

func combat():
	var sim = Duel.new(sample(),P.starter(),0,42)
	var a = sim.bots[0]
	var b = sim.bots[1]
	check(a.motors.size()==2 and a.joints.size()==2 and a.supports.size()==2,"structural components")
	check(a.arms[0].zone==2 and a.packs[0].pos==Vector2(0,-0.75),"component positions")
	b.pos = a.pos+sim.forward(a)*2.5
	var actions = sim.attacks(0,a,b)
	check(actions.any(func(e):return e.get("hazard")=="LIFTER") and actions.any(func(e):return e.get("hazard")=="STRIKER"),"active hinges")
	for action in actions:
		sim.resolve(action)
	check(b.vz>0 and a.joints[0].angle<0,"hinge transfer")
	var row = Wire.snapshot(sim).bots[0]
	var other = Duel.new(sample(),P.starter(),0,42).bots[0]
	check(Wire.correct(other,row) and other.joints[0].angle==a.joints[0].angle,"hinge sync")
	var e = {"damage":500,"weapon":P.Weapon.HAMMER,"deflect":false}
	Components.hit(a,e,Vector2(-1,-0.4))
	check(a.dents[0].z>0 and a.dents[1]==Vector3.ZERO,"localized dent")
	check(a.panels[0].hp==0 and a.hp==a.s.hp and a.supports[0].hp>0,"armor absorbs entire strike")
	e.damage = 35
	Components.hit(a,e,Vector2(-1,-0.4))
	check(a.supports[0].hp==0 and e.damage<35 and a.supports[1].hp>0,"localized brace failure")
	var before = a.mass
	e.damage = 20
	Components.hit(a,e,Vector2(-0.3,0.7))
	check(a.joints[0].hp==0 and a.joints[1].hp==0 and not a.arms[0].working and a.mass<before,"pod loss cascades to attached parts")
	Components.damage(a,a.motors[0],40,{})
	check(a.pull>0 and a.wheel<0.5,"motor fault")
	for seed_value in 5:
		var duel = Duel.new(sample(),sample(),seed_value%3,seed_value+1)
		for tick in 4200:
			if duel.result!=-1:
				break
			duel.step()
		check(duel.result!=-1 and duel.bots[0].mass>0 and duel.bots[1].pos.is_finite(),"complete match")

func workshop():
	var w = Workshop.new()
	var api = FakeUGC.new()
	var doc = P.design_of(sample())
	S.put(doc.shape,2,0,Vector2(3,-3))
	doc.private_data = "excluded"
	w.attach(api)
	w.browse()
	check(api.overlay.contains("searchtext=Byte+Club"),"Byte Club Workshop search")
	w.publish(doc)
	check(api.submitted and w.pending.id==123,"publish stages")
	check(DirAccess.get_files_at(api.path)==PackedStringArray([Workshop.FILE]) and api.preview.get_base_dir()!=api.path,"isolated content")
	var published = FileAccess.get_file_as_string(api.path.path_join(Workshop.FILE))
	check(not published.contains("private_data"),"strip extra fields")
	check(JSON.parse_string(published).shape.slots.is_empty(),"strip legacy robot anchors from Workshop chassis")
	w.refresh()
	check(api.downloading and w.items.is_empty(),"subscription download")
	api.ready = true
	api.item_downloaded.emit(1,123,480)
	check(w.items==[P.design_of(sample())],"import subscribed item")
	var file = FileAccess.open(api.path.path_join(Workshop.FILE),FileAccess.WRITE)
	file.store_string("x".repeat(Workshop.MAX_BYTES+1))
	file.close()
	check(w.read_item(api.path).is_empty(),"oversized file rejected")
	api.item_updated.emit(1,false,456)
	check(not w.pending.is_empty(),"ignore unrelated callback")
	api.item_updated.emit(1,true,123)
	check(w.pending.is_empty() and w.status.contains("agreement") and api.overlay.contains("123") and not DirAccess.dir_exists_absolute(api.path),"completion and cleanup")

	api.tag = "Tactics"
	var program = P.Tactics.preset()
	P.Tactics.upgrade(program)
	var tactics = {"format":"byte_tactics_1","name":"Cobra","program":program,"private_data":true}
	w.publish(tactics)
	check(api.submitted and w.pending.tag=="Tactics","Publish independent program")
	check(DirAccess.get_files_at(api.path)==PackedStringArray([Workshop.TACTICS_FILE]),"Tactics gets its own data file")
	tactics.erase("private_data")
	w.refresh()
	check(w.items.is_empty() and w.programs==[tactics],"Round trip only program and name")
	api.item_updated.emit(1,false,123)
	check(w.pending.is_empty() and not DirAccess.dir_exists_absolute(api.path),"Clean tactics staging files")
	program.nodes[0][2] = 0
	check(w.tactic_doc(tactics).is_empty(),"Reject subscribed program loop")

func _init():
	geometry()
	storage()
	combat()
	workshop()
	print("Chassis Studio: %d checks, %d failures"%[checks,failed])
	quit(int(failed>0))
