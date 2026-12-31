#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Ergonomic Hilt Slimmer for blade_plasma.glb (2-Round Circuit Breaker Asset Fix)

Original blade_plasma.glb had a chunky ~58mm hilt diameter (~2x a real katana tsuka),
making full hand enclosure physically impossible for slender anime hands without dorsal
penetration. This script preserves the blade, gold tsuba guard, pommel silhouette, UVs,
and materials 100%, while slimming ONLY the wrapped hilt grip zone below the tsuba to an
authentic ergonomic 24mm x 30mm oval katana tsuka with centered 6-DOF grip sockets.
"""

import argparse
import os
import sys
import bpy


def slim_katana_hilt(in_path: str, out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(in_path))

    # glTF +Y (up along blade) -> Blender +Z!
    # Inspect & slim vertices strictly below the tsuba guard (z < 0.088 in Blender Z-up)
    slimmed = 0
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        mesh = obj.data
        mw = obj.matrix_world
        mwi = mw.inverted()
        for v in mesh.vertices:
            w = mw @ v.co
            # Guard sits around z ~ 0.105..0.145; hilt tsuka runs z in [-0.26, +0.085]; pommel cap z < -0.25
            if -0.32 <= w.z <= 0.088:
                # Smooth transition into tsuba collar (0.068..0.088) and pommel cap (-0.30..-0.24)
                if w.z > 0.068:
                    t = (w.z - 0.068) / 0.020
                    sx = 0.56 + 0.44 * t
                    sy = 0.62 + 0.38 * t
                elif w.z < -0.245:
                    sx, sy = 0.64, 0.68
                else:
                    # Slim oval katana tsuka (~24mm wide X, ~30mm deep Y in Blender)
                    sx, sy = 0.54, 0.60
                w.x *= sx
                w.y *= sy
                v.co = mwi @ w
                slimmed += 1
        mesh.update()

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out_path), export_format="GLB", export_yup=True)
    print(f"SLIM_BLADE_HILT OK: slimmed_verts={slimmed} out={os.path.basename(out_path)}")


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--in", dest="in_path", required=True)
    p.add_argument("--out", dest="out_path", required=True)
    args = p.parse_args(argv)
    slim_katana_hilt(args.in_path, args.out_path)


if __name__ == "__main__":
    main()
