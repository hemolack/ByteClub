extends SceneTree

const Fake = preload("res://tests/fake_steam.gd")
const Net = preload("res://steam_match.gd")
const Weight = preload("res://weight_class.gd")
const Wire = preload("res://match_wire.gd")
const Parts = preload("res://parts.gd")
const Arena = preload("res://arena.gd")
var checks := 0
var errors := 0
var bus = {"rooms":{},"clients":{},"next":109775241299900000}

func _init():
	run.call_deferred()

func check(value:bool,why:String):
	checks += 1
	if not value:
		push_error(why)
		errors += 1

func client(side:int):
	var game = load("res://main.tscn").instantiate()
	game.profile.path = "user://online-%s-%s.cfg"%[Time.get_ticks_usec(),side]
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.net.attach(Fake.new(bus,side))
	game.profile.machines = [0,1,2,3,4]
	game.profile.wins = 25
	game.profile.build = Parts.rival(2) if side else Parts.starter()
	game.garage(game.MENU)
	press(game,"Online")
	return game

func press(game,title:String):
	for button in game.ui.get_children():
		if button is Button and button.text==title:
			button.pressed.emit()
			return
	check(false,"Missing button "+title)

func handshake(a,b):
	for i in 10:
		a.net.poll(0.05)
		b.net.poll(0.05)
		if a.sim and b.sim:
			break
	check(a.sim!=null and b.sim!=null,"Both peers started: %s %s"%[a.online_note,b.online_note])
	if not a.sim or not b.sim:
		return false
	check(a.intro.names==b.intro.names and not a.intro.can_skip and not b.intro.can_skip,"Shared intro order and duration")
	check(a.online_side==0 and b.online_side==1,"Host and guest assigned")
	check(a.sim.bots[1].build==b.build and b.sim.bots[0].build==a.build,"Canonical builds and sides")
	check(a.sim.match_seed>0 and a.sim.match_seed==b.sim.match_seed and a.sim.arena.id==b.sim.arena.id,"Shared arena and seed")
	check(a.net.api.outgoing[0]==[b.net.me,9,Net.CHANNEL],"Reliable channel to lobby peer only")
	return true

func play(a,b):
	b.stage.adjust_view(Vector2(0.5,0.0),1.1)
	b.pause_match()
	b.cycle_speed()
	check(not b.paused and b.speed==1.0 and b.stage.yaw!=a.stage.yaw,"Private camera and shared speed")
	var row = Wire.snapshot(a.sim).bots[0]
	var original_pos = b.sim.bots[0].pos
	row[0] += 10
	row[Wire.VECTORS.size()*2+Wire.VALUES.find("mass")] = 0
	check(not Wire.correct(b.sim.bots[0],row) and b.sim.bots[0].pos==original_pos,"Bad checkpoint cannot partially change a robot")
	b.sim.bots[0].hp -= 1
	b.sim.bots[0].panels[0].hp -= 5
	var corrected = false
	for tick in 1300+ceili(a.FightIntro.END*20):
		a._process(0.05)
		b._process(0.05)
		if not corrected and b.sim.time>=0.2 and b.sim.time<0.3:
			corrected = b.sim.bots[0].hp==a.sim.bots[0].hp and b.sim.bots[0].panels[0].hp==a.sim.bots[0].panels[0].hp
		if a.sim.result!=-1 and b.sim.result!=-1 and a.finishing==0 and b.finishing==0:
			break
	check(corrected,"Authoritative checkpoint corrects guest hull and plate HP")
	check(a.sim.result!=-1 and a.sim.result==b.sim.result and a.sim.time==b.sim.time and a.sim.reason==b.sim.reason,"Result and final tick agree")
	check(a.sim.bots[0].pos==b.sim.bots[0].pos and absf(a.sim.bots[1].hp-b.sim.bots[1].hp)<1e-9,"Final state agrees")
	for side in 2:
		for i in a.sim.bots[side].panels.size():
			check(is_equal_approx(a.sim.bots[side].panels[i].hp,b.sim.bots[side].panels[i].hp),"Final plate HP matches")
	check((a.perspective()==2 and b.perspective()==2) or a.perspective()+b.perspective()==1,"Result from each player's side")
	for game in [a,b]:
		check(game.profile.wins==25 and game.profile.cash==0 and game.profile.losses==0,"No solo rewards")
		var loaded = game.Profile.new()
		loaded.path = game.profile.path
		loaded.load_data()
		var key = Parts.Livery.key(game.reward_mode,game.reward_class,Parts.Livery.Goal.FIGHTS)
		check(loaded.progress.get(key,0)>0 and loaded.progress==game.profile.progress,"Persist online cosmetic progress")
		var win_key = Parts.Livery.key(game.reward_mode,game.reward_class,Parts.Livery.Goal.WINS)
		check((loaded.progress.get(win_key,0)>0)==(game.perspective()==0),"Credit the local winner")
		press(game,"Online menu")
	check(bus.rooms.is_empty(),"Lobby cleaned up")

func weight_queues(a,b):
	var left = a.net.api
	var right = b.net.api
	var original = b.build
	b.profile.build = Parts.rival(3)
	b.online_menu()
	press(a,"Quick Match")
	left.list_now()
	press(b,"Quick Match")
	right.list_now()
	check(bus.rooms.size()==2 and left.filter!=right.filter,"Different classes wait separately")
	for g in [a,b]:
		g.net.poll(5.0)
		g.net.api.list_now()
	check(bus.rooms.size()==2 and not a.sim and not b.sim,"Retry never widens to other weights")
	press(b,"Cancel")
	b.profile.build = original
	b.online_menu()
	press(b,"Open")
	press(b,"Quick Match")
	right.list_now()
	check(bus.rooms.size()==2 and b.net.division==Weight.OPEN,"Open cannot join a matching-mass standard lobby")
	press(a,"Cancel")
	press(b,"Cancel")
	b.profile.build = Parts.starter()
	for i in 17:
		Parts.add_weapon(b.build,Parts.Weapon.SAW)
	Parts.provision(b.build)
	b.set_open(false)
	b.begin_online(Net.QUICK)
	check(b.net.state=="" and b.online_note.contains("100 kg"),"Reject overweight Quick Match before discovery")
	press(a,"Open")
	press(b,"Open")
	press(a,"Quick Match")
	left.list_now()
	press(b,"Quick Match")
	right.list_now()
	if handshake(a,b):
		check(a.match_class==Weight.OPEN and b.match_class==Weight.OPEN and Weight.of(b.build)==Weight.OVER,"Both players opt in to a cross-weight match")
		a.forfeit()
		b.net.poll(0.1)
		a.online_return()
		b.online_return()
	b.profile.build = original
	a.set_open(false)
	b.set_open(false)
	# Validate the actual robot even when a peer claims the correct class.
	for forged in [[Weight.LIGHT,Parts.rival(3)],[Weight.OPEN,Parts.starter()]]:
		press(a,"Quick Match")
		left.list_now()
		press(b,"Quick Match")
		right.list_now()
		a.net.poll(0.01)
		var packet = JSON.stringify([str(a.net.lobby),"kit",forged]).to_utf8_buffer()
		a.net.receive({"identity":right.id,"payload":packet})
		check(a.net.state=="" and not a.sim and a.online_note.contains("weight class"),"Reject misdeclared class before match")
		b.cancel_queue()
	check(bus.rooms.is_empty(),"Weight test lobbies closed")

func run():
	var a = client(0)
	var b = client(1)
	var left = a.net.api
	var right = b.net.api
	check(Wire.blueprint(Parts.starter())==Parts.starter(),"Round-trip starter")
	for n in Parts.RIVALS.size():
		var raw = JSON.parse_string(JSON.stringify(Parts.rival(n)))
		check(Wire.blueprint(raw)==Parts.rival(n),"Round-trip rival %d"%n)
	var bad = Parts.starter()
	bad.sources = 99999
	check(Wire.blueprint(bad).is_empty(),"Reject excessive source count")
	bad = Parts.starter()
	bad.weapons[0].id = 200
	check(Wire.blueprint(bad).is_empty(),"Reject invalid part ID")
	bad = Parts.starter()
	bad.look.decals = [false]
	check(Wire.blueprint(bad).is_empty(),"Reject malformed decals")
	check(not Wire.valid_frame({"tick":6,"result":0,"reason":"Knockout","bots":[[],[INF]]},0),"Reject non-finite state")
	check(not Wire.valid_frame({"tick":12,"result":0,"reason":"Knockout","bots":[[],[]]},0),"Reject skipped sequence")
	press(a,"Quick Match")
	left.list_now()
	check(a.net.state=="Waiting" and left.getLobbyData(a.net.lobby,Net.KEY)==Net.QUICK+"_0","Empty queue creates public two-player lobby")
	press(b,"Quick Match")
	right.list_now()
	if handshake(a,b):
		left.network_messages_session_request.emit(42)
		check(left.accepted==0,"Ignore unsolicited network session")
		left.network_messages_session_request.emit(b.net.me)
		check(left.accepted==b.net.me,"Accept matched session")
		a.net.receive({"identity":"steamid:1","payload":PackedByteArray()})
		check(a.net.state=="Playing","Ignore packets from outsiders")
		check(a.reward_mode==Parts.Livery.QUICK and b.reward_mode==Parts.Livery.QUICK,"Quick Match rewards")
		play(a,b)
	await process_frame
	a.profile.machines.append(Parts.Tactics.WORKSTATION)
	a.build.tactics = Parts.Tactics.preset(5)
	Parts.Tactics.upgrade(a.build.tactics)
	press(a,"Open")
	press(a,"Challenge Friend")
	press(a,Arena.NAMES[a.arena_id])
	a.select_arena(Arena.FOUNDRY)
	check(a.section==5 and a.friend_page==0,"Return to friend list after arena selection")
	press(a,"Invite")
	check(a.ui.get_children().any(func(n):return n is Button and n.text=="Cancel"),"challenge waiting screen offers cancellation")
	check(right.prompts.size()==1 and left.getLobbyData(a.net.lobby,Net.KEY)==Net.FRIEND and bus.rooms[a.net.lobby].mode==0,"Private, targeted invitation")
	right.join_requested.emit(right.prompts[0][0],left.id)
	press(b,"Accept")
	if handshake(a,b):
		check(b.sim.arena.id==Arena.FOUNDRY,"Friend joins selected arena")
		check(b.sim.bots[0].computer.working and b.sim.bots[0].build.tactics==a.build.tactics,"Advanced program received by peer")
		check(a.reward_mode==Parts.Livery.FRIEND and b.reward_mode==Parts.Livery.FRIEND,"Private rewards")
		check(a.reward_class==Weight.OPEN and b.reward_class==Weight.LIGHT,"Each friend chooses their own reward class")
		play(a,b)
	await process_frame
	a.build.erase("tactics")
	a.set_open(false)
	var before_interrupt = [a.profile.progress.duplicate(),b.profile.progress.duplicate()]
	# Concurrent empty searches produce two owners. Only one switches rooms.
	press(a,"Quick Match")
	press(b,"Quick Match")
	left.lobby_match_list.emit([])
	right.lobby_match_list.emit([])
	a.net.poll(5.0)
	b.net.poll(5.0)
	left.list_now()
	right.list_now()
	if handshake(a,b):
		check(bus.rooms.size()==1,"Two simultaneous searches converge")
		a.forfeit()
		b.net.poll(0.1)
		check(b.sim.result==2 and b.online_note=="Opponent withdrew.","Withdrawal ends both sessions")
		a.online_return()
		b.online_return()
	press(a,"Quick Match")
	press(a,"Cancel")
	left.list_now()
	check(a.net.state=="" and bus.rooms.is_empty(),"Cancelled search rejects late results")
	press(a,"Quick Match")
	left.list_now()
	press(b,"Quick Match")
	right.list_now()
	if handshake(a,b):
		b.net.cancel()
		a.net.poll(0.1)
		check(a.online_note=="Opponent disconnected." and a.sim.result==2,"Disconnect ends unranked bout")
		a.online_return()
		b.online_return()
	press(a,"Quick Match")
	a.net.poll(17.0)
	check(a.net.state=="" and a.online_note.contains("timed out"),"Search timeout")
	b.net.launch(PackedStringArray(["+connect_lobby","109775241299900001"]))
	check(b.net.invite_id==109775241299900001,"Launch invite keeps 64-bit ID")
	press(b,"Dismiss")
	check(b.net.invite_id==0,"Dismiss invitation")
	# A shared test App ID also produces unrelated lobby invites.
	var other = bus.next+1
	bus.rooms[other] = {"mode":0,"members":[left.id],"capacity":2,"open":true}
	right.join_requested.emit(other,left.id)
	press(b,"Accept")
	check(b.net.state=="" and b.net.peer==0 and left.getNumLobbyMembers(other)==1,"Reject unrelated Spacewar game")
	left.leaveLobby(other)
	left.online = false
	a.online_menu()
	check(not a.net.available(),"Offline Steam unavailable")
	left.online = true
	a.online_menu()
	press(a,"Quick Match")
	left.list_now()
	check(a.net.state=="Waiting","Reconnect after going offline")
	press(a,"Cancel")
	check(bus.rooms.is_empty(),"Cancel leaves waiting lobby")
	weight_queues(a,b)
	check([a.profile.progress,b.profile.progress]==before_interrupt,"Withdrawals and disconnects give no progress")
	for game in [a,b]:
		DirAccess.remove_absolute(game.profile.path)
		game.queue_free()
	await process_frame
	bus.clients.clear()
	print("Steam multiplayer: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
