# How the people are made

Everything in `assets/characters` comes out of these scripts, so any body, face, garment or move can be changed and rebuilt.

1. `mh.py` reads the MakeHuman base body and its shape targets. `sculpt.py` paints muscle on it as strokes.
2. `ao.py`, `dobake.py` and `foldtex.py` make the skin, hair and cloth textures.
   `muscle.py` then wraps the fighter's skin onto a sculpted athletic body (`athlete.npz`) and shapes belly and forearms, and legs, feet and shorts with `legs.py`, `gloves.py` gives him whole hands and builds the gloves round his fists, `arms.py` gives the coaches and the referee the same forearms and hands, `stand.py` straightens everyone's knees in the clips, `drape.py` sews T-shirts from a pattern, lets them hang on a man and a woman and writes `tees.npz`, `shirts.py` puts those into the models of the coaches and the referee, `brows.py` paints the brows and the softened relief that lights the face, `details.py` draws wrinkles, pores and brow hairs, and `cuts.py` sculpts every haircut and beard into `assets/hair`. All three read the head out of `fighter.glb` through `headtex.py`, so run them after `export.py`.
3. `rigdef.py` is the 63-bone skeleton. `people.py` cuts the head, body, hair, shorts, gloves, clothes and shoes, and holds the face and body shapes (`FACES`, `EXPR`, `BODIES`).
4. The moves:
   - `motion.py` reads motion capture onto our body. `fc.py` builds the stance, footwork, strikes and defence from it. `refs.py` does the referee, the walks and the celebrations.
   - `phys.py` is a jointed body with muscles, run in the MuJoCo physics engine. `react.py` hits it: every reaction and knockout is that body taking the blow. The table at the top says where each strike lands and how hard.
   - `pairs.py` puts two of those bodies on the mat together, so weight, grips and contact are worked out instead of drawn. `mat.py` holds the key poses for the takedown, the ground shots, the submissions, the escapes and the stand-ups.
   - `moves.py` has the few poses still made by hand. `full.py` puts the whole set together, and `clips.py` keeps every limb on the right side of the mat.
   - `solve.py` keeps every pose within what a body can do (`LIM`), and `calm` in `full.py` stops elbows, wrists and ankles flipping over. `joints.py` measures all of it.
5. `export.py` writes `fighter.glb`, `crew_m.glb`, `crew_f.glb`, `ref.glb` and `moves.json`. `python3 export.py fighter` does only one. `badge.py` letters the referee's shirt.
6. `reach.py` works out how far apart two fighters must stand for each strike to touch. Put its numbers in `data/fight_moves.json`.

To add a submission: write its key poses and grips in `mat.py` (`subs`) as `<name>_top`, `<name>_bottom` and both with `_esc`, a `<name>_up` in `full.py` (`done_with_him`), export, then add the name to `SUBMISSIONS` in `core/fight_sim.gd` and its two lines of commentary in `fight/fight.gd`.

## Rebuild

Python 3.13 with numpy, scipy, scikit-image, opencv-python, pillow, OpenEXR, mujoco and bpy (Blender, only for `ao.py`), plus gcc.

    git clone https://github.com/makehumancommunity/makehuman
    git clone https://github.com/makehumancommunity/mpfb2
    export MAKEHUMAN=... MPFB=... CMU_MOCAP=... ACCAD=...   # folders holding those, the CMU BVH set and the ACCAD BVH sets
    python3 ao.py && python3 dobake.py && python3 foldtex.py && cp tex/{body,head}_[ndh].png tex/folds_n.png ../../assets/characters/
    python3 export.py
    python3 muscle.py && python3 gloves.py && for m in crew_m crew_f ref; do python3 arms.py $m && python3 stand.py $m && python3 shirts.py $m; done && python3 stand.py fighter && python3 brows.py && python3 details.py && python3 cuts.py

New shirts: change `MAN` or `WOMAN` in `drape.py` (the measurements of the pattern) and run it, about three minutes. It needs the models as `stand.py` leaves them, before `shirts.py`, and the finished `fighter.glb`.

`python3 sheet2.py jab hit_cross takedown_att+takedown_def` draws any clips as a strip in `sheet.jpg`.

In the game, `godot --path . res://tests/fight_shots.tscn -- <folder> sub:armbar` films one moment of a fight.

## Sources

- Athletic body in `athlete.npz`, and its legs at the finest level in `athlete_legs.npz`: "Body Male - Realistic" by Dan Ulrich, from Blender Studio's Human Base Meshes 1.4.1 (https://download.blender.org/demo/asset-bundles/human-base-meshes/), CC0.
- The woman under the shirts of the women, `athlete_f.npz`: "Body Female - Realistic" from the same bundle, CC0. Only `drape.py` uses it.
- Base body, shape targets, default rig weights and texture masks: MakeHuman and MPFB, released by their authors as CC0. Only those data files are used, none of their program code.
- Motion for the stance, strikes, defence, footwork, walks and referee: Open Motion Data Project by ACCAD, The Ohio State University (https://accad.osu.edu/research/motion-lab/mocap-system-and-data), licensed under CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Retargeted to our body, trimmed, retimed and blended. Sets used: Male 1 and Male 2 BVH.
- Motion for the knee, the run and small idle movement: The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
