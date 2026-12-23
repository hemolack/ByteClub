# Robot Fighters

A 3D robot builder with autonomous solo battles and one-on-one Steam multiplayer. Godot builds the 3D models, lighting and icons. The original sound bank ships with the project. No asset downloads are needed.

## Play on Windows

Launch `build/RobotFighters.exe` from the local Windows build. Keep `RobotFighters.pck` and `steam_api64.dll` beside it. If you have the source only, open `project.godot` in the GodotSteam editor and press F5.

1. Enter the arena with Rivet for a quick first bout. The default opponent, Scrapjack, pays $100 per win. A second win earns enough for the $180 printer.
2. Buy the printer in **Workshop**. In **Builder > Parts**, choose ABS for the frame, armor or both. Machines permanently unlock free fabrication and refitting.
3. In **Blueprints**, save a design or choose **New chassis** to start from a bare frame. Starting a new chassis saves your current design if needed. A main power source, drive, at least one weapon and adequate power for all three systems are required to enter. Armor and utilities are optional.
4. Click a part to compare choices. Click a locked choice to see the required machine. Drag the model to rotate, scroll to zoom and click the circular arrow to reset. The pencil edits the name.
5. Change plate thickness, drive and weapon output, and AI in **Tuning**. Change body and accent colors in **Paint**. Choose **Change rival** to page through eleven opponents.
6. Watch the solo match. Pause with Escape or the pause button. The speed button cycles through 1×, 2× and 0.5×. Withdrawing records a loss.

Build changes, up to six blueprints, cash, workshop machines, sound preference and record are saved in `user://garage.cfg`. On Windows this is normally `%APPDATA%\Godot\app_userdata\Robot Fighters\garage.cfg`.

## Weight classes

Skirmishes, Steam Quick Match and Career automatically weigh the complete robot, including every weapon, utility, battery and pressure system. Changing the build updates the class. Click **Open** beside the automatic class to remove the weight limit, or click the automatic class to switch back. Open still requires a functional robot and enough power. Above 100 kg you must explicitly choose Open or reduce mass.

| Class | Registered mass |
| --- | --- |
| Light | Up to 35 kg |
| Middle | Over 35 through 50 kg |
| Cruiser | Over 50 through 70 kg |
| Heavy | Over 70 through 100 kg |
| Open | Any mass, opt-in only |

- **Skirmish** uses the selector above the mass and hull readouts. The rival list shows the equipped mass of each opponent. CPU rivals have class-specific loadouts using the same part and power rules as your robot. Open uses the original rival designs.
- **Career** has its own selector next to **Enter tournament**. All seven opponents compete in the selected class. The registered class remains fixed through damage, repairs, build edits and saved sessions. Each new tournament defaults to automatic matching. A saved tournament from an older version with an entry over 100 kg requires **Continue in Open**.
- **Steam Quick Match** uses the selector on the Online screen. Only players in the same class match. Both players must select Open for a cross-class match. An empty queue never widens to another class. Direct friend challenges remain unrestricted by weight.

Open choices are independent for each mode. Skirmish and Quick Match return to automatic matching when you restart the game.

## Offline Career Mode

Select **Career** in the builder to preview the draw. **Enter tournament** registers the current robot against seven other robots. Your entry stays fixed for the event, so you can work on another design or play a skirmish without changing the bracket. No Steam connection is required.

Win a quarterfinal, semifinal and final to take the cup. A loss or withdrawal eliminates you. The game simulates the other matches and shows the winner. Judges break draws by average remaining component health, then by a seeded draw in an exact tie.

Each league has three tournaments, one per arena. Earn one point for each round won and one additional point for the cup. Points accumulate across all three events. Qualify to move up or repeat that league with a new draw. The World Championship is a single tournament in The Foundry. You can retry it or defend your title.

| Stage | Points needed | Quarterfinal win | Semifinal win | Final win |
| --- | ---: | ---: | ---: | ---: |
| Club | 3 | $100 | $200 | $400 |
| Regional | 5 | $170 | $340 | $680 |
| Pro | 7 | $260 | $520 | $1,040 |
| World Championship | Win the cup | $400 | $800 | $1,600 |

Choose **View bracket** after a fight to visit the pit. Hull and component damage persists across rounds, tournaments and saved sessions. Fires are extinguished and surviving packs recharge to their remaining capacity. Opponents start each bout fully serviced. Pay for individual systems or **Repair all** from workshop cash. You may fight with damage if the hull, frame, drive, power supply and at least one weapon remain functional. To change robots between events, settle outstanding repairs first.

Career and skirmish wins share cash, unlocks and the offline record. If you run short on cash, select **Back to builder** and win skirmishes for prize money. Skirmish repairs are free and do not affect career damage. The game saves registration, results and repairs with the garage profile. Resuming an unfinished fight starts that round again with its original seed.

## Steam multiplayer

Use the same Windows build on two PCs, each signed in to a different Steam account. Launch Robot Fighters on both PCs before sending an invitation. This test build uses the shared Spacewar App ID 480, so Steam may display Spacewar. Each player should equip a battle-ready robot in the builder and select **Online**.

- **Quick Match** searches for another waiting Robot Fighters player in your class. If no one is waiting, it opens a two-player lobby and keeps searching. The host picks a random arena. Use **Cancel** or Escape to leave the queue.
- **Challenge Friend** lets you pick an online Steam friend and send an invitation to a private match. Set **Friend Arena** at the bottom of the screen first. The other player accepts the invitation in Steam, then selects **Accept** in Robot Fighters. If the invitation expires, send a new one.
- Both players watch the same autonomous fight at normal speed. Each can orbit and zoom independently. The host is blue and the guest is red. Diagnostics are available after the fight. Withdrawing or losing the connection interrupts the match. All online matches are unranked and leave cash, unlocks and the solo record unchanged.
- Online designs can have up to 32 weapons, 32 utilities, 32 of each supply type, 64 decals and a 15-character name. The usual equipment and power checks still apply. These network limits do not change solo construction.
- If Steam is offline, sign in and select **Retry connection**. Solo play works without Steam.

For a live test, try both matchmaking paths and compare the arena, robot colors, final time and winning robot on both screens. Then cancel a search and disconnect one participant during a separate fight. Check that both players can return to the builder and queue again.

## Match variation

Each new skirmish and **Rematch** starts with a fresh random seed. Robots start at slightly different positions and headings and can take up to 0.12 seconds to start driving. They make small steering corrections as they close in. Flank drivers can circle either way, and Skirmish drivers vary their retreat distance. The same damage, traction, power and armor rules apply to both sides. A strong build can still win consistently.

**Diagnostics** shows the seed during or after a fight. To reproduce a bout in a simulation test, use the same game version, builds, starting sides and arena, then pass the recorded number as the fourth argument to `Match.new(player, rival, arena_id, match_seed)`. Only combat uses that seed. Cosmetic particles and sounds can vary. The normal Rematch button always rolls a new seed.

## Arenas

Click the arena name under **Change arena** at the bottom of the builder. Pick a map, then click **Enter Arena**. You can use any rival on any floor. Rematches keep the same arena and reset the machinery. The game starts in Quick Pit each time you launch it.

| Arena | Playable area | Features |
| --- | ---: | --- |
| Quick Pit | 1x | Original starting positions and rails for quick fights |
| Switchyard | 2x | Longer approaches and open lanes for flanking |
| The Foundry | 4x | Two traveling floor saws and six twin-drum shredders |

Area measures the space available to the center of a robot. The larger floors keep the original proportions. Both robots start farther apart, so budget enough power for the approach. All three arenas have shock rails and allow ring-outs.

In The Foundry, the moving blades cut into armor and drives and kick robots into the air. Shredders pull robots toward their rollers, briefly reduce traction and can tear off wheels. Impact labels identify the machine and show whether it struck armor or the hull. Airborne robots can clear the cutters. The machinery follows the match clock, including pause and slow motion.

## Battle camera

Drag in the arena with either mouse button to orbit around the fighters. Drag vertically to change elevation. Scroll up to zoom in or down to zoom out. You can also hold the arrow keys to orbit and **+** or **−** to zoom. Click **Reset view**, press **R** or **Home**, or click the middle mouse button to return to the starting angle and zoom.

The camera tracks the midpoint of the two robots and pulls back when they separate. You can inspect a paused hit from any angle. Your view stays in place when you resume or return from Diagnostics. Each new bout starts at the default view.

## Sound

Use the speaker in the builder to mute or restore all sound. The setting persists between sessions. Fitting a part, removing a mount, spraying paint and buying a machine have separate workshop sounds.

In the arena, motor pitch follows speed and rotor pitch follows spin-up and energy lost on contact. The sounds pan with each robot. A strike combines the weapon mechanism with the material it hits. Removing armor exposes the frame material to later hits. Listen for detached wheels, broken plates, battery fires, net catches, shock rails and landings. Pausing or opening Diagnostics during combat freezes the action sounds.

## Paint and personalization

Open **Builder > Paint**. Choose a swatch in **Colors** to pick a custom body, accent or pattern color. Enter six-digit hex values in the picker for exact matches. Try a three-color preset, then choose matte or glossy. Color and finish are cosmetic. Blueprints retain their own designs. Existing builds retain their original palette choices.

- **Patterns** lets you change the scale, angle and design. The pattern uses the ink swatch from Colors.
- **Decals** starts with a two-digit race number. Choose **Add decal** to stack more layers. Cycle through layers with the arrows. Drag on the square to position a layer, then adjust its size, angle and color. Use **Bring to Front** or **Send to Back** to move the selected decal above or below all other decals. **Undo** or **Ctrl+Z** restores the previous decal edit, including deleted layers. A whole drag, slider adjustment or color selection counts as one edit. The last 50 edits are available until you load another build, start a new chassis or exit the game. The front of the robot is at the bottom of the placement square.
- Check the rotating model for fit. Artwork projects onto painted panels from above. It can cross panel seams and may be interrupted by mounts, hardware, hinges or gaps in the chassis.
- Lifetime wins unlock permanent rewards automatically, including wins from older saves. No workshop cash is spent.

| Offline wins | Pattern | Decal |
| ---: | --- | --- |
| 0 | Solid | Number |
| 1 | Hazard | Bolt |
| 2 | | Bullseye |
| 3 | Checkers | |
| 4 | | Star |
| 5 | Hex grid | |
| 6 | | Skull |
| 8 | Chevron | |
| 9 | | Wings |
| 12 | Shards | |
| 14 | | Crown |
| 16 | Circuit | |
| 18 | | Reactor |
| 22 | Tiger | |

## Mounting weapons and utilities

Open **Builder > Parts > Weapons** and choose **Add weapon**. Select a family, then a weapon. Adding another copy creates a separate mount. You can save a draft with insufficient power.

- Click a numbered mount or cycle through the arrows next to the weapon name. Drag the marker anywhere on the plan. The top edge is the front. The edges mount weapons lower, while the interior places them on raised supports.
- Right-drag to aim or use the bearing controls. Zero degrees points forward, 90 degrees right, 180 degrees backward and 270 degrees left. Adjust elevation in five-degree steps from -45 to +45 degrees. Drag the 3D model separately to inspect clearance.
- Use **Remove** to delete just the selected weapon. The number of conventional mounts has no fixed cap. A body spinner occupies the central rotor and can coexist with extra weapons.
- The AI presents its highest sustained-damage directional weapon on approach. Every mount checks its own arc, position, reach, cooldown and spin speed. Multiple weapons can hit on the same tick. The damage estimate assumes every weapon can reach the target.

Open **Builder > Parts > Utilities > Add utility** to fit any number of flippers, net launchers, roll cages, EMP emitters or auxiliary flamethrowers. Use the same drag, bearing, elevation and removal controls. Gray outlines show nearby mounts from the other category. Earlier single gadgets are converted on load, including saved blueprints.

- Active utilities have individual cooldowns. Each unit adds mass and its own power draw. A rear flipper aimed at 180 degrees can throw a pursuer while a front weapon recharges.
- Interior utility flippers extend along the roof to the edge. Their forks must reach low enough to engage. Nets and torches need a target within their own firing arc. The EMP operates radially from its mount. The passive roll cage protects the whole robot and its benefit does not stack.

### Flamethrowers

Plywood and ABS heat up quickly. Steel and aluminum resist heat. Each jet adds heat and deals damage, and high heat drains the battery faster. At full heat the robot takes 4 extra damage and shuts down for 0.45 seconds. All jets share a 1.4-second cooldown on that target's shutdown and bonus damage, starting when it overheats. Other weapons can still stun or restrain it.

The auxiliary torch deals 1 base damage per burst. Holding a rival or launching it into the air boosts that to 2.5 and increases heat transfer. Both jets use the heat resistance of the plate they hit, or the frame material if that side is bare. Overheating can interrupt an armored robot, but the plate absorbs the extra damage.

### Net launcher

A net opens in flight and catches the target after about 0.15 to 0.33 seconds, depending on range. **Entangled** shows the remaining time. For 2.7 seconds, the drive has 12% of its normal traction and 28% of its steering rate. The robot can still coast, take a hit and fire its weapons. The net itself deals no damage. Further catches refresh the timer without stacking the penalty.

The game checks aim, range and elevation at launch. A successful shot stays locked during flight. The weighted net uses flexible strands fitted to a simplified chassis shape. It splits and drops away when the drive recovers. Individual ropes do not collide with spinning blades or other attachments.

## Supplying power

Open **Builder > Parts > Power systems** or click the wattage readout. **Change source** selects a battery, supercapacitor or gas engine. Use **+** and **-** to adjust the number of identical main units and independently add pneumatic or hydraulic modules. Each installed unit adds weight. The meters compare simultaneous peak load with installed capacity in game watts. The ratings are game balance values.

| System | Capacity per unit | Added mass | Examples at weapon output 3 |
| --- | ---: | ---: | --- |
| Main supply | 2,800 to 7,200 W | 3 to 11 kg | Saw 700 W, electric lifter 850 W |
| Pneumatics | 1,500 W | 3.5 kg | Pneumatic flipper 1,200 W, hammer-saw 750 W plus 760 W main |
| Hydraulics | 2,000 W | 5.5 kg | Hydraulic flipper 1,500 W, crusher 1,750 W plus 100 W main |

The hydraulic pump consumes another 30% of hydraulic demand from the main supply. The drive load scales with total mass, motor setting and track choice. A heavier build moves more slowly and draws more power at the same settings. Installed power sources also add energy storage. Check all three meters after editing any equipment or changing output in **Tuning**.

Try two saws spaced apart on the front edge and a backward-facing pneumatic flipper at the rear. Fit a gas engine and one pneumatic unit. At the default settings this leaves enough power for the drive and both saws.

Older single-weapon profiles and blueprints are converted when loaded. Their original weapon and lateral position are retained, and sufficient modules are assigned during migration. Subsequent edits require manual provisioning.

## Combat and upgrades

The simulation ticks at 60 Hz. Each robot steers, selects its attacks and activates gadgets automatically. Damage, weapon reach, turn rate, mass, traction, heat resistance, knockback and battery duration affect outcomes. Attacking from the side or rear deals extra damage. Both robots can land hits on the same tick. Losing the hull or running out of energy ends a match. After 60 simulated seconds, the larger remaining fraction of hull wins. A simultaneous knockout or a tied decision is a draw.

### Live damage display

Each corner of the match HUD shows a robot from above, with its nose always pointing up. Read the left diagram for your robot and the right for your rival. A flash marks the latest major hit and a short label shows the part and its remaining health.

- Green means intact, amber means damaged, and red means critical (35% HP or less). An X marks an offline part, including a weapon that has lost its power or pressure supply.
- The outline represents the frame. The outer treads show each drive section, the long inner strips represent armor, and the lightning bolt marks the power bay. A pulsing flame marks a burning pack.
- Circles mark weapons and diamonds mark utilities. Their short lines show the firing direction. The toothed perimeter on a shell or ring chassis represents the integrated spinner. Mounts sharing a diagram cell show the worst condition. Open **Diagnostics** to check individual parts.

### Ablative armor

Hull HP comes from the frame and its material. Fitting armor adds two independent plates. The builder lists the HP of each plate at the selected thickness. For example, Rivet starts with 73 hull HP and two 49 HP plywood plates. Changing to ABS gives each plate 70 HP and leaves the hull at 73 HP.

The contact point determines which plate takes a hit. The plate absorbs the entire blow, including excess damage from the hit that tears it off. Later hits on the exposed side can damage the hull and nearby parts. The opposite plate keeps protecting its side. This applies to weapons, torches, shock rails, saws and shredders. An unarmored robot is exposed from the start.

Read the **L** and **R** armor meters under the hull bar. **OUT** means the next hit there can reach the robot. Blue impact numbers show armor loss. A plate breaking sheds mass and exposes that side. Impacts still launch, tip, pin and push armored opponents. Ring-outs, overturns, thermal shutdowns, EMP and battery exhaustion remain possible without a breach.

Career keeps hull and plate repairs separate. Older saves retain the fraction of hull and armor damage on the registered robot, including any missing plates.

### Component health and power failures

Choose **Diagnostics** in the arena to pause and compare both robots, or **View diagnostics** on the results screen. The arrows page through larger builds. Each row shows current and maximum HP and operating status. Skirmish and online robots start each match at full health for free. Career repairs cost workshop cash. Damage never changes saved blueprints.

Each robot has overall hull HP plus separate HP for its frame, two armor sections when fitted, four wheels or tread sections, every weapon and utility, each power source, and each pneumatic and hydraulic unit. Impacts damage nearby parts in chassis coordinates. Armor shields components until torn. Rear hits threaten the power bay. Crushers and hammer-saws can reach a pack through a breach. Zero HP destroys the part. Frame collapse, losing three drive sections or destruction of the last power source can end a fight while the hull still has HP.

The AI switches to surviving weapons. A broken grabber releases its target, and a destroyed roll cage loses its protection. Available pneumatic and hydraulic capacity goes to working weapons in mount order. An intact arm can go offline if it loses pressure. Its HP stays intact and the display shows the dependency fault.

Every pack contributes to available watts and stored energy. Destroying one loses its remaining share. Spare packs can keep the robot moving. If output falls below active demand, acceleration, top speed, turning, rotor charging and attack recovery slow down. The live display reports available watts, the number of offline components and any power shortfall.

| Source | HP per unit | Damage behavior in the game |
| --- | ---: | --- |
| NiMH | 42 | Output scales with remaining health. Charge falls more slowly. |
| Lead-acid | 64 | Gradual loss of output and charge. Resistant to damage. |
| Li-ion | 36 | Ignites at 40% HP or below, or up to 68% HP on a hot hit. Burns for 3 seconds, further reducing output. |
| Supercapacitor | 32 | Charge falls with the square of remaining health. Half health leaves a quarter of the charge. |
| Gas engine | 58 | Power falls sharply. A hot strike at 55% HP or below ignites a four-second fuel fire. |

A flame hit or a hit while heat is at least 50% counts as hot. Each source can ignite once. A burning source loses 3 HP per second and adds heat and 4 hull damage per second. These are deterministic gameplay values.

### Visible damage

The two sides of the chassis show wear separately. Damaged armor shows exposed metal, cracks and lifted edges. Tires lose tread and tilt before breaking off. Damaged weapons, utilities and pressure tanks bend or lose pieces. A damaged pack can smoke before it ignites, and failed pressure units vent vapor. These effects follow combat HP and leave saved paint intact. Unrepaired wear remains visible in the next Career bout. Scratches and fractures are stylized visual stages.

Both flamethrower types emit particles from their individual nozzles. Burning power sources give off rising flames and embers. The fire follows the match clock, including slow motion and pause.

### What happens on impact

Rotor power charges rotational kinetic energy at each simulation step. RPM follows from stored energy and estimated rotational inertia. Check peak RPM in the mount editor and current speed in the arena for a single spinner. Contact checks use hub position, swept radius, bearing and reach. The simulation combines tip speed, relative closing speed, impact direction and the effective mass at the point of contact. Speed drops as energy transfers out of the rotor.

Horizontal blows push and twist both robots. Vertical spinners can launch a target while the floor braces the attacker. Off-center impacts change yaw and rock the chassis. Airborne robots coast under gravity until touchdown. Ground traction limits how quickly the AI can recover. Arena units represent 0.33 m and gravity is 9.81 m/s².

Each armor half wears independently. Material strength and thickness determine how much abuse it can take. A torn plate reduces mass and exposes that side to further damage. Low strikes and exposed side hits can damage individual wheels, reduce traction, pull the robot off course and eventually tear wheels off. Losing three wheels disables the drive. Tracks resist cuts and full-body rotors shield their internal drive.

The starting kit includes a saw, hammer, flipper and roll cage. Numbers in the panel are estimates before enemy defenses and gadget effects. Steel resists heat but slows the drive. Carbon fiber saves weight. High motor and weapon power can drain the battery before a knockout.

| Machine | Cost | Fabrication unlocks |
| --- | ---: | --- |
| 3D printer | $180 | ABS, omni wheels, net launcher, eggbeater, midcutter disk, clamper |
| CNC mill | $430 | Aluminum, Li-ion pack, twin blade, overhead bar, hammer-saw, shell and ring |
| Welding rig | $750 | Steel, tank tracks, both flamethrowers, hydraulic flipper and crusher |
| Composite oven | $1,200 | Carbon fiber, supercapacitor, EMP |

## Chassis and weapon guide

Choose **Builder > Parts > Chassis frame** or **Weapons > Add weapon**, then select a group above the part list. The 8 frames and 21 primary weapons include the original designs. The [BattleBots Wiki weapons index](https://battlebots.fandom.com/wiki/Category:Weapons) informed the terminology. The models, balance values and combat rules are original to this game.

| Chassis | How it plays |
| --- | --- |
| Box, Sprint and Bulwark | Rectangular platforms with different mass, speed and hull strength. |
| Wedge | Get the nose under a rival to break traction. The front ramp deflects most horizontal hits until the undercarriage is damaged. |
| Invertible | Symmetrical drive keeps moving after landing upside down. |
| Shell and ring | Select either the frame or the weapon to fit both together. The shell spins over a core. The ring also runs inverted. Removing the integrated rotor restores the box frame. Changing the chassis removes the integrated rotor and preserves conventional weapons. |
| Articulated | A hinged pod follows the two raised panel seams so low weapons retain reach. |

Try these matchups.

- **Vertical** has the circular saw, vertical disk, toothed drum and eggbeater. The three kinetic rotors launch rivals. A full charge delivers harder hits and can strip two armor sections over successive hits. RPM varies during spin-up and after contact.
- **Horizontal** offers the twin blade, undercutter disk, midcutter bar and disk, and overhead bar. The undercutter slows wheels. The overhead bar clears a wedge. **Full body** offers all-around shell and ring attacks.
- **Lifting** offers a rear-hinged pneumatic flipper, a front-hinged hydraulic flipper and a slower electric four-bar lifter. Lighter targets are easier to overturn. A successful launch over the rail wins immediately. A robot left on its back loses after three seconds unless it runs inverted. A roll cage lets it right itself during the flip. The smaller utility flipper only interrupts opponents.
- **Overhead** includes a hammer, hammer-saw and axe. These target roof armor. The hammer-saw briefly interrupts electronics and drains battery power.
- **Control** includes the crusher, grabber, clamper and primary flamethrower. Crushers can puncture batteries on an exposed side. Grabbers push opponents into orange shock rails. Clampers hold them in place. With the welding rig installed, choose **Utilities > Add utility > Auxiliary flamethrower** to add heat while lifting or pinning a target. Overheating stuns and damages electronics.

## Development

The installed GodotSteam editor reports Godot 4.6.1 and GodotSteam module 4.17.1. The local Windows release template reports Godot 4.6.2. Compatibility with a release labeled 6.4.1 has not been verified. The project also supports running without the Steam singleton. Replace 480 with the assigned Robot Fighters App ID in `steam/initialization/app_id` before publishing. Leave automatic initialization and embedded callbacks disabled because the game calls `steamInitEx` and pumps callbacks itself. Set the ID to zero to disable Steam.

In PowerShell, run these commands from the project root. The build script imports the project, runs the test suite, exports the game pack and copies the installed GodotSteam Windows x64 template and matching Steam DLL. Adjust the installation directory if needed.

```powershell
& 'D:\GodotSteam\godotsteam.461.editor.win64.console.exe' --headless --import
& 'D:\GodotSteam\godotsteam.461.editor.win64.console.exe' --headless --script tests/verify.gd
& 'D:\GodotSteam\godotsteam.461.editor.win64.console.exe' --headless --script tests/online.gd
& 'D:\GodotSteam\godotsteam.461.editor.win64.console.exe' --headless --script tests/career.gd
.\build.ps1 -GodotSteam 'D:\GodotSteam'
```

- `weight_class.gd` defines the limits and class-specific rival loadouts. Quick Match verifies the class again after exchanging builds.
- `career.gd` handles the bracket, promotion, prize money, damage and repair costs. `career_ui.gd` draws the circuit and pit screen. `tests/career.gd` checks the offline flow, saves, advancement and repair accounting.
- `steam_match.gd` manages matchmaking, invitations, peer selection, Steam Networking Messages and disconnects. Only lobbies tagged for the same game, mode and protocol version qualify. Increment `VERSION` when changing the protocol or simulation rules.
- `match_wire.gd` validates robot designs and host updates. The host supplies the arena and random seed, confirms state every six physics ticks and decides the result. This trusts the host and is intended for casual play.
- `tests/online.gd` runs two game instances against `tests/fake_steam.gd`. This covers local game logic and simulated Steam callbacks. It does not exercise the live Steam service, overlay or Internet transport.
- `parts.gd` holds the catalog, unlock requirements, rivals, build validation and formulas. Existing numeric slot IDs are stored in saves. Preserve their order when adding items.
- `arena.gd` defines floor dimensions and hazard contacts. `arena_floor.gd` builds the 3D decks and `arena_map.gd` draws their previews.
- `match.gd` runs combat independently of rendering. `motion.gd` resolves rotor impulses, yaw, suspension response and ballistic flight. `components.gd` tracks damage, power distribution, fire and component failures.
- `geometry.gd`, `chassis.gd` and `forge.gd` build the component models. `stage.gd` handles environments, cameras and combat effects.
- `damage_map.gd` draws the live damage diagrams. `fire_fx.gd` and `flame.gdshader` simulate and render the fire particles. `net_fx.gd` renders each cast, the flexible mesh and its release.
- `main.gd`, `mount_board.gd`, `interface.gd` and `glyph.gd` implement the game flow, UI and controls. `profile.gd` handles saves and rewards.
- `livery.gd` defines rewards and validates paint layers. `paint_art.gd` draws the vector artwork, and `coating.gdshader` projects it onto panels and renders the finish and wear.
- `sound.gd` handles the effects mix, loop speeds, voice limits, stereo placement and peak limiter. The 48 kHz, 16-bit PCM sounds in `audio/` are synthesized offline. To regenerate them, run `python tools/render_audio.py` with NumPy and SciPy installed and reimport the project. Keep the WAV import files for loop settings. Playing and building the game require no Python packages.
- Run the editor with `--headless --script tests/fight_pacing.gd` to replay 261 seeded bouts across the three arenas. The report tracks duration, weapon contacts, plate breaks, fights under five seconds, finishes more than five seconds after the last weapon hit, time limits and victory conditions.
- Run the editor with `--headless --script tests/flame_balance.gd` for a deterministic balance report. The report uses seed zero to hold starts and steering at their reference values. Single and double builds face 18 other mountable weapon types with matching weapon counts, five armor materials, three driving strategies and both starting sides. The box chassis, aluminum frame, Li-ion power type and tuning stay fixed. Each design carries its required supplies. The report also compares utilities, Kiln loadouts and campaign opponents. Results count wins, losses and draws in that order. The rows overlap.
- `tests/verify.gd` checks simulation results, progression, temporary saves, construction, audio and the match loop.

The simulation uses simplified hulls, swept weapon volumes, estimated inertia and tuned energy transfer. Pitch and roll use a damped response. Powered overturns use a lift threshold. Debris is visual. There is no deformable mesh or individual tooth collision simulation.

The mount plan uses normalized chassis coordinates and a simplified reach model. A proximity warning helps with spacing, but weapons can overlap. The game does not simulate self-collisions or independent fluid depletion. Extra supply units are counted individually, with compact representative geometry for large banks.
