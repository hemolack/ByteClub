extends RefCounted

const Weight = preload("res://weight_class.gd")
const Wire = preload("res://match_wire.gd")
const Arena = preload("res://arena.gd")
const Match = preload("res://match.gd")
# Spacewar is shared with unrelated games. Bump this when rules or packets change.
const KEY = "robot_fighters_queue"
# Programmed drivers and controller HP require matching simulation rules.
const VERSION = "robot_fighters_7"
const QUICK = VERSION+"_quick"
const FRIEND = VERSION+"_friend"
const CHANNEL = 37
const RELIABLE = 9 # k_nSteamNetworkingSend_ReliableNoNagle
const OK_RESULT = 1
const PUBLIC = 2
const PRIVATE = 0
const FRIENDS = 4

signal changed
signal invited
signal started(simulation,side:int)
signal failed(message:String)

var api
var me := 0
var state := ""
var lobby := 0
var peer := 0
var host := false
var mode := ""
var division := -1
var arena_id := 0
var friend_id := 0
var invite_id := 0
var inviter := 0
var joining := 0
var creating := false
var searching := false
var deadline := 0.0
var retry := 0.0
var kit := {}
var opponent := {}
var seed_value := 0
var frames := {}
var confirmed := 0
var final_received := false
var duration := 0.0

func attach(steam):
	api = steam
	me = api.getSteamID()
	api.lobby_match_list.connect(listed)
	api.lobby_created.connect(created)
	api.lobby_joined.connect(joined)
	api.join_requested.connect(invite)
	api.lobby_kicked.connect(kicked)
	api.network_messages_session_request.connect(requested)
	api.network_messages_session_failed.connect(session_failed)

func available() -> bool:
	if api==null or not api.loggedOn():
		return false
	if not me:
		me = api.getSteamID()
	return me>0

func friends() -> Array:
	var result = []
	if available():
		for i in api.getFriendCount(FRIENDS):
			var id:int = api.getFriendByIndex(i,FRIENDS)
			if id>0 and api.getFriendPersonaState(id)>0:
				result.append({"id":id,"name":api.getFriendPersonaName(id)})
		result.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	return result

func invite(id:int,from_id:int):
	if id>0 and id!=lobby and from_id!=me:
		invite_id = id
		inviter = from_id
		invited.emit()

func launch(args:PackedStringArray):
	var idx = args.find("+connect_lobby")
	if idx>=0 and idx+1<args.size() and args[idx+1].is_valid_int():
		invite(args[idx+1].to_int(),0)

func transition(next:String,timeout:=16.0):
	state = next
	deadline = timeout
	changed.emit()

func leave():
	if lobby:
		api.leaveLobby(lobby)
	lobby = 0

func cancel():
	leave()
	if peer:
		api.closeSessionWithUser(peer)
	peer = 0
	host = false
	joining = 0
	searching = false
	kit = {}
	opponent = {}
	frames.clear()
	confirmed = 0
	final_received = false
	state = ""

func fail(message:String):
	cancel()
	failed.emit(message)

func queue_key() -> String:
	return QUICK+"_"+str(division) if mode==QUICK else FRIEND

func begin(build:Dictionary,queue:String,arena:int,friend:=0,join_id:=0,choose_open:=false):
	if state!="":
		return
	if not available():
		fail("Sign in to Steam and try again.")
		return
	if creating:
		fail("Steam is finishing the last request. Try again shortly.")
		return
	kit = Wire.blueprint(build)
	if kit.is_empty():
		fail("Check power, parts and online build limits.")
		return
	division = Weight.of(kit,choose_open) if queue==QUICK else -1
	if division==Weight.OVER:
		fail("Over 100 kg. Choose Open or reduce mass.")
		return
	duration = 0.0
	mode = queue
	friend_id = friend
	arena_id = arena
	if join_id:
		invite_id = 0
		inviter = 0
		join_room(join_id)
	elif queue==QUICK:
		transition("Searching")
		search()
	elif friend>0 and api.hasFriend(friend,FRIENDS):
		create_room()
	else:
		fail("Select a Steam friend to challenge.")

func search():
	searching = true
	api.addRequestLobbyListStringFilter(KEY,queue_key(),0)
	api.addRequestLobbyListFilterSlotsAvailable(1)
	api.addRequestLobbyListDistanceFilter(3)
	api.requestLobbyList()

func listed(ids:Array):
	if not searching or state not in ["Searching","Waiting"]:
		return
	searching = false
	if lobby and api.getNumLobbyMembers(lobby)>1:
		return
	# Two simultaneous searches can both create rooms. Only the higher
	# lobby ID yields, so the two owners never swap empty rooms.
	ids.sort()
	for id in ids:
		if id>0 and (not lobby or id<lobby) and api.getLobbyData(id,KEY)==queue_key():
			leave()
			join_room(id)
			return
	if not lobby:
		create_room()
	else:
		retry = randf_range(2.5,4.0)

func create_room():
	creating = true
	transition("Creating")
	api.createLobby(PUBLIC if mode==QUICK else PRIVATE,2)

func created(result:int,id:int):
	creating = false
	if state!="Creating":
		if result==OK_RESULT and id>0 and id!=lobby:
			api.leaveLobby(id)
		return
	if result!=OK_RESULT or not id:
		fail("Steam could not create the match.")
		return
	lobby = id
	if not api.setLobbyData(lobby,KEY,queue_key()):
		fail("Could not publish the match settings.")
		return
	if mode==FRIEND and not api.inviteUserToLobby(lobby,friend_id):
		fail("Steam could not send the invitation.")
		return
	retry = randf_range(2.5,4.0)
	transition("Waiting",120.0)

func join_room(id:int):
	joining = id
	transition("Joining")
	api.joinLobby(id)

func joined(id:int,_permissions:int,_locked:bool,response:int):
	# Steam also emits lobby_joined for the creator.
	if state!="Joining" or id!=joining:
		if response==OK_RESULT and id!=lobby and state!="Creating":
			api.leaveLobby(id)
		return
	joining = 0
	if response!=OK_RESULT:
		if mode==QUICK:
			retry = randf_range(0.4,1.2)
			transition("Searching")
		else:
			fail("The invitation has expired or the match is full.")
		return
	lobby = id
	var owner:int = api.getLobbyOwner(id)
	if api.getLobbyData(id,KEY)!=queue_key() or api.getLobbyMemberLimit(id)!=2 or owner==me:
		fail("This match is unavailable or uses another version.")
		return
	if mode==FRIEND and (not api.hasFriend(owner,FRIENDS) or (friend_id and owner!=friend_id)):
		fail("This challenge is not from the expected friend.")
		return
	transition("Connecting")

func pair():
	if api.getNumLobbyMembers(lobby)!=2:
		return
	var first:int = api.getLobbyMemberByIndex(lobby,0)
	var second:int = api.getLobbyMemberByIndex(lobby,1)
	if me!=first and me!=second:
		fail("You are no longer in this match.")
		return
	peer = second if first==me else first
	host = api.getLobbyOwner(lobby)==me
	if peer<=0 or peer==me or (friend_id and peer!=friend_id):
		fail("Unexpected opponent joined the match.")
		return
	if host:
		api.setLobbyJoinable(lobby,false)
		if mode==QUICK:
			arena_id = randi_range(0,Arena.NAMES.size()-1)
		seed_value = randi_range(1,2147483647)
	transition("Exchanging")
	send("kit",[division,kit])

func requested(id:int):
	if id==peer and peer>0:
		api.acceptSessionWithUser(id)

func kicked(id:int,_admin:int,_reason:int):
	if lobby==id and id>0:
		fail("Steam closed the match.")

func session_failed(_reason:int,id:int,_code:int,_debug:String):
	if peer==id and peer and not final_received and state!="Finished":
		fail("Steam connection to the opponent failed.")

func send(kind:String,data=null) -> bool:
	var packet = JSON.stringify([str(lobby),kind,data],"",false,true).to_utf8_buffer()
	if packet.size()>Wire.MAX_PACKET or api.sendMessageToUser(peer,packet,RELIABLE,CHANNEL)!=OK_RESULT:
		fail("Steam could not send match data.")
		return false
	return true

static func sender(value) -> int:
	if value is int:
		return value
	if value is String:
		var text = value.trim_prefix("steamid:")
		if text.is_valid_int():
			return text.to_int()
	return 0

func receive(message:Dictionary):
	if not peer or sender(message.get("identity"))!=peer:
		return
	var raw = message.get("payload")
	if not raw is PackedByteArray or raw.size()>Wire.MAX_PACKET:
		fail("Invalid match packet.")
		return
	var packet = JSON.parse_string(raw.get_string_from_utf8())
	if not packet is Array or packet.size()!=3 or not packet[0] is String or packet[0]!=str(lobby):
		return
	var kind = packet[1]
	var data = packet[2]
	if not kind is String:
		return
	if kind=="kit" and state=="Exchanging":
		if not data is Array or data.size()!=2 or not Wire.integer(data[0],division,division):
			fail("Opponent chose a different weight class.")
			return
		opponent = Wire.blueprint(data[1])
		if opponent.is_empty():
			fail("Opponent sent an invalid robot.")
			return
		# Validate the received parts independently of lobby metadata.
		if mode==QUICK and division!=Weight.OPEN and Weight.of(opponent)!=division:
			fail("Opponent is outside this weight class.")
			return
		if host:
			transition("Starting")
			send("offer",[arena_id,seed_value])
		else:
			transition("Preparing")
	elif kind=="offer" and not host and state=="Preparing":
		if not data is Array or data.size()!=2 or not Wire.integer(data[0],0,Arena.NAMES.size()-1) or not Wire.integer(data[1],1,2147483647):
			fail("Invalid match settings.")
			return
		arena_id = int(data[0])
		seed_value = int(data[1])
		transition("Starting")
		send("ready")
	elif kind=="ready" and host and state=="Starting":
		if send("go"):
			play()
	elif kind=="go" and not host and state=="Starting":
		play()
	elif kind=="frame" and not host and state=="Playing" and not final_received:
		if not Wire.valid_frame(data,confirmed) or frames.size()>=100:
			fail("Match synchronization failed.")
			return
		confirmed = int(data.tick)
		frames[confirmed] = data
		final_received = data.result!=-1
		deadline = 15.0
	elif kind=="ack" and host and state=="Finished":
		cancel()
	elif kind=="quit" and state=="Playing" and not final_received:
		fail("Opponent withdrew.")

func play():
	transition("Playing",15.0)
	var sim = Match.new(kit if host else opponent,opponent if host else kit,arena_id,seed_value)
	started.emit(sim,0 if host else 1)

func poll(delta:float):
	if state=="":
		return
	duration += delta
	deadline -= delta
	retry -= delta
	if state=="Finished":
		if deadline<=0 or not available() or api.getNumLobbyMembers(lobby)<2:
			cancel()
			return
	elif not available():
		fail("Connection to Steam lost.")
		return
	elif state in ["Waiting","Connecting"]:
		pair()
		if state=="Waiting" and mode==QUICK and retry<=0 and not searching:
			search()
	elif state=="Searching" and not searching and retry<=0:
		search()
	if peer:
		for message in api.receiveMessagesOnChannel(CHANNEL,32):
			receive(message)
			if not peer:
				return
		if state!="Finished" and not final_received and api.getNumLobbyMembers(lobby)!=2:
			fail("Opponent disconnected.")
			return
	if state!="" and state!="Playing" and state!="Finished" and (deadline<=0 or duration>150):
		fail("Match request timed out. Try again.")
	elif state=="Playing" and not host and deadline<=0 and not final_received:
		fail("No match updates from the host.")

func can_step(sim) -> bool:
	return host or roundi(sim.time/Match.DT)<confirmed

func after_step(sim) -> bool:
	var tick = roundi(sim.time/Match.DT)
	if host:
		if tick%Wire.INTERVAL==0 or sim.result!=-1:
			if not send("frame",Wire.snapshot(sim)):
				return false
		if sim.result!=-1:
			transition("Finished",10.0)
	else:
		# Never award a local prediction. Only the host can end this bout.
		sim.result = -1
		sim.reason = ""
		if frames.has(tick):
			var frame = frames[tick]
			frames.erase(tick)
			for i in 2:
				if not Wire.correct(sim.bots[i],frame.bots[i]):
					fail("Invalid robot state from the host.")
					return false
				sim.bots[i].out = ""
			sim.result = int(frame.result)
			sim.reason = frame.reason
			if sim.result!=-1:
				transition("Finished",10.0)
				# The result is already confirmed. Losing the final acknowledgement
				# must not invalidate it.
				var ack = JSON.stringify([str(lobby),"ack",null]).to_utf8_buffer()
				api.sendMessageToUser(peer,ack,RELIABLE,CHANNEL)
	return true
