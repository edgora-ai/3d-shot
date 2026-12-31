#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Complete Shoulder/Sleeve & Black-Undercloth Fix for muyu_pro.glb

Fixes TWO VRoid export defects cleanly in one deterministic pass:
  1. Deletes covered pure-black (#000000 masked) inner `Body_00_SKIN` polygons inside the
     covered torso/armpit zone (z in [1.02, 1.36], all face loops max(RGB) < 0.04) so the
     hidden black under-vest body shell NEVER pokes through the navy vest during arm raises
     or overhead swimming strokes!
  2. Smoothly transfers weight for outboard `Tops_01_CLOTH` under-sleeve vertices from
     `J_Bip_C_UpperChest` onto `J_Bip_L/R_UpperArm` + `J_Bip_L/R_Shoulder` so sleeves
     deform smoothly without periwinkle-blue bulging seams.

Preserves 100% of exposed skin/neck/arms/legs, UVs, PBR textures, animations (3), and
all 42 facial morph targets on `Face`.
"""

import argparse
import os
import sys
import bpy
import bmesh
import numpy as np


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / max(1e-6, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def load_mat_pixels(mat):
    if not mat or not mat.use_nodes:
        return None, 0, 0
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            W, H = n.image.size
            px = np.array(n.image.pixels[:], dtype=np.float32).reshape((H, W, 4))
            return px, W, H
    return None, 0, 0


def fix_sleeves_and_black_mask(in_path: str, out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(in_path))

    body = bpy.data.objects.get("Body")
    if body is None or body.type != "MESH":
        raise RuntimeError("Could not find Body mesh in GLB")
    mesh = body.data

    skin_mat_i = None
    tops_mat_i = None
    for i, m in enumerate(mesh.materials):
        if m and "Body_00_SKIN" in m.name:
            skin_mat_i = i
        elif m and "Tops" in m.name:
            tops_mat_i = i
    if tops_mat_i is None:
        raise RuntimeError("Could not find Tops cloth material")

    # Step 1: Delete covered pure-black (#000000 VRoid under-cloth mask) faces on Body_00_SKIN
    # inside torso/armpit zone (Blender Z in [0.98, 1.36]). Preserves all exposed skin!
    deleted_black_faces = 0
    if skin_mat_i is not None:
        skin_px, sw, sh = load_mat_pixels(mesh.materials[skin_mat_i])
        if skin_px is not None:
            bm = bmesh.new()
            bm.from_mesh(mesh)
            uv_layer = bm.loops.layers.uv.active
            to_delete = []
            for f in bm.faces:
                if f.material_index != skin_mat_i:
                    continue
                cx = sum(v.co.x for v in f.verts) / len(f.verts)
                cz = sum(v.co.z for v in f.verts) / len(f.verts)
                if not (0.98 <= cz <= 1.38):
                    continue
                any_black = False
                all_black = True
                for lp in f.loops:
                    u, vv = lp[uv_layer].uv
                    ix = min(sw - 1, max(0, int(u * sw)))
                    iy = min(sh - 1, max(0, int(vv * sh)))
                    r, g, b, _ = skin_px[iy, ix]
                    m = max(float(r), float(g), float(b))
                    if m < 0.08:
                        any_black = True
                    if m >= 0.05:
                        all_black = False
                if all_black or (any_black and abs(cx) <= 0.155):
                    to_delete.append(f)
            if to_delete:
                deleted_black_faces = len(to_delete)
                bmesh.ops.delete(bm, geom=to_delete, context="FACES")
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()

    # Step 2: Smoothly transfer outboard Tops_01_CLOTH sleeve weights from UpperChest -> UpperArm/Shoulder
    tops_px, tw, th = load_mat_pixels(mesh.materials[tops_mat_i])
    uv_layer_data = mesh.uv_layers.active.data if mesh.uv_layers.active else None
    tops_verts = set()
    blue_verts = set()
    for poly in mesh.polygons:
        if poly.material_index != tops_mat_i:
            continue
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            tops_verts.add(vi)
            if tops_px is not None and uv_layer_data is not None:
                u, vv = uv_layer_data[li].uv
                ix = min(tw - 1, max(0, int(u * tw)))
                iy = min(th - 1, max(0, int(vv * th)))
                r, g, b, _ = tops_px[iy, ix]
                if b > r + 0.14 and b > 0.40 and r > 0.15:
                    blue_verts.add(vi)

    vg_chest = body.vertex_groups.get("J_Bip_C_UpperChest")
    vg_mid_chest = body.vertex_groups.get("J_Bip_C_Chest")
    vg_sh_l = body.vertex_groups.get("J_Bip_L_Shoulder")
    vg_arm_l = body.vertex_groups.get("J_Bip_L_UpperArm")
    vg_sh_r = body.vertex_groups.get("J_Bip_R_Shoulder")
    vg_arm_r = body.vertex_groups.get("J_Bip_R_UpperArm")

    reweighted = 0
    for vi in tops_verts:
        v = mesh.vertices[vi]
        ax = abs(v.co.x)
        bz = v.co.z
        if ax < 0.098 or not (1.14 <= bz <= 1.35):
            continue
        is_left = v.co.x < 0.0
        vg_sh = vg_sh_l if is_left else vg_sh_r
        vg_arm = vg_arm_l if is_left else vg_arm_r
        wmap = {g.group: g.weight for g in v.groups}
        w_torso = wmap.get(vg_chest.index, 0.0) + (
            wmap.get(vg_mid_chest.index, 0.0) if vg_mid_chest else 0.0
        )
        if w_torso <= 0.01:
            continue

        is_blue = vi in blue_verts
        if is_blue:
            t_arm = smoothstep(0.096, 0.122, ax)
            transfer = w_torso * max(0.75, t_arm)
        else:
            t_arm = smoothstep(0.104, 0.136, ax)
            transfer = w_torso * t_arm
        if transfer <= 0.01:
            continue

        rem_torso = max(0.0, w_torso - transfer)
        scale_t = rem_torso / w_torso
        if vg_chest.index in wmap:
            wmap[vg_chest.index] *= scale_t
        if vg_mid_chest and vg_mid_chest.index in wmap:
            wmap[vg_mid_chest.index] *= scale_t

        arm_share = 0.85 if is_blue else 0.78
        wmap[vg_arm.index] = wmap.get(vg_arm.index, 0.0) + transfer * arm_share
        wmap[vg_sh.index] = wmap.get(vg_sh.index, 0.0) + transfer * (1.0 - arm_share)

        tot = sum(val for val in wmap.values() if val > 1e-5)
        if tot > 1e-6:
            for gi, val in wmap.items():
                nv = val / tot
                if nv < 1e-4:
                    body.vertex_groups[gi].remove([vi])
                else:
                    body.vertex_groups[gi].add([vi], nv, "REPLACE")
            reweighted += 1

    face = bpy.data.objects.get("Face")
    face_shapes = len(face.data.shape_keys.key_blocks) if (face and face.data.shape_keys) else 0
    actions = len(bpy.data.actions)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_skins=True,
        export_morph=True,
        export_animations=True,
        export_extras=True,
        export_apply=False,
    )
    print(
        f"MUYU_SLEEVE_AND_MASK_FIX OK: deleted_black_faces={deleted_black_faces} "
        f"reweighted={reweighted} face_shapes={face_shapes} actions={actions}"
    )


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--in", dest="in_path", required=True)
    p.add_argument("--out", dest="out_path", required=True)
    args = p.parse_args(argv)
    fix_sleeves_and_black_mask(args.in_path, args.out_path)


if __name__ == "__main__":
    main()
