~~Make paint work with a color picker so the colors can be customized.  Add matte and glossy paint options.  Add patterns to apply to the paint as unlockable rewards.  Add decals as unlockable rewards.  Personalization and customization is extremely important.  Show visual scratches and partial breaks when components are broken due to damage (e.g. a wheel falling off, a smoking battery, a damaged armor panel).  Feel free to use particle effects where appropriate.~~

~~Sound effects are awful, like an old Atari.  Realistic sound effects, please.~~

~~Add the ability to rotate the camera and zoom in during battle.~~

~~Add a wireframe HUD that shows damage.~~

~~Particle effects for smoke and flamethrower instead of little cubes.~~

~~Add more arenas.  The current one is a bit small.  Make one about twice the size.  Add another four times the size but with more hazards (saw blades, shredders, etc.).~~

~~Implement an offline "Career Mode" where the user enters their robot in an 8-robot single-elimination tournament.  The player will compete in multiple tournaments across a league circuit.  If they qualify they will be able to move up to a higher league, ultimately leading to the world championship.  In career mode repairs cost money between battles.  In test / skirmish / simulation (whatever) mode they do not.~~

~~The net is just a cross-hatch of lines.  Does it actually do anything?  Can it behave more net-like in the sense that it doesn't look like a grill laid on top of the bot?~~

~~Add "undo" and "Send to Back" buttons on editor.~~

~~Check to make sure that flamethrowers are not overpowered.  It seems like the flamethrower always wins.~~

~~Implement mutiplayer with Steam so that two users can match up and have their robots fight each other.~~

~~Implement weight classes for quickplay and career mode so that someone can't just pack on tons of weapons and automatically win.  There should be an "Open" weight class as well that allows anything-goes builds.~~  

~~Fights are too short.  Examine how armor works.  It should not simply add more hitpoints.  It should have its own hit points and only allow damage to the robot itself after it has been destroyed, like ablative armor.  See what can be done to make the fights a little longer, but while still being exciting to watch.~~

Add an ELO ranking system similar to chess for quickplay multiplayer

Visual language for AI:
```
Events (start a stack)

On match start
On enemy spotted
On hit taken (side)
On flipped
On part lost (part)
On critical damage (last words)

Movement

Drive (direction, speed)
Turn (degrees)
Face (target)
Charge (target)
Circle (target, distance)
Retreat (distance)
Brake

Weapons and defense

Spin up / spin down
Fire flipper / swing hammer
Grab / release
Present armor (side)
Self-right
Detonate battery

Sensors (values that plug into other blocks)

Enemy distance / angle / speed
Enemy weapon state
Nearest hazard
My health (part)
My heat / power
Time remaining

Logic

If / else
Repeat while
Wait until
Wait (seconds)
And / or / not
Random chance (%)
Set / change variable

Behavior

Set priority (stack), so urgent actions interrupt others
Interrupt current action
Switch mode (aggressive, evasive, custom)
Run custom block

Advanced (unlockable)

Predict enemy position
Remember last attack
Bait (maneuver)
Lure into hazard
Trigger arena trap

A sample bot: On enemy spotted → Spin up → If enemy weapon is recharging → Charge, else → Circle.
```