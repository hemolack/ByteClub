extends Control

const AI = preload("res://tactics.gd")
var game
var index = 0
var weapon = 0

func bind(g):
	game = g
	index = maxi(0,g.online_side)
	g.put(self,0,0,1440,900)
	g.button("AI debug  [D]",40,764,159,42,g.toggle_debug,g.CARD,g.GOLD if g.debug_ai else g.BLUE,16,g.LINE)
	visible = g.debug_ai
	if visible:
		g.button("Next bot",207,764,110,42,next_bot,g.CARD,g.WHITE,15,g.LINE).disabled = g.online_side>=0
		g.button("Weapon ›",325,764,107,42,next_weapon,g.CARD,g.WHITE,15,g.LINE)

func next_bot():
	index = (index+1)%game.sim.bots.size()
	weapon = 0
	queue_redraw()

func next_weapon():
	weapon = (weapon+1)%maxi(1,game.sim.bots[index].arms.size())
	queue_redraw()

func project(p:Vector2) -> Vector2:
	return game.stage.camera.unproject_position(Vector3(p.x,0.42,p.y))

func line_at(s:String,row:int,col:String):
	draw_string(game.mono,Vector2(56,546+27*row),s,HORIZONTAL_ALIGNMENT_LEFT,368,16,Color(col))

func _draw():
	var g = game
	if not g.sim:
		return
	var sim = g.sim
	var bot = sim.bots[index]
	var driver = bot.driver
	var info = driver.info
	var dest = driver.target
	var target = sim.bots[dest] if dest>=0 else null
	var danger = sim.arena.sense(bot,sim.time)
	var pos = project(bot.pos)
	if not bot.out:
		if target and not target.out:
			var point = project(target.pos)
			draw_dashed_line(pos,point,Color(g.BLUE,0.65),2,9)
			draw_arc(point,27,0,TAU,40,Color(g.BLUE),2,true)
		if driver.desired.length()>0.05:
			var end = project(bot.pos+driver.desired.normalized()*2.9)
			var dir = (end-pos).normalized()
			draw_line(pos,end,Color(g.GOLD),4,true)
			draw_colored_polygon(PackedVector2Array([end+dir*9,end-dir*7+dir.orthogonal()*8,end-dir*7-dir.orthogonal()*8]),Color(g.GOLD))
		var hazard = project(danger.point)
		draw_arc(hazard,14,0,TAU,24,Color(g.RED),3,true)
		draw_string(g.heavy,hazard+Vector2(17,5),danger.hazard,0,144,15,Color(g.RED))
	draw_style_box(g.style("07101bed",8,g.LINE),Rect2(38,517,397,235))
	line_at("AI  /  "+bot.build.name.to_upper(),0,g.GOLD)
	if bot.out:
		line_at("Eliminated · "+bot.out,1,g.RED)
		return
	if not target:
		line_at("Waiting for the start",1,g.GRAY)
		return
	line_at("Target   "+target.build.name+"  %.1f m"%(bot.pos.distance_to(target.pos)*g.Parts.METERS),1,g.BLUE)
	var command = g.Parts.options.aim[bot.build.aim][0]
	if info and info.action!=AI.STOCK:
		command = AI.ACTIONS[info.action]
	if sim.disabled(bot):
		command = "Self-righting" if bot.righting>0 else ("Pinned" if bot.held else ("Airborne" if bot.flip else "Disabled"))
	line_at("Goal     "+command,2,g.WHITE)
	var trace = info.get("rule","Module offline · stock AI" if bot.computer else "Stock AI")
	if trace.length()>38:
		trace = "Path … "+trace.right(31)
	line_at(trace,3,g.MINT)
	line_at(info.get("branch","Gold arrow shows intended motion"),4,g.GRAY)
	line_at("Hazard   %s  %.1f m"%[danger.hazard,maxf(0,danger.distance*g.Parts.METERS)],5,g.RED)
	if bot.arms:
		var arm = bot.arms[weapon]
		line_at("W%d / %d   %s"%[weapon+1,bot.arms.size(),g.Parts.options.weapon[arm.id][0]],6,g.WHITE)
		line_at(sim.weapon_status(bot,target,weapon),7,g.GOLD)
