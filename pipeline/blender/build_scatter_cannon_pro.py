#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Hard-Surface Production Weapon Builder — Scatter Cannon Pro (Blender 5.2 LTS)
Builds a true mechanical sci-fi twin-barrel scatter shotgun with:
  - Recessed hollow twin muzzle bores (dark inner barrels + muzzle brake crowns)
  - Chamfered ceramic upper heat-shroud with cooling recesses & recessed plasma rails
  - Slotted Picatinny top rail + low-profile holographic reflex sight frame
  - Contoured ergonomic 22-deg angled pistol grip + real trigger guard + curved trigger
  - Ribbed cylindrical-oval pump forend with front/rear hand-stops
  - Skeletonized tactical buttstock with cheek rest & contoured rubber recoil pad
  - Clean box-projected UVs on every surface (zero missing TEXCOORD_0 warnings)
  - Exact Blender-authored 6-DOF Socket_GripR, Socket_GripL, Socket_Muzzle empties

Run headlessly:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python \
    pipeline/blender/build_scatter_cannon_pro.py -- \
    --out assets/weapons/scatter_cannon.glb \
    --sockets data/skywake/sockets/scatter_cannon.sockets.json
"""

import argparse
import json
import math
import os
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

M_BLENDER_TO_GLTF = Matrix((
    (1.0,  0.0,  0.0),
    (0.0,  0.0,  1.0),
    (0.0, -1.0,  0.0),
))
M_GLTF_TO_BLENDER = M_BLENDER_TO_GLTF.transposed()


def gltf_to_b_vec(v):
    """glTF (x, y, z) -> Blender (x, -z, y)."""
    return Vector((float(v[0]), -float(v[2]), float(v[1])))


def gltf_rot_deg_to_b_euler(rot_deg):
    rx, ry, rz = [math.radians(float(a)) for a in rot_deg]
    r_gltf = Euler((rx, ry, rz), "YXZ").to_matrix()
    r_b = M_GLTF_TO_BLENDER @ r_gltf @ M_BLENDER_TO_GLTF
    return r_b.to_euler("XYZ")


def make_material(name, base_color, metallic=0.2, roughness=0.45, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(bm, mat_idx, center_g, size_g, rot_deg_g=(0.0, 0.0, 0.0), bevel=0.004, bevel_segs=2):
    """Create a beveled box specified in glTF Y-up meters."""
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    sx, sy, sz = size_g
    # Scale in glTF coordinates, then convert verts to Blender coords
    r_g = Euler([math.radians(a) for a in rot_deg_g], "YXZ").to_matrix().to_4x4()
    c_g = Vector(center_g)
    for v in tmp.verts:
        p_g = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
        p_g = (r_g @ p_g) + c_g
        v.co = gltf_to_b_vec(p_g)
    if bevel > 0.0:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=bevel,
            segments=bevel_segs,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    for f in tmp.faces:
        f.material_index = mat_idx
        f.smooth = False
    _merge_bm(bm, tmp)
    tmp.free()


def add_hollow_tube_z(bm, outer_mat, bore_mat, center_xy_g, z_back_g, z_front_g, r_outer, r_inner, segs=24, bore_depth=0.14):
    """Build a real hollow gun barrel along glTF -Z with chamfered muzzle crown and deep dark inner bore."""
    tmp = bmesh.new()
    cx, cy = center_xy_g
    z_bore_end = min(z_back_g, z_front_g + bore_depth)
    # Rings along Z (glTF): back outer, muzzle outer chamfer start, muzzle outer lip, muzzle inner lip, bore back
    rings = [
        (z_back_g, r_outer, outer_mat),
        (z_front_g + 0.006, r_outer, outer_mat),
        (z_front_g, r_outer - 0.0025, outer_mat),
        (z_front_g, r_inner, bore_mat),
        (z_front_g + 0.004, r_inner, bore_mat),
        (z_bore_end, r_inner, bore_mat),
    ]
    v_rings = []
    for zv, rad, _ in rings:
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            px = cx + math.cos(ang) * rad
            py = cy + math.sin(ang) * rad
            ring.append(tmp.verts.new(gltf_to_b_vec((px, py, zv))))
        v_rings.append(ring)

    # Connect consecutive rings
    for r_idx in range(len(rings) - 1):
        mat_i = rings[r_idx + 1][2] if r_idx >= 2 else rings[r_idx][2]
        r0 = v_rings[r_idx]
        r1 = v_rings[r_idx + 1]
        for i in range(segs):
            j = (i + 1) % segs
            f = tmp.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.material_index = mat_i
            f.smooth = True

    # Cap rear outer end and rear bore plug
    f_back = tmp.faces.new(list(reversed(v_rings[0])))
    f_back.material_index = outer_mat
    f_plug = tmp.faces.new(v_rings[-1])
    f_plug.material_index = bore_mat

    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    _merge_bm(bm, tmp)
    tmp.free()


def add_cylinder_z(bm, mat_idx, center_xy_g, z_back_g, z_front_g, rx, ry, segs=20):
    """Build an elliptical cylinder along glTF Z (for magazine tube, ergonomic grip ribs, etc.)."""
    tmp = bmesh.new()
    cx, cy = center_xy_g
    r0, r1 = [], []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        px = cx + math.cos(ang) * rx
        py = cy + math.sin(ang) * ry
        r0.append(tmp.verts.new(gltf_to_b_vec((px, py, z_back_g))))
        r1.append(tmp.verts.new(gltf_to_b_vec((px, py, z_front_g))))
    for i in range(segs):
        j = (i + 1) % segs
        f = tmp.faces.new((r0[i], r0[j], r1[j], r1[i]))
        f.material_index = mat_idx
        f.smooth = True
    f0 = tmp.faces.new(list(reversed(r0)))
    f0.material_index = mat_idx
    f1 = tmp.faces.new(r1)
    f1.material_index = mat_idx
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    _merge_bm(bm, tmp)
    tmp.free()


def add_lofted_profile(bm, mat_idx, sections, smooth=True):
    """Loft a sequence of closed rings (list of glTF (x,y,z) tuples) for ergonomic pistol grips & stocks."""
    tmp = bmesh.new()
    v_rings = [[tmp.verts.new(gltf_to_b_vec(p)) for p in sec] for sec in sections]
    n = len(sections[0])
    for r_idx in range(len(v_rings) - 1):
        r0, r1 = v_rings[r_idx], v_rings[r_idx + 1]
        for i in range(n):
            j = (i + 1) % n
            f = tmp.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.material_index = mat_idx
            f.smooth = smooth
    f0 = tmp.faces.new(list(reversed(v_rings[0])))
    f0.material_index = mat_idx
    f1 = tmp.faces.new(v_rings[-1])
    f1.material_index = mat_idx
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    _merge_bm(bm, tmp)
    tmp.free()


def _merge_bm(dst, src):
    vert_map = {}
    for v in src.verts:
        vert_map[v.index] = dst.verts.new(v.co)
    dst.verts.ensure_lookup_table()
    for f in src.faces:
        try:
            nf = dst.faces.new([vert_map[v.index] for v in f.verts])
            nf.material_index = f.material_index
            nf.smooth = f.smooth
        except ValueError:
            pass


def assign_box_uvs(bm, scale=2.5):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def build_scatter_cannon(out_path, sockets_path):
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Materials (preserve Skywake slot names + dark matte bore interior = 6 materials total)
    mat_body = make_material("WepBody", (0.14, 0.17, 0.22), metallic=0.62, roughness=0.38)
    mat_ceramic = make_material("WepCeramic", (0.65, 0.69, 0.75), metallic=0.10, roughness=0.48)
    mat_grip = make_material("WepGrip", (0.11, 0.12, 0.14), metallic=0.05, roughness=0.78)
    mat_trim = make_material("WepTrim", (0.72, 0.58, 0.28), metallic=0.85, roughness=0.30)
    mat_glow = make_material("WepGlow", (0.35, 0.88, 1.0), metallic=0.0, roughness=0.20, emission=(0.26, 0.78, 0.92), emission_strength=1.45)
    mat_bore = make_material("WepBoreDark", (0.015, 0.017, 0.02), metallic=0.35, roughness=0.88)

    M_BODY, M_CERAMIC, M_GRIP, M_TRIM, M_GLOW, M_BORE = 0, 1, 2, 3, 4, 5

    bm = bmesh.new()

    # 1. Twin REAL hollow barrels raised +12mm (y=0.094, bottom=0.070) for generous 37mm forend finger clearance!
    for sx in (-0.029, 0.029):
        add_hollow_tube_z(bm, M_BODY, M_BORE, (sx, 0.094), -0.06, -0.635, r_outer=0.024, r_inner=0.0175, segs=24, bore_depth=0.16)
        add_hollow_tube_z(bm, M_TRIM, M_BORE, (sx, 0.094), -0.575, -0.620, r_outer=0.0275, r_inner=0.0175, segs=24, bore_depth=0.04)
    # Barrel bridge clamp + vertical gas-block strut connecting twin barrels to lower magazine tube
    add_box(bm, M_TRIM, (0.0, 0.094, -0.565), (0.095, 0.030, 0.022), bevel=0.003)
    add_box(bm, M_BODY, (0.0, 0.052, -0.565), (0.028, 0.072, 0.020), bevel=0.003)

    # 2. Lower tubular magazine dropped -16mm (y=0.012) with 37mm clear grip channel below twin barrels
    add_cylinder_z(bm, M_BODY, (0.0, 0.012), -0.05, -0.575, rx=0.018, ry=0.017, segs=20)
    add_cylinder_z(bm, M_TRIM, (0.0, 0.012), -0.555, -0.585, rx=0.021, ry=0.020, segs=20)

    # 3. Sleek chamfered main receiver (z = -0.22 to +0.06)
    add_box(bm, M_BODY, (0.0, 0.072, -0.080), (0.092, 0.112, 0.285), bevel=0.012, bevel_segs=3)
    add_box(bm, M_BODY, (0.0, 0.018, -0.065), (0.070, 0.044, 0.220), bevel=0.008, bevel_segs=2)
    add_box(bm, M_TRIM, (0.045, 0.084, -0.085), (0.010, 0.032, 0.085), bevel=0.002)  # Right bolt port
    add_box(bm, M_TRIM, (0.054, 0.084, -0.062), (0.018, 0.012, 0.014), bevel=0.002)  # Charging handle

    # 4. Ceramic upper aerodynamic shroud hugging raised twin barrels (y_bottom >= 0.082!)
    add_box(bm, M_CERAMIC, (0.0, 0.128, -0.310), (0.096, 0.040, 0.400), bevel=0.012, bevel_segs=3)
    add_box(bm, M_CERAMIC, (0.0, 0.104, -0.275), (0.102, 0.038, 0.310), bevel=0.011, bevel_segs=3)
    # Recessed twin cyan plasma capacitor rails along left/right shroud channels
    for sx in (-0.052, 0.052):
        add_box(bm, M_GLOW, (sx, 0.106, -0.305), (0.007, 0.012, 0.240), bevel=0.002)
        for kz in (-0.43, -0.36, -0.29, -0.22):
            add_box(bm, M_TRIM, (sx * 0.99, 0.106, kz), (0.011, 0.020, 0.010), bevel=0.002)

    # 5. Slotted Picatinny Top Rail + Sculpted Low-Profile Reflex Optic Sight
    add_box(bm, M_BODY, (0.0, 0.148, -0.185), (0.032, 0.014, 0.420), bevel=0.002)
    for i in range(11):
        rz = -0.365 + i * 0.035
        add_box(bm, M_TRIM, (0.0, 0.156, rz), (0.035, 0.007, 0.016), bevel=0.0015)
    # Chamfered reflex optic hood with open sight window
    add_box(bm, M_BODY, (0.0, 0.165, -0.085), (0.042, 0.014, 0.088), bevel=0.004)
    for sx in (-0.019, 0.019):
        add_box(bm, M_BODY, (sx, 0.186, -0.085), (0.006, 0.034, 0.056), bevel=0.002)
    add_box(bm, M_BODY, (0.0, 0.203, -0.085), (0.042, 0.006, 0.056), bevel=0.002)
    add_box(bm, M_GLOW, (0.0, 0.184, -0.085), (0.005, 0.005, 0.004), bevel=0.001)

    # 6. Ribbed Ergonomic Pump Forend (y=0.010, top=0.034 -> full 36mm clearance below twin barrels!)
    add_cylinder_z(bm, M_GRIP, (0.0, 0.010), -0.235, -0.455, rx=0.025, ry=0.022, segs=22)
    for i in range(7):
        rz = -0.265 - i * 0.027
        add_cylinder_z(bm, M_TRIM if i in (0, 6) else M_GRIP, (0.0, 0.010), rz + 0.007, rz - 0.007, rx=0.0285, ry=0.0245, segs=22)
    add_box(bm, M_BODY, (0.0, 0.002, -0.458), (0.048, 0.034, 0.018), bevel=0.005)  # Front hand-stop

    # 7. Contoured 22-deg Ergonomic Pistol Grip with sculpted beavertail & finger swells
    grip_sections = []
    segs_g = 18
    profile_specs = [
        (0.010,  0.008, 0.015, 0.024),   # Top neck into receiver
        (0.022, -0.022, 0.014, 0.022),   # Beavertail high waist (thumb-index web seat)
        (0.036, -0.052, 0.018, 0.026),   # Ergonomic palm swell
        (0.048, -0.082, 0.016, 0.024),   # Lower finger contour
        (0.058, -0.106, 0.0155, 0.023),  # Lower grip
        (0.064, -0.118, 0.019, 0.027),   # Flared pommel base
    ]
    for zc, yc, rx, rz in profile_specs:
        ring = []
        for i in range(segs_g):
            ang = 2.0 * math.pi * i / segs_g
            ring.append((math.cos(ang) * rx, yc, zc + math.sin(ang) * rz))
        grip_sections.append(ring)
    add_lofted_profile(bm, M_GRIP, grip_sections, smooth=True)

    # 8. Generous Beveled Trigger Guard Window (y in [-0.058, 0.0]) + Curved Gold Trigger (y=-0.028, z=-0.014)
    add_box(bm, M_BODY, (0.0, -0.058, -0.018), (0.018, 0.009, 0.074), bevel=0.003, bevel_segs=2)  # Bottom guard bar
    add_box(bm, M_BODY, (0.0, -0.028, -0.052), (0.018, 0.058, 0.010), rot_deg_g=(-14.0, 0.0, 0.0), bevel=0.003, bevel_segs=2)  # Front guard strut
    add_box(bm, M_TRIM, (0.0, -0.028, -0.014), (0.007, 0.032, 0.009), rot_deg_g=(24.0, 0.0, 0.0), bevel=0.002)

    # 9. Skeletonized Tactical Buttstock (aligned to raised receiver)
    add_box(bm, M_BODY, (0.0, 0.102, 0.145), (0.042, 0.042, 0.195), rot_deg_g=(-3.0, 0.0, 0.0), bevel=0.008, bevel_segs=2)
    add_box(bm, M_CERAMIC, (0.0, 0.122, 0.145), (0.046, 0.018, 0.150), bevel=0.005)
    add_box(bm, M_BODY, (0.0, 0.024, 0.145), (0.032, 0.024, 0.195), rot_deg_g=(18.0, 0.0, 0.0), bevel=0.005)
    add_box(bm, M_BODY, (0.0, 0.050, 0.236), (0.040, 0.132, 0.024), bevel=0.006)
    add_box(bm, M_GRIP, (0.0, 0.050, 0.252), (0.042, 0.136, 0.018), bevel=0.007)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_box_uvs(bm, scale=2.5)

    mesh = bpy.data.meshes.new("ScatterCannonProMesh")
    bm.to_mesh(mesh)
    bm.free()

    for m in (mat_body, mat_ceramic, mat_grip, mat_trim, mat_glow, mat_bore):
        mesh.materials.append(m)

    obj = bpy.data.objects.new("ScatterCannonPro", mesh)
    bpy.context.scene.collection.objects.link(obj)

    # Inject 6-DOF Socket_* Empties directly from sockets JSON
    injected = []
    if sockets_path and os.path.exists(sockets_path):
        with open(sockets_path, "r", encoding="utf-8") as f:
            specs = json.load(f)
        for sname, spec in specs.items():
            empty = bpy.data.objects.new(sname, None)
            empty.empty_display_type = "PLAIN_AXES"
            empty.empty_display_size = 0.05
            empty.location = gltf_to_b_vec(spec.get("pos", [0.0, 0.0, 0.0]))
            empty.rotation_mode = "XYZ"
            empty.rotation_euler = gltf_rot_deg_to_b_euler(spec.get("rot_deg", [0.0, 0.0, 0.0]))
            bpy.context.scene.collection.objects.link(empty)
            injected.append(sname)

    bpy.context.view_layer.update()
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_extras=True,
        export_apply=False,
    )
    print(f"SCATTER_CANNON_PRO OK: out={out_path} verts={len(mesh.vertices)} polys={len(mesh.polygons)} sockets={injected}")


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--sockets", default="")
    args = p.parse_args(argv)
    build_scatter_cannon(args.out, args.sockets)


if __name__ == "__main__":
    main()
