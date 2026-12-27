extends RefCounted

# Stable API suffix, title, objective, pit lore, render source and asset ID.
# Keep the eight entries in each category together when updating the atlas.
const GROUPS = ["Workshop","Practice","Weight classes","Combat","Career","Tactics & Online","Engineering"]
const COLORS = ["55d7ff","b0ee53","bc9aff","ff7357","ffbd39","47e5bf","ff81b7"]
const ROWS = [
	["PLAN","Keep the Receipts","Save a robot blueprint.","The pencil marks survived. The prototype didn’t.","bot",-1],
	["PRINT","Hot Off the Bed","Buy the 3D printer.","The first print was a new handle for the printer.","bot",11],
	["SHOP","Three-Phase Power","Own every workshop machine.","The lights dim three blocks away when you clock in.","decal",21],
	["FRAME","Cut Here","Save a design in Chassis Studio.","Someone finally measured the door to the arena.","decal",13],
	["CUSTOM","One of One","Win with a custom chassis.","The parts desk has filed your request under ‘what?’","bot",5],
	["PAINT","Wet Paint","Finish a fight wearing a pattern and two or more decals.","Give it ten minutes to dry or one second to chip.","skin",16],
	["PALETTE","Swatch This","Collect 50 patterns and decals in total.","By now the paint booth knows your order.","skin",27],
	["PROGRAM","Commit to Main","Save a combat tactics program.","A mechanic signed the first printout in grease.","decal",52],

	["DUEL","Sparks on the House","Finish a Practice duel.","The first dent is free. So are all the others here.","weapon",0],
	["SCRAP","Jack of All Trades","Beat Scrapjack in a Practice duel.","Scrapjack still owes the house a hammer.","bot",0],
	["KILN","Cold Start","Beat Kiln in a Practice duel.","For once the sprinkler crew got to watch the fight.","bot",3],
	["VENUES","Road Case","Win Practice duels in all three arenas.","Quick Pit dust, Switchyard grease, Foundry ash.","bot",17],
	["ROSTER","Local Legend","Beat 10 different roster rivals in Practice duels.","They put your photo up behind the parts counter.","bot",4],
	["ROYAL","Table for Eight","Finish a Battle Royale in the Cauldron.","Eight charging sockets. One drain.","decal",24],
	["SURVIVOR","Last Bot Standing","Win a Battle Royale.","The acid crew counted seven sets of serial numbers.","bot",44],
	["GUEST","Visiting Hours","Finish a duel against a Steam Workshop robot.","The crate had air holes. Nobody asked why.","decal",27],

	["LIGHT","Carry-On","Win a Light fight.","Fits in the overhead bin. Banned from the flight.","bot",14],
	["MIDDLE","Middle Management","Win a Middle fight.","Your department now handles impact testing.","bot",15],
	["CRUISER","Cruise Control","Win a Cruiser fight.","The speed limit was painted on the floor you tore up.","bot",26],
	["HEAVY","Forklift Certified","Win a Heavy fight.","The pit crew negotiated a second forklift.","bot",30],
	["OPEN","Bring the Trailer","Win an Open fight.","The scales have gone on lunch break.","bot",40],
	["CLASSES","Five Holes in the Belt","Win in all five weight classes.","Same driver’s seat. Still empty.","decal",95],
	["MATERIALS","Materials Science","Win with all five frame materials.","Plywood started the argument. Carbon fiber settled it.","skin",34],
	["WINS","Quarter Century","Record 25 victories.","Twenty-five tally marks on the good side of the door.","decal",43],

	["VERTICAL","Uppercut","Win with a Vertical weapon mounted.","The ceiling crew would like a word.","weapon",5],
	["HORIZONTAL","Trim Service","Win with a Horizontal weapon mounted.","A little off the sides. Both sides.","weapon",8],
	["BODY","No Safe Side","Win with a shell or ring spinner.","The arrow marked FRONT came loose on the first spin.","bot",8],
	["LIFT","Going Up","Win with a Lifting weapon mounted.","Next stop, the other side of the rail.","weapon",13],
	["OVERHEAD","Roof Inspector","Win with an Overhead weapon mounted.","The warranty didn’t mention skylights.","weapon",16],
	["CONTROL","Terms of Surrender","Win with a Control weapon mounted.","Vice calls it a handshake. The judges disagree.","weapon",18],
	["RINGOUT","Special Delivery","Win a duel by ring-out.","The return address is stamped into the guardrail.","decal",64],
	["RECOVER","This Side Up","Use an active self-righter to get upright and finish the fight.","That arrow on the crate was a suggestion.","bot",24],

	["ROUND","On the Board","Win a Career quarterfinal.","The bracket clerk switched from pencil to ink.","decal",88],
	["REPAIR","Pit Receipt","Pay for a Career repair.","Labor is cheap. Straight axles are not.","decal",12],
	["CLUB","House Favorite","Win a Club tournament.","The trophy was once the shop’s best socket.","decal",90],
	["REGIONAL","County Lines","Win a Regional tournament.","The hometown banner barely fits in the van.","decal",93],
	["PRO","Factory Backed","Win a Pro tournament.","Your sponsor sent two shirts and a pallet of steel.","decal",96],
	["QUALIFY","Passport to the Pit","Reach the World Championship league.","Customs asked if the teeth were really necessary.","decal",97],
	["WORLD","Top of the Scrap Heap","Win the World Championship.","They raised your chassis to the rafters this time.","decal",99],
	["REPEAT","Make Room on the Shelf","Win the World Championship twice.","The shelf is now a load-bearing structure.","bot",39],

	["PRIORITY","First Things First","Win with the Priority module installed.","Rule one used to be ‘avoid the saw.’","decal",48],
	["ADVANCED","Branch Office","Win with an Advanced tactics flowchart.","Both branches eventually lead to the hammer.","decal",55],
	["TRACE","Read the Room","Open AI debug during a fight and finish it.","The log says it meant to do that.","decal",57],
	["QUICK","Open Channel","Complete a Steam Quick Match.","A stranger just asked for your torque specs.","decal",49],
	["QUICK_WIN","Signal Strength","Win a Steam Quick Match.","The replay crossed the ocean before the wheel landed.","bot",29],
	["FRIEND","Friendly Fire","Complete a Steam friend challenge.","Both crews agreed to leave the good tools at home.","decal",75],
	["FRIEND_WIN","Bragging Rights","Win a Steam friend challenge.","The group chat has a new pinned message.","bot",10],
	["TOUR","The Full Circuit","Win a Practice duel, Battle Royale, Career bout, Quick Match and friend challenge.","Five stamps on a pit pass held together with tape.","decal",47],

	["NET","Catch of the Day","Snare an opponent with a net and finish the fight.","The weigh station insists you throw it back.","bot",1],
	["EMP","Dead Air","Stun a rival with an EMP and finish the fight.","Even the scoreboard blinked.","decal",58],
	["TORCH","Flame Grilled","Hit a held or flipping bot with the auxiliary flamethrower and finish the fight.","The concession stand wants its burner back.","weapon",3],
	["PRESSURE","Under Pressure","Win with both pneumatic and hydraulic systems installed.","The pit crew now speaks fluent hiss.","decal",14],
	["TRACKS","Leave a Mark","Win on tank tracks.","They can follow you all the way back to the van.","bot",22],
	["POWER","Current Affairs","Win with all five power source types, including gas.","The electrician and the mechanic finally shook hands.","decal",60],
	["PLATES","Down to the Studs","Win with both armor plates destroyed.","The paint survived. It’s over by the wall.","decal",35],
	["DRIVE","Spare Parts","Win with a wheel or track destroyed.","The fourth corner was mostly decorative.","bot",6]
]
const GOALS = {"SHOP":5,"PALETTE":50,"VENUES":3,"ROSTER":10,"CLASSES":5,"MATERIALS":5,"WINS":25,"REPEAT":2,"TOUR":5,"POWER":5}

static func api(id:String) -> String:
	return "BC_"+id
