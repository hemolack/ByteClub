extends RefCounted

# In-process stand-in for the installed GodotSteam 4.17 callbacks.
signal lobby_match_list(lobbies)
signal lobby_created(result,id)
signal lobby_joined(id,permissions,locked,response)
signal join_requested(id,friend)
signal lobby_kicked(id,admin,reason)
signal network_messages_session_request(id)
signal network_messages_session_failed(reason,id,state,message)
const BASE = 76561198123456789
var id:int
var bus:Dictionary
var online := true
var inbox = []
var outgoing = []
var prompts = []
var filter = ""
var requests := 0
var accepted := 0
var peer_id:int

func _init(network:Dictionary,side:int):
	id = BASE+side
	peer_id = BASE+1-side
	bus = network
	bus.clients[id] = self

func getSteamID(): return id
func getPersonaName(): return getFriendPersonaName(id)
func getFriendPersonaName(user): return "RivetPilot" if user==BASE else "Copperhead"
func loggedOn(): return online
func getFriendCount(_flags): return 1
func getFriendByIndex(_index,_flags): return peer_id
func getFriendPersonaState(_friend): return 1
func hasFriend(other,_flags): return other==peer_id
func getNumLobbyMembers(room): return bus.rooms[room].members.size() if bus.rooms.has(room) else 0
func getLobbyMemberByIndex(room,index): return bus.rooms[room].members[index]
func getLobbyOwner(room): return getLobbyMemberByIndex(room,0)
func getLobbyMemberLimit(room): return bus.rooms[room].capacity
func getLobbyData(room,key): return bus.rooms[room].get(key,"")
func setLobbyData(room,key,value):
	bus.rooms[room][key] = value
	return true
func setLobbyJoinable(room,value): bus.rooms[room].open = value
func addRequestLobbyListStringFilter(_key,tag,_comparison): filter = tag
func addRequestLobbyListFilterSlotsAvailable(_slots): pass
func addRequestLobbyListDistanceFilter(_distance): pass
func requestLobbyList(): requests += 1
func list_now():
	var hits = []
	for room in bus.rooms:
		var spec = bus.rooms[room]
		if spec.mode==2 and spec.open and getLobbyData(room,"robot_fighters_queue")==filter:
			hits.append(room)
	lobby_match_list.emit(hits)

func createLobby(mode,capacity):
	bus.next += 1
	var room = bus.next
	bus.rooms[room] = {"mode":mode,"members":[id],"capacity":capacity,"open":true}
	lobby_created.emit(1,room)
	lobby_joined.emit(room,0,false,1)

func joinLobby(room):
	if not bus.rooms.has(room) or not bus.rooms[room].open or getNumLobbyMembers(room)>=2:
		lobby_joined.emit(room,0,false,4)
		return
	bus.rooms[room].members.append(id)
	lobby_joined.emit(room,0,false,1)

func leaveLobby(room):
	if bus.rooms.has(room):
		bus.rooms[room].members.erase(id)
		if getNumLobbyMembers(room)==0:
			bus.rooms.erase(room)

func inviteUserToLobby(room,user):
	bus.clients[user].prompts.append([room,id])
	return true

func sendMessageToUser(other,payload,flags,channel):
	outgoing.append([other,flags,channel])
	bus.clients[other].inbox.append({"identity":"steamid:"+str(id),"payload":payload})
	return 1

func receiveMessagesOnChannel(_channel,limit):
	var result = inbox.slice(0,limit)
	inbox = inbox.slice(limit)
	return result

func acceptSessionWithUser(other): accepted = other
func closeSessionWithUser(_other): pass
