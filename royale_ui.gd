extends RefCounted

const Arena = preload("res://arena.gd")
const Royale = preload("res://royale.gd")
const DamageMap = preload("res://damage_map.gd")
const ArenaMap = preload("res://arena_map.gd")
var diagram
var summary
var remaining
var clock
var rows := []
var exit_button:Button

static func setup_panel(g):
	g.label("BATTLE ROYALE",990,104,420,47,29,g.WHITE,g.title_font)
	g.label("8 BOTS    /    LAST BOT STANDING",992,151,420,28,17,g.GOLD,g.mono)
	g.panel(990,198,424,325,g.CARD,8,g.LINE)
	var map = ArenaMap.new()
	map.layout = Arena.new(Arena.ACID)
	g.put(map,1026,211,352,254)
	g.label(Arena.ACID_NAME,998,464,408,45,26,g.WHITE,g.heavy,1)
	g.label("01",993,542,42,33,18,g.BLUE,g.mono)
	g.label("Your robot and seven random rivals",1037,542,377,33,18,g.WHITE,g.heavy)
	g.label("Two moving saws and four shredders guard\nthe center. Push a rival over the striped rim\nfor an instant elimination.",993,580,421,91,18,g.GRAY)
	g.panel(990,695,424,62,"233127",6,"4a6538")
	g.icon("battle",1006,713,26,"bcee60")
	g.label("ACID PIT   /   Instant loss at any HP",1046,705,365,42,17,"bcee60",g.heavy)

func build(g):
	rows.clear()
	g.panel(0,0,1440,130,"071019ef")
	g.shade(0,130,1440,41,"071019de","07101900")
	g.shade(0,746,1440,154,"060b1200","060b12fa")
	diagram = DamageMap.new()
	diagram.bot = g.sim.bots[0]
	diagram.team = Color(g.BLUE)
	diagram.font = g.mono
	g.put(diagram,14,4,152,154)
	diagram.scale = Vector2.ONE*0.77
	g.label("BATTLE ROYALE",147,11,235,33,21,g.WHITE,g.title_font)
	remaining = g.label("",147,43,200,46,29,g.GOLD,g.heavy)
	clock = g.label("",147,91,226,27,16,g.GRAY,g.mono)
	for i in 8:
		var b = g.sim.bots[i]
		var x = 376+(i%4)*263
		var y = 8+(i>>2)*59
		var color = Arena.BANDS[i]
		g.panel(x,y,253,53,"132331" if i==0 else g.BG,5,color if i==0 else g.LINE)
		g.label("%02d"%(i+1),x+9,y+2,32,30,17,color,g.mono)
		var name_label = g.label(b.build.name,x+42,y+2,153,30,17,g.WHITE,g.heavy)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var state = g.label("",x+194,y+2,50,30,15,color,g.mono,2)
		var health = g.panel(x+10,y+36,233,7,color,3)
		var cause = g.label("",x+42,y+26,210,22,14,g.GRAY,g.heavy)
		rows.append([state,health,cause,name_label])
	summary = g.label("",492,821,579,54,17,g.WHITE,g.heavy,1)
	g.pause_button = g.button("Resume" if g.paused else "Pause",42,825,134,48,g.pause_match)
	g.speed_button = g.button("%.1fx"%g.speed,187,825,114,48,g.cycle_speed)
	g.button("Diagnostics",315,825,167,48,g.open_diagnostics,g.CARD,g.BLUE)
	g.camera_hint = g.label("Drag to orbit    /    Scroll to zoom    /    R to reset",360,763,720,46,17,g.WHITE,g.heavy,1)
	g.camera_hint.add_theme_constant_override("outline_size",5)
	g.button("Reset view",1080,825,156,48,g.stage.reset_battle_view)
	exit_button = g.button("Withdraw",1253,825,143,48,g.forfeit)
	refresh(g)

func refresh(g):
	var sim = g.sim
	g.camera_hint.visible = g.paused or g.elapsed<0
	remaining.text = "%d / 8 alive"%sim.alive.size()
	clock.text = "PAUSED" if g.paused else "%s   /   %.1f s"%[g.Weight.NAMES[g.match_class].to_upper(),sim.time]
	diagram.sync(sim.time)
	for i in 8:
		var b = sim.bots[i]
		var row = rows[i]
		var ratio = clampf(b.hp/b.s.hp,0,1)
		row[0].text = "#%d"%b.place if b.out else "%d%%"%ceili(100*ratio)
		row[1].size.x = ratio*233
		row[1].visible = not b.out
		row[2].text = b.out
		row[3].modulate.a = 0.52 if b.out else 1
	var player = sim.bots[0]
	if player.out:
		exit_button.text = "Finish now"
		summary.text = "YOU   /   #%d   ·   %s     /     Spectating"%[player.place,player.out]
	else:
		var state = "On fire" if player.fire>0 else ("Entangled" if player.net>0 else ("Overturned" if player.down>0 else "%d offline"%player.offline))
		if player.righting>0:
			state = "Righting %d%%"%int(player.righting*100)
		summary.text = "YOU   /   %d HP   ·   %.1f s power   ·   %s"%[ceili(player.hp),player.battery,state]

static func report(g):
	var sim = g.sim
	var win = sim.winner==0
	g.panel(0,0,1440,900,"040a12bb")
	g.panel(304,50,832,793,g.BG,10,g.LINE)
	g.label("BATTLE ROYALE   /   THE CAULDRON   /   %.1f s"%sim.time,330,66,780,37,18,g.GRAY,g.mono,1)
	var title = "VICTORY" if win else "PLACED #%d"%sim.bots[0].place
	if sim.reason=="Withdrawal":
		title = "WITHDRAWN"
	elif sim.winner<0:
		title = "NO SURVIVORS"
	g.label(title,330,101,780,70,48,g.GOLD if win else g.WHITE,g.title_font,1)
	var payout = "+$%d"%Royale.PRIZE if win else "No prize"
	g.label("%s   /   Balance $%d   /   Free repairs"%[payout,g.profile.cash] if g.saved else "Could not save result",330,171,780,32,18,g.MINT,g.heavy,1)
	var order = sim.standings.duplicate()
	if sim.reason=="Withdrawal":
		order = sim.alive+order
	for rank in order.size():
		var i = order[rank]
		var b = sim.bots[i]
		var y = 222+rank*51
		var c = Arena.BANDS[i]
		g.panel(340,y,760,46,"193345" if i==0 else g.CARD,4,g.BLUE if i==0 else "")
		g.label("#%d"%b.place if b.place else "—",355,y,50,46,20,g.GOLD if sim.winner==i else g.GRAY,g.mono)
		g.label("%02d"%(i+1),413,y,49,46,17,c,g.mono)
		g.label(b.build.name+("   /   YOU" if i==0 else ""),462,y,263,46,18,g.WHITE,g.heavy)
		var status = b.out if b.out else ("Winner" if i==sim.winner else "Still active")
		g.label(status,730,y,222,46,17,"bcee60" if status==Royale.PIT_LOSS else g.GRAY,g.heavy)
		g.label("%.1f s"%b.exit_time if b.out else "%d HP"%ceili(b.hp),958,y,125,46,16,g.WHITE,g.mono,2)
	if g.prizes:
		var earned = g.label("Unlocked   /   "+"   +   ".join(g.prizes),349,637,742,58,16,g.MINT,g.heavy,1)
		earned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.button("Fight again",340,710,367,60,g.start_royale,g.GOLD,g.INK,20)
	g.button("Return to practice",720,710,380,60,g.garage.bind(g.ROYALE),g.CARD,g.WHITE,19,g.LINE)
	g.button("View diagnostics",589,779,262,46,g.open_diagnostics,g.BG,g.BLUE,17)
