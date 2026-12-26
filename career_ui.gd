extends RefCounted

const UI = preload("res://interface.gd")
const Weight = preload("res://weight_class.gd")
const C = preload("res://career.gd")
const Parts = preload("res://parts.gd")
const Arena = preload("res://arena.gd")
var g
var c
var driver:String

func draw(game):
	g = game
	c = g.profile.career
	driver = g.build.name if c.entry.is_empty() else c.entry.name
	g.panel(0,82,1440,818,UI.INK)
	g.panel(0,82,1440,146,UI.BG)
	g.label("CAREER    /    OFFLINE CIRCUIT",40,98,440,31,17,UI.GOLD,g.mono)
	var world = c.league==C.WORLD
	var title = C.LEAGUES[c.league]+("" if world else " League")
	g.label(title.to_upper(),37,127,603,60,34 if world else 42,UI.WHITE,g.title_font)
	var record = "Cups  %d     /     World titles  %d"%[c.cups,c.titles]
	g.icon("cup",41,186,22,UI.GOLD)
	g.label(record,74,184,490,29,17,UI.GRAY)
	for i in 4:
		var x = 649+i*191
		var color = UI.MINT if i<c.league else (UI.GOLD if i==c.league else UI.GRAY)
		g.label(["01   CLUB","02   REGIONAL","03   PRO","04   WORLD"][i],x,110,180,33,17,color,g.mono)
		g.panel(x,153,176,5,color if i<=c.league else UI.LINE,2)
	if world:
		g.label("Win all three rounds to claim the world title.",649,175,745,37,19,UI.WHITE,g.heavy)
	else:
		g.label("Event %d of 3     /     %d of %d points to qualify"%[c.event+1,c.points,C.TARGET[c.league]],649,175,740,37,20,UI.WHITE,g.heavy)
	g.panel(36,250,897,514,UI.BG,10,UI.LINE)
	for r in 3:
		var x = 59+r*300
		var current = r==maxi(0,c.grid.size()-1)
		g.label(["QUARTERFINALS","SEMIFINALS","FINAL"][r],x,264,206,36,17,UI.GOLD if current else UI.GRAY,g.mono)
		g.label("$%d"%(C.PAY[c.league]*[1,2,4][r]),x+155,264,95,36,17,UI.MINT,g.mono,2)
		var height = 110<<r
		for j in (4>>r):
			var y = 305+height*j+height/2
			if r<2:
				var dy = height/2*(1 if j%2==0 else -1)
				g.panel(x+250,y,25,2,UI.LINE)
				g.panel(x+274,mini(y,y+dy),2,absi(dy)+2,UI.LINE)
				g.panel(x+275,y+dy,25,2,UI.LINE)
			pairing(r,j,x,y-44)
	if c.finished():
		g.icon("cup",763,580,40,UI.GOLD)
		g.label("WORLD CHAMPION" if world else "CUP WINNER",658,623,250,34,16,UI.GOLD,g.mono,1)
		g.label(name_of(c.grid.back()[0]),649,653,267,43,24,UI.MINT,g.heavy,1)
	else:
		g.label("SINGLE ELIMINATION",658,613,250,35,16,UI.BLUE,g.mono,1)
		var hint = "One loss ends your run." if world else "1 point per win\n+1 for the cup"
		g.label(hint,653,652,260,57,17,UI.GRAY,null,1)
	pit()
	footer()

func name_of(id:int) -> String:
	return driver if id==C.PLAYER else Parts.RIVALS[id][0]

func pairing(r:int,j:int,x:int,y:int):
	var row = c.grid[r] if r<c.grid.size() else (c.lineup() if r==0 else [])
	var done = r+1<c.grid.size()
	var playing = not row.is_empty() and row[2*j]==C.PLAYER and not done
	g.panel(x,y,250,88,UI.CARD if row else UI.INK,7,UI.GOLD if playing else UI.LINE)
	g.panel(x+12,y+43,226,1,UI.LINE)
	for i in 2:
		var top = y+44*i
		if row.is_empty():
			g.label("Awaiting winner",x+15,top,214,43,16,UI.GRAY)
			continue
		var id = row[j*2+i]
		var winner = done and c.grid[r+1][j]==id
		var color = UI.BLUE if id==C.PLAYER else (UI.GRAY if done and not winner else UI.WHITE)
		g.label(name_of(id),x+14,top,186,43,18,color,g.heavy)
		if winner:
			g.icon("check",x+211,top+11,21,UI.MINT)
		elif id==C.PLAYER:
			g.label("YOU",x+193,top,47,43,15,UI.BLUE,g.mono,1)

func pit():
	g.panel(957,250,447,514,UI.BG,10,UI.LINE)
	g.label("PIT CREW",981,264,145,36,17,UI.GOLD,g.mono)
	var robot = g.build if c.entry.is_empty() else c.entry
	var division = Weight.of(robot,g.career_open) if c.grid.is_empty() else c.division()
	g.label("%s  /  %.2f kg"%[Weight.NAMES[division].to_upper(),Parts.stats(robot).mass],1122,264,259,36,16,UI.BLUE,g.mono,2)
	g.label(driver,981,305,246,43,25,UI.WHITE,g.heavy)
	var costs = c.quote()
	var total = costs.reduce(func(a,b):return a+b,0)
	var status = "Ready"
	if not c.entry.is_empty():
		var bot = c.fresh()
		c.apply_wear(bot)
		status = "%d / %d HP"%[ceili(bot.hp),bot.s.hp]
	elif Parts.missing(g.build):
		status = "Incomplete"
	g.label(status,1223,305,158,43,17,UI.MINT if not total else UI.GOLD,g.mono,2)
	for i in C.SYSTEMS.size():
		var y = 363+i*51
		g.panel(981,y-3,399,1,UI.LINE)
		g.label(C.SYSTEMS[i],981,y,231,44,18,UI.WHITE)
		if costs[i]:
			repair_button("Repair   $%d"%costs[i],i,costs[i],1220,y+2,160,39)
		else:
			g.label("Intact",1220,y,160,44,16,UI.MINT,g.mono,2)
	if total:
		repair_button("Repair all    /    $%d"%total,-1,total,981,626,399,50)
		var note = "Need cash? Practice pays prizes\nand never damages your career robot." if total>g.profile.cash else "Damage carries over. Repair all before\nswitching robots between tournaments."
		g.label(note,982,685,404,61,17,UI.GRAY)
	else:
		g.label("No repairs needed",982,623,399,44,19,UI.MINT,g.heavy)
		var note = "Choose your next robot in the builder." if c.finished() else "One fixed build per tournament."
		g.label(note+"\nPractice includes free repairs.",982,676,405,65,17,UI.GRAY)

func repair_button(text:String,i:int,cost:int,x:int,y:int,w:int,h:int):
	if cost>g.profile.cash:
		g.panel(x,y,w,h,UI.INK,6,UI.LINE)
		g.label(text,x,y,w,h,17,UI.RED,g.heavy,1)
	else:
		g.button(text,x,y,w,h,g.career_repair.bind(i),UI.CARD,UI.BLUE,17,UI.LINE)

func footer():
	g.panel(0,788,1440,112,UI.BG)
	g.button("Workshop",36,813,208,62,g.page.bind(0),UI.CARD,UI.WHITE,18,UI.LINE)
	var title = Arena.NAMES[c.arena()]
	var detail = "Eight robots   /   The losing robot is eliminated"
	var action = "Enter tournament"
	var blocked = c.blocked()
	if c.finished():
		title = "Cup won" if c.won() else "Eliminated"
		detail = "Winner   /   "+name_of(c.grid.back()[0])
		action = "Next tournament"
		if c.league==C.WORLD:
			title = "World champion" if c.won() else "World title attempt ended"
			action = "Defend title" if c.won() else "Retry championship"
		elif c.event==2:
			detail = "Qualified for "+C.LEAGUES[c.league+1] if c.qualified() else "Qualification missed. Try this league again."
			action = "Move up" if c.qualified() else "Repeat league"
		elif c.qualified():
			detail = "Qualification secured. Finish the circuit to move up."
		blocked = ""
	elif c.active() and c.division()==Weight.OVER:
		# An in-progress tournament from before weight classes existed.
		g.button("Continue in Open",977,812,427,65,g.continue_open,UI.GOLD,UI.INK,21)
		g.label("This saved entry exceeds 100 kg.",275,807,684,70,20,UI.WHITE,g.heavy)
		return
	elif c.active():
		var rival = c.opponent(c.grid.back()[1])
		title += "    /    vs "+rival.name+"    /    %.2f kg"%Parts.stats(rival).mass
		detail = "%s    /    %s"%[Parts.options.frame[rival.frame][0],Parts.weapon_name(rival)]
		action = "Start "+C.ROUNDS[c.grid.size()-1].to_lower()
	else:
		var robot = g.build if c.entry.is_empty() else c.entry
		g.label("TOURNAMENT CLASS",642,799,302,30,15,UI.GRAY,g.mono)
		g.weight_selector(robot,g.career_open,642,832)
		detail = "8 robots   /   Single elimination"
		if Parts.missing(robot):
			blocked = "Finish your build"
		elif g.profile.borrowed(robot):
			blocked = "Unlock or replace borrowed gear"
		elif Weight.of(robot,g.career_open)==Weight.OVER:
			blocked = "Reduce mass or choose Open"
	g.label(title,275,801,684,44,24,UI.WHITE,g.heavy)
	g.label(detail if g.saved else "Save failed. Check user folder permissions.",276,846,691,34,18,UI.GRAY if g.saved else UI.RED)
	if blocked:
		g.label(blocked,971,810,432,68,21,UI.RED,g.heavy,1)
	else:
		g.button(action,977,812,427,65,g.career_next,UI.GOLD,UI.INK,21)
