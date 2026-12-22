# Design

## Agreed

- You are the **manager**. One desk is the whole menu; tapping an object opens a big, bold menu over the blurred desk.
- PC, mouse or touch. Three facts up front, **hold** for full numbers and graphs. Nothing depends on hovering.
- One action at a time. Each costs hours and moves Energy, Health, Mood or Trust. Skills never decay; sharpness does.
- Estimates are shown outside fights and never during them.
- Rounds last **30 seconds**. The corner acts by itself through three stats:
  - **Fight IQ**: buffs against the opponent's style
  - **Inspiration**: energy and heart
  - **Medical**: healing between rounds
- Buffs show as an icon and a name. You can only throw in the towel.
- The gym can be upgraded: equipment, building, staff. A better gym has room for more fighters, up to **four**.
- A run ends when you are broke or have no fighters. A world title wins it.

## Several fighters on one clock

`Game.advance()` moves time to the moment the next fighter is free, then waits for you.
Fighters compete for stations (`station` in `actions.json`) and share coaches at 75% each.
A fighter can be handed to a coach (`Game.set_coach`), who picks his sessions at 88% of the gain; several fighters can share one coach.
All of this works in the core and is covered by tests.

## Adding things

| To add | Do this |
|---|---|
| A training or recovery action | One entry in `data/actions.json`. A new `clip` needs a case in `GymView.film()` |
| A coach or cornerman | One entry in `data/staff.json`, picture `assets/ui/staff_<id>.jpg` |
| An upgrade | One entry in `data/upgrades.json`, its look in `GymView.rebuild()`, picture `assets/ui/up_<id>.jpg` |
| A buff | One entry in `data/buffs.json`. `mods` keys are read by `FightSim.Fighting.mod()` |
| A strike | A motion capture stretch in `tools/characters/clips.py` or poses in `moves.py`, run `export.py`, then one entry in `data/fight_moves.json` (`reach.py` gives the range) |
| A face or body type | A shape in `tools/characters/people.py`, run `export.py`, then use its name in a look's `face` |
| A haircut | A length rule in `characters/shaders/hairstyle.gdshaderinc` |
| A promotion | One entry in `data/orgs.json` |

## Fights

`FightSim` decides everything and emits events (`strikes`, `takedown`, `ground_strikes`, `submission`, `standup`, `break`, `buff`...).
`Fight` turns events into animation, camera and sound. They only meet through those events, so either can be replaced.
Wrestling moves are animated in pairs, made for fighters exactly 1.05 m apart (`Fight.PAIR`).

## The poster look

Fights are printed: flat ink, flat shadow, black outline. The gym and menus are not.
`fight/poster.gdshaderinc` shades everything in the cage. `Fight.setup()` turns on `Actor.poster`, which builds people with the `#ifdef POSTER` parts of their usual shaders.
`fight/outline.gdshader` draws the lines. It tells materials apart by their roughness, so in poster mode roughness is an id and not a finish.
`fight/press.gdshader` adds paper grain and misprint under the HUD. The arena has no tonemapping, so an ink on screen is the colour written in code.
`fight/impact.gdshader` is the red, black and paper picture a knockdown freezes on. `Fight.IMPACT_SECS` is how long it holds.
Arena colours are the ramp in `Crowd.RAMP`; `Arena.title` switches to the blackout.

## Heavy bags

`HeavyBag` is a simulated weight on a chain. It reads the fists and feet of its `hitter` each frame, so any strike that touches it moves it, dents it and makes the sound.
All the feel is in the constants at the top of `gym/heavy_bag.gd`: `MASS` (heavier swings less), `AIR` and `CREAK` (how fast it settles), `KEEP` and `FILL_SLOW` (how long dents last).
Combos are `PUNCHES` and `KICKS` in `gym/gym_view.gd`. Stepping distance is measured from the animations (`HeavyBag.reach`), so new moves need nothing.
If the bones change, check `PARTS`: it says which bones hit and where the fist or foot is on them.

## Not in the demo yet

- Weight cuts, injuries that last, contracts, sponsors, press
- Clinch work against the fence, more submissions, guard and side control
- Portraits for staff are one model in different colours
- Southpaws, women's models, more body types, hair and faces
- Music, commentary, walkouts
- Settings screen and exported builds
