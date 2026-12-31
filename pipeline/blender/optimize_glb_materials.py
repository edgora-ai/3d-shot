#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Layer 2 Deterministic GLB Material Deduplicator & Bucket Merger (optimize_glb_materials.py)

Reduces draw-call bloat on solid-color rigged GLBs (e.g., mech_guard.glb 59 -> <=8 mats)
and multi-material architectural GLBs (coastal_cafe.glb 35 -> <=14, roadside_diner.glb 21 -> <=14)
while preserving armatures, skinning weights, animations, primary textured surfaces, and emissives.
"""

import argparse
import hashlib
import math
import os
import sys
import bpy
import numpy as np


def _mat_signature(mat):
    """Extract (is_tex, tex_hash, is_emissive, rgb, metallic, roughness, alpha) from Principled BSDF."""
    rgb = (0.5, 0.5, 0.5)
    metallic = 0.0
    roughness = 0.5
    alpha = 1.0
    is_emissive = False
    em_col = (0.0, 0.0, 0.0)
    tex_hash = None

    if mat and mat.use_nodes:
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                try:
                    w, h = n.image.size
                    # Fast deterministic fingerprint from size + sampled pixels
                    raw = np.array(n.image.pixels[:], dtype=np.float32)
                    sample = raw[:: max(1, len(raw) // 2048)].tobytes()
                    tex_hash = hashlib.md5(f"{w}x{h}".encode() + sample).hexdigest()[:16]
                except Exception:
                    tex_hash = n.image.name
                break
        for n in mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                bc = n.inputs.get("Base Color")
                if bc:
                    rgb = tuple(float(c) for c in bc.default_value[:3])
                mt = n.inputs.get("Metallic")
                if mt:
                    metallic = float(mt.default_value)
                rg = n.inputs.get("Roughness")
                if rg:
                    roughness = float(rg.default_value)
                al = n.inputs.get("Alpha")
                if al:
                    alpha = float(al.default_value)
                ec = n.inputs.get("Emission Color")
                es = n.inputs.get("Emission Strength")
                if ec and es and float(es.default_value) > 0.05:
                    em_col = tuple(float(c) for c in ec.default_value[:3])
                    if max(em_col) > 0.05:
                        is_emissive = True
                break
    return {
        "is_tex": tex_hash is not None,
        "tex_hash": tex_hash,
        "is_emissive": is_emissive,
        "em_col": em_col,
        "rgb": rgb,
        "metallic": metallic,
        "roughness": roughness,
        "alpha": alpha,
    }


def _color_dist(s1, s2):
    if s1["is_emissive"] != s2["is_emissive"]:
        return 100.0
    if (s1["alpha"] < 0.95) != (s2["alpha"] < 0.95):
        return 100.0
    c1 = s1["em_col"] if s1["is_emissive"] else s1["rgb"]
    c2 = s2["em_col"] if s2["is_emissive"] else s2["rgb"]
    dr = c1[0] - c2[0]
    dg = c1[1] - c2[1]
    db = c1[2] - c2[2]
    dm = (s1["metallic"] - s2["metallic"]) * 0.65
    drg = (s1["roughness"] - s2["roughness"]) * 0.35
    return math.sqrt(dr * dr + dg * dg + db * db + dm * dm + drg * drg)


def _tex_avg_rgb(mat):
    if mat and mat.use_nodes:
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                try:
                    raw = np.array(n.image.pixels[:], dtype=np.float32).reshape((-1, 4))
                    m = raw[:: max(1, len(raw) // 2048), :3].mean(axis=0)
                    return (float(m[0]), float(m[1]), float(m[2]))
                except Exception:
                    pass
    return (0.5, 0.5, 0.5)


def optimize_materials(in_path: str, out_path: str, max_mats: int = 8):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(in_path))

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    # Count polygon usage per material across all meshes
    poly_counts = {}
    all_mats = []
    for obj in meshes:
        for si, m in enumerate(obj.data.materials):
            if m is None:
                continue
            if m not in poly_counts:
                poly_counts[m] = 0
                all_mats.append(m)
        for p in obj.data.polygons:
            if p.material_index < len(obj.data.materials):
                m = obj.data.materials[p.material_index]
                if m:
                    poly_counts[m] = poly_counts.get(m, 0) + 1

    orig_count = len(all_mats)
    if orig_count <= max_mats:
        print(f"OPT_MATS SKIP: {os.path.basename(in_path)} already has {orig_count} <= {max_mats} mats")
        return

    sigs = {m: _mat_signature(m) for m in all_mats}
    # Pass 1: Deduplicate identical texture hashes (keep highest-poly representative)
    remap = {}
    by_tex = {}
    for m in sorted(all_mats, key=lambda x: -poly_counts.get(x, 0)):
        s = sigs[m]
        if s["is_tex"]:
            key = (s["tex_hash"], s["is_emissive"], s["alpha"] < 0.95)
            if key in by_tex:
                remap[m] = by_tex[key]
            else:
                by_tex[key] = m
                remap[m] = m
        else:
            remap[m] = m

    # Remaining unique representatives
    unique_mats = sorted(set(remap.values()), key=lambda x: -poly_counts.get(x, 0))
    # Pass 2: If still > max_mats, preserve top textured materials and greedily merge smallest/closest materials
    # Keep representatives sorted by face count; merge lowest-face materials into nearest compatible kept material
    if len(unique_mats) > max_mats:
        # First check: keep all emissives & glass up to budget, prioritize high-poly textured mats
        kept = []
        # Always protect distinct emissives (at most 2) and transparent/glass (at most 1)
        em_kept = [m for m in unique_mats if sigs[m]["is_emissive"]][:2]
        tr_kept = [m for m in unique_mats if sigs[m]["alpha"] < 0.95 and m not in em_kept][:1]
        kept.extend(em_kept)
        kept.extend(tr_kept)

        # Fill remaining slots up to max_mats:
        # For solid-only assets (no textures), use farthest-point / weighted greedy selection so all major color groups survive!
        tex_rest = [m for m in unique_mats if sigs[m]["is_tex"] and m not in kept]
        solid_rest = [m for m in unique_mats if not sigs[m]["is_tex"] and m not in kept]

        # Keep largest textured materials first (leave 2 slots for solid trim if solid_rest exists and budget permits)
        solid_reserve = min(len(solid_rest), 2 if tex_rest else max_mats)
        tex_budget = max(0, max_mats - len(kept) - solid_reserve)
        kept.extend(tex_rest[:tex_budget])

        # Fill remaining slots with farthest-point perceptual selection from solid_rest (weighted by face count)
        while len(kept) < max_mats and solid_rest:
            if not any(not sigs[k]["is_tex"] for k in kept):
                best = solid_rest[0]
            else:
                best = max(
                    solid_rest,
                    key=lambda cand: min(_color_dist(sigs[cand], sigs[k]) for k in kept)
                    * (1.0 + 0.15 * math.log1p(poly_counts.get(cand, 1))),
                )
            kept.append(best)
            solid_rest.remove(best)

        # If still room and leftover tex_rest, add them
        for m in tex_rest[tex_budget:]:
            if len(kept) >= max_mats:
                break
            kept.append(m)

        # Compute average RGB for textured mats so merged excess textured mats map cleanly to closest color/solid mat
        for m in unique_mats:
            if sigs[m]["is_tex"]:
                sigs[m]["rgb"] = _tex_avg_rgb(m)

        # Map every non-kept unique material to closest kept material
        kept_set = set(kept)
        for m in unique_mats:
            if m in kept_set:
                continue
            # Prefer matching solid->solid or tex->closest-color
            pool = [k for k in kept if sigs[k]["is_emissive"] == sigs[m]["is_emissive"] and (sigs[k]["alpha"] < 0.95) == (sigs[m]["alpha"] < 0.95)]
            if not pool:
                pool = kept
            # For excess low-poly textured mats, map to closest solid mat if available (avoids UV mismatch on different texture!)
            if sigs[m]["is_tex"]:
                solid_pool = [k for k in pool if not sigs[k]["is_tex"]]
                if solid_pool:
                    pool = solid_pool
            best_k = min(pool, key=lambda k: _color_dist(sigs[m], sigs[k]))
            remap[m] = best_k

        # Resolve transitive remaps
        for m in list(remap.keys()):
            cur = remap[m]
            while cur in remap and remap[cur] != cur:
                cur = remap[cur]
            remap[m] = cur

    # Rebuild each mesh's material slots cleanly & remap polygon material_index
    final_used = set()
    for obj in meshes:
        mesh = obj.data
        old_slots = list(mesh.materials)
        new_slots = []
        slot_map = {}
        for old_i, old_m in enumerate(old_slots):
            tgt_m = remap.get(old_m, old_m) if old_m else None
            if tgt_m is None:
                slot_map[old_i] = 0
                continue
            if tgt_m not in new_slots:
                new_slots.append(tgt_m)
                final_used.add(tgt_m)
            slot_map[old_i] = new_slots.index(tgt_m)
        for p in mesh.polygons:
            p.material_index = slot_map.get(p.material_index, 0)
        mesh.materials.clear()
        for nm in new_slots:
            mesh.materials.append(nm)
        mesh.update()

    # Purge unused materials so glTF exports ONLY the clean merged set
    for m in list(bpy.data.materials):
        if m not in final_used:
            bpy.data.materials.remove(m)

    # Preserve existing animations on NLA tracks if rigged
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    has_anims = bool(bpy.data.actions)
    if arm and has_anims:
        if arm.animation_data is None:
            arm.animation_data_create()
        if not arm.animation_data.nla_tracks:
            acts = list(bpy.data.actions)
            arm.animation_data.action = None
            for a in acts:
                trk = arm.animation_data.nla_tracks.new()
                trk.name = a.name
                trk.strips.new(a.name, int(round(a.frame_range[0])), a)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_skins=arm is not None,
        export_morph=True,
        export_animations=has_anims,
        export_animation_mode="NLA_TRACKS" if (arm and has_anims) else "ACTIONS",
        export_extras=True,
        export_apply=False,
    )
    print(f"OPT_MATS OK: {os.path.basename(out_path)} mats {orig_count} -> {len(final_used)} (anims={len(bpy.data.actions)})")


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--in", dest="in_path", required=True)
    p.add_argument("--out", dest="out_path", required=True)
    p.add_argument("--max-mats", type=int, default=8)
    args = p.parse_args(argv)
    optimize_materials(args.in_path, args.out_path, args.max_mats)


if __name__ == "__main__":
    main()
