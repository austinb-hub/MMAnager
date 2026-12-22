# The 3D office

The office is being rebuilt as a real 3D scene, one item per thread: shell (desk, wall, window), then the
calendar, corkboard, lamp, phone, clipboard, gloves and wraps, blueprint, TV and tapes, and small props.
Read this before starting one of them.

Until the last thread, the game still shows the old poster (`assets/ui/desk.png`, `desk/spots.json`,
`tools/art/desk.py`). The 3D office lives only in `tests/office.tscn`. The thread that finishes the
props switches `main.gd` over to it and deletes those three files.

## Files

| What | Where |
|------|-------|
| Blender source, all items | `tools/art/office.blend`, scene `office`, one collection per item (`shell`, `lamp`, ...) |
| Export script | `tools/art/office_export.py` |
| Exported models | `assets/models/office/<collection>.glb`, one per collection |
| Godot host | `desk/office.gd` (`Office`), `desk/office.gdshader` |
| Check and picture | `tests/office.tscn` |

Item and object names are lower snake case: `desk_top`, `window_frame`, `phone_handset`.

## Units, axes, origins

- Metres. Blender Z-up exports to glTF Y-up: Blender `(x, y, z)` is Godot `(x, z, -y)`. Blender +Y goes
  into the room, towards the gym.
- One shared frame for the office and the gym. Nothing is re-centred. Every object stays at its real
  place, and every glb drops in at the origin. Sizes and places for items still to be modelled are in
  `desk()` in `tools/art/desk.py`. Use them so the picture keeps its layout.
- Landmarks (Blender coordinates):
  - desk top centre `(0, 0.36, 0.735)`, 2.3 x 1.02 x 0.05
  - back wall face at y = 0.98, wall centre y = 1.02
  - window hole x -0.56 to 0.60, z 1.10 to 1.98
- Camera: `GymView.WINDOW_CAM`, at Godot `(0.02, 1.70, 1.16)` looking at `(0.02, 1.045, -0.62)`, fov 43.3.
  This is the same camera as the old poster (Blender lens 25.5 mm).

## Materials

Each mesh gets one material, named by its ink. Godot reads the name, not the colour:

- `ink_<hex>`: one flat ink, for example `ink_8a3a27`.
- `grain_<hex>_<hex>`: a base ink with a second ink in stretched blots along x, as wood grain.

`Office` replaces every material with `desk/office.gdshader`. That shader includes
`fight/poster.gdshaderinc`, so the result is flat ink, one darker shade tone, then black. It tints
everything to night. The lamp thread adds the lamp's pool of light. Don't use textures unless the item
truly needs a printed picture (photos, the TV screen). Keep the inks from `tools/art/desk.py`.

## Light

- The office is on render layer 2 (`Office.LAYER`). It has its own sun, in the same direction as the old
  poster sun. That sun lights only layer 2.
- The gym sun leaves out layer 2. So the office wall does not shade the gym, and the gym sun does not
  light the office.
- Ink lines and the paper come from the gym's passes (`Arena.lines`, `Arena.press_sheet`), which cover
  the whole picture.

## Clickable spots

These replace `desk/spots.json`.

- In Blender, add an empty named `spot_<key>` (key as in `Desk.LABELS`: `phone`, `training`, `money`,
  ...). Put it where the item's tag pins.
- Parent the item's meshes to that empty. They become its click target. A mesh named `hit_<anything>`
  is a hidden click target only. The window uses one (`hit_gym`) to fill the hole.
- `Office` gives every office mesh a collider on layer 2. Meshes with no spot block the ray, so items
  behind them are not clicked by mistake.
- `Office.pick(cam, screen_point)` returns the key or `""`. `Office.tag_at(cam, key)` gives the tag's
  screen position. The tags stay 2D `Slab` buttons.
- The shell has one spot, `gym`, on the window. The old poster opened the gym from the blueprint. The
  blueprint thread decides whether both open it.

## The window

The office and the gym are one 3D world, seen by one camera (`GymView.cam`). The window is a real hole
in the wall, and the gym is behind it. Clip cameras (`GymView.SPOTS`) stand between the wall and the
desk, so hide the office while a clip is filmed.

## Making an item

1. Open `tools/art/office.blend`. Add a collection named after the item to the `office` scene. Model it
   in place, with materials named as above and a `spot_<key>` empty if it is clickable.
2. Export it with `tools/art/office_export.py` (pass `'ONLY': ['<item>']`). Save the .blend.
3. Run `godot --path . res://tests/office.tscn -- <folder>` and look at `<folder>/office.png`. If you add
   a spot, add a check for it to `tests/office.gd`.
