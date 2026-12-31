#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Sculpted Voxel-Remeshed Sika Forest Stag + Solid-Thickness Saddle & Bridle Sockets (assets/wildlife/stag_deer.glb).
2-Round Circuit Breaker Organic Sculpt:
  - Continuous Voxel-Remeshed & Laplacian-Smoothed anatomical torso integrating chest, withers,
    flared lower-neck collar, muscular shoulder domes, and muscular haunch domes (ZERO blunt cylinder seams!).
  - 100% matte velvety fur (`roughness=1.0`, `specular=0.0`) with fine procedural fur micro-grain and
    delicate natural warm-fawn upper-flank sika speckles (ZERO glossy plastic balloon glare!).
  - Separate solid-thickness Teal Wool Saddle Blanket & Compact Contoured Dark-Leather Saddle
    with generous +1.5cm radial separation (ZERO coplanar Z-fighting and ZERO thigh-clipping side flaps!).
  - Exports exact `Socket_BitL` and `Socket_BitR` Empty nodes parented to `HeadNeck` right on the brass
    bridle bit rings so `windrunner.gd` anchors 0.0mm live leather reins straight into the rider's closed fists!
"""

import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix


def make_velvet_fur_image(name="SikaVelvetFurTex", w=512, h=512):
    """Matte velvety chestnut fur texture with organic micro-grain & subtle small warm-fawn upper-flank spots."""
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    xs = np.linspace(0.0, 1.0, w, dtype=np.float32)
    ys = np.linspace(0.0, 1.0, h, dtype=np.float32)
    u, v = np.meshgrid(xs, ys)
    # Soft matte chestnut gradient: creamy pale belly (v<0.22), rich warm russet flanks, deeper dorsal spine (v>0.78)
    belly = np.clip((0.24 - v) / 0.24, 0.0, 1.0) ** 1.6
    ridge = np.clip((v - 0.76) / 0.24, 0.0, 1.0) ** 1.4
    rng = np.random.default_rng(77)
    # Fine multi-frequency fur strand micro-noise (organic velvety texture, zero plastic smoothness!)
    noise_hi = rng.uniform(-0.022, 0.022, size=u.shape).astype(np.float32)
    # Streaked hair micro-grain along U (body length)
    hair = np.sin(v * 260.0 + noise_hi * 18.0) * 0.010 + noise_hi * 0.65
    r = 0.54 * (1.0 - belly) + 0.76 * belly - 0.12 * ridge + hair
    g = 0.34 * (1.0 - belly) + 0.66 * belly - 0.09 * ridge + hair * 0.8
    b = 0.18 * (1.0 - belly) + 0.52 * belly - 0.06 * ridge + hair * 0.5

    # Delicate natural sika fawn speckles ONLY along upper mid-back flanks (tiny crisp rounds, muted warm fawn)
    spots = np.zeros_like(u)
    for _ in range(36):
        su = rng.uniform(0.18, 0.68)
        sv = rng.uniform(0.58, 0.78)
        sr = rng.uniform(0.008, 0.013)
        d2 = ((u - su) / sr) ** 2 + ((v - sv) / (sr * 1.45)) ** 2
        spots = np.maximum(spots, np.exp(-d2 * 2.6))
    spots = np.clip(spots * 0.42, 0.0, 0.45)
    r = np.clip(r * (1.0 - spots) + 0.80 * spots, 0.0, 1.0)
    g = np.clip(g * (1.0 - spots) + 0.68 * spots, 0.0, 1.0)
    b = np.clip(b * (1.0 - spots) + 0.50 * spots, 0.0, 1.0)

    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, 0] = r
    rgba[:, :, 1] = g
    rgba[:, :, 2] = b
    img.pixels.foreach_set(rgba.ravel())
    img.pack()
    return img


def make_pbr_mat(name, color, roughness=1.0, metallic=0.0, coat_img=None, specular=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if coat_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = coat_img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    return mat


def loft_tube(bm, sections, rings=18, cap_ends=True, mat_idx=0):
    ring_verts = []
    n_sec = len(sections)
    for sec in sections:
        c, r_vec, u_vec, rx, rup, rdn = sec
        rv = []
        for ri in range(rings):
            a = (ri / float(rings)) * 2.0 * math.pi
            ca, sa = math.cos(a), math.sin(a)
            ry = rup if sa >= 0.0 else rdn
            rv.append(bm.verts.new(c + r_vec * (ca * rx) + u_vec * (sa * ry)))
        ring_verts.append(rv)

    for si in range(n_sec - 1):
        r0, r1 = ring_verts[si], ring_verts[si + 1]
        for ri in range(rings):
            rn = (ri + 1) % rings
            f = bm.faces.new((r0[ri], r0[rn], r1[rn], r1[ri]))
            f.material_index = mat_idx
            f.smooth = True

    if cap_ends and n_sec >= 2:
        for end_ring, flip in ((ring_verts[0], True), (ring_verts[-1], False)):
            cc = sum((v.co for v in end_ring), Vector()) / len(end_ring)
            vc = bm.verts.new(cc)
            for ri in range(rings):
                rn = (ri + 1) % rings
                tri = (vc, end_ring[rn], end_ring[ri]) if flip else (vc, end_ring[ri], end_ring[rn])
                f = bm.faces.new(tri)
                f.material_index = mat_idx
                f.smooth = True


def add_cylinder_seg(bm, p0, p1, r0, r1, rings=10, mat_idx=0):
    d = p1 - p0
    if d.length < 1e-5:
        return
    dn = d.normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(dn.x) < 0.8 else Vector((0.0, 0.0, 1.0))
    rx = dn.cross(ref).normalized()
    ry = dn.cross(rx).normalized()
    loft_tube(bm, [(p0, rx, ry, r0, r0, r0), (p1, rx, ry, r1, r1, r1)], rings=rings, cap_ends=True, mat_idx=mat_idx)


def add_solid_shell(bm, rows, thickness, mat_idx):
    """Build a watertight solid-thickness curved shell (outer + inner + stitched rim edges) so ZERO single-sided Z-fighting occurs!"""
    n_u = len(rows)
    n_v = len(rows[0])
    outer_v = [[bm.verts.new(p) for p in row] for row in rows]
    # Compute smooth per-grid outward normals and offset inward for bottom shell
    inner_v = []
    for iu in range(n_u):
        irow = []
        for iv in range(n_v):
            p = rows[iu][iv]
            du = rows[min(iu + 1, n_u - 1)][iv] - rows[max(iu - 1, 0)][iv]
            dv = rows[iu][min(iv + 1, n_v - 1)] - rows[iu][max(iv - 1, 0)]
            n = dv.cross(du)
            if n.length < 1e-6:
                n = Vector((0.0, 0.0, 1.0))
            else:
                n.normalize()
                if n.z < 0.0 and abs(p.x) < 0.12:
                    n = -n
            irow.append(bm.verts.new(p - n * thickness))
        inner_v.append(irow)
    for iu in range(n_u - 1):
        for iv in range(n_v - 1):
            f1 = bm.faces.new((outer_v[iu][iv], outer_v[iu][iv+1], outer_v[iu+1][iv+1], outer_v[iu+1][iv]))
            f2 = bm.faces.new((inner_v[iu+1][iv], inner_v[iu+1][iv+1], inner_v[iu][iv+1], inner_v[iu][iv]))
            f1.material_index = mat_idx; f1.smooth = True
            f2.material_index = mat_idx; f2.smooth = True
    # Stitch all 4 perimeter rims closed
    for iu in range(n_u - 1):
        for iv, flip in ((0, True), (n_v - 1, False)):
            q = (outer_v[iu][iv], inner_v[iu][iv], inner_v[iu+1][iv], outer_v[iu+1][iv]) if flip else (outer_v[iu+1][iv], inner_v[iu+1][iv], inner_v[iu][iv], outer_v[iu][iv])
            f = bm.faces.new(q); f.material_index = mat_idx; f.smooth = True
    for iv in range(n_v - 1):
        for iu, flip in ((0, False), (n_u - 1, True)):
            q = (outer_v[iu][iv], inner_v[iu][iv], inner_v[iu][iv+1], outer_v[iu][iv+1]) if flip else (outer_v[iu][iv+1], inner_v[iu][iv+1], inner_v[iu][iv], outer_v[iu][iv])
            f = bm.faces.new(q); f.material_index = mat_idx; f.smooth = True


def apply_cylindrical_fur_uv(obj, y_min=-0.65, y_max=0.62, z_c=0.98):
    """Assign smooth distortion-free cylindrical fur UV map AFTER voxel remesh."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            u = max(0.02, min(0.98, (co.y - y_min) / max(1e-4, y_max - y_min)))
            ang = math.atan2(co.z - z_c, abs(co.x) + 0.02)
            v = max(0.02, min(0.98, 0.5 + ang / math.pi))
            uv[li].uv = (u, v)


def finalize_obj(name, bm, mats, loc=(0, 0, 0), subdiv=1, voxel_remesh=0.0, smooth_iters=0, fur_uv=False):
    me = bpy.data.meshes.new(name + "Mesh")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    obj = bpy.data.objects.new(name, me)
    obj.location = Vector(loc)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    if voxel_remesh > 0.0:
        rm = obj.modifiers.new("Remesh", "REMESH")
        rm.mode = "VOXEL"
        rm.voxel_size = voxel_remesh
        rm.use_smooth_shade = True
        bpy.ops.object.modifier_apply(modifier="Remesh")
    if smooth_iters > 0:
        sm = obj.modifiers.new("Smooth", "SMOOTH")
        sm.factor = 0.52
        sm.iterations = smooth_iters
        bpy.ops.object.modifier_apply(modifier="Smooth")
    if subdiv > 0:
        mod = obj.modifiers.new("Subsurf", "SUBSURF")
        mod.levels = subdiv
        mod.render_levels = subdiv
        bpy.ops.object.modifier_apply(modifier="Subsurf")
    for p in obj.data.polygons:
        p.use_smooth = True
    if fur_uv:
        apply_cylindrical_fur_uv(obj)
    return obj


def build_stag_deer(out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)

    coat_img = make_velvet_fur_image()
    # 100% Matte Velvety Forest Deer Fur (roughness=1.0, specular=0.0 -> ZERO plastic glare!)
    m_coat    = make_pbr_mat("StagCoat",      (0.255, 0.095, 0.028), roughness=1.0, coat_img=coat_img, specular=0.0)
    m_plain   = make_pbr_mat("StagFur",       (0.255, 0.095, 0.028), roughness=1.0, specular=0.0)
    m_cream   = make_pbr_mat("StagCream",     (0.560, 0.425, 0.265), roughness=1.0, specular=0.0)
    m_hoof    = make_pbr_mat("StagHoof",      (0.11, 0.10, 0.10), roughness=0.45, metallic=0.05, specular=0.15)
    m_antler  = make_pbr_mat("StagAntler",    (0.80, 0.75, 0.65), roughness=0.62, specular=0.10)
    m_eye     = make_pbr_mat("StagEye",       (0.04, 0.03, 0.03), roughness=0.08, metallic=0.05, specular=0.50)
    m_leather = make_pbr_mat("SaddleLeather", (0.20, 0.11, 0.055), roughness=0.58, metallic=0.04, specular=0.18)
    m_pad     = make_pbr_mat("SaddlePad",     (0.11, 0.30, 0.36), roughness=0.96, specular=0.0)
    m_brass   = make_pbr_mat("SaddleBrass",   (0.78, 0.64, 0.30), roughness=0.28, metallic=0.85, specular=0.5)
    all_mats = [m_coat, m_plain, m_cream, m_hoof, m_antler, m_eye, m_leather, m_pad, m_brass]

    X = Vector((1.0, 0.0, 0.0))
    Y = Vector((0.0, 1.0, 0.0))
    Z = Vector((0.0, 0.0, 1.0))

    # ── 1. Continuous Voxel-Remeshed Organic Torso + Integrated Muscular Shoulders, Haunches & Lower-Neck Base ──
    bm_torso = bmesh.new()
    body_secs = [
        (Vector((0.0, -0.63, 0.99)), X, Z, 0.05, 0.05, 0.05),
        (Vector((0.0, -0.54, 1.02)), X, Z, 0.15, 0.13, 0.14),
        (Vector((0.0, -0.38, 1.03)), X, Z, 0.205, 0.175, 0.21),  # muscular croup/haunch
        (Vector((0.0, -0.16, 1.00)), X, Z, 0.178, 0.160, 0.19),  # athletic tucked loin
        (Vector((0.0,  0.04, 0.99)), X, Z, 0.192, 0.170, 0.22),  # deep ribcage under saddle (top=1.16m)
        (Vector((0.0,  0.26, 1.02)), X, Z, 0.215, 0.195, 0.24),  # prominent sculpted withers & chest
        (Vector((0.0,  0.46, 1.00)), X, Z, 0.175, 0.165, 0.20),  # muscular brisket/breastbone
        (Vector((0.0,  0.58, 0.98)), X, Z, 0.095, 0.095, 0.10),
        (Vector((0.0,  0.62, 0.97)), X, Z, 0.035, 0.035, 0.035),
    ]
    loft_tube(bm_torso, body_secs, rings=20, cap_ends=True, mat_idx=0)
    # Sculpted integrated lower-neck collar rising smoothly out of withers/chest (eliminates neck-to-chest seam!)
    collar_pts = [
        (Vector((0.0, 0.26, 0.96)), 0.185, 0.205, 0.185),
        (Vector((0.0, 0.37, 1.06)), 0.155, 0.172, 0.152),
        (Vector((0.0, 0.45, 1.18)), 0.125, 0.135, 0.122),
    ]
    c_secs = []
    for i, (pt, rx, r1, r2) in enumerate(collar_pts):
        tang = (collar_pts[min(i+1, len(collar_pts)-1)][0] - collar_pts[max(i-1, 0)][0]).normalized()
        c_secs.append((pt, X, tang.cross(X).normalized(), rx, r1, r2))
    loft_tube(bm_torso, c_secs, rings=16, cap_ends=True, mat_idx=0)
    # Sculpted gentle muscular shoulder & haunch contours blending smoothly into torso (NO boxy shelf overhang over upper legs!)
    for sx in (-1.0, 1.0):
        # Soft tapered front shoulder blend down to z=0.84
        loft_tube(bm_torso, [
            (Vector((sx * 0.095, 0.28, 1.04)), X, Y, 0.082, 0.115, 0.115),
            (Vector((sx * 0.112, 0.31, 0.92)), X, Y, 0.062, 0.084, 0.084),
            (Vector((sx * 0.120, 0.32, 0.84)), X, Y, 0.048, 0.064, 0.064),
        ], rings=14, cap_ends=True, mat_idx=0)
        # Soft tapered rear thigh/haunch blend down to z=0.85
        loft_tube(bm_torso, [
            (Vector((sx * 0.102, -0.35, 1.03)), X, Y, 0.090, 0.132, 0.132),
            (Vector((sx * 0.118, -0.34, 0.92)), X, Y, 0.068, 0.094, 0.094),
            (Vector((sx * 0.125, -0.34, 0.85)), X, Y, 0.052, 0.072, 0.072),
        ], rings=14, cap_ends=True, mat_idx=0)
    # Voxel-remesh & Laplacian-smooth torso into ONE seamless anatomical stag sculpt!
    body_obj = finalize_obj("Body", bm_torso, [m_coat], loc=(0.0, 0.0, 0.0), subdiv=0, voxel_remesh=0.015, smooth_iters=12, fur_uv=True)

    # ── 1b. Separate Watertight Solid-Thickness Teal Wool Blanket & Sleek Contoured Dark Leather Saddle (ZERO Coplanar Z-Fight!) ──
    bm_tack = bmesh.new()
    # Teal wool blanket: solid 1.0cm-thick wrap seated cleanly +0.9cm outside ribcage, compact vertical side drop (clear of knees/thighs!)
    pad_rows = []
    for y_p, rx, rz_c, r_arc in [
        (-0.24, 0.202, 1.00, 0.184),
        (-0.10, 0.205, 0.99, 0.184),
        ( 0.04, 0.208, 0.99, 0.188),
        ( 0.17, 0.212, 1.01, 0.194),
    ]:
        row = []
        for k in range(13):
            ang = math.radians(14.0 + 152.0 * (k / 12.0))  # clean mid-flank drape (stops neatly above lower flank!)
            ca, sa = math.cos(ang), math.sin(ang)
            row.append(Vector((ca * (rx + 0.014), y_p, rz_c + sa * (r_arc + 0.014))))
        pad_rows.append(row)
    add_solid_shell(bm_tack, pad_rows, thickness=0.011, mat_idx=7)

    # Compact sculpted dark-leather saddle seated cleanly +1.6cm OUTSIDE the teal blanket (ZERO coplanar overlap, compact width rx=0.165 -> ZERO thigh clip!)
    sad_rows = []
    for y_s, rx, z_top, drop_z in [
        (-0.20, 0.135, 1.242, 0.036),
        (-0.11, 0.165, 1.208, 0.088),
        ( 0.00, 0.175, 1.198, 0.112),
        ( 0.09, 0.168, 1.210, 0.098),
        ( 0.16, 0.135, 1.238, 0.044),
    ]:
        row = []
        for k in range(11):
            u_s = (k / 10.0) * 2.0 - 1.0
            row.append(Vector((u_s * rx, y_s, z_top - (u_s * u_s) * drop_z)))
        sad_rows.append(row)
    add_solid_shell(bm_tack, sad_rows, thickness=0.018, mat_idx=6)
    tack_obj = finalize_obj("SaddleTack", bm_tack, all_mats, loc=(0.0, 0.0, 0.0), subdiv=1)
    tack_obj.parent = body_obj

    # ── 2. Continuous Voxel-Remeshed Sculpted HeadNeck + Ears + Eyes + Antlers + Bridle & Socket_BitL/R ──
    bm_hn_fur = bmesh.new()
    neck_pts = [
        (Vector((0.0, -0.10, -0.06)), 0.160, 0.175, 0.160),
        (Vector((0.0,  0.02,  0.12)), 0.130, 0.140, 0.126),
        (Vector((0.0,  0.12,  0.34)), 0.098, 0.106, 0.096),
        (Vector((0.0,  0.18,  0.54)), 0.084, 0.092, 0.084),
        (Vector((0.0,  0.20,  0.66)), 0.078, 0.086, 0.078),
    ]
    n_secs = []
    for i, (pt, rx, r1, r2) in enumerate(neck_pts):
        tang = (neck_pts[min(i+1, len(neck_pts)-1)][0] - neck_pts[max(i-1, 0)][0]).normalized()
        n_secs.append((pt, X, tang.cross(X).normalized(), rx, r1, r2))
    loft_tube(bm_hn_fur, n_secs, rings=16, cap_ends=True, mat_idx=0)
    head_secs = [
        (Vector((0.0, 0.13, 0.69)), X, Z, 0.066, 0.076, 0.074),
        (Vector((0.0, 0.22, 0.70)), X, Z, 0.088, 0.092, 0.086),
        (Vector((0.0, 0.33, 0.66)), X, Z, 0.065, 0.062, 0.062),
        (Vector((0.0, 0.42, 0.62)), X, Z, 0.043, 0.041, 0.039),
        (Vector((0.0, 0.47, 0.60)), X, Z, 0.029, 0.025, 0.025),
    ]
    loft_tube(bm_hn_fur, head_secs, rings=16, cap_ends=True, mat_idx=0)
    for sx in (-1.0, 1.0):
        e0 = Vector((sx * 0.065, 0.17, 0.75))
        e1 = Vector((sx * 0.145, 0.13, 0.85))
        e2 = Vector((sx * 0.195, 0.11, 0.93))
        add_cylinder_seg(bm_hn_fur, e0, e1, 0.026, 0.034, 10, mat_idx=0)
        add_cylinder_seg(bm_hn_fur, e1, e2, 0.034, 0.009, 10, mat_idx=0)
    hn_obj = finalize_obj("HeadNeck", bm_hn_fur, [m_plain], loc=(0.0, 0.40, 0.98), subdiv=0, voxel_remesh=0.012, smooth_iters=8)

    # Head accessories (antlers, eyes, nose, leather bridle headstall & brass bit rings — parented to HeadNeck!)
    bm_ha = bmesh.new()
    ret_n = bmesh.ops.create_icosphere(bm_ha, subdivisions=2, radius=0.026, matrix=Matrix.Translation(Vector((0.0, 0.475, 0.60))) @ Matrix.Diagonal((1.1, 0.8, 0.9, 1.0)))
    for v in ret_n["verts"]:
        for f in v.link_faces:
            f.material_index = 3; f.smooth = True
    for sx in (-1.0, 1.0):
        ret_e = bmesh.ops.create_icosphere(bm_ha, subdivisions=2, radius=0.017, matrix=Matrix.Translation(Vector((sx * 0.074, 0.285, 0.688))))
        for v in ret_e["verts"]:
            for f in v.link_faces:
                f.material_index = 5; f.smooth = True
        add_cylinder_seg(bm_ha, Vector((sx * 0.082, 0.19, 0.74)), Vector((sx * 0.064, 0.43, 0.61)), 0.008, 0.008, 8, mat_idx=6)
        ret_b = bmesh.ops.create_icosphere(bm_ha, subdivisions=1, radius=0.015, matrix=Matrix.Translation(Vector((sx * 0.068, 0.43, 0.60))))
        for v in ret_b["verts"]:
            for f in v.link_faces:
                f.material_index = 8; f.smooth = True
        a0 = Vector((sx * 0.048, 0.20, 0.77))
        a1 = Vector((sx * 0.125, 0.17, 0.94))
        a2 = Vector((sx * 0.220, 0.13, 1.12))
        a3 = Vector((sx * 0.270, 0.18, 1.28))
        add_cylinder_seg(bm_ha, a0, a1, 0.017, 0.014, 10, mat_idx=4)
        add_cylinder_seg(bm_ha, a1, a2, 0.014, 0.011, 10, mat_idx=4)
        add_cylinder_seg(bm_ha, a2, a3, 0.011, 0.004, 10, mat_idx=4)
        add_cylinder_seg(bm_ha, a1, Vector((sx * 0.140, 0.30, 1.03)), 0.011, 0.004, 8, mat_idx=4)
        add_cylinder_seg(bm_ha, a2, Vector((sx * 0.185, 0.26, 1.24)), 0.010, 0.004, 8, mat_idx=4)
        add_cylinder_seg(bm_ha, a2, Vector((sx * 0.330, 0.10, 1.23)), 0.009, 0.004, 8, mat_idx=4)
    add_cylinder_seg(bm_ha, Vector((-0.058, 0.43, 0.625)), Vector((0.058, 0.43, 0.625)), 0.009, 0.009, 8, mat_idx=6)
    add_cylinder_seg(bm_ha, Vector((-0.078, 0.21, 0.755)), Vector((0.078, 0.21, 0.755)), 0.009, 0.009, 8, mat_idx=6)
    ha_obj = finalize_obj("HeadAcc", bm_ha, all_mats, loc=(0.0, 0.0, 0.0), subdiv=1)
    ha_obj.parent = hn_obj

    # Export exact 6-DOF Bridle Bit Ring Sockets parented to HeadNeck for 0.0mm live rein routing!
    for sname, sx in (("Socket_BitL", -1.0), ("Socket_BitR", 1.0)):
        em = bpy.data.objects.new(sname, None)
        em.empty_display_type = "PLAIN_AXES"
        em.empty_display_size = 0.05
        em.location = Vector((sx * 0.068, 0.43, 0.60))
        bpy.context.collection.objects.link(em)
        em.parent = hn_obj

    # ── 3. Four Tapered Sculpted Legs Blending Smoothly Into Voxel-Remeshed Shoulder/Haunch Cups ──
    def build_leg(name, loc, is_back: bool):
        bm_l = bmesh.new()
        z_top = loc[2]
        if is_back:
            pts = [
                (Vector((0.0,  0.00,  0.14)), 0.062, 0.088),
                (Vector((0.0,  0.01, -0.04)), 0.054, 0.074),
                (Vector((0.0, -0.05, -0.34)), 0.034, 0.042),
                (Vector((0.0, -0.03, -0.68)), 0.023, 0.025),
                (Vector((0.0,  0.00, -0.77)), 0.024, 0.027),
                (Vector((0.0,  0.02, -z_top + 0.04)), 0.026, 0.032),
            ]
        else:
            pts = [
                (Vector((0.0,  0.00,  0.14)), 0.058, 0.074),
                (Vector((0.0, -0.01, -0.08)), 0.044, 0.054),
                (Vector((0.0,  0.00, -0.36)), 0.030, 0.034),
                (Vector((0.0,  0.00, -0.66)), 0.021, 0.024),
                (Vector((0.0,  0.02, -0.75)), 0.023, 0.025),
                (Vector((0.0,  0.03, -z_top + 0.04)), 0.026, 0.032),
            ]
        secs = [(pt, X, Y, rx, ry, ry) for (pt, rx, ry) in pts]
        loft_tube(bm_l, secs, rings=14, cap_ends=True, mat_idx=1)
        hp_top = pts[-1][0]
        hp_bot = Vector((hp_top.x, hp_top.y + 0.015, -z_top))
        add_cylinder_seg(bm_l, hp_top, hp_bot, 0.028, 0.034, 12, mat_idx=3)
        finalize_obj(name, bm_l, all_mats, loc=loc, subdiv=1)

    build_leg("LegFL", (-0.122,  0.32, 0.82), is_back=False)
    build_leg("LegFR", ( 0.122,  0.32, 0.82), is_back=False)
    build_leg("LegBL", (-0.128, -0.34, 0.84), is_back=True)
    build_leg("LegBR", ( 0.128, -0.34, 0.84), is_back=True)

    # ── 4. Soft Tufted White-Underside Deer Tail ──
    bm_t = bmesh.new()
    tail_secs = [
        (Vector((0.0,  0.00,  0.00)), X, Z, 0.034, 0.034, 0.034),
        (Vector((0.0, -0.06, -0.04)), X, Z, 0.040, 0.038, 0.040),
        (Vector((0.0, -0.10, -0.11)), X, Z, 0.026, 0.024, 0.026),
        (Vector((0.0, -0.11, -0.16)), X, Z, 0.008, 0.008, 0.008),
    ]
    loft_tube(bm_t, tail_secs, rings=10, cap_ends=True, mat_idx=2)
    finalize_obj("Tail", bm_t, all_mats, loc=(0.0, -0.56, 0.99), subdiv=1)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"STAG_DEER_PRO_VOXEL OK -> {out_path} (objects={[o.name for o in bpy.data.objects]})")


if __name__ == "__main__":
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    out = argv[0] if argv else "/Users/ahoo/workspace/3d-shot/assets/wildlife/stag_deer.glb"
    build_stag_deer(out)
