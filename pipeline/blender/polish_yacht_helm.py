#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Deterministic Blender 5.2 Helm Cockpit Upgrade for `assets/world/yacht_cruiser.glb`:
  1. Removes the legacy low-poly starboard helm seat shell (`YachtSunLeather` in starboard helm box)
     and legacy translucent floating steering ring (`YachtStainless` in helm wheel box) so ZERO double-chair
     interpenetration or crude boxy overrides exist.
  2. Builds ONE unified, high-craft marine Pedestal Captain's Bolster Chair bolted flush to the
     y=2.02m bridge deck (flanged chrome deck plate, vertical pedestal column, contoured dark marine-navy
     bolster seat & wrap backrest, and solidly mounted L-bracket armrests).
  3. Builds ONE crisp 3-spoke opaque dark-leather-wrapped marine sports steering wheel + brushed stainless
     spokes & central hub mounted cleanly to the helm console, tilted 22 deg ergonomically toward the captain.
  4. Updates `Socket_SeatHips`, `Socket_WheelL`, and `Socket_WheelR` empties to millimeter-exact contact coordinates
     (0.35m seat-to-wheel reach -> well inside scaled pilot arm reach for 0.0mm 9-and-3 o'clock dual-hand lock!).
"""

import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler


def make_mat(name, color, roughness=0.45, metallic=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def add_box(bm, center, size, rot_euler=(0, 0, 0), mat_idx=0, bevel=0.0):
    m = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
        faces = list({f for v in verts for f in v.link_faces})
    for f in bm.faces:
        if f.material_index == 0 and mat_idx != 0 and any(v in verts for v in f.verts):
            f.material_index = mat_idx
            f.smooth = True
    return verts


def add_cyl(bm, p0, p1, r0, r1, segs=18, mat_idx=0):
    p0 = Vector(p0); p1 = Vector(p1)
    d = p1 - p0
    if d.length < 1e-5:
        return
    dn = d.normalized()
    ref = Vector((1, 0, 0)) if abs(dn.x) < 0.8 else Vector((0, 0, 1))
    rx = dn.cross(ref).normalized()
    ry = dn.cross(rx).normalized()
    r0_v, r1_v = [], []
    for i in range(segs):
        a = (i / float(segs)) * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        r0_v.append(bm.verts.new(p0 + rx * (ca * r0) + ry * (sa * r0)))
        r1_v.append(bm.verts.new(p1 + rx * (ca * r1) + ry * (sa * r1)))
    for i in range(segs):
        inext = (i + 1) % segs
        f = bm.faces.new((r0_v[i], r0_v[inext], r1_v[inext], r1_v[i]))
        f.material_index = mat_idx; f.smooth = True
    for ring, flip in ((r0_v, True), (r1_v, False)):
        c = sum((v.co for v in ring), Vector()) / len(ring)
        vc = bm.verts.new(c)
        for i in range(segs):
            inext = (i + 1) % segs
            tri = (vc, ring[inext], ring[i]) if flip else (vc, ring[i], ring[inext])
            f = bm.faces.new(tri); f.material_index = mat_idx; f.smooth = True


def add_torus(bm, center, axis_n, r_major, r_minor, seg_u=28, seg_v=12, mat_idx=0):
    c = Vector(center)
    n = Vector(axis_n).normalized()
    ref = Vector((1, 0, 0)) if abs(n.x) < 0.8 else Vector((0, 0, 1))
    tx = n.cross(ref).normalized()
    ty = n.cross(tx).normalized()
    rings = []
    for iu in range(seg_u):
        au = (iu / float(seg_u)) * 2.0 * math.pi
        rad_dir = tx * math.cos(au) + ty * math.sin(au)
        rc = c + rad_dir * r_major
        rv = []
        for iv in range(seg_v):
            av = (iv / float(seg_v)) * 2.0 * math.pi
            pt = rc + rad_dir * (math.cos(av) * r_minor) + n * (math.sin(av) * r_minor)
            rv.append(bm.verts.new(pt))
        rings.append(rv)
    for iu in range(seg_u):
        r0 = rings[iu]
        r1 = rings[(iu + 1) % seg_u]
        for iv in range(seg_v):
            ivn = (iv + 1) % seg_v
            f = bm.faces.new((r0[iv], r0[ivn], r1[ivn], r1[iv]))
            f.material_index = mat_idx; f.smooth = True


def polish_yacht_helm(in_path: str, out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(in_path))

    yacht = bpy.data.objects.get("yacht_cruiser")
    if yacht is None:
        raise RuntimeError("Missing yacht_cruiser mesh")
    me = yacht.data
    mw = yacht.matrix_world
    mw_inv = mw.inverted()

    # 1. Cleanly prune ONLY legacy starboard helm seat shell (YachtSunLeather) and legacy helm wheel ring (YachtStainless)
    #    Coordinates in Godot Y-up (gX, gY, gZ) <-> Blender Z-up (bX=gX, bY=-gZ, bZ=gY)!
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    to_del = []
    for f in bm.faces:
        mn = me.materials[f.material_index].name if f.material_index < len(me.materials) else ""
        c = mw @ f.calc_center_median()
        gx, gy, gz = c.x, c.z, -c.y
        # Prune BOTH starboard & port legacy broken seat shells across the open bridge deck (leaves pristine white bridge deck!)
        if mn == "YachtSunLeather" and (-0.95 <= gx <= 0.95) and (1.80 <= gy <= 2.75) and (-0.98 <= gz <= -0.22):
            to_del.append(f)
        elif mn == "YachtStainless" and (0.24 <= gx <= 0.86) and (1.84 <= gy <= 2.60) and (-1.48 <= gz <= -0.54):
            to_del.append(f)
    if to_del:
        bmesh.ops.delete(bm, geom=to_del, context="FACES")
        bm.to_mesh(me)
        me.update()
    bm.free()
    print(f"YACHT_HELM_PRUNE: deleted={len(to_del)} legacy seat/wheel faces")

    # 2. Build ONE unified sculpted Marine Pedestal Captain's Chair + 3-Spoke Sports Helm Wheel in Blender Z-up (matching Godot Y-up on export!)
    m_leather = make_mat("CaptainChairLeather", (0.11, 0.16, 0.24), roughness=0.52, metallic=0.04)
    m_trim    = make_mat("CaptainChairPiping", (0.20, 0.42, 0.52), roughness=0.42, metallic=0.10)
    m_chrome  = make_mat("HelmChrome",         (0.82, 0.86, 0.90), roughness=0.22, metallic=0.88)
    m_grip    = make_mat("HelmWheelLeather",   (0.08, 0.10, 0.13), roughness=0.52, metallic=0.08)
    mats = [m_leather, m_trim, m_chrome, m_grip]

    # Note: Godot Y-up (gx, gy, gz) -> Blender Z-up (bx=gx, by=-gz, bz=gy)!
    def g2b(gx, gy, gz):
        return Vector((gx, -gz, gy))

    # Seat & Wheel Center X = 0.54 (aligned dead-center with starboard helm dash!), Deck floor gy = 2.02!
    cx = 0.54
    seat_gz = -0.84  # 0.34m aft of wheel rim at gz=-1.18 -> comfortable dual-hand 9 & 3 o'clock reach!
    # Sleek chest-height 3-spoke sports wheel (gY=2.60, r=0.145 -> bottom rim at gY=2.455, 10cm+ CLEANLY ABOVE knees!)
    wheel_c = g2b(cx, 2.60, -1.18)
    wheel_n = Vector((0.0, -math.cos(math.radians(24.0)), math.sin(math.radians(24.0)))).normalized()  # faces aft-up toward pilot!

    bm_h = bmesh.new()
    # A. Flanged Stainless Deck Baseplate + Pedestal Column (gy 2.02 -> 2.34)
    add_cyl(bm_h, g2b(cx, 2.01, seat_gz), g2b(cx, 2.04, seat_gz), 0.17, 0.16, 20, mat_idx=2)
    add_cyl(bm_h, g2b(cx, 2.04, seat_gz), g2b(cx, 2.33, seat_gz), 0.068, 0.062, 18, mat_idx=2)
    add_cyl(bm_h, g2b(cx, 2.32, seat_gz), g2b(cx, 2.35, seat_gz), 0.14, 0.14, 18, mat_idx=2)

    # B. Sculpted Contoured Dark-Navy Marine Bolster Cushion + Side Bolsters + Wrap Backrest
    def add_bevel_box(g_center, g_size, rot_x_deg=0.0, mat_i=0):
        # g_size = (sx, sy_up, sz_fwd) -> b_size = (sx, sz_fwd, sy_up)
        bc = g2b(*g_center)
        bs = (g_size[0], g_size[2], g_size[1])
        m = Matrix.Translation(bc) @ Euler((math.radians(rot_x_deg), 0.0, 0.0), "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((bs[0], bs[1], bs[2], 1.0))
        ret = bmesh.ops.create_cube(bm_h, size=1.0, matrix=m)
        verts = ret["verts"]
        fs = list({f for v in verts for f in v.link_faces})
        es = list({e for f in fs for e in f.edges})
        ret_b = bmesh.ops.bevel(bm_h, geom=es, offset=min(bs) * 0.24, segments=2, affect="EDGES", clamp_overlap=True)
        for f in fs + ret_b.get("faces", []):
            if f.is_valid:
                f.material_index = mat_i; f.smooth = True

    # Seat cushion (top at gy=2.395)
    add_bevel_box((cx, 2.365, seat_gz), (0.48, 0.065, 0.42), 0.0, 0)
    # Contoured backrest + headrest bolster (tilted cleanly aft 10 deg)
    add_bevel_box((cx, 2.62, seat_gz + 0.18), (0.46, 0.46, 0.075), 10.0, 0)
    # Subtle cyan-teal marine piping accent stripe across upper backrest
    add_bevel_box((cx, 2.76, seat_gz + 0.155), (0.42, 0.035, 0.025), 10.0, 1)
    # Solidly mounted chrome L-bracket armrests bolted into seat underside (ZERO floating armrests!)
    for sx in (-1.0, 1.0):
        ax = cx + sx * 0.265
        # Vertical rear chrome support strut bolted from cushion side up to armrest pad
        add_cyl(bm_h, g2b(ax, 2.36, seat_gz + 0.09), g2b(ax, 2.51, seat_gz + 0.09), 0.018, 0.018, 12, mat_idx=2)
        # Horizontal lower bracket into seat base
        add_cyl(bm_h, g2b(cx + sx * 0.20, 2.36, seat_gz + 0.09), g2b(ax, 2.36, seat_gz + 0.09), 0.018, 0.018, 12, mat_idx=2)
        # Padded navy armrest top ending cleanly behind steering wheel
        add_bevel_box((ax, 2.52, seat_gz + 0.01), (0.055, 0.042, 0.24), 0.0, 0)

    # C. Crisp 3-Spoke Opaque Dark-Leather Marine Sports Steering Wheel + Bolted Sloped Helm Binnacle Column!
    r_wheel = 0.145
    # Steering column runs cleanly FORWARD-DOWN into a bolted dark-navy helm binnacle mounted flush ON the console (ZERO mid-air overshoot!)
    binnacle_top = wheel_c - wheel_n * 0.10
    dash_anchor  = g2b(cx, 2.26, -1.42)
    add_cyl(bm_h, dash_anchor, binnacle_top, 0.068, 0.048, 18, mat_idx=0)
    add_cyl(bm_h, binnacle_top, wheel_c, 0.042, 0.036, 16, mat_idx=2)
    # Center brushed-chrome wheel boss cap
    add_cyl(bm_h, wheel_c - wheel_n * 0.02, wheel_c + wheel_n * 0.032, 0.052, 0.044, 18, mat_idx=2)
    # Opaque matte-black stitched leather wheel rim (r_major=0.145, r_minor=0.019)
    add_torus(bm_h, wheel_c, wheel_n, r_wheel, 0.019, seg_u=32, seg_v=12, mat_idx=3)
    # 3 Bold Brushed Stainless Y-Spokes (10 o'clock=150deg, 2 o'clock=30deg, 6 o'clock=270deg — unmistakably visible inside rim!)
    w_right = Vector((1.0, 0.0, 0.0))
    w_up = w_right.cross(wheel_n).normalized()
    if w_up.z < 0.0:
        w_up = -w_up
    for ang_deg in (30.0, 150.0, 270.0):
        ar = math.radians(ang_deg)
        s_dir = w_right * math.cos(ar) + w_up * math.sin(ar)
        add_cyl(bm_h, wheel_c + s_dir * 0.030, wheel_c + s_dir * (r_wheel - 0.008), 0.018, 0.015, 12, mat_idx=2)

    me_h = bpy.data.meshes.new("YachtHelmProMesh")
    bmesh.ops.recalc_face_normals(bm_h, faces=bm_h.faces)
    bm_h.to_mesh(me_h)
    bm_h.free()
    for m in mats:
        me_h.materials.append(m)
    helm_obj = bpy.data.objects.new("YachtHelmPro", me_h)
    bpy.context.collection.objects.link(helm_obj)
    for p in helm_obj.data.polygons:
        p.use_smooth = True

    # 3. Update exact 6-DOF sockets in yacht_cruiser.glb (Blender Z-up = g2b!)
    def set_socket(name, b_pos):
        em = bpy.data.objects.get(name)
        if em is None:
            em = bpy.data.objects.new(name, None)
            bpy.context.collection.objects.link(em)
        em.location = b_pos

    # 9-and-3 o'clock exact rim grips on the 3-spoke leather sports wheel!
    set_socket("Socket_SeatHips", g2b(cx, 2.44, seat_gz))
    set_socket("Socket_WheelL",   wheel_c - w_right * r_wheel + w_up * 0.02)
    set_socket("Socket_WheelR",   wheel_c + w_right * r_wheel + w_up * 0.02)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"YACHT_HELM_PRO OK -> {out_path}")


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--in", dest="in_path", required=True)
    p.add_argument("--out", dest="out_path", required=True)
    args = p.parse_args(argv)
    polish_yacht_helm(args.in_path, args.out_path)


if __name__ == "__main__":
    main()
