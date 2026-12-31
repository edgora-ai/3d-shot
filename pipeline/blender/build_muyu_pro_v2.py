#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Production Character Pipeline for muyu_pro.glb (V3 — AAA Weight Transfer)

Deterministic 5-stage character build from clean VRoid source:
  1. Builds a dense KD-Tree over untouched Body_00_SKIN vertex weights (upper body & legs)
     BEFORE removing hidden covered black-mask torso polygons, so every cloth vertex can
     inherit exact continuous anatomical bone weights from the underlying body surface.
  2. Cleans VRoid multi-shell armhole/sleeve geometry & texture:
     - Deletes 1,447 covered pure-black (#000000) inner Body_00_SKIN torso/armpit faces.
     - Deletes redundant detached dark inner sleeve linings (61 faces x2) and pitch-black
       armhole backwalls (36 faces x2) that caused cloth-on-cloth clipping & dark voids.
     - Repaints saturated royal/periwinkle-blue VRoid armhole AO pixels ONLY within the
       vest/sleeve UV islands (never touching collar or orange ribbon) to neutral navy/white.
     - Separates concentric rest shells cleanly (outer vest rim > tucked sleeve root;
       exposed white sleeve >= 7mm outside arm skin) AND transfers exact KD-Tree Body_00_SKIN
       weights uniformly across vest armhole, armhole bridge, white sleeve, and cuff so ALL
       overlapping layers deform in 1:1 lockstep (zero armpit pouch, zero deltoid poke,
       zero white-through-navy shards!).
  3. Pleated Skirt (`Bottoms_01_CLOTH`):
     - Transfers exact same-side Body_00_SKIN thigh/hip weights (smooth midline blend across
       |x| < 18mm, >= 97% same-side UpperLeg below hip joint z=0.86) and enforces >= 16mm
       radial clearance (>= 19mm anterior) from measured Body_00_SKIN thigh vertices so
       flexed thighs NEVER sawtooth-puncture the pleated hem!
  4. Authors & bakes a 100% periodic 48-frame (1.60s @ 30fps) cyclic `SwimBreaststroke`
     keyframe Action directly onto the Armature with progressive frog-draw timing, wide
     lateral whip-kick propulsion arc, generous gather palm clearance, and exact loop error 0.
  5. Evaluates the deformed mesh across Swim F1/F3/F4/F5/F6 inside Blender (`depsgraph`) to
     verify zero thigh-through-skirt and zero deltoid-through-sleeve clipping before export!
"""

import argparse
import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree


def smoothstep(e0: float, e1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - e0) / max(1e-6, e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def clampf(x: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, x))


def load_mat_pixels(mat):
    if not mat or not mat.use_nodes:
        return None, 0, 0
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            w, h = n.image.size
            px = np.array(n.image.pixels[:], dtype=np.float32).reshape((h, w, 4))
            return px, w, h
    return None, 0, 0


def _build_skin_kdtrees(body, skin_i: int):
    """Capture original untouched Body_00_SKIN vertex coordinates & bone weights before face cleanup."""
    mesh = body.data
    skin_vis = sorted({vi for p in mesh.polygons if p.material_index == skin_i for vi in p.vertices})

    # Upper-body skin (L and R separated so armpit/chest transfer stays crisp per side)
    up_l = []
    up_r = []
    leg_l = []
    leg_r = []
    arm_skin_l = []
    arm_skin_r = []
    thigh_skin_l = []
    thigh_skin_r = []

    for vi in skin_vis:
        v = mesh.vertices[vi]
        co = v.co.copy()
        wmap = {g.group: g.weight for g in v.groups if g.weight > 1e-5}
        if not wmap:
            continue
        if 1.05 <= co.z <= 1.42:
            if co.x <= 0.02:
                up_l.append((co, wmap))
            if co.x >= -0.02:
                up_r.append((co, wmap))
            if co.x < -0.115 and 1.18 <= co.z <= 1.34:
                arm_skin_l.append(co)
            elif co.x > 0.115 and 1.18 <= co.z <= 1.34:
                arm_skin_r.append(co)
        if 0.65 <= co.z <= 0.99:
            if co.x <= 0.015:
                leg_l.append((co, wmap))
            if co.x >= -0.015:
                leg_r.append((co, wmap))
            if co.x < -0.005 and 0.70 <= co.z <= 0.92:
                thigh_skin_l.append(co)
            elif co.x > 0.005 and 0.70 <= co.z <= 0.92:
                thigh_skin_r.append(co)

    def make_kd(entries):
        kd = KDTree(len(entries))
        for i, (co, _) in enumerate(entries):
            kd.insert(co, i)
        kd.balance()
        return kd, entries

    return (
        make_kd(up_l),
        make_kd(up_r),
        make_kd(leg_l),
        make_kd(leg_r),
        arm_skin_l,
        arm_skin_r,
        thigh_skin_l,
        thigh_skin_r,
    )


def _sample_kd_weights(kd_pair, pos: Vector, k: int = 10, sigma: float = 0.024) -> dict:
    kd, entries = kd_pair
    acc = {}
    inv_2s2 = 1.0 / (2.0 * sigma * sigma)
    for co, idx, dist in kd.find_n(pos, k):
        wt = math.exp(-dist * dist * inv_2s2) + 1e-6
        for gi, val in entries[idx][1].items():
            acc[gi] = acc.get(gi, 0.0) + val * wt
    tot = sum(acc.values())
    if tot <= 1e-8:
        return {}
    # Keep top 4 weights (glTF standard 4-bone skinning limit) and renormalize!
    top4 = sorted(acc.items(), key=lambda t: -t[1])[:4]
    tot4 = sum(v for _, v in top4)
    return {gi: v / tot4 for gi, v in top4 if v / tot4 > 1e-4}


def fix_body_topology_and_weights(body):
    mesh = body.data
    skin_i = None
    tops_i = None
    bot_i = None
    for i, m in enumerate(mesh.materials):
        if not m:
            continue
        if "Body_00_SKIN" in m.name:
            skin_i = i
        elif "Tops" in m.name:
            tops_i = i
        elif "Bottoms" in m.name:
            bot_i = i

    # ── Stage 1: Snapshot untouched Body_00_SKIN KD-Trees BEFORE deleting black inner faces ──
    (
        kd_up_l,
        kd_up_r,
        kd_leg_l,
        kd_leg_r,
        arm_skin_l,
        arm_skin_r,
        thigh_skin_l,
        thigh_skin_r,
    ) = _build_skin_kdtrees(body, skin_i)

    # ── Stage 2a: Clean Tops_01_CLOTH UV islands (vest v<0.635 & sleeves/armhole u<0.33/u>0.67, v>=0.635) ──
    # Eliminates glowing royal/periwinkle-blue VRoid AO seams while leaving collar & orange ribbon 100% untouched!
    if tops_i is not None and mesh.materials[tops_i] and mesh.materials[tops_i].use_nodes:
        for nd in mesh.materials[tops_i].node_tree.nodes:
            if nd.type == "TEX_IMAGE" and nd.image:
                img = nd.image
                w, h = img.size
                px = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
                uu = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]
                vv = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]

                # Vest UV band (v < 0.635): smooth continuous blue-chroma desaturation (ZERO hard threshold blotches!)
                vest_uv = vv < 0.635
                vest_rg = np.maximum(px[:, :, 0], px[:, :, 1])
                vest_excess = np.where(vest_uv, np.maximum(0.0, px[:, :, 2] - vest_rg - 0.040), 0.0)
                px[:, :, 2] = np.clip(px[:, :, 2] - vest_excess * 0.90, 0.0, 1.0)

                # Sleeve + armhole-bridge UV bands (u < 0.332 or u > 0.668, v >= 0.635):
                # Smoothly desaturate VRoid's periwinkle-blue shadow tint to crisp neutral cool-white/gray
                # (NEVER darken sleeve folds to navy — preserves pristine white shirt folds on Swim F1..F8 & Rifle!)
                slv_uv = (vv >= 0.635) & ((uu < 0.332) | (uu > 0.668))
                slv_rg = np.maximum(px[:, :, 0], px[:, :, 1])
                slv_excess = np.where(slv_uv, np.maximum(0.0, px[:, :, 2] - slv_rg - 0.028), 0.0)
                px[:, :, 2] = np.clip(px[:, :, 2] - slv_excess * 0.92, 0.0, 1.0)
                # Gently lift any deep blue-shadowed sleeve crease up into clean soft cool-white shirt shade
                slv_dark = slv_uv & (slv_excess > 0.05) & (slv_rg < 0.58)
                if np.any(slv_dark):
                    px[slv_dark, 0] = np.clip(px[slv_dark, 0] * 0.65 + 0.24, 0.0, 0.88)
                    px[slv_dark, 1] = np.clip(px[slv_dark, 1] * 0.65 + 0.245, 0.0, 0.89)
                    px[slv_dark, 2] = np.clip(px[slv_dark, 2] * 0.65 + 0.265, 0.0, 0.91)

                img.pixels.foreach_set(px.ravel())
                img.pack()
                break

    # ── Stage 2b: Delete black inner-body faces + redundant dark inner sleeve linings (61x2) & black armhole backwalls (36x2) ──
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.active
    to_delete = []
    deleted_black = 0
    deleted_armhole = 0

    if skin_i is not None:
        skin_px, sw, sh = load_mat_pixels(mesh.materials[skin_i])
        if skin_px is not None:
            for f in bm.faces:
                if f.material_index != skin_i:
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
                    mx = max(float(r), float(g), float(b))
                    if mx < 0.08:
                        any_black = True
                    if mx >= 0.05:
                        all_black = False
                if all_black or (any_black and abs(cx) <= 0.155):
                    to_delete.append(f)
                    deleted_black += 1
                elif 0.108 <= abs(cx) <= 0.240 and 1.19 <= cz <= 1.340:
                    # Covered deltoid/bicep skin strictly inside the short sleeve (leaves 1.8cm skin inside 0.258 cuff mouth!)
                    to_delete.append(f)
                    deleted_black += 1

    # Classify Tops_01_CLOTH connected components by exact topology
    vest_verts = set()
    sleeve_verts = set()
    bridge_verts = set()
    cuff_verts = set()

    if tops_i is not None:
        visited_t = set()
        for f in bm.faces:
            if f.material_index != tops_i or f in visited_t:
                continue
            comp = []
            st = [f]
            visited_t.add(f)
            while st:
                cur = st.pop()
                comp.append(cur)
                for e in cur.edges:
                    for nf in e.link_faces:
                        if nf.material_index == tops_i and nf not in visited_t:
                            visited_t.add(nf)
                            st.append(nf)
            nf_c = len(comp)
            xs = [v.co.x for cf in comp for v in cf.verts]
            min_ax = min(abs(x) for x in xs)
            max_ax = max(abs(x) for x in xs)
            # Delete detached dark inner sleeve linings (61 faces) & pitch-black armhole backwalls (36 faces)
            if (nf_c == 61 and min_ax > 0.15 and max_ax > 0.24) or (nf_c == 36 and 0.10 < min_ax < 0.13 and max_ax < 0.15):
                to_delete.extend(comp)
                deleted_armhole += nf_c
                continue
            if nf_c > 500:
                for cf in comp:
                    for v in cf.verts:
                        vest_verts.add(v)
            elif nf_c == 211 and max_ax > 0.24:
                for cf in comp:
                    for v in cf.verts:
                        sleeve_verts.add(v)
            elif nf_c == 72 and 0.10 < min_ax < 0.13 and max_ax < 0.15:
                # Delete lower under-armpit hanging faces (z < 1.255) that protruded below the short sleeve as a pouch;
                # keep only the tiny upper shoulder-cap seam bridge tucked strictly inside the dark vest!
                for cf in comp:
                    cf_z = sum(v.co.z for v in cf.verts) / len(cf.verts)
                    if cf_z < 1.255:
                        to_delete.append(cf)
                        deleted_armhole += 1
                    else:
                        for v in cf.verts:
                            bridge_verts.add(v)
            elif nf_c == 30 and min_ax > 0.23:
                for cf in comp:
                    for v in cf.verts:
                        cuff_verts.add(v)

    # ── Stage 2c: Clean concentric shell clearance in rest pose (preserved 1:1 after KD-Tree weight transfer!) ──
    # 1) Measure arm skin max radius at each x slice so white sleeve ALWAYS clears deltoid/bicep by >= 7.5mm!
    def max_arm_skin_r(x_val: float, is_left: bool) -> float:
        pts = arm_skin_l if is_left else arm_skin_r
        best = 0.036
        for p in pts:
            if abs(p.x - x_val) <= 0.022:
                r = math.hypot(p.y - (-0.005), p.z - 1.268)
                if r > best:
                    best = r
        return best

    for v in sleeve_verts | cuff_verts:
        ax = abs(v.co.x)
        is_left = v.co.x < 0.0
        dy = v.co.y - (-0.005)
        dz = v.co.z - 1.268
        r_cur = math.hypot(dy, dz)
        if r_cur < 1e-4:
            continue
        if ax >= 0.140:
            # Exposed white sleeve over bare deltoid/bicep: guarantee >= 10mm clearance outside skin!
            need_r = max_arm_skin_r(v.co.x, is_left) + 0.0105
            if r_cur < need_r:
                k = smoothstep(0.140, 0.162, ax)
                tgt_r = r_cur + (need_r - r_cur) * k
                sc = tgt_r / r_cur
                v.co.y = -0.005 + dy * sc
                v.co.z = 1.268 + dz * sc
        else:
            # Sleeve root tucked cleanly INSIDE the navy vest shoulder cap (-3.0mm inward) so ZERO white slivers clip through vest!
            k = smoothstep(0.145, 0.125, ax)
            sc = max(0.84, (r_cur - 0.0030 * k) / r_cur)
            v.co.y = -0.005 + dy * sc
            v.co.z = 1.268 + dz * sc

    # Gently offset navy vest armhole rim (+2.5mm outward) & tuck armhole bridge (-1.5mm behind vest rim)
    for v in vest_verts:
        ax = abs(v.co.x)
        if ax >= 0.112 and 1.14 <= v.co.z <= 1.35:
            k = smoothstep(0.112, 0.148, ax)
            dy = v.co.y - (-0.005)
            dz = v.co.z - 1.268
            r_cur = math.hypot(dy, dz)
            if r_cur > 1e-4:
                sc = (r_cur + 0.0028 * k) / r_cur
                v.co.y = -0.005 + dy * sc
                v.co.z = 1.268 + dz * sc
    for v in bridge_verts:
        dy = v.co.y - (-0.005)
        dz = v.co.z - 1.268
        r_cur = math.hypot(dy, dz)
        if r_cur > 1e-4:
            sc = max(0.80, (r_cur - 0.0055) / r_cur)
            v.co.y = -0.005 + dy * sc
            v.co.z = 1.268 + dz * sc

    if to_delete:
        bmesh.ops.delete(bm, geom=list(set(to_delete)), context="FACES")

    # ── Stage 3a: Pleated skirt measured thigh-clearance envelope (>= 16mm radial, >= 19mm anterior clearance!) ──
    def max_thigh_skin_r(x_val: float, z_val: float, y_val: float) -> float:
        pts = thigh_skin_l if x_val < 0.0 else thigh_skin_r
        th_cx = -0.077 if x_val < 0.0 else 0.077
        best = 0.068
        for p in pts:
            if abs(p.z - z_val) <= 0.032:
                # Match same anterior/posterior hemisphere so anterior skirt measures anterior thigh!
                if (y_val >= 0.0 and p.y >= -0.02) or (y_val < 0.0 and p.y <= 0.02):
                    r = math.hypot(p.x - th_cx, p.y - 0.002)
                    if r > best:
                        best = r
        return best

    if bot_i is not None:
        bot_v_seen = set()
        for f in bm.faces:
            if f.material_index != bot_i:
                continue
            for v in f.verts:
                if v in bot_v_seen:
                    continue
                bot_v_seen.add(v)
                if 0.70 <= v.co.z <= 0.94:
                    flare = smoothstep(0.94, 0.73, v.co.z)
                    v.co.x *= 1.0 + 0.14 * flare
                    v.co.y *= 1.0 + 0.16 * flare
                    if v.co.z <= 0.91:
                        th_cx = 0.077 if v.co.x >= 0.0 else -0.077
                        dx = v.co.x - th_cx
                        dy = v.co.y - 0.002
                        dist_th = math.hypot(dx, dy)
                        extra_ant = 0.005 if dy > 0.0 else 0.0
                        min_r = max_thigh_skin_r(v.co.x, v.co.z, v.co.y) + 0.016 + extra_ant
                        if 1e-4 < dist_th < min_r:
                            k_push = smoothstep(0.91, 0.85, v.co.z)
                            tgt_r = dist_th + (min_r - dist_th) * k_push
                            sc_r = tgt_r / dist_th
                            v.co.x = th_cx + dx * sc_r
                            v.co.y = 0.002 + dy * sc_r

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    # ── Stage 2d & 3b: EXACT KD-Tree Weight Transfer from Body_00_SKIN to Tops_01_CLOTH & Bottoms_01_CLOTH ──
    tops_verts = set()
    bot_verts = set()
    for poly in mesh.polygons:
        if poly.material_index == tops_i:
            for vi in poly.vertices:
                tops_verts.add(vi)
        elif poly.material_index == bot_i:
            for vi in poly.vertices:
                bot_verts.add(vi)

    reweighted_sleeve = 0
    for vi in tops_verts:
        v = mesh.vertices[vi]
        ax = abs(v.co.x)
        bz = v.co.z
        # Transfer exact continuous skin weights across entire shoulder/armhole/sleeve zone!
        if ax < 0.088 or not (1.10 <= bz <= 1.36):
            continue
        kd_pair = kd_up_l if v.co.x < 0.0 else kd_up_r
        w_skin = _sample_kd_weights(kd_pair, v.co, k=10, sigma=0.022)
        if not w_skin:
            continue
        # Smooth blend-in across x in [0.088, 0.112] so torso center keeps original crisp vest weights!
        blend = smoothstep(0.088, 0.112, ax)
        w_old = {g.group: g.weight for g in v.groups if g.weight > 1e-5}
        w_mix = {}
        for gi, val in w_old.items():
            w_mix[gi] = w_mix.get(gi, 0.0) + val * (1.0 - blend)
        for gi, val in w_skin.items():
            w_mix[gi] = w_mix.get(gi, 0.0) + val * blend
        top4 = sorted(w_mix.items(), key=lambda t: -t[1])[:4]
        tot4 = sum(val for _, val in top4)
        if tot4 <= 1e-6:
            continue
        for g in list(v.groups):
            body.vertex_groups[g.group].remove([vi])
        for gi, val in top4:
            if val / tot4 > 1e-4:
                body.vertex_groups[gi].add([vi], val / tot4, "REPLACE")
        reweighted_sleeve += 1

    vg_hips = body.vertex_groups.get("J_Bip_C_Hips")
    vg_leg_l = body.vertex_groups.get("J_Bip_L_UpperLeg")
    vg_leg_r = body.vertex_groups.get("J_Bip_R_UpperLeg")
    reweighted_skirt = 0
    if vg_hips and vg_leg_l and vg_leg_r:
        for vi in bot_verts:
            v = mesh.vertices[vi]
            bz = v.co.z
            if bz > 0.96:
                continue
            # Transfer exact same-side Body_00_SKIN thigh/hip weights (smooth blend across narrow |x|<18mm midline!)
            r_share = smoothstep(-0.018, 0.018, v.co.x)
            l_share = 1.0 - r_share
            w_out = {}
            if l_share > 1e-4:
                wl = _sample_kd_weights(kd_leg_l, v.co, k=8, sigma=0.026)
                for gi, val in wl.items():
                    w_out[gi] = w_out.get(gi, 0.0) + val * l_share
            if r_share > 1e-4:
                wr = _sample_kd_weights(kd_leg_r, v.co, k=8, sigma=0.026)
                for gi, val in wr.items():
                    w_out[gi] = w_out.get(gi, 0.0) + val * r_share

            # Below the hip joint (z <= 0.88), guarantee tight thigh lockstep (>= 97% UpperLeg) so flexed
            # thighs NEVER lag behind or sawtooth-clip the pleated skirt hem!
            if bz <= 0.89:
                lock = smoothstep(0.89, 0.84, bz)
                w_lock = {}
                if l_share > 1e-4:
                    w_lock[vg_leg_l.index] = 0.98 * l_share
                if r_share > 1e-4:
                    w_lock[vg_leg_r.index] = 0.98 * r_share
                w_lock[vg_hips.index] = 0.02
                w_mix = {}
                for gi, val in w_out.items():
                    w_mix[gi] = w_mix.get(gi, 0.0) + val * (1.0 - lock)
                for gi, val in w_lock.items():
                    w_mix[gi] = w_mix.get(gi, 0.0) + val * lock
                w_out = w_mix

            top4 = sorted(w_out.items(), key=lambda t: -t[1])[:4]
            tot4 = sum(val for _, val in top4)
            if tot4 <= 1e-6:
                continue
            for g in list(v.groups):
                body.vertex_groups[g.group].remove([vi])
            for gi, val in top4:
                if val / tot4 > 1e-4:
                    body.vertex_groups[gi].add([vi], val / tot4, "REPLACE")
            reweighted_skirt += 1

    return deleted_black, deleted_armhole, reweighted_sleeve, reweighted_skirt


# ─────────────────────────────────────────────────────────────────────────────
# Stage 4: Analytical 2-Bone IK + Cyclic 48-Frame Breaststroke Action Baker
# ─────────────────────────────────────────────────────────────────────────────

def _solve_2bone_arm_blender(
    arm_obj,
    is_right: bool,
    wrist_target_arm: Vector,
    pole_dir_arm: Vector,
    wrist_roll_rad: float = 0.0,
):
    """Exact 2-bone analytical IK in Blender Armature space (X=Right, +Y=Forward, +Z=Up)."""
    s = 1.0 if is_right else -1.0
    tag = "R" if is_right else "L"
    pb_u = arm_obj.pose.bones[f"J_Bip_{tag}_UpperArm"]
    pb_l = arm_obj.pose.bones[f"J_Bip_{tag}_LowerArm"]
    pb_h = arm_obj.pose.bones[f"J_Bip_{tag}_Hand"]

    bpy.context.view_layer.update()
    sh_pos = pb_u.matrix.translation.copy()
    l1 = (arm_obj.data.bones[f"J_Bip_{tag}_LowerArm"].head_local - arm_obj.data.bones[f"J_Bip_{tag}_UpperArm"].head_local).length
    l2 = (arm_obj.data.bones[f"J_Bip_{tag}_Hand"].head_local - arm_obj.data.bones[f"J_Bip_{tag}_LowerArm"].head_local).length

    to_t = wrist_target_arm - sh_pos
    dist = clampf(to_t.length, abs(l1 - l2) + 0.02, (l1 + l2) * 0.992)
    dir_t = to_t.normalized() if to_t.length > 1e-5 else Vector((s, 0.0, 0.0))

    pole_n = pole_dir_arm.normalized() if pole_dir_arm.length > 1e-5 else Vector((s, -0.3, -0.3)).normalized()
    bend_dir = pole_n - dir_t * pole_n.dot(dir_t)
    if bend_dir.length < 1e-4:
        bend_dir = Vector((0.0, 0.0, -1.0)) - dir_t * (-dir_t.z)
    bend_dir.normalize()

    cos_a = clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    elbow_pos = sh_pos + (dir_t * cos_a + bend_dir * sin_a) * l1
    wrist_pos = sh_pos + dir_t * dist

    u_want = (elbow_pos - sh_pos).normalized()
    f_want = (wrist_pos - elbow_pos).normalized()

    hinge = u_want.cross(f_want)
    if hinge.length < 1e-4:
        hinge = u_want.cross(bend_dir)
    if hinge.length < 1e-4:
        hinge = Vector((0.0, 0.0, 1.0))
    hinge.normalize()
    if hinge.dot(u_want.cross(bend_dir)) < 0.0:
        hinge = -hinge

    y_u = (hinge * s).normalized()
    x_u = (u_want * s).normalized()
    z_u = x_u.cross(y_u).normalized()
    y_u = z_u.cross(x_u).normalized()
    m_u_arm = Matrix((x_u, y_u, z_u)).transposed()

    y_f = (hinge * s).normalized()
    x_f = (f_want * s).normalized()
    z_f = x_f.cross(y_f).normalized()
    y_f = z_f.cross(x_f).normalized()
    m_f_arm = Matrix((x_f, y_f, z_f)).transposed()

    def set_pb_world_rot(pb, target_m3: Matrix):
        bpy.context.view_layer.update()
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        bpy.context.view_layer.update()
        base_m3 = pb.matrix.to_3x3().normalized()
        rel = base_m3.transposed() @ target_m3
        pb.rotation_quaternion = rel.to_quaternion().normalized()
        bpy.context.view_layer.update()

    set_pb_world_rot(pb_u, m_u_arm)
    set_pb_world_rot(pb_l, m_f_arm)

    pb_h.rotation_mode = "QUATERNION"
    pb_h.rotation_quaternion = Quaternion(Vector((1.0, 0.0, 0.0)), wrist_roll_rad * s)
    bpy.context.view_layer.update()
    return pb_h.matrix.translation.copy()


def _set_paddle_fingers(arm_obj, is_right: bool, cup: float = 0.14):
    """Key watertight closed swimmer's paddle hands (lateral Y-adduction eliminates VRM starfish gaps!)."""
    s = 1.0 if is_right else -1.0
    tag = "R" if is_right else "L"
    adduct_map = {"Index": -s * 0.18, "Middle": 0.0, "Ring": s * 0.16, "Little": s * 0.28}
    for grp, add_y in adduct_map.items():
        for seg in (1, 2, 3):
            pb = arm_obj.pose.bones.get(f"J_Bip_{tag}_{grp}{seg}")
            if not pb:
                continue
            pb.rotation_mode = "QUATERNION"
            rz = -s * cup * (1.0 if seg == 1 else (1.15 if seg == 2 else 0.85))
            ry = add_y if seg == 1 else 0.0
            pb.rotation_quaternion = Euler((0.0, ry, rz), "YXZ").to_quaternion()
    for seg, k in ((1, 0.72), (2, 0.38), (3, 0.25)):
        pb = arm_obj.pose.bones.get(f"J_Bip_{tag}_Thumb{seg}")
        if not pb:
            continue
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Euler((0.12 * k, -s * 0.94 * k, -s * 0.20 * k), "YXZ").to_quaternion()


def _pose_swim_frame(arm_obj, t: float):
    """Pose Armature at normalized periodic breaststroke cycle phase t in [0, 1]."""
    u = t % 1.0

    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    # ── 1. Torso & Head Breathing Undulation (Horizontal Prone -78 deg around +X) ──
    # Smooth rhythmic breathing rise on F3-F4 and smooth settle into F5-F6-F7-F8 (ZERO F5 head-dip hack!)
    breath = math.sin(clampf((u - 0.14) / 0.44, 0.0, 1.0) * math.pi) if (0.14 <= u <= 0.58) else 0.0
    hips_pitch = -1.36 + 0.07 * breath
    chest_pitch = 0.10 + 0.09 * breath
    head_pitch = 0.72 + 0.05 * breath

    pb_hips = arm_obj.pose.bones["J_Bip_C_Hips"]
    pb_hips.location = Vector((0.0, 0.016 * breath, 0.0))
    pb_hips.rotation_quaternion = Euler((hips_pitch, 0.0, 0.0), "YXZ").to_quaternion()

    for bn, px in (
        ("J_Bip_C_Spine", 0.04 + 0.04 * breath),
        ("J_Bip_C_Chest", 0.04 + 0.04 * breath),
        ("J_Bip_C_UpperChest", chest_pitch),
        ("J_Bip_C_Neck", 0.34 + 0.04 * breath),
        ("J_Bip_C_Head", head_pitch + 0.05),
    ):
        pb = arm_obj.pose.bones.get(bn)
        if pb:
            pb.rotation_quaternion = Euler((px, 0.0, 0.0), "YXZ").to_quaternion()

    # ── 2. Progressive Olympic Breaststroke Legs (heels 100% BELOW hip line on F4-F5, razor-flat glide toes on F1-F3/F7-F8!) ──
    if u < 0.28:
        draw = 0.0
        whip = 0.0
    elif u < 0.56:
        k = smoothstep(0.28, 0.56, u)
        draw = k
        whip = 0.16 * k
    elif u < 0.84:
        k = smoothstep(0.56, 0.84, u)
        draw = max(0.0, (1.0 - k) * (1.0 - 0.55 * k))
        whip = math.sin(k * math.pi) * 1.15 + 0.16 * (1.0 - k)
    else:
        draw = 0.0
        whip = 0.0

    glide_w = clampf(1.0 - max(draw, whip) * 1.4, 0.0, 1.0)
    flutter = math.sin(u * 2.0 * math.pi) * 0.03 * glide_w

    max_knee_deg = 0.0
    for is_r in (False, True):
        s = 1.0 if is_r else -1.0
        tag = "R" if is_r else "L"
        pb_ul = arm_obj.pose.bones[f"J_Bip_{tag}_UpperLeg"]
        pb_ll = arm_obj.pose.bones[f"J_Bip_{tag}_LowerLeg"]
        pb_ft = arm_obj.pose.bones[f"J_Bip_{tag}_Foot"]

        # Deep downward thigh flexion (0.92 rad = 53 deg) + wide lateral knee/heel abduction (0.52 rad) with controlled
        # external rotation (0.22 rad) keeps BOTH heels cleanly BELOW the hip/back line AND neatly separated (never bunched!)
        hip_flex = 0.90 * draw + 0.20 * whip + (flutter * s)
        hip_abd = s * (0.44 * draw + 0.46 * whip)
        hip_ext_rot = -s * (0.16 * draw + 0.16 * whip)
        pb_ul.rotation_quaternion = Euler((hip_flex, hip_ext_rot, hip_abd), "YXZ").to_quaternion()

        knee_flex = -(1.76 * draw + 0.36 * whip)  # ~101 deg deep frog-draw (heels stay strictly BELOW hip/back line!)
        max_knee_deg = max(max_knee_deg, math.degrees(abs(knee_flex)))
        pb_ll.rotation_quaternion = Euler((knee_flex, 0.0, 0.0), "YXZ").to_quaternion()

        # True flat plantarflexed streamline toes (-1.48 rad = -85 deg inline with shin!) on glide F1-F3/F7-F8;
        # anatomical downward dorsiflexion (+0.52 rad) + realistic 16 deg outward eversion on F4-F6 (symmetric downward on L & R!)
        kick_catch = clampf(draw * 0.92 + whip * 0.78, 0.0, 1.0)
        foot_pitch = -1.48 * (1.0 - kick_catch) + 0.52 * kick_catch
        foot_evert_y = -s * 0.26 * kick_catch
        foot_evert_z = s * 0.10 * kick_catch
        pb_ft.rotation_quaternion = Euler((foot_pitch, foot_evert_y, foot_evert_z), "YXZ").to_quaternion()

    # ── 3. Heart-Shaped Olympic Breaststroke Arms (authentic ~98 deg HIGH-ELBOW curved power pull on F4!) ──
    bpy.context.view_layer.update()
    sh_l_arm = arm_obj.pose.bones["J_Bip_L_UpperArm"].matrix.translation.copy()
    sh_r_arm = arm_obj.pose.bones["J_Bip_R_UpperArm"].matrix.translation.copy()
    ch_arm = arm_obj.pose.bones["J_Bip_C_UpperChest"].matrix.translation.copy()

    hands_pos = []
    for is_r in (False, True):
        s = 1.0 if is_r else -1.0
        sh_p = sh_r_arm if is_r else sh_l_arm

        p_glide = Vector((s * 0.105, sh_p.y + 0.39, sh_p.z - 0.04))
        p_wide  = Vector((s * 0.380, sh_p.y + 0.19, sh_p.z - 0.08))
        # High-elbow curved Olympic insweep pull (dist ~0.30m from shoulder -> forces ~96 deg crisp elbow bend with elevated elbows!)
        p_pull  = Vector((s * 0.215, ch_arm.y + 0.05, ch_arm.z - 0.20))
        p_tuck  = Vector((s * 0.130, ch_arm.y + 0.14, ch_arm.z - 0.14))
        p_shoot = Vector((s * 0.115, sh_p.y + 0.26, sh_p.z - 0.08))

        if u < 0.06:
            tgt = p_glide
            pole = Vector((s * 0.86, -0.35, -0.10))
            w_roll = 0.0
            flat_wrist = True
        elif u < 0.26:
            # Wide lateral catch (F2=14% opening, F3=29% peak wide catch transitioning into high-elbow insweep)
            k = smoothstep(0.06, 0.26, u)
            mid = math.sin(k * math.pi)
            tgt = p_glide.lerp(p_wide, k) + Vector((s * 0.03 * mid, 0.0, -0.02 * mid))
            pole = Vector((s * 0.96, -0.18, 0.34 * mid))
            w_roll = -0.28 * mid
            flat_wrist = False
        elif u < 0.45:
            # Authentic Olympic High-Elbow Curved Power Pull (F4=43% hits right at ~96 deg bent high-elbow insweep!)
            k = smoothstep(0.26, 0.45, u)
            mid = math.sin(k * math.pi)
            tgt = p_wide.lerp(p_pull, k) + Vector((s * 0.02 * mid, -0.02 * mid, -0.02 * mid))
            pole = Vector((s * 0.94, -0.12, 0.56))
            w_roll = -0.16 * (1.0 - k) + 0.16 * k
            flat_wrist = False
        elif u < 0.58:
            # Compact Under-Chest Gather (F5=57% right at peak gather with generous >=24cm wrist clearance!)
            k = smoothstep(0.45, 0.58, u)
            tgt = p_pull.lerp(p_tuck, k)
            pole = Vector((s * 0.92, -0.42, 0.08 * (1.0 - k) - 0.12 * k))
            w_roll = 0.20
            flat_wrist = False
        elif u < 0.80:
            # Central Forward Underwater Shoot (F6=71% dynamic mid-shoot completing into glide)
            k = smoothstep(0.58, 0.80, u)
            if k < 0.48:
                tgt = p_tuck.lerp(p_shoot, k / 0.48)
            else:
                tgt = p_shoot.lerp(p_glide, (k - 0.48) / 0.52)
            pole = Vector((s * 0.88, -0.40, -0.12))
            w_roll = 0.20 * (1.0 - k)
            flat_wrist = k > 0.85
        else:
            tgt = p_glide
            pole = Vector((s * 0.86, -0.35, -0.10))
            w_roll = 0.0
            flat_wrist = True

        pb_clav = arm_obj.pose.bones[f"J_Bip_{'R' if is_r else 'L'}_Shoulder"]
        protract = clampf((tgt.y - sh_p.y) * 0.35, -0.10, 0.16)
        pb_clav.rotation_mode = "QUATERNION"
        pb_clav.rotation_quaternion = Euler((0.0, s * protract, 0.0), "YXZ").to_quaternion()

        h_pos = _solve_2bone_arm_blender(arm_obj, is_r, tgt, pole, w_roll)
        # Keep glide hands razor-flat horizontal (zero slight upward wrist extension on F1/F7/F8!)
        if flat_wrist:
            pb_h = arm_obj.pose.bones[f"J_Bip_{'R' if is_r else 'L'}_Hand"]
            pb_h.rotation_quaternion = (pb_h.rotation_quaternion @ Euler((0.0, 0.0, -s * 0.14), "YXZ").to_quaternion()).normalized()
        hands_pos.append(h_pos)
        _set_paddle_fingers(arm_obj, is_r, cup=0.10 if flat_wrist else 0.14)

    bpy.context.view_layer.update()
    ft_l = arm_obj.pose.bones["J_Bip_L_Foot"].matrix.translation
    ft_r = arm_obj.pose.bones["J_Bip_R_Foot"].matrix.translation
    hips_z = arm_obj.pose.bones["J_Bip_C_Hips"].matrix.translation.z
    r_sh = arm_obj.pose.bones["J_Bip_R_UpperArm"].matrix.translation
    r_el = arm_obj.pose.bones["J_Bip_R_LowerArm"].matrix.translation
    r_wr = arm_obj.pose.bones["J_Bip_R_Hand"].matrix.translation
    v1 = (r_sh - r_el).normalized()
    v2 = (r_wr - r_el).normalized()
    elbow_deg = math.degrees(math.acos(clampf(v1.dot(v2), -1.0, 1.0)))
    heel_rel_z = max(ft_l.z, ft_r.z) - hips_z
    return (hands_pos[0] - hands_pos[1]).length, abs(ft_r.x - ft_l.x), max_knee_deg, elbow_deg, heel_rel_z


def verify_deformed_zero_clipping(body, arm_obj, act):
    """Evaluate deformed mesh on critical SwimBreaststroke frames and measure skin-vs-skirt & skin-vs-sleeve clearance."""
    mesh = body.data
    skin_i = [i for i, m in enumerate(mesh.materials) if m and "Body_00_SKIN" in m.name][0]
    bot_i = [i for i, m in enumerate(mesh.materials) if m and "Bottoms" in m.name][0]
    tops_i = [i for i, m in enumerate(mesh.materials) if m and "Tops" in m.name][0]

    # Identify rest thigh skin vertices (0.74 <= z <= 0.87) & rest upper-arm skin vertices (0.155 <= |x| <= 0.240)
    thigh_vis = []
    arm_vis = []
    for p in mesh.polygons:
        if p.material_index != skin_i:
            continue
        for vi in p.vertices:
            v = mesh.vertices[vi]
            if 0.74 <= v.co.z <= 0.87 and abs(v.co.x) > 0.015:
                thigh_vis.append(vi)
            elif 0.155 <= abs(v.co.x) <= 0.240 and 1.20 <= v.co.z <= 1.32:
                arm_vis.append(vi)
    thigh_vis = sorted(set(thigh_vis))
    arm_vis = sorted(set(arm_vis))
    skirt_vis = sorted({vi for p in mesh.polygons if p.material_index == bot_i for vi in p.vertices if mesh.vertices[vi].co.z <= 0.92})
    sleeve_vis = sorted({vi for p in mesh.polygons if p.material_index == tops_i for vi in p.vertices if abs(mesh.vertices[vi].co.x) >= 0.140})

    arm_obj.animation_data.action = act
    worst_thigh_poke = 0
    worst_arm_poke = 0
    for fr in (1, 15, 22, 28, 35):
        bpy.context.scene.frame_set(fr)
        deps = bpy.context.evaluated_depsgraph_get()
        ev_obj = body.evaluated_get(deps)
        ev_mesh = ev_obj.to_mesh()

        # Check thigh skin vs skirt radial distance from each leg's deformed bone axis
        for tag, sgn in (("R", 1.0), ("L", -1.0)):
            p_hip = arm_obj.pose.bones[f"J_Bip_{tag}_UpperLeg"].matrix.translation
            p_kn = arm_obj.pose.bones[f"J_Bip_{tag}_LowerLeg"].matrix.translation
            axis = (p_kn - p_hip).normalized()
            # Build skirt KDTree in evaluated space for this side
            sk_pts = [ev_mesh.vertices[vi].co.copy() for vi in skirt_vis if mesh.vertices[vi].co.x * sgn >= -0.01]
            kd_sk = KDTree(len(sk_pts))
            for idx, pt in enumerate(sk_pts):
                kd_sk.insert(pt, idx)
            kd_sk.balance()
            for vi in thigh_vis:
                if mesh.vertices[vi].co.x * sgn <= 0.0:
                    continue
                pt = ev_mesh.vertices[vi].co
                proj = p_hip + axis * (pt - p_hip).dot(axis)
                r_skin = (pt - proj).length
                # Nearest skirt vertex radial distance from same leg axis
                near_sk, _, d_sk = kd_sk.find(pt)
                proj_sk = p_hip + axis * (near_sk - p_hip).dot(axis)
                r_sk = (near_sk - proj_sk).length
                if d_sk < 0.05 and r_skin > r_sk - 0.002:
                    worst_thigh_poke += 1

        # Check upper-arm skin vs white sleeve radial distance from deformed arm axis
        for tag, sgn in (("R", 1.0), ("L", -1.0)):
            p_sh = arm_obj.pose.bones[f"J_Bip_{tag}_UpperArm"].matrix.translation
            p_el = arm_obj.pose.bones[f"J_Bip_{tag}_LowerArm"].matrix.translation
            axis = (p_el - p_sh).normalized()
            sl_pts = [ev_mesh.vertices[vi].co.copy() for vi in sleeve_vis if mesh.vertices[vi].co.x * sgn > 0.0]
            kd_sl = KDTree(len(sl_pts))
            for idx, pt in enumerate(sl_pts):
                kd_sl.insert(pt, idx)
            kd_sl.balance()
            for vi in arm_vis:
                if mesh.vertices[vi].co.x * sgn <= 0.0:
                    continue
                pt = ev_mesh.vertices[vi].co
                proj = p_sh + axis * (pt - p_sh).dot(axis)
                r_skin = (pt - proj).length
                near_sl, _, d_sl = kd_sl.find(pt)
                proj_sl = p_sh + axis * (near_sl - p_sh).dot(axis)
                r_sl = (near_sl - proj_sl).length
                if d_sl < 0.05 and r_skin > r_sl - 0.001:
                    worst_arm_poke += 1

        ev_obj.to_mesh_clear()

    return worst_thigh_poke, worst_arm_poke


def bake_swim_action(body, arm_obj, num_frames: int = 48):
    """Bake a 100% periodic cyclic 48-frame SwimBreaststroke action onto Armature."""
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    existing_actions = list(bpy.data.actions)

    if "SwimBreaststroke" in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions["SwimBreaststroke"])
    act = bpy.data.actions.new(name="SwimBreaststroke")
    arm_obj.animation_data.action = act

    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = num_frames + 1

    key_bones = [pb for pb in arm_obj.pose.bones if not pb.name.endswith("_end") and "Hair" not in pb.name and "Eye" not in pb.name]

    min_hand_sep = 999.0
    max_foot_spread = 0.0
    max_knee_bend = 0.0
    max_heel_rel_z = -999.0
    f4_elbow_deg = 180.0
    f5_heel_sep = 0.0
    f0_quats = {}
    prev_quats = {}
    f_end_err = 0.0

    for fi in range(num_frames + 1):
        frame = fi + 1
        t = 0.0 if fi == num_frames else (float(fi) / float(num_frames))
        scene.frame_set(frame)
        hand_sep, foot_sp, k_deg, el_deg, heel_rz = _pose_swim_frame(arm_obj, t)
        min_hand_sep = min(min_hand_sep, hand_sep)
        max_foot_spread = max(max_foot_spread, foot_sp)
        max_knee_bend = max(max_knee_bend, k_deg)
        max_heel_rel_z = max(max_heel_rel_z, heel_rz)
        if abs(t - 0.43) < 0.015:
            f4_elbow_deg = el_deg
        if abs(t - 0.57) < 0.015:
            f5_heel_sep = foot_sp

        for pb in key_bones:
            q = pb.rotation_quaternion.normalized()
            if pb.name in prev_quats and q.dot(prev_quats[pb.name]) < 0.0:
                q.negate()
            pb.rotation_quaternion = q
            prev_quats[pb.name] = q.copy()
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
            if pb.name == "J_Bip_C_Hips":
                pb.keyframe_insert(data_path="location", frame=frame)
            if fi == 0:
                f0_quats[pb.name] = q.copy()
            elif fi == num_frames:
                dot = min(1.0, abs(f0_quats[pb.name].dot(q)))
                err = 2.0 * math.acos(dot)
                f_end_err = max(f_end_err, err)

    if min_hand_sep < 0.16:
        raise RuntimeError(f"SWIM_BAKE INVARIANT FAIL: hands too close ({min_hand_sep:.3f}m < 0.16m)")
    if max_foot_spread < 0.42:
        raise RuntimeError(f"SWIM_BAKE INVARIANT FAIL: whip-kick spread too narrow ({max_foot_spread:.3f}m < 0.42m)")
    if max_knee_bend < 100.0:
        raise RuntimeError(f"SWIM_BAKE INVARIANT FAIL: frog-kick knee flexion too shallow ({max_knee_bend:.1f}deg < 100deg)")
    if f_end_err > 1e-3:
        raise RuntimeError(f"SWIM_BAKE INVARIANT FAIL: non-periodic loop end error ({f_end_err:.6f} rad)")

    thigh_poke, arm_poke = verify_deformed_zero_clipping(body, arm_obj, act)
    print(
        f"  SWIM_METRICS: f4_elbow={f4_elbow_deg:.1f}deg f5_heel_sep={f5_heel_sep:.3f}m max_heel_rel_z={max_heel_rel_z:+.3f}m"
    )
    return act, min_hand_sep, max_foot_spread, max_knee_bend, f_end_err, thigh_poke, arm_poke


def _set_grip_fingers(arm_obj, is_right: bool, curl: float = 0.86):
    """Natural tightly adducted martial katana / closed-fist fingers (wrapped thumb over curled phalanges)."""
    s = 1.0 if is_right else -1.0
    tag = "R" if is_right else "L"
    add_map = {"Index": -s * 0.14, "Middle": 0.0, "Ring": s * 0.14, "Little": s * 0.24}
    for grp, add_y in add_map.items():
        pinky_boost = 1.10 if grp == "Little" else 1.0
        for seg, mult in ((1, 1.04), (2, 1.38), (3, 1.00)):
            pb = arm_obj.pose.bones.get(f"J_Bip_{tag}_{grp}{seg}")
            if not pb:
                continue
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = Euler((0.0, add_y if seg == 1 else 0.0, -s * curl * mult * pinky_boost), "YXZ").to_quaternion()
    for seg, rx, ry, rz in ((1, 0.34, -s * 0.78, -s * 0.26), (2, 0.26, -s * 0.44, -s * 0.40), (3, 0.16, -s * 0.28, -s * 0.42)):
        pb = arm_obj.pose.bones.get(f"J_Bip_{tag}_Thumb{seg}")
        if not pb:
            continue
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Euler((rx * curl, ry * curl, rz * curl), "YXZ").to_quaternion()


def _orient_climb_palm_forward(arm_obj, is_right: bool):
    """Explicitly pronate J_Bip_{L|R}_Hand so the PALM presses FORWARD (+Y) onto the bark,
    DORSAL (back of hand, +col 1) faces BACKWARD (-Y) toward the camera, and THUMB points MEDIALLY INWARD (-s*X)!"""
    s = 1.0 if is_right else -1.0
    tag = "R" if is_right else "L"
    pb_l = arm_obj.pose.bones[f"J_Bip_{tag}_LowerArm"]
    pb_h = arm_obj.pose.bones[f"J_Bip_{tag}_Hand"]
    bpy.context.view_layer.update()
    # Distal fingers point UPWARD along bark (+Z, gently inclined inward along forearm direction)
    f_raw = (pb_h.matrix.translation - pb_l.matrix.translation).normalized()
    distal = (Vector((-s * 0.14, 0.18, 0.97)) * 0.72 + f_raw * 0.28).normalized()
    # Dorsal (back of hand, +col 1 of VRM hand bone!) faces BACKWARD (-Y) toward camera & slightly outward
    dorsal_want = Vector((s * 0.16, -0.97, 0.12)).normalized()
    # Bone +X = s * distal (right hand +X = distal fingers, left hand -X = distal fingers -> +X = -distal!)
    x_h = (distal * s).normalized()
    y_h = dorsal_want - x_h * dorsal_want.dot(x_h)
    y_h.normalize()
    z_h = x_h.cross(y_h).normalized()
    y_h = z_h.cross(x_h).normalized()
    target_m3 = Matrix((x_h, y_h, z_h)).transposed()

    pb_h.rotation_mode = "QUATERNION"
    pb_h.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
    bpy.context.view_layer.update()
    base_m3 = pb_h.matrix.to_3x3().normalized()
    rel = base_m3.transposed() @ target_m3
    pb_h.rotation_quaternion = rel.to_quaternion().normalized()
    bpy.context.view_layer.update()


def _set_climb_fingers(arm_obj, is_right: bool):
    """Natural pronated bark-gripping climbing hand: gently arched fingers + thumb tucked MEDIALLY inward against bark!"""
    s = 1.0 if is_right else -1.0
    tag = "R" if is_right else "L"
    adduct_map = {"Index": -s * 0.08, "Middle": 0.0, "Ring": s * 0.06, "Little": s * 0.14}
    for grp, add_y in adduct_map.items():
        for seg, mult in ((1, 0.34), (2, 0.56), (3, 0.44)):
            pb = arm_obj.pose.bones.get(f"J_Bip_{tag}_{grp}{seg}")
            if not pb:
                continue
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = Euler((0.0, add_y if seg == 1 else 0.0, -s * mult), "YXZ").to_quaternion()
    # Medial thumb tucked neatly forward/inward alongside index finger on bark
    for seg, rx, ry, rz in ((1, 0.18, -s * 0.62, -s * 0.22), (2, 0.14, -s * 0.30, -s * 0.28), (3, 0.08, -s * 0.18, -s * 0.24)):
        pb = arm_obj.pose.bones.get(f"J_Bip_{tag}_Thumb{seg}")
        if not pb:
            continue
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Euler((rx, ry, rz), "YXZ").to_quaternion()


def _aim_hand_blade_blender(arm_obj, desired_blade_dir_arm: Vector):
    """Explicitly orient J_Bip_R_Hand so its radial/thumb (-Z) axis points along desired_blade_dir_arm,
    WHILE enforcing the exact kenjutsu biomechanical wrist envelope (-0.08 <= f_want . blade <= +0.44,
    i.e. 64..95 deg forward-outward off the right forearm):
      - NEVER allows blade to fold back onto right elbow (dot < -0.08) -> eliminates strained reverse wrist & tsuba-forearm overlap!
      - NEVER allows rear tsuka/pommel to project back into right forearm (dot > +0.44) -> guarantees >= 18cm pommel clearance!
      - Preserves the desired lateral/vertical sweep quadrant cleanly when clamping!"""
    pb_l = arm_obj.pose.bones["J_Bip_R_LowerArm"]
    pb_h = arm_obj.pose.bones["J_Bip_R_Hand"]
    bpy.context.view_layer.update()
    f_want = (pb_h.matrix.translation - pb_l.matrix.translation).normalized()
    blade_n = desired_blade_dir_arm.normalized()
    dot_fb = f_want.dot(blade_n)
    lo_dot, hi_dot = -0.08, 0.44
    if dot_fb < lo_dot or dot_fb > hi_dot:
        perp = blade_n - f_want * dot_fb
        if perp.length < 0.25:
            # Near-collinear fallback preserving forward-hemisphere lateral sweep (+Y >= 0.05!)
            fallback = Vector((blade_n.x * 0.65 + (0.45 if blade_n.x >= 0.0 else -0.45), 0.92, blade_n.z * 0.55 + 0.15)).normalized()
            perp = fallback - f_want * f_want.dot(fallback)
            if perp.length < 0.12:
                perp = Vector((0.0, 0.0, 1.0)) - f_want * f_want.z
        perp.normalize()
        clamped = max(lo_dot, min(hi_dot, dot_fb))
        blade_n = (f_want * clamped + perp * math.sqrt(max(0.0, 1.0 - clamped * clamped))).normalized()
        if blade_n.y < -0.05:
            fwd_p = Vector((0.0, 1.0, 0.20)).normalized()
            fwd_p = fwd_p - f_want * f_want.dot(fwd_p)
            if fwd_p.length > 0.15:
                fwd_p.normalize()
                perp = (perp * 0.45 + fwd_p * 0.55).normalized()
                perp = (perp - f_want * f_want.dot(perp)).normalized()
                blade_n = (f_want * clamped + perp * math.sqrt(max(0.0, 1.0 - clamped * clamped))).normalized()
    z_h = -blade_n
    x_h = (f_want - z_h * f_want.dot(z_h)).normalized()
    y_h = z_h.cross(x_h).normalized()
    x_h = y_h.cross(z_h).normalized()
    target_m3 = Matrix((x_h, y_h, z_h)).transposed()

    pb_h.rotation_mode = "QUATERNION"
    pb_h.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
    bpy.context.view_layer.update()
    base_m3 = pb_h.matrix.to_3x3().normalized()
    rel = base_m3.transposed() @ target_m3
    pb_h.rotation_quaternion = rel.to_quaternion().normalized()
    bpy.context.view_layer.update()
    actual_b = -(pb_h.matrix.to_3x3().col[2]).normalized()
    return actual_b, f_want.dot(actual_b)


def _set_vrm_leg_euler(arm_obj, is_right: bool, hip_flex: float, hip_abd: float, hip_ext_rot: float, knee_flex: float, foot_pitch: float):
    """Set anatomically exact VRM leg Euler angles (same proven convention as SwimBreaststroke!).
    +hip_flex lifts thigh forward; -knee_flex bends knee backward; +foot_pitch dorsiflexes toes upward."""
    s = 1.0 if is_right else -1.0
    tag = "R" if is_right else "L"
    pb_ul = arm_obj.pose.bones[f"J_Bip_{tag}_UpperLeg"]
    pb_ll = arm_obj.pose.bones[f"J_Bip_{tag}_LowerLeg"]
    pb_ft = arm_obj.pose.bones[f"J_Bip_{tag}_Foot"]
    pb_ul.rotation_mode = "QUATERNION"
    pb_ll.rotation_mode = "QUATERNION"
    pb_ft.rotation_mode = "QUATERNION"
    pb_ul.rotation_quaternion = Euler((hip_flex, -s * hip_ext_rot, s * hip_abd), "YXZ").to_quaternion()
    pb_ll.rotation_quaternion = Euler((knee_flex, 0.0, 0.0), "YXZ").to_quaternion()
    pb_ft.rotation_quaternion = Euler((foot_pitch, 0.0, 0.0), "YXZ").to_quaternion()


def _pose_climb_frame(arm_obj, t: float):
    """Pose Armature at normalized periodic tree/wall climbing cycle phase t in [0, 1].
    Hugs vertical bark cylinder closely (+Y=+0.28m) with mathematically mirror-symmetric wide alternating
    L/R upward reaches (100% clear of head/hair), tucked downward elbows (zero sleeve flare), cupped bark hands,
    and BOTH boots planted squarely on bark!
    """
    u = t % 1.0
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    ph = u * 2.0 * math.pi
    s_alt = math.sin(ph)
    c_alt = math.cos(ph)
    bob = 0.020 * math.sin(ph * 2.0)

    # Hug torso neatly near trunk (local -Z = +Y forward onto bark, local +Y = +Z vertical bob!)
    pb_hips = arm_obj.pose.bones["J_Bip_C_Hips"]
    pb_hips.location = Vector((0.012 * s_alt, -0.04 + bob, -0.05))
    pb_hips.rotation_quaternion = Euler((-0.05, 0.06 * s_alt, 0.025 * s_alt), "YXZ").to_quaternion()

    for bn, rx, ry, rz in (
        ("J_Bip_C_Spine", 0.04, -0.03 * s_alt, -0.012 * s_alt),
        ("J_Bip_C_Chest", 0.05, -0.03 * s_alt, -0.012 * s_alt),
        ("J_Bip_C_UpperChest", 0.04, -0.03 * s_alt, -0.012 * s_alt),
        ("J_Bip_C_Neck", 0.11, 0.02 * s_alt, 0.0),
        ("J_Bip_C_Head", 0.18, 0.03 * s_alt, 0.0),
    ):
        pb = arm_obj.pose.bones.get(bn)
        if pb:
            pb.rotation_quaternion = Euler((rx, ry, rz), "YXZ").to_quaternion()

    bpy.context.view_layer.update()
    sh_z_mid = 0.5 * (arm_obj.pose.bones["J_Bip_L_UpperArm"].matrix.translation.z + arm_obj.pose.bones["J_Bip_R_UpperArm"].matrix.translation.z)

    # Wide, mathematically mirror-symmetric alternating handholds on bark cylinder (X=+-0.215 clears hair 100%, max Z~1.64m!)
    l_lift = max(0.0, c_alt) * 0.032
    r_lift = max(0.0, -c_alt) * 0.032
    tgt_l = Vector((-0.215, 0.275 - l_lift, sh_z_mid + 0.13 + 0.125 * s_alt))
    tgt_r = Vector(( 0.215, 0.275 - r_lift, sh_z_mid + 0.13 - 0.125 * s_alt))
    # Downward-outward athletic climbing elbow poles + explicit pronated palm-forward hand orientation onto bark!
    _solve_2bone_arm_blender(arm_obj, False, tgt_l, Vector((-0.56, -0.26, -0.78)), wrist_roll_rad=0.0)
    _solve_2bone_arm_blender(arm_obj, True,  tgt_r, Vector(( 0.56, -0.26, -0.78)), wrist_roll_rad=0.0)
    _orient_climb_palm_forward(arm_obj, False)
    _orient_climb_palm_forward(arm_obj, True)
    _set_climb_fingers(arm_obj, False)
    _set_climb_fingers(arm_obj, True)

    # Contralateral athletic footwork with natural climbing knee turnout (abduction around trunk!)
    l_drive = 0.5 - 0.5 * s_alt
    r_drive = 0.5 + 0.5 * s_alt
    _set_vrm_leg_euler(
        arm_obj, False,
        hip_flex=0.56 + 0.40 * l_drive,
        hip_abd=0.22 + 0.14 * l_drive,
        hip_ext_rot=0.18 + 0.14 * l_drive,
        knee_flex=-(0.70 + 0.58 * l_drive),
        foot_pitch=0.26 + 0.20 * l_drive,
    )
    _set_vrm_leg_euler(
        arm_obj, True,
        hip_flex=0.56 + 0.40 * r_drive,
        hip_abd=0.22 + 0.14 * r_drive,
        hip_ext_rot=0.18 + 0.14 * r_drive,
        knee_flex=-(0.70 + 0.58 * r_drive),
        foot_pitch=0.26 + 0.20 * r_drive,
    )
    bpy.context.view_layer.update()


def bake_climb_action(body, arm_obj, num_frames: int = 36):
    """Bake a 100% periodic 36-frame ClimbLoop action onto Armature."""
    if "ClimbLoop" in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions["ClimbLoop"])
    act = bpy.data.actions.new(name="ClimbLoop")
    arm_obj.animation_data.action = act
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = num_frames + 1

    key_bones = [pb for pb in arm_obj.pose.bones if not pb.name.endswith("_end") and "Hair" not in pb.name and "Eye" not in pb.name]
    f0_quats, prev_quats = {}, {}
    f_end_err = 0.0

    for fi in range(num_frames + 1):
        frame = fi + 1
        t = 0.0 if fi == num_frames else (float(fi) / float(num_frames))
        scene.frame_set(frame)
        _pose_climb_frame(arm_obj, t)
        for pb in key_bones:
            q = pb.rotation_quaternion.normalized()
            if pb.name in prev_quats and q.dot(prev_quats[pb.name]) < 0.0:
                q.negate()
            pb.rotation_quaternion = q
            prev_quats[pb.name] = q.copy()
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
            if pb.name == "J_Bip_C_Hips":
                pb.keyframe_insert(data_path="location", frame=frame)
            if fi == 0:
                f0_quats[pb.name] = q.copy()
            elif fi == num_frames:
                err = 2.0 * math.acos(min(1.0, abs(f0_quats[pb.name].dot(q))))
                f_end_err = max(f_end_err, err)

    if f_end_err > 1e-3:
        raise RuntimeError(f"CLIMB_BAKE INVARIANT FAIL: non-periodic loop end error ({f_end_err:.6f} rad)")
    return act, f_end_err


def _pose_slash_combo_frame(arm_obj, t: float, rest_sole_z: float):
    """3-Hit True Cross-Body Kenjutsu SlashCombo (48 frames = 1.60s) — Circuit-Breaker V10:
    1. True full cross-body 3-hit choreography spanning BOTH hemispheres (Character +X Right <-> -X Left):
       - Beat 1 (F1->F2->F3): High-Right Overhead Hasso Chamber -> Forward Diagonal Cleave -> FULL Cross-Body Low-Left Follow-Through!
       - Beat 2 (F4->F5->F6): Coiled Low-Left Chamber -> Explosive Center Horizontal Sweep -> Wide Right-Flank Horizontal Follow-Through!
       - Beat 3 (F7->F8): High Overhead Rising Windup -> Deepest Committed Cross-Body Low-Left Samurai Finisher (Zanshin)!
    2. Dynamic 75-115 deg bent-elbow martial left off-arm (chest guard on windup <-> back-hip counterbalance on cleave; ZERO stiff A-pose!).
    3. Committed athletic forward torso lean (chest_pitch -0.36..-0.66) + natural head follow-through + wide braced footing (<= 2mm dual-boot grounding!).
    4. Exact kenjutsu wrist envelope (-0.08 <= f_want.blade <= +0.44) -> ZERO reverse-wrist tsuba overlap & ZERO forearm-tsuka clipping!
    """
    u = clampf(t, 0.0, 1.0)
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    # Keyframed 8-beat spline (evaluated at 0.00, 0.14, 0.28, 0.42, 0.56, 0.70, 0.84, 0.96..1.00)
    # Each key: (u_k, hip_yaw, chest_yaw, chest_pitch, lunge, r_tgt, r_pole, blade_dir, l_rel_sh, l_pole)
    # l_rel_sh is anchored directly to LIVE left shoulder (len 0.29..0.33m -> guarantees dynamic 85..112 deg elbow bend!)
    keys = [
        # F1 (0%): High-Right Hasso Overhead Chamber — katana soaring HIGH UP-RIGHT, crisp ~90 deg left chest-guard fist!
        (0.00, -0.58, -0.78, -0.34, 0.72,
         Vector(( 0.38,  0.22, 1.58)), Vector(( 0.84,  0.22, -0.50)), Vector(( 0.48,  0.28,  0.83)),
         Vector((-0.06,  0.20, -0.22)), Vector((-0.72, -0.45, -0.52))),
        # F2 (14%): Explosive Overhead Forward-Diagonal Cleave Apex — deep forward drive, blade cutting diagonally center-left-forward!
        (0.14,  0.04,  0.16, -0.52, 0.90,
         Vector(( 0.14,  0.44, 1.24)), Vector(( 0.80, -0.34, -0.49)), Vector((-0.68,  0.60, -0.42)),
         Vector((-0.18,  0.05, -0.24)), Vector((-0.62, -0.68, -0.38))),
        # F3 (29%): FULL Cross-Body Low-Left Follow-Through (VIEWER'S RIGHT!) — hand crosses centerline to X=-0.28, blade sweeps OUT-LEFT!
        (0.28,  0.74,  1.06, -0.54, 0.95,
         Vector((-0.28,  0.42, 0.94)), Vector(( 0.44,  0.52, -0.73)), Vector((-0.80,  0.56, -0.22)),
         Vector((-0.16, -0.18, -0.20)), Vector((-0.36, -0.88, -0.30))),
        # F4 (43%): Coiled Low-Left Reverse Horizontal Chamber (VIEWER'S RIGHT!) — coiled low at left hip ready to whip across!
        (0.42,  0.80,  1.10, -0.46, 0.86,
         Vector((-0.26,  0.40, 1.04)), Vector(( 0.42,  0.48, -0.77)), Vector((-0.78,  0.56,  0.28)),
         Vector((-0.15, -0.20, -0.19)), Vector((-0.34, -0.90, -0.26))),
        # F5 (57%): Explosive Center Horizontal Sweep (Left -> Right) — blade slicing dead-horizontal forward across center!
        (0.56, -0.28, -0.42, -0.50, 0.92,
         Vector(( 0.24,  0.46, 1.12)), Vector(( 0.68, -0.56, -0.47)), Vector(( 0.44,  0.88,  0.16)),
         Vector((-0.14,  0.14, -0.24)), Vector((-0.72, -0.48, -0.50))),
        # F6 (71%): Wide Right-Flank Horizontal Follow-Through — arm sweeps back-right, blade extends HORIZONTALLY FORWARD-RIGHT!
        (0.70, -0.76, -1.04, -0.42, 0.86,
         Vector(( 0.46,  0.00, 1.14)), Vector(( 0.56, -0.72, -0.40)), Vector(( 0.26,  0.93,  0.24)),
         Vector((-0.05,  0.22, -0.21)), Vector((-0.78, -0.30, -0.55))),
        # F7 (86%): High Overhead Rising Spin-Windup — blade soaring diagonally high overhead-right ready for Finisher (100% in frame!)
        (0.84, -0.48, -0.66, -0.34, 0.84,
         Vector(( 0.32,  0.30, 1.48)), Vector(( 0.82,  0.34, -0.46)), Vector((-0.44,  0.48,  0.76)),
         Vector((-0.10,  0.22, -0.19)), Vector((-0.78, -0.32, -0.54))),
        # F8 (100%): Deepest Committed Cross-Body Zanshin Finisher (VIEWER'S RIGHT!) — max lunge, max forward lean, bold low-left cleave!
        (0.96,  0.82,  1.16, -0.62, 1.00,
         Vector((-0.28,  0.44, 0.88)), Vector(( 0.40,  0.54, -0.74)), Vector((-0.76,  0.58, -0.29)),
         Vector((-0.16, -0.20, -0.19)), Vector((-0.36, -0.88, -0.30))),
    ]
    # Piecewise smoothstep interpolation across key intervals
    if u >= keys[-1][0]:
        k0 = k1 = keys[-1]
        alpha = 0.0
    else:
        idx = 0
        for ki in range(len(keys) - 1):
            if u <= keys[ki + 1][0]:
                idx = ki
                break
        k0, k1 = keys[idx], keys[idx + 1]
        alpha = smoothstep(k0[0], k1[0], u)

    hip_yaw     = k0[1] + (k1[1] - k0[1]) * alpha
    chest_yaw   = k0[2] + (k1[2] - k0[2]) * alpha
    chest_pitch = k0[3] + (k1[3] - k0[3]) * alpha
    lunge       = k0[4] + (k1[4] - k0[4]) * alpha
    r_tgt       = k0[5].lerp(k1[5], alpha)
    r_pole      = k0[6].lerp(k1[6], alpha).normalized()
    blade_dir   = k0[7].lerp(k1[7], alpha).normalized()
    l_tgt       = k0[8].lerp(k1[8], alpha)
    l_pole      = k0[9].lerp(k1[9], alpha).normalized()

    # 1. Committed athletic spine & wide braced warrior lunge legs (front L deep knee bend, rear R braced wide — ZERO tightrope!)
    pb_hips = arm_obj.pose.bones["J_Bip_C_Hips"]
    hips_b2a = pb_hips.bone.matrix_local.to_3x3().normalized()
    pb_hips.location = hips_b2a.transposed() @ Vector((0.0, 0.14 * lunge, 0.0))
    pb_hips.rotation_quaternion = Euler((chest_pitch * 0.30, hip_yaw, 0.0), "YXZ").to_quaternion()

    # Distribute forward combat lean strongly through Spine/Chest; let Neck/Head track ~55% toward target (natural gaze, NOT rigid vertical!)
    for bn, rx, ry in (
        ("J_Bip_C_Spine",      chest_pitch * 0.34, (chest_yaw - hip_yaw) * 0.34),
        ("J_Bip_C_Chest",      chest_pitch * 0.38, (chest_yaw - hip_yaw) * 0.36),
        ("J_Bip_C_UpperChest", chest_pitch * 0.36, (chest_yaw - hip_yaw) * 0.30),
        ("J_Bip_C_Neck",      -chest_pitch * 0.30, -chest_yaw * 0.24),
        ("J_Bip_C_Head",      -chest_pitch * 0.34, -chest_yaw * 0.32),
    ):
        pb = arm_obj.pose.bones.get(bn)
        if pb:
            pb.rotation_quaternion = Euler((rx, ry, 0.0), "YXZ").to_quaternion()

    # Wide, rock-solid samurai lunge (hip_abd >= 0.24 guarantees generous lateral stance width on ALL 8 frames!)
    l_hip = 0.68 + 0.22 * lunge
    l_kn  = -(1.00 + 0.28 * lunge)
    r_hip = -(0.20 + 0.16 * lunge)
    r_kn  = -(0.26 + 0.16 * lunge)
    _set_vrm_leg_euler(arm_obj, False, hip_flex=l_hip, hip_abd=0.25 + 0.04 * lunge, hip_ext_rot=0.16, knee_flex=l_kn, foot_pitch=-(l_hip + l_kn) * 0.92)
    _set_vrm_leg_euler(arm_obj, True,  hip_flex=r_hip, hip_abd=0.28 + 0.04 * lunge, hip_ext_rot=0.24, knee_flex=r_kn, foot_pitch=-(r_hip + r_kn) * 0.85)
    bpy.context.view_layer.update()

    # 2. Exact dual-leg solver matching R foot height to L foot height (<= 2mm!) + exact Armature-space hip grounding solve!
    l_kn_adj = l_kn
    r_kn_adj = r_kn
    for _ in range(12):
        ft_l_z = arm_obj.pose.bones["J_Bip_L_Foot"].matrix.translation.z
        ft_r_z = arm_obj.pose.bones["J_Bip_R_Foot"].matrix.translation.z
        err_lr = ft_r_z - ft_l_z
        if abs(err_lr) <= 0.002:
            break
        if err_lr > 0.0 and r_kn_adj >= -0.08:
            l_kn_adj = clampf(l_kn_adj - err_lr * 2.2, -1.55, -0.45)
            _set_vrm_leg_euler(arm_obj, False, hip_flex=l_hip, hip_abd=0.25 + 0.04 * lunge, hip_ext_rot=0.16, knee_flex=l_kn_adj, foot_pitch=-(l_hip + l_kn_adj) * 0.92)
        else:
            r_kn_adj = clampf(r_kn_adj + err_lr * 2.5, -1.35, -0.06)
            _set_vrm_leg_euler(arm_obj, True, hip_flex=r_hip, hip_abd=0.28 + 0.04 * lunge, hip_ext_rot=0.24, knee_flex=r_kn_adj, foot_pitch=-(r_hip + r_kn_adj) * 0.85)
        bpy.context.view_layer.update()

    ft_l_z = arm_obj.pose.bones["J_Bip_L_Foot"].matrix.translation.z
    ft_r_z = arm_obj.pose.bones["J_Bip_R_Foot"].matrix.translation.z
    dz_arm = rest_sole_z - min(ft_l_z, ft_r_z)
    pb_hips.location += hips_b2a.transposed() @ Vector((0.0, 0.0, dz_arm))
    bpy.context.view_layer.update()

    # Anchor right hand relative to live grounded drop + 30cm head-exclusion safety sphere;
    # Anchor left counterbalance hand directly to LIVE left shoulder at clamped biomechanical reach [0.27..0.33m] -> ~82..112 deg elbow!
    hd_pos = arm_obj.pose.bones["J_Bip_C_Head"].matrix.translation.copy()
    sh_l_pos = arm_obj.pose.bones["J_Bip_L_UpperArm"].matrix.translation.copy()
    r_tgt_g = r_tgt + Vector((0.0, 0.0, dz_arm + 0.04))
    r_from_hd = r_tgt_g - hd_pos
    if r_from_hd.length < 0.30:
        push_dir = Vector((r_from_hd.x, max(0.35, r_from_hd.y), r_from_hd.z)).normalized()
        r_tgt_g = hd_pos + push_dir * 0.30
    l_off = l_tgt.normalized() * clampf(l_tgt.length, 0.27, 0.33)
    l_tgt_g = sh_l_pos + l_off

    # 3. Solve both arms + exact kenjutsu wrist-envelope blade alignment!
    _solve_2bone_arm_blender(arm_obj, True,  r_tgt_g, r_pole, wrist_roll_rad=0.0)
    actual_blade, fb_dot = _aim_hand_blade_blender(arm_obj, blade_dir)
    _solve_2bone_arm_blender(arm_obj, False, l_tgt_g, l_pole, wrist_roll_rad=0.24)
    _set_grip_fingers(arm_obj, True, curl=0.92)
    _set_grip_fingers(arm_obj, False, curl=0.88)
    bpy.context.view_layer.update()

    ft_l_fin = arm_obj.pose.bones["J_Bip_L_Foot"].matrix.translation.z
    ft_r_fin = arm_obj.pose.bones["J_Bip_R_Foot"].matrix.translation.z
    r_hd_fin = arm_obj.pose.bones["J_Bip_R_Hand"].matrix.translation
    hd_fin   = arm_obj.pose.bones["J_Bip_C_Head"].matrix.translation
    sh_l_fin = arm_obj.pose.bones["J_Bip_L_UpperArm"].matrix.translation
    el_l_fin = arm_obj.pose.bones["J_Bip_L_LowerArm"].matrix.translation
    hl_fin   = arm_obj.pose.bones["J_Bip_L_Hand"].matrix.translation
    l_elb_deg = math.degrees((sh_l_fin - el_l_fin).normalized().angle((hl_fin - el_l_fin).normalized()))
    return actual_blade, fb_dot, abs(ft_l_fin - ft_r_fin), abs(min(ft_l_fin, ft_r_fin) - rest_sole_z), (r_hd_fin - hd_fin).length, r_hd_fin.x, l_elb_deg


def bake_slash_combo_action(body, arm_obj, num_frames: int = 48):
    """Bake a crisp 48-frame 3-hit cross-body kenjutsu SlashCombo action onto Armature with hard geometric assertions."""
    if "SlashCombo" in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions["SlashCombo"])
    for pb in arm_obj.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
    bpy.context.view_layer.update()
    rest_sole_z = min(
        arm_obj.pose.bones["J_Bip_L_Foot"].matrix.translation.z,
        arm_obj.pose.bones["J_Bip_R_Foot"].matrix.translation.z,
    )

    act = bpy.data.actions.new(name="SlashCombo")
    arm_obj.animation_data.action = act
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = num_frames + 1

    key_bones = [pb for pb in arm_obj.pose.bones if not pb.name.endswith("_end") and "Hair" not in pb.name and "Eye" not in pb.name]
    prev_quats = {}
    min_blade_fwd = 999.0
    min_blade_x, max_blade_x, max_blade_z = 999.0, -999.0, -999.0
    min_rh_x, max_rh_x = 999.0, -999.0
    min_fb_dot, max_fb_dot = 999.0, -999.0
    max_foot_diff, max_floor_err, min_head_clr = 0.0, 0.0, 999.0
    min_l_elb, max_l_elb = 999.0, 0.0

    for fi in range(num_frames + 1):
        frame = fi + 1
        t = float(fi) / float(num_frames)
        scene.frame_set(frame)
        b_dir, fb_dot, f_diff, fl_err, hd_clr, rh_x, l_elb = _pose_slash_combo_frame(arm_obj, t, rest_sole_z)
        min_blade_fwd = min(min_blade_fwd, b_dir.y)
        min_blade_x = min(min_blade_x, b_dir.x)
        max_blade_x = max(max_blade_x, b_dir.x)
        max_blade_z = max(max_blade_z, b_dir.z)
        min_rh_x = min(min_rh_x, rh_x)
        max_rh_x = max(max_rh_x, rh_x)
        min_fb_dot = min(min_fb_dot, fb_dot)
        max_fb_dot = max(max_fb_dot, fb_dot)
        max_foot_diff = max(max_foot_diff, f_diff)
        max_floor_err = max(max_floor_err, fl_err)
        min_head_clr = min(min_head_clr, hd_clr)
        min_l_elb = min(min_l_elb, l_elb)
        max_l_elb = max(max_l_elb, l_elb)
        for pb in key_bones:
            q = pb.rotation_quaternion.normalized()
            if pb.name in prev_quats and q.dot(prev_quats[pb.name]) < 0.0:
                q.negate()
            pb.rotation_quaternion = q
            prev_quats[pb.name] = q.copy()
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
            if pb.name == "J_Bip_C_Hips":
                pb.keyframe_insert(data_path="location", frame=frame)
    print(
        f"  SLASH_METRICS: blade_y_min={min_blade_fwd:.3f} blade_x=[{min_blade_x:+.2f},{max_blade_x:+.2f}] blade_z_max={max_blade_z:+.2f} "
        f"rh_x=[{min_rh_x:+.2f},{max_rh_x:+.2f}] fb_dot=[{min_fb_dot:+.2f},{max_fb_dot:+.2f}] "
        f"L_elb=[{min_l_elb:.0f},{max_l_elb:.0f}]deg foot_diff={max_foot_diff*1000:.1f}mm floor_err={max_floor_err*1000:.1f}mm hd_clr={min_head_clr*100:.1f}cm"
    )
    if min_blade_fwd < -0.10:
        raise RuntimeError(f"SLASH_BAKE INVARIANT FAIL: blade flipped backward (min_blade_fwd={min_blade_fwd:.3f})")
    if min_rh_x > -0.18 or max_rh_x < 0.30 or min_blade_x > -0.50:
        raise RuntimeError(f"SLASH_BAKE INVARIANT FAIL: not full cross-body (rh_x=[{min_rh_x:.2f},{max_rh_x:.2f}] blade_x_min={min_blade_x:.2f})")
    if min_fb_dot < -0.14 or max_fb_dot > 0.50:
        raise RuntimeError(f"SLASH_BAKE INVARIANT FAIL: wrist/forearm angle out of kenjutsu bounds ([{min_fb_dot:.2f},{max_fb_dot:.2f}])")
    if max_l_elb > 132.0 or min_l_elb < 55.0:
        raise RuntimeError(f"SLASH_BAKE INVARIANT FAIL: stiff/broken left off-arm elbow ({min_l_elb:.0f}..{max_l_elb:.0f} deg)")
    if max_foot_diff > 0.020 or max_floor_err > 0.008:
        raise RuntimeError(f"SLASH_BAKE INVARIANT FAIL: floating boot (foot_diff={max_foot_diff:.3f}m floor_err={max_floor_err:.3f}m)")
    if min_head_clr < 0.24:
        raise RuntimeError(f"SLASH_BAKE INVARIANT FAIL: hilt too close to head ({min_head_clr:.3f}m < 0.24m)")
    return act


def finalize_nla_tracks(arm_obj, all_acts):
    while arm_obj.animation_data.nla_tracks:
        arm_obj.animation_data.nla_tracks.remove(arm_obj.animation_data.nla_tracks[0])
    arm_obj.animation_data.action = None
    for a in all_acts:
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = a.name
        start_f = int(round(a.frame_range[0]))
        trk.strips.new(a.name, start_f, a)
    for pb in arm_obj.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
    bpy.context.view_layer.update()


def build_muyu_pro_v2(in_path: str, out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(in_path))

    body = bpy.data.objects.get("Body")
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if body is None or arm is None:
        raise RuntimeError("Missing Body mesh or Armature in source GLB")

    del_black, del_armhole, rew_sleeve, rew_skirt = fix_body_topology_and_weights(body)
    existing_actions = [a for a in list(bpy.data.actions) if a.name not in ("SwimBreaststroke", "ClimbLoop", "SlashCombo")]
    swim_act, min_hand_sep, max_foot_sp, max_knee_deg, loop_err, thigh_poke, arm_poke = bake_swim_action(body, arm, num_frames=48)
    climb_act, climb_loop_err = bake_climb_action(body, arm, num_frames=36)
    slash_act = bake_slash_combo_action(body, arm, num_frames=48)
    finalize_nla_tracks(arm, existing_actions + [swim_act, climb_act, slash_act])

    face = bpy.data.objects.get("Face")
    face_shapes = len(face.data.shape_keys.key_blocks) if (face and face.data.shape_keys) else 0
    action_names = sorted(a.name for a in bpy.data.actions)

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import pack_char_materials as pcm
    orig_mats, packed_mats = pcm.pack_character_scene_materials()

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_image_format="WEBP",
        export_image_quality=92,
        export_skins=True,
        export_morph=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_extras=True,
        export_apply=False,
    )
    print(
        f"MUYU_PRO_V4 OK: mats={orig_mats}->{packed_mats} del_black={del_black} del_armhole={del_armhole} "
        f"rew_sleeve={rew_sleeve} rew_skirt={rew_skirt} "
        f"swim_hand_sep={min_hand_sep:.3f}m swim_whip_spread={max_foot_sp:.3f}m "
        f"swim_knee_max={max_knee_deg:.1f}deg swim_loop_err={loop_err:.5f}rad "
        f"climb_loop_err={climb_loop_err:.5f}rad "
        f"deformed_clip(thigh={thigh_poke},arm={arm_poke}) "
        f"face_shapes={face_shapes} actions={action_names}"
    )


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--in", dest="in_path", required=True)
    p.add_argument("--out", dest="out_path", required=True)
    args = p.parse_args(argv)
    build_muyu_pro_v2(args.in_path, args.out_path)


if __name__ == "__main__":
    main()
