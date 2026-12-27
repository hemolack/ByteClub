extends RefCounted
const Parts = preload("res://parts.gd")
const Career = preload("res://career.gd")
const Livery = Parts.Livery
var career = Career.new()
var achievements = preload("res://achievements.gd").new()
signal garage_saved
var build := Parts.starter()
var machines := [0]
var cash := 0
var wins := 0
var progress := {}
var losses := 0
var designs := []
var blueprints := []
var programs := {}
var bot_sharing := false
var muted := false
const DEFAULT_PATH = "user://garage.cfg"
var path := DEFAULT_PATH

func load_data():
	var file = ConfigFile.new()
	# Renaming the application moves user://. Only fall back for a missing
	# default garage, never for test profiles or an existing Byte Club save.
	var source = path
	if path==DEFAULT_PATH and not FileAccess.file_exists(path):
		source = OS.get_user_data_dir().get_base_dir().path_join("Robot Fighters/garage.cfg")
	if file.load(source) != OK:
		return
	var owned = file.get_value("garage","machines",[])
	if owned is Array:
		for i in owned:
			if i is int and i > 0 and i < Parts.SHOPS.size() and i not in machines:
				machines.append(i)
	for key in ["cash","wins","losses"]:
		var v = file.get_value("garage",key,0)
		if v is int:
			set(key,maxi(v,0))
	# Load earned cosmetics before validating any of the player's paint.
	var counters = file.get_value("garage","progress",{})
	progress.clear()
	if counters is Dictionary:
		for mode in Livery.MODES.size():
			for division in Livery.CLASSES.size():
				for goal in [Livery.Goal.FIGHTS,Livery.Goal.WINS]:
					var key = Livery.key(mode,division,goal)
					if counters.get(key) is int and counters[key]>0:
						progress[key] = mini(counters[key],Livery.FIGHT_TARGET if goal==Livery.Goal.FIGHTS else Livery.WIN_TARGET)
		for league in Livery.LEAGUES.size():
			var key = "league%d"%league
			if counters.get(key) is int and counters[key] in [1,2,3]:
				progress[key] = counters[key]
	bot_sharing = file.get_value("garage","bot_sharing",false) == true
	var saved = file.get_value("garage","build",{})
	if saved is Dictionary:
		var migrated = load_build(saved)
		if not migrated.is_empty():
			build = migrated
	var shapes = file.get_value("garage","designs",[])
	if shapes is Array:
		for shape in shapes:
			var doc = Parts.read_design(shape)
			if not doc.is_empty():
				designs.append(doc)
	var library = file.get_value("garage","programs",{})
	if library is Dictionary and Parts.Tactics.WORKSTATION in machines:
		for title in library:
			if title is String and title.length() in range(1,25) and programs.size()<12:
				var program = Parts.Tactics.decode(library[title])
				if program:
					programs[title] = program
	var plans = file.get_value("garage","blueprints",[])
	if plans is Array:
		for plan in plans:
			if plan is Dictionary and blueprints.size()<6:
				var migrated = load_build(plan)
				if not migrated.is_empty():
					blueprints.append(migrated)
	var restored = Career.new()
	career = restored if restored.restore(file.get_value("career","circuit",{}),machines,wins,progress) else Career.new()
	# Old saves preserve the current bracket and world titles, but have
	# no record of which weight or mode earned the lifetime win count.
	if career.titles>0:
		credit_rounds(Career.WORLD,3)
	for r in range(1,career.grid.size()):
		if career.grid[r][0]==Career.PLAYER:
			credit_rounds(career.league,r)
	muted = file.get_value("garage","muted",false) == true
	achievements.restore(file.get_value("garage","achievements",{}))
	achievements.scan(self)

# A Workshop copy can retain borrowed gear for local practice. Normal
# equipment and paint unlocks still govern fabrication, Career and Online.
func load_build(robot:Dictionary) -> Dictionary:
	if robot.get("workshop_copy")==true:
		return robot if practice_valid(robot) else {}
	return Parts.migrate(robot,machines,wins,progress)

func practice_valid(robot:Dictionary) -> bool:
	if robot.get("workshop_copy")==true:
		return Parts.valid(robot,range(Parts.SHOPS.size()),0,{},false)
	return Parts.valid(robot,machines,wins,progress)

func borrowed(robot:Dictionary) -> bool:
	return robot.get("workshop_copy")==true and not Parts.valid(robot,machines,wins,progress)

func save() -> bool:
	var file = ConfigFile.new()
	for key in ["build","machines","cash","wins","losses","blueprints","programs","designs","bot_sharing","muted","progress"]:
		file.set_value("garage",key,get(key))
	file.set_value("career","circuit",career.data())
	achievements.scan(self)
	file.set_value("garage","achievements",achievements.data())
	if file.save(path)!=OK:
		return false
	garage_saved.emit()
	return true

func purchase(i:int) -> bool:
	if i < 1 or i >= Parts.SHOPS.size() or i in machines or cash < Parts.SHOPS[i][1]:
		return false
	cash -= Parts.SHOPS[i][1]
	machines.append(i)
	return true

func reward(result:int, rival:int):
	award(result,Parts.RIVALS[rival][1])

func award(result:int,prize:int):
	if result == 0:
		cash += prize
		wins += 1
	elif result == 1:
		losses += 1

func record_fight(mode:int,division:int,won:bool,round_number:=0):
	if mode<0 or mode>=Livery.MODES.size() or division<0 or division>=Livery.CLASSES.size():
		return
	var played = Livery.key(mode,division,Livery.Goal.FIGHTS)
	progress[played] = mini(Livery.FIGHT_TARGET,progress.get(played,0)+1)
	if won:
		var victories = Livery.key(mode,division,Livery.Goal.WINS)
		progress[victories] = mini(Livery.WIN_TARGET,progress.get(victories,0)+1)
		if mode==Livery.CAREER and round_number in [1,2,3]:
			credit_rounds(career.league,round_number)

func credit_rounds(league:int,round_number:int):
	# Promotion is permanent. Higher leagues also satisfy earlier goals.
	for tier in range(league+1):
		var key = "league%d"%tier
		progress[key] = maxi(round_number,progress.get(key,0))

func store_build():
	if blueprints.size() < 6 and build not in blueprints:
		blueprints.append(build.duplicate(true))
