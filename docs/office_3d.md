# The 3D office

The office is being rebuilt as a real 3D scene, one item per thread. This file holds the rules every
item thread follows. The shell thread adds its pipeline sections here when it merges.

## Camera and framing

The old poster camera sat close over the desk and felt tight. The 3D office pulls back to show the
room: the whole desk, a strip of floor, both side walls and a big window onto the gym.

![Framing, with grey stand-ins for the room and the gym](office_3d_framing.png)

The picture is a blockout. The poster props are real, but the floor, side walls, chair, side-wall props
and the gym are rough stand-ins.

### Camera

| | Blender (Z up) | Godot (Y up) |
|-|----------------|--------------|
| Position | `(0, -2.2, 1.95)` | `(0, 1.95, 2.2)` |
| Looks at | `(0, 0.5, 1.05)` | `(0, 1.05, -0.5)` |
| Lens | 22 mm, 36 mm sensor | `fov = 49.4` (vertical), `keep_aspect = KEEP_HEIGHT` |

In Godot this is `GymView.OFFICE_CAM`. `GymView.WINDOW_CAM` stays on the old poster camera while the game
still shows the poster, so the gym keeps lining up with the painted window. The thread that switches the
game to the 3D office points `GymView.cam` at `OFFICE_CAM` and deletes `WINDOW_CAM`.

Why these values:

- 2.2 m back from the desk edge (it was 1.16 m) shows the room around the desk, so the shot no longer
  feels cramped.
- 1.95 m high looks down on the desk top, so the chair sits below the props instead of in front of them.
- 22 mm is wide enough to show both side walls, without the stretched corners of a wider lens.
- A fixed vertical FOV keeps the desk the same size on every screen. Wider screens show more side wall.

### The room

| Part | Size and place (Blender) |
|------|--------------------------|
| Side walls | x = -1.8 and x = 1.8, from the back wall to past the camera |
| Back wall | x -1.8 to 1.8, face at y = 0.98 (trim the old 6 m wall) |
| Window hole | x -1.3 to 1.3, z 1.10 to 2.15, one thin mullion at x = 0 |
| Floor | z = 0, whole room |
| Ceiling | z = 3.02, modelled but out of frame |

Nothing behind the camera is modelled. The room is 3.6 m wide so that the side walls show. At 4.4 m
or more they fall out of frame. The window fills most of the back wall because the wall props moved to
the side walls.

### What goes where

- Desk and desk props: where `desk()` in `tools/art/desk.py` puts them.
- Lamp: on the desk, in front of the glass.
- Calendar: left side wall, about y 0.0 to 0.6, z 1.3 to 2.0.
- Corkboard: right side wall, about y -0.2 to 0.75, z 1.3 to 1.95.
- Chair: empty office chair, pushed back from the desk and turned to the lower left, cut by the frame
  corner. It must never cover the desk top. It is not clickable. It gets its own item thread.

### Screen safe areas

The design frame is 1920x1080. The HUD covers the top 90 px (date and fight chips) and the bottom 120 px
(roster). Keep every clickable item and its tag between them. In this shot the top band is wall and
window frame, and the bottom band is floor and chair, so nothing is lost under the HUD.

### Camera movement

- Mouse parallax only. The camera turns up to about 2 degrees and slides up to about 3 cm toward the
  cursor, eased. Picking still casts from the live camera, and tags follow `Office.tag_at`, so clicks
  stay correct while it moves.
- No zoom when an item is clicked. Panels open over the shot as they do now. Each zoom would add a wait
  to every click and need a close-up camera per item.
- Turning to face a side wall is decided after the side-wall props are modelled, only if they are hard
  to read from this shot.
- The parallax is built by the thread that switches the game to the 3D office.

### The gym through the window

The window now shows about three times more gym than the poster did. When the gym is first seen
through `OFFICE_CAM`, check the edges and the far wall, and fill anything bare. The clip cameras
(`GymView.SPOTS`) do not change.
