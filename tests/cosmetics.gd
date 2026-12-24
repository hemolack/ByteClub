extends SceneTree

const Art = preload("res://paint_art.gd")
const Parts = preload("res://parts.gd")
const Profile = preload("res://profile.gd")
const L = Parts.Livery
const Weight = preload("res://weight_class.gd")
const Wire = preload("res://match_wire.gd")
var checks := 0
var errors := 0

func _init():
	run.call_deferred()

func check(ok:bool,why:String):
	checks += 1
	if not ok:
		errors += 1
		push_error(why)

func milestones():
	check(L.PATTERNS.size()==52 and L.DECALS.size()==100,"Catalog counts")
	check(L.CLASSES==Weight.NAMES.slice(0,Weight.OPEN+1),"Reward classes match game divisions")
	check(L.owned(0,{}).size()==2 and L.owned(1000,{}).size()==16,"Solo totals cannot bypass new milestones")
	var profile = Profile.new()
	for mode in L.MODES.size():
		for division in L.CLASSES.size():
			var block = mode*5+division
			var first = 8+2*block
			var badge = 8+4*block
			for n in range(1,9):
				# Lose the first bout, then earn five wins, then two losses.
				var wins = clampi(n-1,0,5)
				profile.record_fight(mode,division,n>1 and n<=6)
				for i in 2:
					check(L.unlocked(L.PATTERNS[first+i],0,profile.progress)==(wins>=[1,5][i]),"Pattern %d after %d bouts"%[first+i,n])
				for i in 4:
					check(L.unlocked(L.DECALS[badge+i],0,profile.progress)==[true,wins>=2,wins>=3,n>=8][i],"Decal %d after %d bouts"%[badge+i,n])
				check(L.unlocked(L.PATTERNS[48+mode],0,profile.progress)==(division==Weight.OPEN and wins>0),"Mastery requires every division")
				if block<19:
					check(not L.unlocked(L.DECALS[badge+4],0,profile.progress),"Do not credit neighboring class")
	check(L.owned(22,profile.progress).size()==140,"Tournament rewards require player round wins")
	for league in 4:
		profile.career.league = league
		for r in range(1,4):
			profile.record_fight(L.CAREER,Weight.OPEN,true,r)
			check(L.owned(22,profile.progress).size()==140+league*3+r,"League %d round %d"%[league,r])
	var all = L.owned(22,profile.progress)
	for name in all:
		check(all.count(name)==1,"Unique reward "+name)
	var promoted = Profile.new()
	promoted.career.league = 3
	promoted.record_fight(L.CAREER,Weight.OPEN,true,2)
	for i in 12:
		check(L.unlocked(L.DECALS[88+i],0,promoted.progress)==(i%3<2),"Promoted players can still earn earlier rounds")
	return profile

func persistence(profile):
	profile.path = "user://cosmetic-tests-%d.cfg"%Time.get_ticks_usec()
	profile.wins = 22
	profile.build.look.pattern = 51
	profile.build.look.decals = [L.sticker(99)]
	profile.store_build()
	check(profile.career.register(profile),"Newly earned paint can enter a tournament")
	check(profile.save(),"Save painted build")
	var restored = Profile.new()
	restored.path = profile.path
	restored.load_data()
	check(restored.progress==profile.progress and restored.build==profile.build,"Round trip counters and equipped paint")
	check(restored.career.entry==profile.build and restored.blueprints==[profile.build],"Restore tournament and plans with earned paint")
	check(not Parts.valid(profile.build,[0],999),"Local ownership enforced")
	check(Wire.blueprint(JSON.parse_string(JSON.stringify(profile.build)))==profile.build,"Online accepts highest valid art IDs")
	profile.build.look.decals[0].id = 100
	check(Wire.blueprint(profile.build).is_empty(),"Out-of-range decal rejected")
	profile.build.look.decals.clear()
	profile.build.look.pattern = 52
	check(Wire.blueprint(profile.build).is_empty(),"Out-of-range pattern rejected")
	var old = ConfigFile.new()
	var legacy = Parts.starter()
	legacy.look.pattern = 7
	legacy.look.decals = [L.sticker(7)]
	old.set_value("garage","wins",22)
	old.set_value("garage","build",legacy)
	old.save(profile.path)
	restored = Profile.new()
	restored.path = profile.path
	restored.load_data()
	check(restored.build==legacy and restored.progress.is_empty(),"Preserve older saves without fabricating class history")
	old.set_value("garage","progress",{"0/0/wins":"invalid","1/0/fights":-1,"league0":8})
	old.save(profile.path)
	restored.load_data()
	check(restored.progress.is_empty(),"Ignore malformed counters")
	DirAccess.remove_absolute(profile.path)

func gallery():
	var game = load("res://main.tscn").instantiate()
	game.profile.path = "user://paint-ui-%d.cfg"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.garage(game.PRACTICE)
	game.set_open(true)
	game.fight()
	game.sim.result = 0
	game.finish()
	game.finish()
	check("Halftone pattern" in game.prizes and "D8 decal" in game.prizes and game.profile.wins==1,"Open practice win, recorded once")
	game.garage(0)
	game.change_tab(2)
	game.paint_page(1)
	game.ui.get_node("art_mode").item_selected.emit(2)
	game.ui.get_node("art_class").item_selected.emit(5)
	game.ui.get_node("art_status").item_selected.emit(1)
	var options = game.ui.get_children().filter(func(n): return n is Art)
	check(options.size()==1 and options[0].item==16,"Filter by Practice, Open and unlocked")
	game.choose_art(false,17)
	check(game.build.look.pattern==0,"Locked filtered pattern rejected")
	game.choose_art(false,16)
	check(game.build.look.pattern==16,"Select using the stable pattern ID")
	game.paint_page(2)
	game.layer_action("add")
	game.gallery_page(12)
	options = game.ui.get_children().filter(func(n): return n is Art)
	check(options.size()==4 and options.back().item==99,"Last decal page")
	game.choose_art(true,24)
	check(game.build.look.decals.back().id==24,"Select rewarded decal")
	DirAccess.remove_absolute(game.profile.path)
	game.queue_free()
	await process_frame

func run():
	var profile = milestones()
	persistence(profile)
	await gallery()
	print("Paint rewards: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
