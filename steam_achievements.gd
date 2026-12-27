extends RefCounted

const Catalog = preload("res://achievement_catalog.gd")
var api
var book
var app := 0
var owner := 0
var confirmed := {}
var pending := []
var retry := 0.0
var ready := false

func attach(client,configured:int,local):
	if configured<=0 or configured==480 or client.getAppID()!=configured or not client.loggedOn():
		return
	if api==client and owner==client.getSteamID():
		sync()
		return
	api = client
	app = configured
	owner = api.getSteamID()
	book = local
	confirmed.clear()
	pending.clear()
	ready = false
	if not api.user_stats_received.is_connected(received):
		api.user_stats_received.connect(received)
		api.user_stats_stored.connect(stored)
	request()

func connected() -> bool:
	return api!=null and api.loggedOn() and api.getAppID()==app and api.getSteamID()==owner

func request():
	retry = 60.0
	if connected():
		api.requestUserStats(owner)

func received(game_id:int,result:int,user_id:int):
	if game_id!=app or user_id!=owner or result!=1 or not connected():
		return
	ready = true
	for row in Catalog.ROWS:
		var id = row[0]
		var status = api.getAchievement(Catalog.api(id))
		if status.get("ret",false) and status.get("achieved",false) and id not in pending:
			confirmed[id] = true
			book.advance(id,Catalog.GOALS.get(id,1))
	if pending.is_empty():
		retry = 0.0
		sync()

func sync():
	if not ready or retry>0 or pending:
		return
	if not connected():
		retry = 60.0
		return
	# SetAchievement updates Steam's local cache before the store callback.
	# Only mark a batch confirmed when the service acknowledges it.
	for id in book.unlocked():
		if confirmed.has(id):
			continue
		if api.setAchievement(Catalog.api(id)):
			pending.append(id)
		else:
			retry = 60.0
	if pending:
		retry = 60.0
		if not api.storeStats():
			pending.clear()

func stored(game_id:int,result:int):
	if game_id!=app or not pending or not connected():
		return
	if result==1:
		for id in pending:
			confirmed[id] = true
	pending.clear()
	if result==1:
		retry = 0.0
		sync()

func poll(delta:float):
	if not api or retry<=0:
		return
	retry -= delta
	if retry<=0:
		if not connected() or not ready:
			request()
		else:
			pending.clear()
			sync()
