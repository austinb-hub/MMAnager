# How the people are made

Everything in `assets/characters` comes out of these scripts, so any body, face, garment or move can be changed and rebuilt.

1. `mh.py` reads the MakeHuman base body and its shape targets. `sculpt.py` paints muscle on it as strokes.
2. `ao.py`, `dobake.py` and `foldtex.py` make the skin, hair and cloth textures.
3. `rigdef.py` is the 63-bone skeleton. `people.py` cuts the head, body, hair, shorts, gloves, clothes and shoes, and holds the face and body shapes (`FACES`, `EXPR`, `BODIES`).
4. `moves.py` has the hand-made poses. `motion.py` reads motion capture. `clips.py` turns both into the game's clips and keeps every limb on the right side of the mat.
5. `export.py` writes `fighter.glb`, `crew_m.glb`, `crew_f.glb` and `moves.json`.
6. `reach.py` works out how far apart two fighters must stand for each strike to touch. Put its numbers in `data/fight_moves.json`.

## Rebuild

Python 3.13 with numpy, scipy, scikit-image, opencv-python and bpy (Blender, only for `ao.py`), plus gcc.

    git clone https://github.com/makehumancommunity/makehuman
    git clone https://github.com/makehumancommunity/mpfb2
    export MAKEHUMAN=... MPFB=... CMU_MOCAP=...      # folders holding those, and the CMU BVH set
    python3 ao.py && python3 dobake.py && python3 foldtex.py && cp tex/{body,head}_[ndh].png tex/folds_n.png ../../assets/characters/
    python3 export.py

`python3 sheet2.py jab cross takedown_att+takedown_def` draws any clips as a strip in `sheet.jpg`.

## Sources

- Base body, shape targets, default rig weights and texture masks: MakeHuman and MPFB, released by their authors as CC0. Only those data files are used, none of their program code.
- Motion for the stance, punches, kicks and run: The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
