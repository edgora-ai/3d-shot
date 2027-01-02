#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Production Dress-Up Character Builder for Starlight Dress-Up.
Builds `assets/dress_up/chars/dressup_muyu.glb` and `assets/dress_up/chars/dressup_lingfeng.glb`
from clean VRoid source rigs WITHOUT modifying `assets/chars/*`.

Each character GLB includes:
  - Clean BodySkin (exposed neck, arms/hands, legs/feet) + Face (blend shapes)
  - 3 Swappable 3D Hairstyles: HairDefault, HairTwinTails, HairPrincess
  - 5 Distinct KD-Tree Skinned 3D Outfits:
      Outfit_Princess, Outfit_Idol, Outfit_Fairy, Outfit_BunnyHoodie, Outfit_Sailor
  - Standardized Outfit Material Slots (DressPrimary, DressSecondary, DressRibbon, DressTrim, ShoesMain, ShoesBow)
  - Measured 6-DOF Sockets: Socket_HeadCrown, Socket_HeadTempleL, Socket_BackMount, Socket_GripR

Run:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python-exit-code 1 \
    --python pipeline/blender/dress_up/build_dressup_chars.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector
from mathutils.kdtree import KDTree

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "dress_up", "chars")
sys.path.insert(0, os.path.dirname(__file__))
import add_dance_anims


def smoothstep(e0: float, e1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - e0) / max(1e-6, e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def make_mat(name: str, rgba, metallic=0.0, roughness=0.45, emit=None, emit_strength=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (rgba[0], rgba[1], rgba[2], 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emit is not None and emit_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = (emit[0], emit[1], emit[2], 1.0)
            bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def ensure_uvs_and_smooth(obj):
    if obj.type != "MESH":
        return
    mesh = obj.data
    if not mesh.uv_layers:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv_layer = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for l in f.loops:
                co = l.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * 1.8 + 0.5, co.y * 1.8 + 0.5
                elif ay >= ax:
                    u, v = co.x * 1.8 + 0.5, co.z * 1.8 + 0.5
                else:
                    u, v = co.y * 1.8 + 0.5, co.z * 1.8 + 0.5
                l[uv_layer].uv = (u, v)
        bm.to_mesh(mesh)
        bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()


def build_reference_kd(body_obj, arm_obj, is_lingfeng: bool):
    """Build dense KD-Tree over Body vertices + bone centroids so sculpted dresses deform smoothly."""
    mesh = body_obj.data
    entries_body = []
    entries_skirt = []
    skin_pts = []
    for v in mesh.vertices:
        wmap = {g.group: g.weight for g in v.groups if g.weight > 1e-4}
        if not wmap:
            continue
        entries_body.append((v.co.copy(), wmap))
    # Also map Skirt/Lower cloth vertices specifically for flared skirt regions
    vg_names = {vg.index: vg.name for vg in body_obj.vertex_groups}
    for v in mesh.vertices:
        wmap = {g.group: g.weight for g in v.groups if g.weight > 1e-4}
        if not wmap:
            continue
        if v.co.z <= 1.02:
            entries_skirt.append((v.co.copy(), wmap))

    # Build a synthetic torso/hip/leg anatomical fallback KD using Tops + Bottoms + Skin
    kd_all = KDTree(len(entries_body))
    for i, (co, _) in enumerate(entries_body):
        kd_all.insert(co, i)
    kd_all.balance()

    kd_skirt = KDTree(max(1, len(entries_skirt)))
    for i, (co, _) in enumerate(entries_skirt):
        kd_skirt.insert(co, i)
    kd_skirt.balance()

    # Record thigh & calf skin envelope for radial anti-clipping clearance
    skin_i = next((i for i, m in enumerate(mesh.materials) if m and "Body_00_SKIN" in m.name), 0)
    skin_vs = sorted({vi for p in mesh.polygons if p.material_index == skin_i for vi in p.vertices})
    for vi in skin_vs:
        skin_pts.append(mesh.vertices[vi].co.copy())

    return kd_all, entries_body, kd_skirt, entries_skirt, skin_pts, vg_names


def transfer_weights(new_obj, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, is_skirt_obj=False, is_upper_back=False):
    # Copy vertex groups matching body_obj + arm_obj bones
    for vg in body_obj.vertex_groups:
        if new_obj.vertex_groups.get(vg.name) is None:
            new_obj.vertex_groups.new(name=vg.name)
    new_obj.vertex_groups.new(name="__dummy")
    vgs = new_obj.vertex_groups
    vg_idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}

    uc_idx = vgs.get("J_Bip_C_UpperChest").index if vgs.get("J_Bip_C_UpperChest") else 0
    ch_idx = vgs.get("J_Bip_C_Chest").index if vgs.get("J_Bip_C_Chest") else uc_idx
    hips_idx = vgs.get("J_Bip_C_Hips").index if vgs.get("J_Bip_C_Hips") else uc_idx

    foot_l_pos = arm_obj.data.bones["J_Bip_L_Foot"].head_local.copy()
    foot_r_pos = arm_obj.data.bones["J_Bip_R_Foot"].head_local.copy()
    toe_l_pos = arm_obj.data.bones["J_Bip_L_ToeBase"].head_local.copy()
    toe_r_pos = arm_obj.data.bones["J_Bip_R_ToeBase"].head_local.copy()
    hips_z = arm_obj.data.bones["J_Bip_C_Hips"].head_local.z
    shoe_z_cut = max(foot_l_pos.z, foot_r_pos.z) + 0.16

    # Read optional explicit shoe_side attribute (-1=Left, +1=Right) authored by _add_cute_shoes
    shoe_side_attr = new_obj.data.attributes.get("shoe_side")

    mesh = new_obj.data
    sigma = 0.042 if is_skirt_obj else 0.026
    inv_2s2 = 1.0 / (2.0 * sigma * sigma)
    for v in mesh.vertices:
        if is_upper_back:
            # Hood / back collar rests cleanly on UpperChest (82%) + Chest (18%)
            vgs[uc_idx].add([v.index], 0.82, "REPLACE")
            if ch_idx != uc_idx:
                vgs[ch_idx].add([v.index], 0.18, "ADD")
            continue
        explicit_side = int(shoe_side_attr.data[v.index].value) if shoe_side_attr else 0
        # Strictly lock shoes / lower boots to explicit or closest same-side Foot/ToeBase/LowerLeg (ZERO cross-foot bridge!)
        if explicit_side != 0 or v.co.z < shoe_z_cut:
            if explicit_side < 0:
                side_tag = "_L_"
                fp, tp = foot_l_pos, toe_l_pos
            elif explicit_side > 0:
                side_tag = "_R_"
                fp, tp = foot_r_pos, toe_r_pos
            else:
                # Hard geometric side guard — vertices left of centerline lock to _L_, right to _R_
                is_left = (v.co.x < 0.0) if abs(v.co.x) > 0.002 else ((v.co.xy - foot_l_pos.xy).length <= (v.co.xy - foot_r_pos.xy).length)
                side_tag = "_L_" if is_left else "_R_"
                fp, tp = (foot_l_pos, toe_l_pos) if is_left else (foot_r_pos, toe_r_pos)
            foot_b = f"J_Bip{side_tag}Foot"
            toe_b = f"J_Bip{side_tag}ToeBase"
            leg_b = f"J_Bip{side_tag}LowerLeg"
            fv = vgs.get(foot_b)
            tv = vgs.get(toe_b)
            lv = vgs.get(leg_b)
            if v.co.z > fp.z + 0.015 and lv is not None and fv is not None:
                t_up = smoothstep(fp.z + 0.01, fp.z + 0.12, v.co.z)
                fv.add([v.index], 1.0 - t_up, "REPLACE")
                lv.add([v.index], t_up, "ADD")
            elif v.co.y > tp.y - 0.018 and tv is not None and fv is not None and v.co.z < fp.z + 0.025:
                t_toe = smoothstep(tp.y - 0.018, tp.y + 0.025, v.co.y) * 0.75
                fv.add([v.index], 1.0 - t_toe, "REPLACE")
                tv.add([v.index], t_toe, "ADD")
            elif fv is not None:
                fv.add([v.index], 1.0, "REPLACE")
            continue
        kd, ents = (kd_skirt, entries_skirt) if (is_skirt_obj and v.co.z < hips_z + 0.04 and entries_skirt) else (kd_all, entries_body)
        acc = {}
        for co, idx, dist in kd.find_n(v.co, 12):
            wt = math.exp(-dist * dist * inv_2s2) + 1e-6
            for gi, val in ents[idx][1].items():
                gname = vg_idx_to_name.get(gi, "")
                # Strictly prevent skirt bone weights above waistband & opposite-leg cross-pull below waist
                if "skirt" in gname.lower() and v.co.z > hips_z + 0.015:
                    continue
                if is_skirt_obj and v.co.z < hips_z - 0.05:
                    if ("_L_" in gname and v.co.x > 0.012) or ("_R_" in gname and v.co.x < -0.012):
                        continue
                acc[gi] = acc.get(gi, 0.0) + val * wt
        if not acc:
            for co, idx, dist in kd_all.find_n(v.co, 6):
                wt = math.exp(-dist * dist * inv_2s2) + 1e-6
                for gi, val in entries_body[idx][1].items():
                    acc[gi] = acc.get(gi, 0.0) + val * wt
        # Blend light Hips stability near waistband, fading down so UpperLeg tracks knees cleanly during run/jump
        if is_skirt_obj and v.co.z < hips_z + 0.04:
            hip_blend = 0.28 - 0.24 * smoothstep(hips_z - 0.02, hips_z - 0.30, v.co.z)
            legs_scale = 1.0 - hip_blend
            for gi in list(acc.keys()):
                acc[gi] *= legs_scale
            body_hips_i = next((gi for gi, nm in vg_idx_to_name.items() if nm == "J_Bip_C_Hips"), -1)
            if body_hips_i >= 0:
                acc[body_hips_i] = acc.get(body_hips_i, 0.0) + hip_blend
        top4 = sorted(acc.items(), key=lambda t: -t[1])[:4]
        tot = sum(val for _, val in top4)
        if tot > 1e-8:
            for gi, val in top4:
                if val / tot > 1e-4:
                    gname = vg_idx_to_name.get(gi, "")
                    dst_vg = vgs.get(gname)
                    if dst_vg:
                        dst_vg.add([v.index], val / tot, "REPLACE")
    dummy_vg = vgs.get("__dummy")
    if dummy_vg:
        vgs.remove(dummy_vg)

    new_obj.parent = arm_obj
    mod = new_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    mod.use_vertex_groups = True


def _loft_rings_bmesh(rings, radial_segs: int, close_top=False, close_bot=False, seam_ruffle=0.0, petal_count=0, pleat_count=0, pleat_depth=0.0, ring_mats=None, petal_phase=0.0):
    """Build smooth UV-mapped lofted surface from list of rings:
    each ring = (z, rx, ry, y_off, ruffle_amp, ruffle_freq). Optional ring_mats swaps material seamlessly across shared vertices."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    grid = []
    n_rings = len(rings)
    for ri, spec in enumerate(rings):
        z, rx, ry, y_off, ruf_a, ruf_f = spec
        t_v = ri / max(1, n_rings - 1)
        row = []
        for si in range(radial_segs):
            ang = si * (2.0 * math.pi / radial_segs)
            ca, sa = math.cos(ang), math.sin(ang)
            r_mod = 1.0
            if pleat_count > 0 and pleat_depth > 0.0:
                r_mod += pleat_depth * math.cos(ang * pleat_count) * smoothstep(0.0, 0.45, t_v)
            if petal_count > 0:
                p_wave = abs(math.sin((ang + petal_phase) * petal_count * 0.5))
                r_mod += 0.16 * (p_wave - 0.5) * smoothstep(0.3, 1.0, t_v)
                z_drop = -0.060 * (1.0 - p_wave) * smoothstep(0.50, 1.0, t_v)
            else:
                z_drop = 0.0
            x = ca * rx * r_mod
            y = sa * ry * r_mod + y_off
            zz = z + z_drop + ruf_a * math.sin(ang * ruf_f) * smoothstep(0.3, 1.0, t_v)
            row.append(bm.verts.new((x, y, zz)))
        grid.append(row)

    for ri in range(n_rings - 1):
        v0_u = ri / max(1, n_rings - 1)
        v1_u = (ri + 1) / max(1, n_rings - 1)
        mat_i = ring_mats[ri] if (ring_mats and ri < len(ring_mats)) else 0
        for si in range(radial_segs):
            sn = (si + 1) % radial_segs
            f = bm.faces.new((grid[ri][si], grid[ri][sn], grid[ri + 1][sn], grid[ri + 1][si]))
            f.material_index = mat_i
            u0 = si / radial_segs
            u1 = (si + 1) / radial_segs
            f.loops[0][uv_layer].uv = (u0, v0_u)
            f.loops[1][uv_layer].uv = (u1, v0_u)
            f.loops[2][uv_layer].uv = (u1, v1_u)
            f.loops[3][uv_layer].uv = (u0, v1_u)

    if close_top and grid:
        c = bm.verts.new((0.0, rings[0][3], rings[0][0]))
        for si in range(radial_segs):
            sn = (si + 1) % radial_segs
            f = bm.faces.new((c, grid[0][sn], grid[0][si]))
            if ring_mats:
                f.material_index = ring_mats[0]
    if close_bot and grid:
        c = bm.verts.new((0.0, rings[-1][3], rings[-1][0]))
        for si in range(radial_segs):
            sn = (si + 1) % radial_segs
            f = bm.faces.new((c, grid[-1][si], grid[-1][sn]))
            if ring_mats:
                f.material_index = ring_mats[-1]

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _add_sleeve_tube(bm, mat_idx, arm_a: Vector, arm_b: Vector, r_a: float, r_b: float, puff=0.0, segs=18, rings_n=6):
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    axis = (arm_b - arm_a)
    length = axis.length
    if length < 1e-4:
        return
    d = axis / length
    up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
    u_ax = d.cross(up).normalized()
    v_ax = u_ax.cross(d).normalized()
    rows = []
    for ri in range(rings_n):
        t = ri / (rings_n - 1)
        p = arm_a.lerp(arm_b, t)
        rad = r_a + (r_b - r_a) * t + puff * math.sin(t * math.pi)
        row = []
        for si in range(segs):
            ang = si * (2.0 * math.pi / segs)
            pt = p + (u_ax * math.cos(ang) + v_ax * math.sin(ang)) * rad
            row.append(bm.verts.new(pt))
        rows.append(row)
    for ri in range(rings_n - 1):
        for si in range(segs):
            sn = (si + 1) % segs
            f = bm.faces.new((rows[ri][si], rows[ri][sn], rows[ri + 1][sn], rows[ri + 1][si]))
            f.material_index = mat_idx
            for li, lp in enumerate(f.loops):
                lp[uv_layer].uv = ((si + (1 if li in (1, 2) else 0)) / segs, (ri + (1 if li >= 2 else 0)) / (rings_n - 1))


def _add_tube_to_bmesh(bm, mat_idx: int, pts: list, rad: float, segs=8):
    """Adds a closed smooth curve tube along pts into an existing outfit bmesh."""
    if len(pts) < 2:
        return
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    rows = []
    n_pts = len(pts)
    for pi, pt in enumerate(pts):
        tang = (pts[min(pi + 1, n_pts - 1)] - pts[max(pi - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(tang.z) < 0.9 else Vector((0, 1, 0))
        u_ax = tang.cross(up).normalized()
        v_ax = u_ax.cross(tang).normalized()
        row = [bm.verts.new(pt + (u_ax * math.cos(si * 2.0 * math.pi / segs) + v_ax * math.sin(si * 2.0 * math.pi / segs)) * rad) for si in range(segs)]
        rows.append(row)
    for ri in range(n_pts - 1):
        for si in range(segs):
            sn = (si + 1) % segs
            f = bm.faces.new((rows[ri][si], rows[ri][sn], rows[ri + 1][sn], rows[ri + 1][si]))
            f.material_index = mat_idx
            for li, lp in enumerate(f.loops):
                lp[uv_layer].uv = ((si + (1 if li in (1, 2) else 0)) / segs, (ri + (1 if li >= 2 else 0)) / max(1, n_pts - 1))


def _add_bow_to_bmesh(bm, mat_ribbon_idx: int, mat_trim_idx: int, center: Vector, facing_y=1.0, scale=1.0):
    """Adds a cute 3D sculpted bow directly into an outfit bmesh so it shares exact armature weights."""
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    # Center knot sphere
    ret = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.015 * scale)
    for v in ret["verts"]:
        v.co = center + Vector((v.co.x * 1.1, v.co.y * 0.8, v.co.z * 0.9))
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = mat_trim_idx
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)
    # Two plump loops + two tails
    for side in (-1.0, 1.0):
        ret_l = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.028 * scale)
        rot_l = Euler((0.0, -0.32 * side, 0.15 * facing_y * side), "XYZ").to_matrix()
        for v in ret_l["verts"]:
            local = Vector((v.co.x * 1.45, v.co.y * 0.45, v.co.z * 0.88))
            v.co = center + rot_l @ local + Vector((0.036 * side * scale, 0.008 * facing_y * scale, 0.004 * scale))
        for v in ret_l["verts"]:
            for f in v.link_faces:
                f.material_index = mat_ribbon_idx
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.5)
        ret_t = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=0.005 * scale, radius2=0.013 * scale, depth=0.072 * scale)
        rot_t = Euler((0.36 * facing_y, -0.52 * side, 0.0), "XYZ").to_matrix()
        for v in ret_t["verts"]:
            local = Vector((v.co.x, v.co.y * 0.35, v.co.z))
            v.co = center + rot_t @ local + Vector((0.028 * side * scale, 0.022 * facing_y * scale, -0.040 * scale))
        for v in ret_t["verts"]:
            for f in v.link_faces:
                f.material_index = mat_ribbon_idx
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.5)


def _add_cute_shoes(bm, mat_shoe_idx: int, mat_bow_idx: int, foot_l: Vector, toe_l: Vector, foot_r: Vector, toe_r: Vector, boot_height=0.0, skin_pts=None):
    """Builds cute rounded Mary-Jane bow shoes or ankle boots fitted tightly around exact BodySkin foot bounds per side (ZERO L/R bridge or heel poke)."""
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    side_layer = bm.verts.layers.int.get("shoe_side") or bm.verts.layers.int.new("shoe_side")
    for side, fp, tp in ((-1, foot_l, toe_l), (1, foot_r, toe_r)):
        f_pts = [
            p for p in (skin_pts or [])
            if p.z < fp.z + 0.03 and ((side < 0 and p.x < -0.004) or (side > 0 and p.x > 0.004))
        ]
        if f_pts:
            x_min = min(p.x for p in f_pts)
            x_max = max(p.x for p in f_pts)
            y_min = min(p.y for p in f_pts)
            y_max = max(p.y for p in f_pts)
            mid_x = (x_min + x_max) * 0.5 + 0.003 * side
            rx_raw = (x_max - x_min) * 0.5 + 0.009
            rx_shoe = min(rx_raw, abs(mid_x) - 0.003)
            heel_y = y_min - 0.015
            toe_y = y_max + 0.018
        else:
            mid_x = (fp.x + tp.x) * 0.5
            rx_shoe = min(0.038, abs(mid_x) - 0.004)
            heel_y = fp.y - 0.056
            toe_y = tp.y + 0.044
        cy = (heel_y + toe_y) * 0.5
        len_y = (toe_y - heel_y) * 0.52
        shoe_z_top = max(0.084, tp.z + 0.034)
        heel_z_top = max(shoe_z_top + 0.012, fp.z - 0.002)
        ret = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
        for v in ret["verts"]:
            vx = v.co.x * rx_shoe
            vy = v.co.y * len_y
            local_top = heel_z_top if v.co.y < 0.08 else shoe_z_top
            vz = (v.co.z + 1.0) * 0.5 * local_top
            v.co = Vector((mid_x + vx, cy + vy, max(0.001, vz)))
            v[side_layer] = side
            for f in v.link_faces:
                f.material_index = mat_shoe_idx
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.5)
        if boot_height > 0.01:
            r_x = rx_shoe * 0.98
            r_y = max(r_x, (fp.y - heel_y) * 0.58 + 0.022)
            boot_base_z = fp.z - 0.035
            boot_cy = (heel_y + fp.y) * 0.5 + 0.012
            ret_c = bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=18, radius1=1.0, radius2=1.08, depth=boot_height + 0.015)
            for v in ret_c["verts"]:
                v.co = Vector((mid_x + v.co.x * r_x, boot_cy + v.co.y * r_y, boot_base_z + (boot_height + 0.015) * 0.5 + v.co.z))
                v[side_layer] = side
                for f in v.link_faces:
                    f.material_index = mat_shoe_idx
                    for lp in f.loops:
                        lp[uv_layer].uv = (0.5, 0.5)
        bow_z = (fp.z - 0.012 + boot_height) if boot_height > 0.01 else (shoe_z_top * 0.86)
        bow_y = (fp.y + 0.044) if boot_height > 0.01 else (tp.y - 0.004)
        pre_n = len(bm.verts)
        bm.verts.ensure_lookup_table()
        # Delicate white lace sock cuff / Mary-Jane collar band fitted FLUSH to ankle/boot without crossing centerline!
        cuff_z = (fp.z - 0.024 + boot_height) if boot_height > 0.01 else (fp.z + 0.030)
        if boot_height > 0.01:
            cuff_rx = min(rx_shoe * 0.92, abs(mid_x) - 0.010)
            cuff_ry = min((fp.y - heel_y) * 0.56 + 0.022, cuff_rx * 1.18)
            cuff_cy = (heel_y + fp.y) * 0.5 + 0.012
        else:
            cuff_rx = min(0.034, rx_shoe * 0.72)
            cuff_ry = cuff_rx * 1.05
            cuff_cy = fp.y + 0.002
        cuff_rings = [
            (cuff_z + 0.014, cuff_rx * 1.03, cuff_ry * 1.03, cuff_cy, 0.0025, 10),
            (cuff_z - 0.006, cuff_rx * 0.96, cuff_ry * 0.96, cuff_cy, 0.0015, 10),
        ]
        bm_cuff = _loft_rings_bmesh(cuff_rings, 20)
        for v in bm_cuff.verts:
            v.co = Vector((mid_x + v.co.x, v.co.y, v.co.z))
        _append_bm(bm, bm_cuff, mat_bow_idx)
        _add_bow_to_bmesh(bm, mat_bow_idx, mat_shoe_idx, Vector((mid_x, bow_y, bow_z)), facing_y=1.0, scale=0.38)
        # Re-fetch custom layer pointer AFTER bmesh additions (prevents stale layer pointer!)
        side_layer = bm.verts.layers.int.get("shoe_side") or bm.verts.layers.int.new("shoe_side")
        bm.verts.ensure_lookup_table()
        for vi in range(pre_n, len(bm.verts)):
            bm.verts[vi][side_layer] = side


def _create_outfit_obj(name: str, bm: bmesh.types.BMesh, mats: list, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, is_skirt=True):
    side_layer = bm.verts.layers.int.get("shoe_side")
    bm.verts.ensure_lookup_table()
    shoe_sides = [int(v[side_layer]) for v in bm.verts] if side_layer else []
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if shoe_sides and len(shoe_sides) == len(mesh.vertices):
        attr = mesh.attributes.new(name="shoe_side", type="INT", domain="POINT")
        for i, val in enumerate(shoe_sides):
            attr.data[i].value = val
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    transfer_weights(obj, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, is_skirt_obj=is_skirt)
    ensure_uvs_and_smooth(obj)
    return obj


def _torso_measurements(arm_obj, is_lingfeng: bool):
    b = arm_obj.data.bones
    hips = b["J_Bip_C_Hips"].head_local.copy()
    chest = b["J_Bip_C_UpperChest"].head_local.copy()
    neck = b["J_Bip_C_Neck"].head_local.copy()
    sh_l = b["J_Bip_L_UpperArm"].head_local.copy()
    el_l = b["J_Bip_L_LowerArm"].head_local.copy()
    sh_r = b["J_Bip_R_UpperArm"].head_local.copy()
    el_r = b["J_Bip_R_LowerArm"].head_local.copy()
    ft_l = b["J_Bip_L_Foot"].head_local.copy()
    to_l = b["J_Bip_L_ToeBase"].head_local.copy()
    ft_r = b["J_Bip_R_Foot"].head_local.copy()
    to_r = b["J_Bip_R_ToeBase"].head_local.copy()
    sc = 1.12 if is_lingfeng else 1.03
    return {
        "hips": hips, "chest": chest, "neck": neck,
        "sh_l": sh_l, "el_l": el_l, "sh_r": sh_r, "el_r": el_r,
        "ft_l": ft_l, "to_l": to_l, "ft_r": ft_r, "to_r": to_r,
        "sc": sc,
    }


def _append_bm(dst: bmesh.types.BMesh, src: bmesh.types.BMesh, mat_idx: int, preserve_mats=False):
    vert_map = {}
    uv_dst = dst.loops.layers.uv.get("UVMap") or dst.loops.layers.uv.new("UVMap")
    uv_src = src.loops.layers.uv.get("UVMap")
    for v in src.verts:
        vert_map[v] = dst.verts.new(v.co)
    for f in src.faces:
        nf = dst.faces.new([vert_map[v] for v in f.verts])
        nf.material_index = f.material_index if preserve_mats else mat_idx
        if uv_src:
            for i, lp in enumerate(f.loops):
                nf.loops[i][uv_dst].uv = lp[uv_src].uv
    src.free()


def _enforce_thigh_clearance(bm: bmesh.types.BMesh, skin_pts: list, hips_z: float, min_clear=0.036):
    """Pushes any skirt vertex above hem outward beyond the thigh skin envelope so thighs never clip pleats."""
    if not skin_pts:
        return
    leg_pts = [p for p in skin_pts if hips_z - 0.34 <= p.z <= hips_z + 0.08]
    if not leg_pts:
        return
    kd_s = KDTree(len(leg_pts))
    for i, p in enumerate(leg_pts):
        kd_s.insert(p, i)
    kd_s.balance()
    for v in bm.verts:
        if hips_z - 0.34 <= v.co.z <= hips_z + 0.06:
            co_s, _idx, _d = kd_s.find(v.co)
            # Check horizontal radial clearance relative to hip center
            dz = abs(v.co.z - co_s.z)
            if dz < 0.055:
                v_r = Vector((v.co.x, v.co.y, 0.0)).length
                s_r = Vector((co_s.x, co_s.y, 0.0)).length
                if v_r < s_r + min_clear and v_r > 1e-4:
                    scale_r = (s_r + min_clear) / v_r
                    v.co.x *= scale_r
                    v.co.y *= scale_r


def build_all_outfits(body_obj, arm_obj, mats, is_lingfeng: bool, kd_all, entries_body, kd_skirt, entries_skirt, skin_pts):
    """Sculpts 4 brand-new adorable 3D outfits + converts original uniform into Outfit_Sailor."""
    m_pri, m_sec, m_rib, m_trim, m_shoe, m_sbow = mats
    tm = _torso_measurements(arm_obj, is_lingfeng)
    hz = tm["hips"].z
    nz = tm["neck"].z
    cz = tm["chest"].z
    sc = tm["sc"]
    sh_l, el_l, sh_r, el_r = tm["sh_l"], tm["el_l"], tm["sh_r"], tm["el_r"]
    outfits = []

    # ── 1. Outfit_Princess: Sweetheart bodice, puff sleeves, waist bow & seamless 3-band ballgown skirt ──
    bm = bmesh.new()
    bodice_rings = [
        (nz + 0.015, 0.074 * sc, 0.066 * sc, -0.004, 0.0, 0),
        (cz + 0.04, 0.132 * sc, 0.102 * sc, 0.010, 0.0, 0),
        (cz - 0.02, 0.122 * sc, 0.110 * sc, 0.016, 0.0, 0),
        (hz + 0.10, 0.110 * sc, 0.100 * sc, 0.015, 0.0, 0),
        (hz + 0.01, 0.132 * sc, 0.114 * sc, 0.014, 0.0, 0),
    ]
    _append_bm(bm, _loft_rings_bmesh(bodice_rings, 28, close_top=True), 0)
    # Satin waist sash band cleanly enveloping torso-to-skirt join (ZERO belly gap!)
    sash_rings = [
        (hz + 0.112, 0.128 * sc, 0.114 * sc, 0.015, 0.0, 0),
        (hz + 0.062, 0.136 * sc, 0.118 * sc, 0.014, 0.0, 0),
    ]
    _append_bm(bm, _loft_rings_bmesh(sash_rings, 28), 2)
    # Continuous shared-vertex multi-tier skirt (primary -> white tulle ruffle -> scalloped hem trim) — ZERO intersection!
    skirt_full = [
        (hz + 0.075, 0.122 * sc, 0.106 * sc, 0.016, 0.0, 0),
        (hz - 0.02, 0.226 * sc, 0.210 * sc, 0.016, 0.005, 14),
        (hz - 0.14, 0.304 * sc, 0.282 * sc, 0.014, 0.009, 14),
        (hz - 0.23, 0.354 * sc, 0.326 * sc, 0.010, 0.011, 14),
        (hz - 0.34, 0.410 * sc, 0.380 * sc, 0.008, 0.015, 14),
        (hz - 0.375, 0.430 * sc, 0.398 * sc, 0.008, 0.017, 14),
    ]
    _append_bm(bm, _loft_rings_bmesh(skirt_full, 56, pleat_count=14, pleat_depth=0.052, ring_mats=[0, 0, 0, 1, 3]), 0, preserve_mats=True)
    # Refined tulip-puff princess sleeves (delicate silhouette tucked neatly into shoulder seam!)
    _add_sleeve_tube(bm, 1, sh_l + Vector((0.006, 0, 0)), sh_l.lerp(el_l, 0.48), 0.052 * sc, 0.044 * sc, puff=0.018)
    _add_sleeve_tube(bm, 1, sh_r + Vector((-0.006, 0, 0)), sh_r.lerp(el_r, 0.48), 0.052 * sc, 0.044 * sc, puff=0.018)
    # Front chest bow + big back waist bow (generous forward clearance off bodice)
    _add_bow_to_bmesh(bm, 2, 3, Vector((0.0, 0.130 * sc, cz + 0.032)), facing_y=1.0, scale=0.68)
    _add_bow_to_bmesh(bm, 2, 3, Vector((0.0, -0.105 * sc, hz + 0.08)), facing_y=-1.0, scale=1.25)
    _enforce_thigh_clearance(bm, skin_pts, hz, 0.044)
    _add_cute_shoes(bm, 4, 5, tm["ft_l"], tm["to_l"], tm["ft_r"], tm["to_r"], skin_pts=skin_pts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    outfits.append(_create_outfit_obj("Outfit_Princess", bm, mats, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, True))

    # ── 2. Outfit_Idol: Cropped pastel cardigan + belted idol shirt + 16-pleat miniskirt + ankle boots ──
    bm = bmesh.new()
    idol_top = [
        (nz + 0.012, 0.074 * sc, 0.066 * sc, -0.004, 0.0, 0),
        (cz + 0.045, 0.132 * sc, 0.102 * sc, 0.010, 0.0, 0),
        (cz - 0.02, 0.118 * sc, 0.100 * sc, 0.014, 0.0, 0),
        (hz + 0.115, 0.096 * sc, 0.082 * sc, 0.014, 0.0, 0),
        (hz + 0.04, 0.114 * sc, 0.094 * sc, 0.012, 0.0, 0),
    ]
    _append_bm(bm, _loft_rings_bmesh(idol_top, 28, close_top=True), 1)
    # High-waist satin idol belt cleanly above hips skirt zone (ZERO skirt-bone spikes!)
    belt_rings = [
        (hz + 0.130, 0.120 * sc, 0.104 * sc, 0.014, 0.0, 0),
        (hz + 0.082, 0.134 * sc, 0.114 * sc, 0.013, 0.0, 0),
    ]
    _append_bm(bm, _loft_rings_bmesh(belt_rings, 36), 2)
    ret_bk = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.022 * sc)
    for v in ret_bk["verts"]:
        v.co = Vector((v.co.x * 1.15, 0.118 * sc + v.co.y * 0.45, hz + 0.106 + v.co.z * 0.90))
        for f in v.link_faces:
            f.material_index = 3
    # Tailored pastel cropped cardigan seamlessly meeting high-waist belt (slender feminine shoulder line!)
    vest_rings = [
        (nz + 0.004, 0.080 * sc, 0.072 * sc, -0.002, 0.0, 0),
        (cz + 0.045, 0.138 * sc, 0.106 * sc, 0.010, 0.0, 0),
        (cz - 0.025, 0.124 * sc, 0.106 * sc, 0.014, 0.0, 0),
        (hz + 0.124, 0.116 * sc, 0.102 * sc, 0.014, 0.0, 0),
    ]
    _append_bm(bm, _loft_rings_bmesh(vest_rings, 28), 0)
    # Continuous shared-vertex 16-pleat idol miniskirt tucked cleanly inside waist belt!
    idol_skirt = [
        (hz + 0.086, 0.128 * sc, 0.108 * sc, 0.012, 0.0, 0),
        (hz - 0.01, 0.212 * sc, 0.188 * sc, 0.005, 0.004, 16),
        (hz - 0.12, 0.275 * sc, 0.244 * sc, 0.002, 0.008, 16),
        (hz - 0.20, 0.305 * sc, 0.272 * sc, 0.000, 0.011, 16),
        (hz - 0.245, 0.322 * sc, 0.288 * sc, 0.000, 0.013, 16),
    ]
    _append_bm(bm, _loft_rings_bmesh(idol_skirt, 64, pleat_count=16, pleat_depth=0.055, ring_mats=[0, 0, 0, 3]), 0, preserve_mats=True)
    _add_sleeve_tube(bm, 0, sh_l + Vector((0.02, 0, 0)), sh_l.lerp(el_l, 0.48), 0.062 * sc, 0.056 * sc, puff=0.014)
    _add_sleeve_tube(bm, 0, sh_r + Vector((-0.02, 0, 0)), sh_r.lerp(el_r, 0.48), 0.062 * sc, 0.056 * sc, puff=0.014)
    _add_bow_to_bmesh(bm, 2, 3, Vector((0.0, 0.128 * sc, cz + 0.05)), facing_y=1.0, scale=0.82)
    _enforce_thigh_clearance(bm, skin_pts, hz, 0.044)
    _add_cute_shoes(bm, 4, 5, tm["ft_l"], tm["to_l"], tm["ft_r"], tm["to_r"], boot_height=0.14, skin_pts=skin_pts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    outfits.append(_create_outfit_obj("Outfit_Idol", bm, mats, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, True))

    # ── 3. Outfit_Fairy: Blossom petal bodice + non-overlapping 6-petal fairy skirt + ballet flats ──
    bm = bmesh.new()
    fairy_bod = [
        (nz + 0.008, 0.078 * sc, 0.068 * sc, -0.004, 0.0, 0),
        (cz + 0.04, 0.144 * sc, 0.104 * sc, 0.010, 0.0, 0),
        (cz - 0.02, 0.130 * sc, 0.110 * sc, 0.016, 0.0, 0),
        (hz + 0.09, 0.108 * sc, 0.090 * sc, 0.014, 0.0, 0),
        (hz + 0.02, 0.130 * sc, 0.104 * sc, 0.012, 0.0, 0),
    ]
    _append_bm(bm, _loft_rings_bmesh(fairy_bod, 28, close_top=True), 0)
    # Inner pastel tulle underskirt strictly inside outer 6-petal overskirt
    fairy_under = [
        (hz + 0.070, 0.114 * sc, 0.096 * sc, 0.013, 0.0, 0),
        (hz - 0.06, 0.205 * sc, 0.184 * sc, 0.006, 0.005, 12),
        (hz - 0.24, 0.268 * sc, 0.240 * sc, 0.000, 0.010, 12),
    ]
    _append_bm(bm, _loft_rings_bmesh(fairy_under, 36, pleat_count=12, pleat_depth=0.03), 1)
    fairy_petals = [
        (hz + 0.075, 0.124 * sc, 0.104 * sc, 0.013, 0.0, 0),
        (hz - 0.03, 0.238 * sc, 0.212 * sc, 0.006, 0.006, 6),
        (hz - 0.16, 0.315 * sc, 0.282 * sc, 0.002, 0.011, 6),
        (hz - 0.27, 0.352 * sc, 0.316 * sc, 0.000, 0.016, 6),
    ]
    _append_bm(bm, _loft_rings_bmesh(fairy_petals, 48, petal_count=6), 0)
    # Staggered upper pastel blossom petal overskirt + floral waist bead accents
    fairy_upper = [
        (hz + 0.082, 0.128 * sc, 0.108 * sc, 0.013, 0.0, 0),
        (hz + 0.00, 0.244 * sc, 0.218 * sc, 0.008, 0.005, 6),
        (hz - 0.11, 0.312 * sc, 0.282 * sc, 0.004, 0.010, 6),
    ]
    _append_bm(bm, _loft_rings_bmesh(fairy_upper, 48, petal_count=6, petal_phase=math.pi / 6.0), 1)
    for bi in range(6):
        ba = bi * (math.pi / 3.0) + 0.3
        ret_f = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.016 * sc)
        for v in ret_f["verts"]:
            v.co = Vector((math.cos(ba) * 0.132 * sc + v.co.x, math.sin(ba) * 0.112 * sc + 0.012 + v.co.y, hz + 0.084 + v.co.z))
            for f in v.link_faces:
                f.material_index = 2 if bi % 2 == 0 else 3
    # Refined petal flutter sleeves (never blocky shoulder balloons)
    _add_sleeve_tube(bm, 1, sh_l + Vector((0.006, 0, 0)), sh_l.lerp(el_l, 0.36), 0.052 * sc, 0.056 * sc, puff=0.016)
    _add_sleeve_tube(bm, 1, sh_r + Vector((-0.006, 0, 0)), sh_r.lerp(el_r, 0.36), 0.052 * sc, 0.056 * sc, puff=0.016)
    _add_bow_to_bmesh(bm, 2, 3, Vector((0.0, 0.118 * sc, hz + 0.090)), facing_y=1.0, scale=0.82)
    _enforce_thigh_clearance(bm, skin_pts, hz, 0.042)
    _add_cute_shoes(bm, 4, 5, tm["ft_l"], tm["to_l"], tm["ft_r"], tm["to_r"], skin_pts=skin_pts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    outfits.append(_create_outfit_obj("Outfit_Fairy", bm, mats, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, True))

    # ── 4. Outfit_BunnyHoodie: Continuous oversized bunny hoodie dress + back floppy-ear hood + candy sneakers ──
    bm = bmesh.new()
    hoodie_rings = [
        (nz + 0.018, 0.088 * sc, 0.078 * sc, -0.004, 0.0, 0),
        (cz + 0.045, 0.165 * sc, 0.122 * sc, 0.008, 0.0, 0),
        (cz - 0.03, 0.160 * sc, 0.130 * sc, 0.012, 0.0, 0),
        (hz + 0.06, 0.172 * sc, 0.144 * sc, 0.010, 0.0, 0),
        (hz - 0.06, 0.222 * sc, 0.192 * sc, 0.006, 0.0, 0),
        (hz - 0.15, 0.252 * sc, 0.220 * sc, 0.002, 0.006, 10),
        (hz - 0.198, 0.264 * sc, 0.232 * sc, 0.000, 0.006, 10),
    ]
    _append_bm(bm, _loft_rings_bmesh(hoodie_rings, 30, close_top=True, ring_mats=[0, 0, 0, 0, 0, 1]), 0, preserve_mats=True)
    # Cozy long sleeves with contrasting pastel ribbed cuffs
    hl_p = arm_obj.data.bones["J_Bip_L_Hand"].head_local
    hr_p = arm_obj.data.bones["J_Bip_R_Hand"].head_local
    _add_sleeve_tube(bm, 0, sh_l + Vector((0.02, 0, 0)), el_l.lerp(hl_p, 0.68), 0.068 * sc, 0.056 * sc, puff=0.018)
    _add_sleeve_tube(bm, 0, sh_r + Vector((-0.02, 0, 0)), el_r.lerp(hr_p, 0.68), 0.068 * sc, 0.056 * sc, puff=0.018)
    _add_sleeve_tube(bm, 1, el_l.lerp(hl_p, 0.66), el_l.lerp(hl_p, 0.80), 0.058 * sc, 0.052 * sc, puff=0.004)
    _add_sleeve_tube(bm, 1, el_r.lerp(hr_p, 0.66), el_r.lerp(hr_p, 0.80), 0.058 * sc, 0.052 * sc, puff=0.004)
    # Sculpted dainty neckline bow + adorable bunny pocket emblem cleanly separated below!
    _add_bow_to_bmesh(bm, 2, 3, Vector((0.0, 0.132 * sc, cz + 0.082)), facing_y=1.0, scale=0.62)
    ret_badge = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=0.032 * sc)
    for v in ret_badge["verts"]:
        v.co = Vector((v.co.x * 1.12, 0.146 * sc + v.co.y * 0.35, cz - 0.045 + v.co.z * 0.92))
        for f in v.link_faces:
            f.material_index = 1
    for bs in (-1.0, 1.0):
        ret_be = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=1.0)
        for v in ret_be["verts"]:
            v.co = Vector((0.014 * bs * sc + v.co.x * 0.009, 0.148 * sc + v.co.y * 0.007, cz - 0.012 + v.co.z * 0.022))
            for f in v.link_faces:
                f.material_index = 1
    ret_bn = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.007)
    for v in ret_bn["verts"]:
        v.co = Vector((v.co.x, 0.157 * sc + v.co.y * 0.45, cz - 0.047 + v.co.z))
        for f in v.link_faces:
            f.material_index = 2
    ret_hd = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
    for v in ret_hd["verts"]:
        v.co = Vector((v.co.x * 0.118, -0.106 + v.co.y * 0.044, nz - 0.062 + v.co.z * 0.048))
        for f in v.link_faces:
            f.material_index = 0
    for side in (-1.0, 1.0):
        ret_ear = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=1.0)
        rot_e = Euler((0.20, 0.12 * side, -0.26 * side), "XYZ").to_matrix()
        for v in ret_ear["verts"]:
            local = Vector((v.co.x * 0.024, v.co.y * 0.012, v.co.z * 0.072))
            v.co = Vector((0.062 * side, -0.124, nz - 0.108)) + rot_e @ local
            for f in v.link_faces:
                f.material_index = 1
    _enforce_thigh_clearance(bm, skin_pts, hz, 0.038)
    _add_cute_shoes(bm, 4, 5, tm["ft_l"], tm["to_l"], tm["ft_r"], tm["to_r"], boot_height=0.06, skin_pts=skin_pts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    outfits.append(_create_outfit_obj("Outfit_BunnyHoodie", bm, mats, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, True))

    return outfits


def _build_extra_hairstyles(hair_obj, arm_obj, hair_mat):
    """Builds 2 cute extra 3D hairstyles (HairTwinTails, HairPrincess) sharing the exact F00_000_Hair_Atlas_HAIR
    material & neutral highlight UV strip of HairDefault so bangs and sculpted locks blend 100% seamlessly."""
    hb = arm_obj.data.bones["J_Bip_C_Head"].head_local.copy()
    head_vg = hair_obj.vertex_groups.get("J_Bip_C_Head")
    head_idx = head_vg.index if head_vg else 0
    locks_mat = hair_mat

    hair_joints = [b for b in arm_obj.data.bones if "HairJoint" in b.name]
    def nearest_hair_vg(obj, pos: Vector):
        best_b = None
        best_d = 999.0
        for b in hair_joints:
            d = (b.head_local - pos).length
            if d < best_d:
                best_d = d
                best_b = b
        if best_b and obj.vertex_groups.get(best_b.name):
            return obj.vertex_groups[best_b.name].index
        return head_idx

    def add_hair_strand_mesh(bm, pts, radii, segs=12):
        uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
        rows = []
        n = len(pts)
        for i in range(n):
            p = Vector(pts[i])
            if i == 0:
                d = (Vector(pts[1]) - p).normalized()
            elif i == n - 1:
                d = (p - Vector(pts[-2])).normalized()
            else:
                d = (Vector(pts[i + 1]) - Vector(pts[i - 1])).normalized()
            ref = Vector((0, 1, 0)) if abs(d.y) < 0.85 else Vector((1, 0, 0))
            u_ax = d.cross(ref).normalized()
            v_ax = u_ax.cross(d).normalized()
            r = radii[i]
            row = []
            for si in range(segs):
                a = si * (2.0 * math.pi / segs)
                pt = p + (u_ax * math.cos(a) * 1.15 + v_ax * math.sin(a) * 0.72) * r
                row.append(bm.verts.new(pt))
            rows.append(row)
        for i in range(n - 1):
            # Map v inside [0.06, 0.21] (root-to-highlight silk band in F00_000_Hair_Atlas_HAIR) and u in [0.56, 0.76]
            v0 = 0.08 + 0.12 * math.sin((i / max(1, n - 1)) * math.pi)
            v1 = 0.08 + 0.12 * math.sin(((i + 1) / max(1, n - 1)) * math.pi)
            for si in range(segs):
                sn = (si + 1) % segs
                f = bm.faces.new((rows[i][si], rows[i][sn], rows[i + 1][sn], rows[i + 1][si]))
                u0 = 0.56 + 0.18 * (si / segs)
                u1 = 0.56 + 0.18 * ((si + 1) / segs)
                f.loops[0][uv_layer].uv = (u0, v0)
                f.loops[1][uv_layer].uv = (u1, v0)
                f.loops[2][uv_layer].uv = (u1, v1)
                f.loops[3][uv_layer].uv = (u0, v1)
        tip = bm.verts.new(Vector(pts[-1]))
        for si in range(segs):
            sn = (si + 1) % segs
            f = bm.faces.new((rows[-1][si], rows[-1][sn], tip))
            for lp in f.loops:
                lp[uv_layer].uv = (0.64, 0.08)

    # 1. HairTwinTails: cute ribbon scrunchie hair-ties + downward-sweeping curled S-wave tails (zero flat top stick!)
    tt_obj = hair_obj.copy()
    tt_obj.data = hair_obj.data.copy()
    tt_obj.name = "HairTwinTails"
    bpy.context.scene.collection.objects.link(tt_obj)

    bm_tails = bmesh.new()
    for side in (-1.0, 1.0):
        base = Vector((0.088 * side, -0.026, hb.z + 0.108))
        # Cute braided hair tie rings wrapping the twin-tail root cleanly!
        for r_off in (-0.006, 0.005):
            ret_tie = bmesh.ops.create_uvsphere(bm_tails, u_segments=14, v_segments=10, radius=0.021)
            for v in ret_tie["verts"]:
                v.co = base + Vector((0.010 * side, 0.0, r_off)) + Vector((v.co.x * 0.72, v.co.y * 0.92, v.co.z * 0.78))
            uv_l = bm_tails.loops.layers.uv.get("UVMap") or bm_tails.loops.layers.uv.new("UVMap")
            for v in ret_tie["verts"]:
                for f in v.link_faces:
                    for lp in f.loops:
                        lp[uv_l].uv = (0.64, 0.18)
        for off_y, off_z, rad_s, len_m in ((0.0, 0.0, 1.32, 0.45), (0.018, -0.008, 1.02, 0.39), (-0.018, -0.009, 1.05, 0.41)):
            pts = []
            rads = []
            steps = 13
            for si in range(steps):
                t = si / (steps - 1)
                arch_x = (0.014 + 0.084 * math.sin(t * math.pi * 0.72) - 0.014 * math.sin(t * math.pi * 2.0)) * side
                arch_y = off_y - 0.030 * t - 0.016 * math.sin(t * math.pi * 1.6)
                arch_z = off_z + 0.010 * math.sin(t * math.pi) * (1.0 - t) - t * len_m
                pts.append(base + Vector((arch_x, arch_y, arch_z)))
                rad = (0.014 + 0.022 * math.sin(t * math.pi * 0.85)) * (1.0 - 0.72 * (t ** 2.1)) * rad_s
                rads.append(max(0.004, rad))
            add_hair_strand_mesh(bm_tails, pts, rads, segs=12)
    bmesh.ops.recalc_face_normals(bm_tails, faces=bm_tails.faces)
    tails_mesh = bpy.data.meshes.new("TwinTailsLocks")
    bm_tails.to_mesh(tails_mesh)
    bm_tails.free()
    tails_mesh.materials.append(locks_mat)
    tails_obj = bpy.data.objects.new("HairTwinTailsLocks", tails_mesh)
    bpy.context.scene.collection.objects.link(tails_obj)
    for vg in tt_obj.vertex_groups:
        tails_obj.vertex_groups.new(name=vg.name)
    hv_l = nearest_hair_vg(tails_obj, Vector((-0.11, -0.06, hb.z + 0.12)))
    hv_r = nearest_hair_vg(tails_obj, Vector((0.11, -0.06, hb.z + 0.12)))
    tv_head = tails_obj.vertex_groups.get("J_Bip_C_Head").index
    for v in tails_obj.data.vertices:
        spr = smoothstep(hb.z + 0.12, hb.z - 0.35, v.co.z) * 0.18
        hv = hv_l if v.co.x < 0 else hv_r
        tails_obj.vertex_groups[tv_head].add([v.index], 1.0 - spr, "REPLACE")
        if hv != tv_head and spr > 1e-4:
            tails_obj.vertex_groups[hv].add([v.index], spr, "ADD")
    tails_obj.parent = arm_obj
    mod_t = tails_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod_t.object = arm_obj
    mod_t.use_vertex_groups = True

    bpy.ops.object.select_all(action="DESELECT")
    tt_obj.select_set(True)
    tails_obj.select_set(True)
    bpy.context.view_layer.objects.active = tt_obj
    bpy.ops.object.join()
    ensure_uvs_and_smooth(tt_obj)

    # 2. HairPrincess: Full glossy long princess back curtain + cute shoulder-framing side locks!
    pr_obj = hair_obj.copy()
    pr_obj.data = hair_obj.data.copy()
    pr_obj.name = "HairPrincess"
    bpy.context.scene.collection.objects.link(pr_obj)
    bm_pr = bmesh.new()
    uv_pr = bm_pr.loops.layers.uv.new("UVMap")
    n_arc = 24
    n_down = 12
    rows_pr = []
    for di in range(n_down):
        tv = di / (n_down - 1)
        z = hb.z + 0.145 - tv * 0.44
        flare = 1.0 + 0.16 * math.sin(tv * math.pi * 0.82)
        row = []
        for ai in range(n_arc):
            tu = ai / (n_arc - 1)
            ang = (tu * 2.0 - 1.0) * 1.56
            rx = 0.114 * flare
            ry = 0.088 * (1.0 + 0.09 * tv)
            wave = 0.010 * math.sin(tu * math.pi * 6.0 + tv * 4.2) * smoothstep(0.18, 1.0, tv)
            # Rounded princess V-taper + gentle tuck clear of back wing stems!
            center_dip = -0.022 * (math.cos(ang) ** 2) * smoothstep(0.42, 1.0, tv)
            edge_lift = 0.096 * ((abs(tu * 2.0 - 1.0)) ** 1.55) * smoothstep(0.32, 1.0, tv)
            x = math.sin(ang) * rx + 0.006 * math.sin(tv * 6.0 + tu * 4.0) * math.sin(ang)
            y = -0.068 - math.cos(ang) * (ry + 0.018 * tv) + wave - center_dip * 0.35
            row.append(bm_pr.verts.new((x, y, z + edge_lift)))
        rows_pr.append(row)
    for di in range(n_down - 1):
        v0 = 0.08 + 0.12 * math.sin((di / (n_down - 1)) * math.pi)
        v1 = 0.08 + 0.12 * math.sin(((di + 1) / (n_down - 1)) * math.pi)
        for ai in range(n_arc - 1):
            f = bm_pr.faces.new((rows_pr[di][ai], rows_pr[di][ai + 1], rows_pr[di + 1][ai + 1], rows_pr[di + 1][ai]))
            u0 = 0.56 + 0.18 * (ai / (n_arc - 1))
            u1 = 0.56 + 0.18 * ((ai + 1) / (n_arc - 1))
            f.loops[0][uv_pr].uv = (u0, v0)
            f.loops[1][uv_pr].uv = (u1, v0)
            f.loops[2][uv_pr].uv = (u1, v1)
            f.loops[3][uv_pr].uv = (u0, v1)
    # Soft cheek-hugging & ear-bridging side curls (closes 3/4 ear V-gap, zero sleeve clipping!)
    for side in (-1.0, 1.0):
        for off_y_f, r_s in ((0.022, 1.0), (-0.014, 0.9)):
            pts_h = []
            rads_h = []
            for si in range(7):
                t = si / 6.0
                pts_h.append(Vector((
                    (0.094 + 0.008 * math.sin(t * math.pi) - 0.012 * t) * side,
                    off_y_f - 0.022 * t,
                    hb.z + 0.082 - t * 0.105,
                )))
                rads_h.append(max(0.003, 0.016 * r_s * (1.0 - 0.72 * (t ** 1.5))))
            add_hair_strand_mesh(bm_pr, pts_h, rads_h, segs=10)
    bmesh.ops.recalc_face_normals(bm_pr, faces=bm_pr.faces)
    pr_locks_m = bpy.data.meshes.new("PrincessLocks")
    bm_pr.to_mesh(pr_locks_m)
    bm_pr.free()
    pr_locks_m.materials.append(locks_mat)
    pr_locks = bpy.data.objects.new("HairPrincessLocks", pr_locks_m)
    bpy.context.scene.collection.objects.link(pr_locks)
    for vg in pr_obj.vertex_groups:
        pr_locks.vertex_groups.new(name=vg.name)
    hv_back = nearest_hair_vg(pr_locks, Vector((0.0, -0.11, hb.z + 0.05)))
    pv_head = pr_locks.vertex_groups.get("J_Bip_C_Head").index
    for v in pr_locks.data.vertices:
        spr = smoothstep(hb.z + 0.08, hb.z - 0.35, v.co.z) * 0.16
        pr_locks.vertex_groups[pv_head].add([v.index], 1.0 - spr, "REPLACE")
        if hv_back != pv_head and spr > 1e-4:
            pr_locks.vertex_groups[hv_back].add([v.index], spr, "ADD")
    pr_locks.parent = arm_obj
    mod_p = pr_locks.modifiers.new(name="Armature", type="ARMATURE")
    mod_p.object = arm_obj
    mod_p.use_vertex_groups = True

    bpy.ops.object.select_all(action="DESELECT")
    pr_obj.select_set(True)
    pr_locks.select_set(True)
    bpy.context.view_layer.objects.active = pr_obj
    bpy.ops.object.join()
    ensure_uvs_and_smooth(pr_obj)

    return [tt_obj, pr_obj]


def _add_feminine_hime_bob(hair_obj, arm_obj, is_fairy: bool):
    """Adds soft rounded cheek-framing girl hime curls & dainty nape wave to HairDefault so EVEN the short cut
    looks 100% undeniably feminine and cute (zero boy-bowl look!)."""
    hb = arm_obj.data.bones["J_Bip_C_Head"].head_local.copy()
    hair_mat = hair_obj.data.materials[0] if hair_obj.data.materials else None
    if hair_mat is None:
        return
    bm_b = bmesh.new()
    uv_l = bm_b.loops.layers.uv.new("UVMap")
    def _tube(pts, rads, segs=10):
        rows = []
        n = len(pts)
        for i in range(n):
            p = Vector(pts[i])
            d = (Vector(pts[1]) - p).normalized() if i == 0 else ((p - Vector(pts[-2])).normalized() if i == n - 1 else (Vector(pts[i + 1]) - Vector(pts[i - 1])).normalized())
            ref = Vector((0, 1, 0)) if abs(d.y) < 0.85 else Vector((1, 0, 0))
            u_ax = d.cross(ref).normalized()
            v_ax = u_ax.cross(d).normalized()
            row = [bm_b.verts.new(p + (u_ax * math.cos(si * TAU_B / segs) * 1.15 + v_ax * math.sin(si * TAU_B / segs) * 0.78) * rads[i]) for si in range(segs)]
            rows.append(row)
        for i in range(n - 1):
            for si in range(segs):
                sn = (si + 1) % segs
                f = bm_b.faces.new((rows[i][si], rows[i][sn], rows[i + 1][sn], rows[i + 1][si]))
                for lp in f.loops:
                    lp[uv_l].uv = (0.62, 0.14)
    TAU_B = 2.0 * math.pi
    bob_len = 0.165 if is_fairy else 0.145
    for side in (-1.0, 1.0):
        for off_y, mul in ((0.032, 1.0), (0.008, 0.86)):
            pts = []
            rads = []
            for si in range(8):
                t = si / 7.0
                pts.append(Vector((
                    (0.088 + 0.012 * math.sin(t * math.pi) - 0.018 * t * t) * side,
                    off_y - 0.016 * t,
                    hb.z + 0.078 - t * bob_len,
                )))
                rads.append(max(0.005, 0.020 * (1.0 - 0.65 * t * t) * mul))
            _tube(pts, rads, 10)
    bmesh.ops.recalc_face_normals(bm_b, faces=bm_b.faces)
    m_bob = bpy.data.meshes.new("GirlBobLocks")
    bm_b.to_mesh(m_bob)
    bm_b.free()
    m_bob.materials.append(hair_mat)
    bob_obj = bpy.data.objects.new("GirlBobTemp", m_bob)
    bpy.context.scene.collection.objects.link(bob_obj)
    head_vg = bob_obj.vertex_groups.new(name="J_Bip_C_Head")
    head_vg.add([v.index for v in bob_obj.data.vertices], 1.0, "REPLACE")
    bob_obj.parent = arm_obj
    mod_b = bob_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod_b.object = arm_obj
    mod_b.use_vertex_groups = True
    bpy.ops.object.select_all(action="DESELECT")
    hair_obj.select_set(True)
    bob_obj.select_set(True)
    bpy.context.view_layer.objects.active = hair_obj
    bpy.ops.object.join()


def _style_sister_girl(face_obj, hair_obj, arm_obj):
    """Creates Character #2 as a distinct cheerful parted-bangs co-star with signature ahoge & heart-shaped cheeks."""
    _add_feminine_hime_bob(hair_obj, arm_obj, True)
    hb = arm_obj.data.bones["J_Bip_C_Head"].head_local.copy()
    hair_mat = hair_obj.data.materials[0] if hair_obj.data.materials else None
    for v in face_obj.data.vertices:
        if v.co.z < hb.z + 0.045 and v.co.y > 0.04:
            v.co.x *= 0.960
    face_obj.data.update()
    # Add cute parted side sweep & playful curved crown ahoge lock so Char #2 has a distinct silhouette!
    if hair_mat is not None:
        crown_z = max(v.co.z for v in hair_obj.data.vertices if abs(v.co.x) < 0.055 and abs(v.co.y) < 0.055)
        bm_ah = bmesh.new()
        uv_l = bm_ah.loops.layers.uv.new("UVMap")
        def _strand(pts, rads, segs=9):
            rows = []
            for i, p_raw in enumerate(pts):
                p = Vector(p_raw)
                d = (Vector(pts[1]) - p).normalized() if i == 0 else ((p - Vector(pts[-2])).normalized() if i == len(pts) - 1 else (Vector(pts[i + 1]) - Vector(pts[i - 1])).normalized())
                ref = Vector((0, 1, 0)) if abs(d.y) < 0.85 else Vector((1, 0, 0))
                u_ax = d.cross(ref).normalized()
                v_ax = u_ax.cross(d).normalized()
                rows.append([bm_ah.verts.new(p + (u_ax * math.cos(si * 6.28318 / segs) + v_ax * math.sin(si * 6.28318 / segs) * 0.72) * rads[i]) for si in range(segs)])
            for i in range(len(pts) - 1):
                for si in range(segs):
                    sn = (si + 1) % segs
                    f = bm_ah.faces.new((rows[i][si], rows[i][sn], rows[i + 1][sn], rows[i + 1][si]))
                    for lp in f.loops:
                        lp[uv_l].uv = (0.63, 0.16)
        _strand([(0.0, 0.010, crown_z - 0.012), (0.016, 0.018, crown_z + 0.042), (0.048, 0.010, crown_z + 0.058), (0.072, 0.002, crown_z + 0.036)], [0.009, 0.010, 0.007, 0.002], 8)
        _strand([(0.015, 0.088, hb.z + 0.118), (0.048, 0.095, hb.z + 0.088), (0.074, 0.078, hb.z + 0.046), (0.084, 0.058, hb.z + 0.005)], [0.012, 0.014, 0.011, 0.004], 8)
        bmesh.ops.recalc_face_normals(bm_ah, faces=bm_ah.faces)
        m_ah = bpy.data.meshes.new("SisterSignLocks")
        bm_ah.to_mesh(m_ah); bm_ah.free()
        m_ah.materials.append(hair_mat)
        ah_obj = bpy.data.objects.new("SisterSignTemp", m_ah)
        bpy.context.scene.collection.objects.link(ah_obj)
        ah_obj.vertex_groups.new(name="J_Bip_C_Head").add([v.index for v in ah_obj.data.vertices], 1.0, "REPLACE")
        ah_obj.parent = arm_obj
        mod_a = ah_obj.modifiers.new(name="Armature", type="ARMATURE")
        mod_a.object = arm_obj; mod_a.use_vertex_groups = True
        bpy.ops.object.select_all(action="DESELECT")
        hair_obj.select_set(True); ah_obj.select_set(True)
        bpy.context.view_layer.objects.active = hair_obj
        bpy.ops.object.join()


def _transplant_lingfeng_head(arm_obj, hair_obj, old_face):
    """Legacy wrapper replaced by genuine feminine character styling so zero masculine face/hair enters Dress-Up."""
    _style_sister_girl(old_face, hair_obj, arm_obj)
    return hair_obj


def _polish_character_textures(body_obj, face_obj, hair_obj, arm_obj, is_lingfeng: bool):
    """Paints Body_00_SKIN dark knee socks into shader-recolorable pure blue (so palette['socks'] paints
    creamy pastel stockings!), adds soft rosy cheek blush to Face_00_SKIN, and brightens/harmonizes eyes & hair."""
    import numpy as _np
    hb = arm_obj.data.bones["J_Bip_C_Head"].head_local.copy()

    # 1. Convert dark sock region in lower half of Body_00_SKIN to pure blue -> shader skin_legs tints cleanly!
    for m in body_obj.data.materials:
        if m and ("skin" in m.name.lower() or "body" in m.name.lower()) and m.use_nodes:
            for nd in m.node_tree.nodes:
                if nd.type == "TEX_IMAGE" and nd.image and nd.image.size[0] >= 512:
                    W, H = nd.image.size[0], nd.image.size[1]
                    arr = _np.array(nd.image.pixels[:]).reshape(H, W, 4)
                    lo_h = int(H * 0.445)
                    sub = arr[:lo_h, :, :3]
                    mean_rgb = sub.mean(axis=2)
                    max_rgb = sub.max(axis=2)
                    # Smooth transition across dark sock mask (never touches warm peach leg skin mean ~0.82)
                    mask_t = _np.clip((0.46 - mean_rgb) / 0.16, 0.0, 1.0) * (max_rgb < 0.50)
                    if mask_t.max() > 0.01:
                        target_b = _np.array([0.08, 0.16, 0.96], dtype=sub.dtype)
                        sub[:] = sub * (1.0 - mask_t[..., None]) + target_b[None, None, :] * mask_t[..., None]
                        arr[:lo_h, :, :3] = sub
                        nd.image.pixels.foreach_set(arr.ravel().tolist())
                        nd.image.update()

    # 2. Sample exact left/right cheek UVs on Face and blend gentle warm anime rosy blush + eye clarity
    bm_f = bmesh.new()
    bm_f.from_mesh(face_obj.data)
    uv_f = bm_f.loops.layers.uv.get("UVMap")
    cheek_uvs = { -1: [], 1: [] }
    if uv_f:
        for f in bm_f.faces:
            c = f.calc_center_median()
            if c.y > 0.055 and (hb.z + 0.036) < c.z < (hb.z + 0.082) and 0.024 < abs(c.x) < 0.058:
                u = sum(lp[uv_f].uv.x for lp in f.loops) / len(f.loops)
                v = sum(lp[uv_f].uv.y for lp in f.loops) / len(f.loops)
                cheek_uvs[-1 if c.x < 0.0 else 1].append((u, v))
    bm_f.free()

    for m in face_obj.data.materials:
        if not (m and m.use_nodes):
            continue
        ml = m.name.lower()
        for nd in m.node_tree.nodes:
            if nd.type != "TEX_IMAGE" or not nd.image:
                continue
            W, H = nd.image.size[0], nd.image.size[1]
            arr = _np.array(nd.image.pixels[:]).reshape(H, W, 4)
            if "face" in ml and "skin" in ml and W >= 256:
                yy, xx = _np.mgrid[0:H, 0:W]
                for side in (-1, 1):
                    pts_uv = cheek_uvs[side]
                    if not pts_uv:
                        continue
                    cu = sum(p[0] for p in pts_uv) / len(pts_uv) * W
                    cv = sum(p[1] for p in pts_uv) / len(pts_uv) * H
                    r_u = W * 0.052
                    r_v = H * 0.032
                    d2 = ((xx - cu) / r_u) ** 2 + ((yy - cv) / r_v) ** 2
                    blush_a = (0.34 if is_lingfeng else 0.28) * _np.exp(-d2 * 1.40) * (d2 < 3.6)
                    skin_m = (arr[:, :, 0] > 0.60) & (arr[:, :, 1] > 0.45)
                    blush_a = blush_a * skin_m
                    blush_col = _np.array([1.0, 0.48, 0.58], dtype=arr.dtype)
                    arr[:, :, :3] = arr[:, :, :3] * (1.0 - blush_a[..., None]) + blush_col[None, None, :] * blush_a[..., None]
                nd.image.pixels.foreach_set(arr.ravel().tolist())
                nd.image.update()
            elif "eyelines" in ml or "facebrow" in ml:
                # Lush dark espresso-berry upper eyelashes & curved sweet brows so eyes look unmistakably feminine!
                arr[:, :, :3] = _np.clip(arr[:, :, :3] * 0.42 + _np.array([0.10, 0.04, 0.06]), 0.0, 1.0)
                nd.image.pixels.foreach_set(arr.ravel().tolist())
                nd.image.update()
            elif "facemouth" in ml:
                # Sweet cherry-rose lip tint
                arr[:, :, :3] = _np.clip(arr[:, :, :3] * 0.72 + _np.array([0.18, -0.02, 0.04]), 0.0, 1.0)
                nd.image.pixels.foreach_set(arr.ravel().tolist())
                nd.image.update()
            elif "eyeopaque" in ml:
                # Clear bright sclera + rich jewel-depth iris gradient preserving deep upper-lid shadow & pupil!
                lum = arr[:, :, :3].mean(axis=2)
                sat = arr[:, :, :3].max(axis=2) - arr[:, :, :3].min(axis=2)
                sclera_m = (sat < 0.09) & (lum > 0.36)
                arr[sclera_m, :3] = _np.clip(arr[sclera_m, :3] * 1.18 + 0.16, 0.90, 1.0)
                iris_m = (~sclera_m) & (lum > 0.07)
                yy_e = _np.linspace(0.0, 1.0, H)[:, None]
                lid_shade = 0.62 + 0.42 * yy_e
                if is_lingfeng:
                    amethyst = _np.array([0.52, 0.36, 0.92], dtype=arr.dtype)
                    arr[iris_m, :3] = _np.clip((arr[iris_m, :3] * 0.45 + amethyst * 0.55) * lid_shade[iris_m[:, 0] if False else 0:1].mean() if False else (arr[iris_m, :3] * 0.45 + amethyst * 0.55) * 0.88, 0.06, 0.95)
                else:
                    emerald_aqua = _np.array([0.24, 0.66, 0.62], dtype=arr.dtype)
                    arr[iris_m, :3] = _np.clip((arr[iris_m, :3] * 0.62 + emerald_aqua * 0.38) * 0.88, 0.05, 0.94)
                # Keep deep upper-iris shadow across top third of iris texture cleanly via 2D mask
                top_sh = _np.clip(0.56 + 0.46 * _np.broadcast_to(yy_e, (H, W)), 0.56, 1.02)
                arr[:, :, :3] = _np.where(iris_m[..., None], _np.clip(arr[:, :, :3] * top_sh[..., None], 0.04, 0.94), arr[:, :, :3])
                nd.image.pixels.foreach_set(arr.ravel().tolist())
                nd.image.update()
            elif "eyehighlight" in ml:
                hi_m = arr[:, :, 3] > 0.02
                arr[hi_m, :3] = 1.0
                nd.image.pixels.foreach_set(arr.ravel().tolist())
                nd.image.update()

    # 3. Warm glossy sakura-rose-blond & pastel lavender-pearl hair palettes (never stark white!)
    if hair_obj:
        for m in hair_obj.data.materials:
            if m and m.use_nodes:
                for nd in m.node_tree.nodes:
                    if nd.type == "TEX_IMAGE" and nd.image and nd.image.size[0] >= 256:
                        arr = _np.array(nd.image.pixels[:]).reshape(-1, 4)
                        lum = 0.3 * arr[:, 0] + 0.59 * arr[:, 1] + 0.11 * arr[:, 2]
                        smooth_l = _np.clip(0.46 + lum * 0.46, 0.44, 0.95)
                        for c_i in range(3):
                            arr[:, c_i] = smooth_l + (arr[:, c_i] - lum) * 0.45
                        if not is_lingfeng:
                            # Warm creamy strawberry-blond rose sheen
                            arr[:, 0] = _np.clip(arr[:, 0] * 1.06, 0.0, 1.0)
                            arr[:, 1] = _np.clip(arr[:, 1] * 0.84, 0.0, 1.0)
                            arr[:, 2] = _np.clip(arr[:, 2] * 0.89, 0.0, 1.0)
                        else:
                            # Dreamy pastel lavender-orchid fairy sheen
                            arr[:, 0] = _np.clip(arr[:, 0] * 0.96, 0.0, 1.0)
                            arr[:, 1] = _np.clip(arr[:, 1] * 0.82, 0.0, 1.0)
                            arr[:, 2] = _np.clip(arr[:, 2] * 1.05, 0.0, 1.0)
                        nd.image.pixels.foreach_set(arr.ravel().tolist())
                        nd.image.update()


def build_character(src_rel: str, dst_name: str, is_lingfeng: bool):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Always build from Muyu's hole-free full-body skin + rig, then transplant Lingfeng's head/face/hair for char 2!
    bpy.ops.import_scene.gltf(filepath=os.path.join(REPO_ROOT, "assets/chars/muyu_pro.glb"))

    for obj in list(bpy.data.objects):
        low = obj.name.lower()
        if low.startswith("icosphere") or "skywake" in low or "aero" in low:
            bpy.data.objects.remove(obj, do_unlink=True)

    arm_obj = bpy.data.objects["Armature"]
    body_obj = bpy.data.objects["Body"]
    hair_obj = bpy.data.objects["Hair001"]
    hair_obj.name = "HairDefault"
    hb_pre = arm_obj.data.bones["J_Bip_C_Head"].head_local.copy()
    base_crown_z = max(v.co.z for v in hair_obj.data.vertices if abs(v.co.x) < 0.055 and abs(v.co.y) < 0.055)
    if is_lingfeng:
        hair_obj = _transplant_lingfeng_head(arm_obj, hair_obj, bpy.data.objects["Face"])
    else:
        _add_feminine_hime_bob(hair_obj, arm_obj, False)
    # Remove Muyu's baked-in red "7" hairpin UV island on BOTH girls so custom 3D accessories & hair dyes never clash!
    bm_mh = bmesh.new()
    bm_mh.from_mesh(hair_obj.data)
    uv_mh = bm_mh.loops.layers.uv.get("UVMap")
    if uv_mh:
        clip_faces = []
        for f in bm_mh.faces:
            if f.loops and f.loops[0][uv_mh].uv.x < 0.42 and f.loops[0][uv_mh].uv.y > 0.48:
                clip_faces.append(f)
        if clip_faces:
            bmesh.ops.delete(bm_mh, geom=clip_faces, context="FACES")
        bm_mh.to_mesh(hair_obj.data)
    bm_mh.free()

    # Use actual hair material for sculpted locks
    hair_mat = hair_obj.data.materials[0] if hair_obj.data.materials else make_mat("DressHairMat", (0.95, 0.90, 0.95), roughness=0.42)

    # Snapshot KD-Trees BEFORE splitting Body into BodySkin + Outfit_Sailor (using seam-clean Muyu scale!)
    kd_all, entries_body, kd_skirt, entries_skirt, skin_pts, _ = build_reference_kd(body_obj, arm_obj, False)

    # Standardized Dress-Up Palette Materials (6 zones)
    m_pri = make_mat("DressPrimary", (1.0, 0.55, 0.72), roughness=0.42)
    m_sec = make_mat("DressSecondary", (1.0, 0.95, 0.97), roughness=0.46)
    m_rib = make_mat("DressRibbon", (1.0, 0.31, 0.55), roughness=0.32)
    m_trim = make_mat("DressTrim", (1.0, 0.85, 0.49), metallic=0.45, roughness=0.26)
    m_shoe = make_mat("ShoesMain", (1.0, 0.44, 0.65), roughness=0.32)
    m_sbow = make_mat("ShoesBow", (1.0, 0.97, 0.98), roughness=0.36)
    outfit_mats = [m_pri, m_sec, m_rib, m_trim, m_shoe, m_sbow]

    # Duplicate Body -> Outfit_Sailor (keep ONLY Tops, Bottoms, Shoes)
    sailor_obj = body_obj.copy()
    sailor_obj.data = body_obj.data.copy()
    sailor_obj.name = "Outfit_Sailor"
    bpy.context.scene.collection.objects.link(sailor_obj)

    # On BodySkin: keep ONLY Skin & Hair cap, AND smoothly tuck hidden toes/soles inside shoes (ZERO shoe pokethrough!)
    bm_skin = bmesh.new()
    bm_skin.from_mesh(body_obj.data)
    drop_skin_mats = {
        i for i, m in enumerate(body_obj.data.materials)
        if m and ("tops" in m.name.lower() or "bottoms" in m.name.lower() or "shoes" in m.name.lower() or (is_lingfeng and "hair" in m.name.lower()))
    }
    del_f = [f for f in bm_skin.faces if f.material_index in drop_skin_mats]
    if del_f:
        bmesh.ops.delete(bm_skin, geom=del_f, context="FACES")
    ft_l_pos = arm_obj.data.bones["J_Bip_L_Foot"].head_local.copy()
    ft_r_pos = arm_obj.data.bones["J_Bip_R_Foot"].head_local.copy()
    for v in bm_skin.verts:
        fp_s = ft_l_pos if v.co.x < 0.0 else ft_r_pos
        if v.co.z < fp_s.z - 0.006:
            t_in = smoothstep(fp_s.z - 0.006, fp_s.z - 0.042, v.co.z)
            # Pull buried foot/toe firmly inside closed shoe shell so zero black sliver protrudes
            target_x = fp_s.x
            target_y = fp_s.y + 0.025
            v.co.x = v.co.x + (target_x - v.co.x) * (0.58 * t_in)
            v.co.y = v.co.y + (target_y - v.co.y) * (0.55 * t_in)
            v.co.z = max(v.co.z, 0.038 if v.co.y > fp_s.y + 0.02 else 0.028)
    bm_skin.to_mesh(body_obj.data)
    bm_skin.free()
    body_obj.name = "BodySkin"

    # On Outfit_Sailor: keep cloth/shoes + add a cute sculpted contrasting DressRibbon sailor bow & gold trim!
    tops_idx = next((i for i, m in enumerate(sailor_obj.data.materials) if m and "tops" in m.name.lower()), -1)
    bots_idx = next((i for i, m in enumerate(sailor_obj.data.materials) if m and "bottoms" in m.name.lower()), -1)
    shoe_idx = next((i for i, m in enumerate(sailor_obj.data.materials) if m and "shoes" in m.name.lower()), -1)
    keep_indices = {i for i in (tops_idx, bots_idx, shoe_idx) if i >= 0}
    bm_s = bmesh.new()
    bm_s.from_mesh(sailor_obj.data)
    del_s = [f for f in bm_s.faces if f.material_index not in keep_indices]
    if del_s:
        bmesh.ops.delete(bm_s, geom=del_s, context="FACES")
    cz_s = arm_obj.data.bones["J_Bip_C_UpperChest"].head_local.z
    nz_s = arm_obj.data.bones["J_Bip_C_Neck"].head_local.z
    sh_ls = arm_obj.data.bones["J_Bip_L_UpperArm"].head_local
    sh_rs = arm_obj.data.bones["J_Bip_R_UpperArm"].head_local
    for f in bm_s.faces:
        c = f.calc_center_median()
        if f.material_index == bots_idx:
            f.material_index = 0
        elif f.material_index == tops_idx:
            # Smoothly paint the existing curved V-neck sailor collar & back cape directly on body mesh (ZERO intersecting collar sheets!)
            if c.z > cz_s + 0.025 and (c.y < 0.030 or (c.y > 0.040 and abs(c.x) < 0.068)):
                f.material_index = 2
            else:
                f.material_index = 1
        elif f.material_index == shoe_idx:
            f.material_index = 4
        else:
            f.material_index = 0
    _add_bow_to_bmesh(bm_s, 2, 3, Vector((0.0, 0.152, cz_s + 0.032)), facing_y=1.0, scale=0.92)
    # Sculpt crisp contrasting DressRibbon sailor shoulder trim & DressSecondary twin collar stripes cleanly flush above collar!
    for side in (-1.0, 1.0):
        trim_pts = [
            Vector((0.012 * side, 0.132, cz_s + 0.044)),
            Vector((0.068 * side, 0.092, nz_s - 0.018)),
            Vector((0.098 * side, -0.020, nz_s - 0.014)),
            Vector((0.086 * side, -0.105, cz_s + 0.036)),
            Vector((0.0, -0.112, cz_s + 0.032)),
        ]
        _add_tube_to_bmesh(bm_s, 2, trim_pts, 0.0085, segs=7)
        for p_i in range(len(trim_pts)):
            trim_pts[p_i] = trim_pts[p_i] + Vector((-0.008 * side, 0.003, 0.006))
        _add_tube_to_bmesh(bm_s, 1, trim_pts, 0.0045, segs=6)
    bm_s.to_mesh(sailor_obj.data)
    bm_s.free()
    sailor_obj.data.materials.clear()
    for m in outfit_mats:
        sailor_obj.data.materials.append(m)
    transfer_weights(sailor_obj, body_obj, arm_obj, kd_all, entries_body, kd_skirt, entries_skirt, is_skirt_obj=True)
    ensure_uvs_and_smooth(sailor_obj)

    # Polish textures (pastel socks, rosy blush, bright clear eyes & warm hair)
    face_final = bpy.data.objects["Face"]
    _polish_character_textures(body_obj, face_final, hair_obj, arm_obj, is_lingfeng)

    # Build the 4 new sculpted 3D Outfits!
    build_all_outfits(body_obj, arm_obj, outfit_mats, False, kd_all, entries_body, kd_skirt, entries_skirt, skin_pts)

    # Build 2 extra hairstyles on Muyu & Lingfeng
    _build_extra_hairstyles(hair_obj, arm_obj, hair_mat)

    # Measure exact crown / clean +X temple / upper back / right hand 6-DOF sockets!
    hb = arm_obj.data.bones["J_Bip_C_Head"].head_local.copy()
    uc = arm_obj.data.bones["J_Bip_C_UpperChest"].head_local.copy()
    hr = arm_obj.data.bones["J_Bip_R_Hand"].head_local.copy()
    crown_z = base_crown_z
    # Sample outermost hair surface along front-right temple so clips sit cleanly outside ALL hair bangs
    temple_r_vs = [v.co for v in hair_obj.data.vertices if 0.052 < v.co.x < 0.145 and 0.042 < v.co.y < 0.135 and (hb.z + 0.095) < v.co.z < (hb.z + 0.155)]
    temple_r_pt = max(temple_r_vs, key=lambda c: (c.x * 0.85 + c.y * 1.15)) if temple_r_vs else Vector((0.098, 0.096, hb.z + 0.122))

    def add_sock(sname: str, arm_local_loc: Vector, rot_xyz=(0.0, 0.0, 0.0)):
        emp = bpy.data.objects.new(sname, None)
        emp.empty_display_type = "PLAIN_AXES"
        emp.empty_display_size = 0.05
        emp.location = arm_obj.matrix_world @ arm_local_loc
        emp.rotation_mode = "XYZ"
        emp.rotation_euler = Euler(rot_xyz, "XYZ")
        bpy.context.scene.collection.objects.link(emp)

    add_sock("Socket_HeadCrown", Vector((0.0, 0.002, crown_z - 0.004)))
    add_sock("Socket_HeadTempleL", Vector((temple_r_pt.x + 0.014, temple_r_pt.y + 0.016, hb.z + 0.132)))
    add_sock("Socket_BackMount", Vector((0.0, -0.168, uc.z + 0.024)))
    add_sock("Socket_GripR", hr + Vector((0.068, 0.0, 0.0)))

    # Bake silky-smooth 2-bone IK + Bezier Idol Dance Animations directly onto Armature NLA
    add_dance_anims.bake_all_dance_animations(arm_obj)

    # Ensure every mesh has valid UVs & smooth shading
    for obj in bpy.context.scene.objects:
        ensure_uvs_and_smooth(obj)

    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, dst_name)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_extras=True,
        export_apply=False,
    )
    print(f"EXPORTED CHARACTER: {out_path}")


def main():
    build_character("assets/chars/muyu_pro.glb", "dressup_muyu.glb", False)
    build_character("assets/chars/lingfeng_pro.glb", "dressup_lingfeng.glb", True)
    print("ALL_DRESSUP_CHARS_COMPLETE")


if __name__ == "__main__":
    main()
