# Design

## Agreed

- You are the **manager**. One desk is the whole menu; tapping an object opens a big, bold menu over the blurred desk.
- PC, mouse or touch. Three facts up front, **hold** for full numbers and graphs. Nothing depends on hovering.
- Skills never decay; sharpness does, except in the two days before a fight.
- A fight offer comes with a **risk**: low, medium or high. It counts the buffs the other man is expected to bring, and it is not updated during camp, so it cannot tell you when to stop training.
- **No taglines, anywhere.** Text says what something is or does.
- Rounds last **30 seconds**. The corner acts by itself through three stats:
  - **Fight IQ**: buffs against the opponent's style
  - **Inspiration**: energy and heart
  - **Medical**: healing between rounds
- Buffs show as small badges, each with its own icon. Hover or tap one for its name and effect. You can only throw in the towel.
- The gym can be upgraded: equipment, building, staff. A better gym has room for more fighters, up to **four**.
- A run ends when you are broke or have no fighters. A world title wins it.

## A day

- Every fighter has **100% of a day**. A coach session costs 25%, an everyday activity 15%, a special day all of it. That makes 4 or 5 picks.
- Picks happen one at a time, and anything that does not fit cannot be picked. Unspent time becomes sleep.
- **One button per coach.** Exercises are only the clip you watch.
- A night gives back about 20 energy (`Game.SLEEP`), more with good food or an early night. Several Hard days in a row wear him down.
- Low energy weakens a session, and so does the same coach twice in a day. The tile says it in one word: Fresh, Tired, Exhausted or Repeat.
- The **head coach** is a long-term hire who trains one art for free and leads the corner. Up to three **camp coaches** are hired per fight, for a fee that grows with the promotion (`camp_fee` in `orgs.json`). Six sessions with a camp coach earn that coach's `signature` buff.
- **Open gym** needs no coach: cardio and sharpness only.
- **Food** is a plan you set once (`food.json`). It trades time against money, and moves sleep, healing and training gains.
- **Fans** raise purses and bring sponsors and press. Growth slows as the crowd gets bigger (`Game.fan_gain`).
- **Special days** ask three questions (`events.json`, `questions.json`). Press and sponsors call 2 to 4 days ahead (`Fighter.invite`). Saying yes puts the day in the diary (`Fighter.dates`), and it cannot be broken. A professional fight books its press conference, two days before, as soon as you take it.
- A **day off** is asked for in the morning and uses that same day.
- Fight day goes straight to the arena.

## Several fighters

Night falls when every fighter's day is done (`Game._advance()`).
The **calendar** plans whole days for everyone and plays them until something needs you. A planned session is worth as much as one you pick. See [CALENDAR.md](CALENDAR.md).

## Adding things

| To add | Do this |
|---|---|
| An everyday activity | One entry in `data/actions.json`, picture `assets/ui/act_<image>.jpg`. A new clip needs a case in `GymView.film()` |
| A stamp or a ready-made week | One entry in `data/stamps.json` or `data/weeks.json` |
| A special day | One entry in `data/events.json`, its questions in `data/questions.json` |
| A coach or cornerman | One entry in `data/staff.json` (`skill` is the id of what he trains, empty for corner staff), picture `assets/ui/staff_<id>.jpg` |
| An upgrade | One entry in `data/upgrades.json`, its look in `GymView.rebuild()`, picture `assets/ui/up_<id>.jpg` |
| A buff | One entry in `data/buffs.json` and an icon in `tools/art/hud_art.py`, which must be unlike the others. `mods` keys are read by `FightSim.Fighting.mod()`, `styles` says which opponents can bring it from camp |
| A strike | A motion capture stretch in `tools/characters/clips.py` or poses in `moves.py`, run `export.py`, then one entry in `data/fight_moves.json` (`reach.py` gives the range) |
| A face or body type | A shape in `tools/characters/people.py`, run `export.py`, then use its name in a look's `face` |
| A haircut | A length rule in `characters/shaders/hairstyle.gdshaderinc` |
| A promotion | One entry in `data/orgs.json`: its bar colours, mat inks, how many buffs its fighters bring and how good their corners are. Its mark and mat are drawn in `tools/art/hud_art.py` |
| Something the announcer says | A line in `data/announcer.json`. Eight words or fewer, and only what just happened |

## Fights

`FightSim` decides everything and emits events (`strikes`, `takedown`, `ground_strikes`, `submission`, `standup`, `break`, `buff`...).
`Fight` turns events into animation, camera and sound. They only meet through those events, so either can be replaced.
**Both men have buffs.** Opponents get theirs from camp, their condition on the day (`Game._fight_day`) and their corner. `Fighting.had` keeps the list for both. Only your own show during the fight; his are on the results screen.
**Three judges** score every round (`FightSim.JUDGE_EYE` is how much they can differ). There are no draws yet.
**Height and reach** show on the bodies and nudge accuracy: long arms at range, short ones up close (`FightSim._length`). Everyone is 155 lb.
Even fights should stay near 50% in every promotion. `tests.tscn` prints and checks it; the `corner` numbers in `orgs.json` are what to tune.
Wrestling moves are animated in pairs, made for fighters exactly 1.05 m apart (`Fight.PAIR`).

## The broadcast

`FightHud` holds it together: `ScoreBar` (names, clock, round markers, then the result), `Badge` and `Tip` for buffs, `Announcer` with his `Bubble`, and `Tale` for the tale of the tape.
The announcer makes one to three ordinary comments a round. Round starts and ends, getting up and escapes are always called. Gold bursts are only for knockdowns, holds that are nearly finished, and finishes.
Cameras are modes in `Fight._aim_camera`. `side` is the main one, outside and above the fence. `close` is used while somebody is hurt, `ground` and `tight` on the floor. `_cut()` changes between them, only between exchanges or on the frozen picture of a knockdown.
To film one: `godot --path . --fixed-fps 30 res://tests/fight_shots.tscn -- <folder> broadcast:402 1 hud org=ironworks`

## The poster look

The whole game is printed: flat ink, flat shadow, black outline.
`fight/poster.gdshaderinc` shades everything in the cage. `Actor.poster` (on by default) builds people with the `#ifdef POSTER` parts of their usual shaders.
`fight/outline.gdshader` draws the lines. It tells materials apart by their roughness, so in poster mode roughness is an id and not a finish.
`fight/press.gdshader` adds a slight colour misprint under the HUD. The arena has no tonemapping, so an ink on screen is the colour written in code.
`fight/impact.gdshader` is the red, black and paper picture a knockdown freezes on. `Fight.IMPACT_SECS` is how long it holds.
Arena colours are the ramp in `Crowd.RAMP`; `Arena.title` switches to the blackout.
Gym colours are `GymView.INKS`, one set before the new lights and one after. `gym/room.gdshader` draws the walls, floor and lamp pools.
Menu pictures are taken in the game: run `tests/pictures.tscn`, then save them as 480 x 720 jpg in `assets/ui`. Do it again when the look or the models change.
The desk is a picture made in Blender by `tools/art/desk.py`, which copies the same rules. Keep its objects where `desk/spots.json` says, or the buttons miss them.

## Heavy bags

`HeavyBag` is a simulated weight on a chain. It reads the fists and feet of its `hitter` each frame, so any strike that touches it moves it, dents it and makes the sound.
All the feel is in the constants at the top of `gym/heavy_bag.gd`: `MASS` (heavier swings less), `AIR` and `CREAK` (how fast it settles), `KEEP` and `FILL_SLOW` (how long dents last).
Combos are `PUNCHES` and `KICKS` in `gym/gym_view.gd`. Stepping distance is measured from the animations (`HeavyBag.reach`), so new moves need nothing unless the limb arrives well before the hit time of the clip: then add it to `HeavyBag.LANDS`. Kicks play backwards from the moment they land, because the clips swing on through where a man would be.
If the bones change, check `PARTS`: it says which bones hit and where the fist or foot is on them.

## Not in the demo yet

- Weight classes and weight cuts, draws, injuries that last, contracts
- Clinch work against the fence, guard and side control, more submissions (rear naked choke, armbar and arm triangle are in)
- Portraits for staff are one model in different colours
- Southpaws, women's models, more body types, hair and faces
- Music, a voice for the announcer and a different one for each promotion, walkouts
- Settings screen and exported builds
