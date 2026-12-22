# The 3D office

The office is a real 3D scene. The player sees it between menus, clips and fights, with the live gym behind
its window. This file describes how it works and the rules for changing it or adding an item: the camera and room
first, then how it is wired into the game, then the pipeline (files, axes, materials, light, clickable spots).
Items: shell (desk, walls, window, floor, ceiling), calendar, corkboard, lamp, phone, clipboard, gloves and tape,
blueprint, TV and tapes, chair, small props.

Some notes below compare an item with "the poster". That was the flat picture of the desk that the game used before.

## Camera and framing

The camera shows the
room: the whole desk, a strip of floor, both side walls and a big window onto the gym.

![The office in the game](office_3d.png)

### Camera

| | Blender (Z up) | Godot (Y up) |
|-|----------------|--------------|
| Position | `(0, -2.2, 1.95)` | `(0, 1.95, 2.2)` |
| Looks at | `(0, 0.5, 1.05)` | `(0, 1.05, -0.5)` |
| Lens | 22 mm, 36 mm sensor | `fov = 49.4` (vertical), `keep_aspect = KEEP_HEIGHT` |

In Godot this is `GymView.OFFICE_CAM`. `GymView.window_camera()` puts `GymView.cam` there.

Why these values:

- 2.2 m back from the desk edge shows the room around the desk, so the shot does not
  feel cramped.
- 1.95 m high looks down on the desk top, so the chair sits below the props instead of in front of them.
- 22 mm is wide enough to show both side walls, without the stretched corners of a wider lens.

### The room

| Part | Size and place (Blender) |
|------|--------------------------|
| Side walls | x = -1.8 and x = 1.8, from the back wall to past the camera |
| Back wall | x -1.8 to 1.8, face at y = 0.98 |
| Window hole | x -1.3 to 1.3, z 1.10 to 2.15, one thin mullion at x = 0 |
| Floor | z = 0, whole room |
| Ceiling | z = 3.02, modelled but out of frame |

Nothing behind the camera is modelled. The room is 3.6 m wide so that the side walls show. At 4.4 m
or more they fall out of frame. The window fills most of the back wall because the wall props hang on
the side walls.

### What goes where

- Desk props: where they stand in `tools/art/office.blend`.
- Lamp: on the desk, in front of the glass.
- Calendar: left side wall, y 0.22 to 0.74, z 1.34 to 1.97. Nearer the camera than y 0.2, a side wall is cut
  by the edge of a 16:9 frame.
- Corkboard: right side wall, y 0.20 to 0.92, z 1.30 to 1.95. Like the calendar, it stays behind y 0.2 so that
  a 16:9 frame does not cut it.
- Chair: empty office chair at (-0.40, -0.80), turned 35 degrees to the lower left, cut by the bottom of the
  frame. It must never cover the desk top. It is not clickable.

### Screen safe areas

The game's canvas is 1600x900 and always 16:9. The HUD covers the bottom 84 px. On the left, the fight chip and the date
chip cover x 0 to 300, y 436 to 592, below the calendar. On the right, the roster covers x 1336 to 1586 from y 436 down, below the
corkboard, once the gym can hold two fighters. The checks in `tests/office.gd` also keep the top 90 px and the bottom 120 px free. Keep every clickable item between them. In this shot the top band is wall and
window frame, and the bottom band is floor and chair, so nothing is lost under the HUD.

### Camera movement

- Mouse parallax only. The camera turns up to 2 degrees and slides up to 3 cm toward the
  cursor, eased (`GymView.LEAN_TURN`, `LEAN_SLIDE`). `Desk` sets `GymView.lean` from the cursor. Picking casts from the
  live camera, so clicks stay correct while it moves. Leaning right takes the edge of the
  calendar out of the frame.
- No zoom when an item is clicked. Panels open over the shot as they do now. Each zoom would add a wait
  to every click and need a close-up camera per item.

### The gym through the window

The sign on the far wall is sized so that all of it shows through the window. It stands just in front of the
mirrors, which would cover its first letters. When something in the gym moves, look at it through the window too.

## In the game

`main.gd` makes the `GymView` and calls `GymView.add_office()`, which puts an `Office` in the gym's world. Tests that
only need the gym leave it out. `Desk` is the flat layer on top: HUD, fight and date chips, roster, speech bubbles,
messages and the End day buttons.

- `Desk` has a full-screen control under all its other parts. A click that nothing flat has taken goes to `Office.pick()`.
  The cursor turns into a hand over anything that opens.
- Nothing in the office has a label. The spot under the cursor is `Office.hovered`: it prints in full and brighter, and rises 3 cm.
  The calendar and the corkboard come 4 cm off their walls. The window is a hole, so its frame lights up instead. Only the drawing
  moves (`hover` and `lift` in the shader). The colliders stay, or a thing would slip from under the cursor.
- `Desk.OPENS` says what each spot opens. The gloves open Train. The clipboard holds the report on the fighter, so it opens
  his page.
- `main._refresh()` runs on every `Game.changed` and after every action. It calls `Office.refresh()`, which redraws the
  calendar, report, blueprint, photos and cash. Nothing else has to call it.
- `GymView.film()` hides the office, because the clip cameras stand where the desk is. `window_camera()` shows it again.
- During a fight the gym and the office are out of the scene tree.

## Files

| What | Where |
|------|-------|
| Blender source, all items | `tools/art/office.blend`, scene `office`, one collection per item (`shell`, `lamp`, ...) |
| Export script | `tools/art/office_export.py` |
| Exported models | `assets/models/office/<collection>.glb`, one per collection |
| Godot host | `desk/office.gd` (`Office`), `desk/office.gdshader` |
| Flat layer on top | `desk/desk.gd` (`Desk`) |
| Check of the scene, with pictures | `tests/office.tscn` |
| Check of the real game, with real clicks | `tests/desk.tscn` (set APPDATA to a temp folder first, it saves the game) |

Item and object names are lower snake case: `desk_top`, `window_frame`, `phone_handset`.

## Units, axes, origins

- Metres. Blender Z-up exports to glTF Y-up: Blender `(x, y, z)` is Godot `(x, z, -y)`. Blender +Y goes
  into the room, towards the gym.
- One shared frame for the office and the gym. Nothing is re-centred. Every object stays at its real
  place, and every glb drops in at the origin. Use the room table above.
- The desk is a straight steel tanker desk, aged green with a brown top, centred under the window and
  against the back wall. Top: x -1.15 to 1.15, y -0.15 to 0.975, surface at z = 0.76 (props stand there). Drawers face the camera (the manager's side), with the kneehole between the cabinets at
  x -0.635 to 0.635.
- A baseboard 0.14 high and 2.5 cm deep runs along the back and side walls.
- Parts of one object should touch or stand at least 1 cm apart. The ink lines turn thinner gaps and steps
  into jagged or dashed edges.

## Materials

Each mesh gets one material, named by its ink. Godot reads the name, not the colour:

- `ink_<hex>`: one flat ink, for example `ink_8a3a27`.
- `grain_<hex>_<hex>`: a base ink with a second ink in stretched blots along x, as wood grain. On a side
  wall the stretch runs into the wall, so the blots come out round: the corkboard uses it as cork.
- `room_<hex>`: walls, floor, ceiling. Shape shading stops at the shade tone, never black, and they cast
  no shadow (the ceiling would shade the whole room).
- `print_<hex>`: flat paper and other printed sheets. No shape shading, only cast shadows. Use it for anything
  flat on the left wall: that wall faces away from the poster light, so an `ink_` there turns solid black.
- `print_<hex>_<key>`: the same, with the texture `Office.prints[<key>]` printed over it. The mesh needs a UV map
  that fills 0 to 1, or covers only the part of the picture to show. The key may contain `_`. The calendar page is
  `print_f0e3c4_calendar`, the photos on the corkboard are `print_ffffff_photo_0` to `print_ffffff_photo_5`.
- `glow_<hex>`: a part that gives light, flat ink with no shading, no night and no shadow, while the lamp is on.
  When the lamp is off it prints as an `ink_`. It casts no shadow. The lamp's inner shade and bulb use it.
- `screen_<hex>_<key>`: a screen that gives its own light. It shows the texture `Office.prints[<key>]` like a
  `print_`, but always lit: no shading, no night, no shadow, and the desk lamp changes nothing. The TV is
  `screen_ffffff_tv`.

`Office` replaces every material with `desk/office.gdshader`. That shader includes
`fight/poster.gdshaderinc`, so the result is flat ink, one darker shade tone, then black. It tints
everything to night, except in the desk lamp's pool (see "The lamp" below). Don't use textures unless the item
truly needs a printed picture (photos, the TV screen). Reuse the inks already in `office.blend`.

## Light

- The office is on render layer 2 (`Office.LAYER`). It has its own sun. That sun lights only layer 2.
- The gym sun leaves out layer 2. So the office walls do not shade the gym, and the gym sun does not
  light the office.
- Ink lines come from the gym's pass (`Arena.lines`), which covers the whole picture.

### The lamp

The desk lamp is the only light in the office besides the sun. Like the "lamp" pass of the old poster, it
lifts a pool of the desk out of the night, but the pool fades out softly instead of ending on a hard edge.

- In Blender, the empty `lamp_light` sits in the shade and points along its -Z. The shade hangs nearly
  straight down, so the pool is centred under it, a little towards the camera. `Office` puts a `SpotLight3D`
  there (layer 2 only, so it never lights the gym).
- The pool is a cone from `lamp_light`: 118 degrees wide (`Office.LAMP_CONE` is half of it). It is at full
  strength within about 43 degrees of the axis and out to 60% of `Office.LAMP_REACH` (2.2 m). From there it
  fades smoothly to nothing at the cone's edge and at the full reach. The shader works it out from the
  position. It covers most of the desk top and stops short of the side walls (2.45 m away). A desk lamp
  that floods a wall 2 m away reads as a floodlight, so keep the reach on the desk.
- Under the lamp, inks print in full colour, 1.2 times brighter (`LAMP` in the shader), with no night
  tint, and never black. Shape shading still gives
  the shade tone. Towards the edge of the pool they blend back to the night print, black included. Sun
  shadows fade out under the lamp the same way.
- The lamp's own cast shadows, and faces turned away from it, print the shade tone in the pool, never
  black.
- Outside the pool nothing changes: night tint, shade tone, black.
- No colour cast. The light's colour and energy do nothing. Only the cone, the reach and the fade matter.
- `Office.lamp_on` (default on) switches the light, the pool and the `glow_` parts. Off, the whole office
  prints at night. The game has no day and night yet, so nothing turns it off. `tests/office.tscn` shoots
  both.

For every later prop: look at it in both pictures, `office.png` and `office_lamp_off.png`. Most desk props
sit in the pool. The walls, the calendar and the corkboard do not. Anything outside the pool, or seen with the lamp off, must still read
at the night tint. Props in the pool throw shade-tone shadows, so keep important printed detail out of
those shadows.

## Clickable spots

- In Blender, add an empty named `spot_<key>` (a key of `Desk.OPENS`: `phone`, `training`, `money`,
  ...). Put it at the item.
- Parent the item's meshes to that empty. They become its click target. A mesh named `hit_<anything>`
  is a hidden click target only. The window uses one (`hit_gym`) to fill the hole.
- A second item that opens the same thing gets its own empty, `spot_<key>-<item>`. It is a spot of
  its own in `Desk.OPENS`, and lights up alone. The gloves use `spot_training-gloves`. Don't pick an item name that is
  a Godot import suffix (`-col`, `-rigid`, `-loop`, ...).
- `Office` gives every office mesh a collider on layer 2. Meshes with no spot (walls, the mullion) block
  the ray, so items behind them are not clicked by mistake.
- `Office.pick(cam, screen_point)` returns the spot, without `spot_`, or `""`.
- The blueprint and the window both open the gym. The blueprint has `spot_gym`, and the left
  pane of the window has `spot_gym-window`.

## The calendar

`WallCalendar` draws the page into a `SubViewport`
(`WallCalendar.page_viewport()`), and `Office.prints["calendar"]` is that picture. It draws once, not every
frame, so call `Office.refresh()` when the days change. The size of the
picture, `WallCalendar.SHEET`, has the same shape as the mesh `calendar_page`. The spot key is `calendar`.

## The corkboard

The photos show the team as it is now: `Game.head` on `photo_0` (top middle, the largest), then `Game.staff` in the
order they were hired on `photo_1` to `photo_5`. Anyone past that gets no photo. Each `photo_<n>` is an empty that
holds the paper, the picture and the pin, and `Office` hides the ones nobody needs. The pictures are
`assets/ui/staff_<id>.jpg`, and the UV map crops them to head and shoulders. `Office` gives them mipmaps, because the
imported files have none and small faces turn to noise. Call `Office.refresh()` when someone is hired or released.
The spot key is `team`.

The photos get their outline because `Office` gives them another material id than the cork (`id` in
`desk/office.gdshader`). The photo paper is a single flat sheet. Paper with thickness gets dashed ink lines along its edge.

## The phone

The spot key is `phone`. `Office.phone_ringing` (default off) says that somebody is calling. While it is on:

- The red light blinks: lit for the first half of every second. `phone_light` is a dark `ink_`. `Office` covers it with
  a flat lit red that ignores the night and the lamp, so a call shows with the lamp off too.
- The handset knocks in its cradle for 0.35 s, at once and then every 14 s (`Office.RING_GAP`). The origin of
  `phone_handset` is on its back edge, which is the hinge.

`Desk.refresh()` sets it when there are calls (fight offers and `Fighter.invite` look the same). With every
rattle `Office` emits `rang`, and `Desk` then plays the ring, so that they stay in step.

The keys and the display are flat patches just above the body, with no sides. Raised keys got more ink lines than
there are pixels.

## The clipboard

The sheet is the report on `Game.current()`: name, record, and bars for boxing, wrestling, cardio and chin. Fighters
have no photo, so the portrait is a silhouette, and the handwriting says nothing. With nobody signed it says
"NO FIGHTER", with empty bars and no handwriting. `FighterReport` draws it into a `SubViewport`, and the mesh
`clipboard_sheet` prints it as `print_f0e3c4_report`. Call `Office.refresh()` when the current fighter, his stats or his
record change. The spot key is `training`.

A `SubViewport` texture has no mipmaps, so small print on a sheet that lies flat turns to noise. `Office` therefore copies
the drawn report into an `ImageTexture` with mipmaps (`Office._print_sheets`), one drawn frame after `refresh()`. A new flat sheet goes into `Office._sheets`. The board
is 1.6 cm thick and the pen 1.8 cm wide, more than on the poster: thinner ones got dashed ink lines.

## The gloves and tape

The collection `gloves` is a pair of red boxing gloves lying on the desk, and two rolls of tape in place of the poster's
hand wraps. They open Train through `spot_training-gloves`. The
gloves lie with the fists and thumbs in view. Seen from behind, with the cuffs to the camera, they did not read as gloves.
Keep detail that is only a few pixels high flush with its surface: grooves and small bevels give the ink lines more edges
than there are pixels, and turn to noise.
The strap of each glove curves down into the mitt. A squared-off strap end has two folds, and prints as a double line.

## The TV and tapes

The screen shows a still picture with its PLAY tag drawn in, `assets/ui/tv_screen.jpg` (cropped from
`tools/art/desk_tv.png`), printed with mipmaps as `Office.prints["tv"]`. The game has no footage of opponents to play.
Everything in the collection `tv`, the three tapes included, opens the spot `scouting`. The grille slats, the bezel
and the tapes are thicker than on the poster, to keep their ink lines whole. The antenna's rods are
1.9 cm thick for the same reason: at 1.1 cm the ink lines swallowed them and they printed black.

## The blueprint

The sheet is a plan of the player's gym. `GymPlan` draws it, and the mesh `blueprint_sheet` prints it as
`print_2a62a8_blueprint`, the same way as the clipboard's report. Equipment he owns is solid and filled, equipment he
can still buy is dashed. The two old bags are always there. Each gym level after the first adds a room on the right, and
the level's name stands next to "THE GYM". Call `Office.refresh()` when an upgrade is bought. New equipment in
`data/upgrades.json` needs a place in `GymPlan.PLACES`. The spot key is `gym`.

It lies 4.5 cm further back than on the poster, or the clipboard's clip covers the title. The pencil is 1.8 cm thick,
like the clipboard's pen.

## The chair

A steel swivel chair to match the desk: frame in the desk's greens (`ink_74845f`, `ink_46543f`), seat and back in oxblood
vinyl (`ink_6a2a22`), black arm pads and casters (`ink_24221f`). The origin of every part is the foot of the column, so
one rotation about the vertical axis turns the chair. It has no spot and no idle motion.

The top of the back, 0.89 m high, ends just under the front edge of the desk top on screen, and the drawer pulls stay
in view. `tests/office.tscn` fails if any part of the chair rises above that edge. Moving the chair closer to the desk lifts
it on screen: at y = -0.70 it already covers the edge.

## The mug, the recovery kit and the cash tin

The mug (collection `mug`) is decoration. It has no spot, so it blocks clicks like a wall.

The recovery kit (`recovery`: pill bottle, tape roll, ice pack) opens the spot `recovery`. It does not change with the game.

The cash tin (`cash`) opens the spot `money`. Its bills follow `Game.cash`: `Office` shows `cash_bill_0` up to the count in
`Office.BILLS`, from an empty tin (nothing or in debt) to 12 bundles in two stacks. Call `Office.refresh()` when the cash
changes. Each bill holds its own piece of the paper band, flush with it, because raised bands drew dots of ink.

The tin stands 15 cm nearer the camera than on the poster and 3.5 cm further left, with a shorter lid. At the poster's place
the lid covered the TV screen from `OFFICE_CAM`. The lid leans back 40 degrees: a fold between two faces draws a dashed ink
line at about 30 degrees or less, and a whole one at 40.

## The window

The office and the gym are one 3D world, seen by one camera (`GymView.cam`). The window is a real hole
in the wall, and the gym is behind it. The gym floor stops at the back wall, so it does not show
through the office floor. Clip cameras (`GymView.SPOTS`) stand between the wall and the desk, so hide
the office while a clip is filmed.

## Making an item

1. Open `tools/art/office.blend`. Add a collection named after the item to the `office` scene. Model it
   in place, with materials named as above and a `spot_<key>` empty if it is clickable.
2. Export it with `tools/art/office_export.py` (pass `'ONLY': ['<item>']`). Save the .blend.
3. Run `godot --path . res://tests/office.tscn -- <folder>` and look at `<folder>/office.png` and
   `<folder>/office_lamp_off.png`. It uses
   `GymView.OFFICE_CAM`. If you add a spot, add a check for it to `tests/office.gd`.
