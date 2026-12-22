# MMAnager

You manage a fighter from one desk: his training, his money, his team and his trust. You never throw a punch.

Built with **Godot 4.8** (Forward+). Mouse or touch.

## Run it

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Open Godot, choose **Import**, and pick `project.godot` in this folder. The first import takes a minute.
3. Press **F5**.

Slow PC? Turn off MSAA and volumetric fog first: *Project Settings > Rendering*, and `_environment()` in `fight/arena.gd`.

## How to play

- Tap an object on the desk to open it. Things you can open light up under the mouse. Most days start with the **boxing gloves**: they open Train.
- Pick up the **Phone** to book a fight. Then hire up to three camp coaches for it.
- Every fighter has 100% of a day. A coach session takes 25%, everyday things in **Life** take 15%. The day ends when nothing else fits, or when you press **End day**.
- Your head coach trains one art for free. Everything else needs a camp coach.
- The **Calendar** on the wall plans whole days. **Play days** runs them until something needs you.
- Press and **hold** a picture for the full numbers.
- On fight night your corner works on its own. The only thing you can do is hold **Throw in the towel**.
- The run ends if you go broke, or lose your last fighter.

## Where things are

| Folder | What's in it |
|---|---|
| `data/` | Actions, staff, food, special days, upgrades, buffs, moves, promotions. **Add content here first**, most of it needs no code |
| `core/` | The rules: `game.gd` (days, money, roster), `fight_sim.gd` (who wins), `fighter.gd`. No visuals |
| `fight/` | Shows a fight: arena, camera, moves, corner scenes |
| `gym/` | The live gym behind the window, upgrades, training clips |
| `desk/`, `ui/` | The 3D office (`docs/office_3d.md`), menus and the shared look (`ui/kit.gd`) |
| `characters/` | The people: faces, bodies, skin, hair, sweat, damage and expressions |
| `tools/` | Python and C scripts that made the models, moves, pictures and sounds. `tools/characters/README.md` explains the people |
| `tests/` | Rules: `godot --headless --path . res://tests/tests.tscn`. Joints that bend wrong in whole fights: `godot --headless --path . --fixed-fps 60 res://tests/joints.tscn -- 3`. Smooth movement: `godot --headless --path . --fixed-fps 60 res://tests/smooth.tscn -- 3`. Whole game on autopilot: `godot --headless --path . --fixed-fps 12 res://tests/play.tscn -- 2`. Clicks on everything in the office: `godot --path . res://tests/desk.tscn -- <folder>`. The last two overwrite your save |

See [docs/DESIGN.md](docs/DESIGN.md) for the design and what comes next.

## Credits

- Body, face shapes and rig weights are built from MakeHuman's CC0 data.
- Stance, strikes, footwork and walking use motion from the Open Motion Data Project by ACCAD, The Ohio State University (https://accad.osu.edu/research/motion-lab/mocap-system-and-data), under CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/), adapted for this game.
- Reactions, knockouts and grappling are worked out with the MuJoCo physics engine.
- The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
