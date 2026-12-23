extends RefCounted
const Parts = preload("res://parts.gd")
const Career = preload("res://career.gd")
var career = Career.new()
var build := Parts.starter()
var machines := [0]
var cash := 0
var wins := 0
var losses := 0
var blueprints := []
var muted := false
var path := "user://garage.cfg"

func load_data():
	var file = ConfigFile.new()
	if file.load(path) != OK:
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
	var saved = file.get_value("garage","build",{})
	if saved is Dictionary:
		var migrated = Parts.migrate(saved,machines,wins)
		if not migrated.is_empty():
			build = migrated
	var plans = file.get_value("garage","blueprints",[])
	if plans is Array:
		for plan in plans:
			if plan is Dictionary and blueprints.size()<6:
				var migrated = Parts.migrate(plan,machines,wins)
				if not migrated.is_empty():
					blueprints.append(migrated)
	var restored = Career.new()
	career = restored if restored.restore(file.get_value("career","circuit",{}),machines,wins) else Career.new()
	muted = file.get_value("garage","muted",false) == true

func save() -> bool:
	var file = ConfigFile.new()
	for key in ["build","machines","cash","wins","losses","blueprints","muted"]:
		file.set_value("garage",key,get(key))
	file.set_value("career","circuit",career.data())
	return file.save(path) == OK

func purchase(i:int) -> bool:
	if i < 1 or i >= Parts.SHOPS.size() or i in machines or cash < Parts.SHOPS[i][1]:
		return false
	cash -= Parts.SHOPS[i][1]
	machines.append(i)
	return true

func reward(result:int, rival:int):
	if result == 0:
		cash += Parts.RIVALS[rival][1]
		wins += 1
	elif result == 1:
		losses += 1

func store_build():
	if blueprints.size() < 6 and build not in blueprints:
		blueprints.append(build.duplicate(true))
