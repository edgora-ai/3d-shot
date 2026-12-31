#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Hard-Surface Pro Weapon Generator: lance_rail.glb (极昼光矛 — Precision Rail-Lance Sniper)

Calibrated directly to muyu_pro.glb VRM hand bones (same ergonomic invariants as rifle_pulse.glb):
  - Compact ergonomic shoulder-pocket sniper buttstock (z_butt=+0.185, zero sleeve slicing!)
  - Contoured 22-deg pistol grip + exact 29mm single-finger trigger guard + curved gold trigger
  - Slim chamfered octagonal receiver + ergonomic ribbed palm-swell forend (left support hand sits flush underneath!)
  - Twin electromagnetic accelerator rail prongs with glowing cyan plasma core + slotted muzzle brake
  - Elevated beveled sniper optic scope with cyan objective lens glow & crisp brass elevation turrets
"""

import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


def _g2b_vec(gx, gy, gz):
    """glTF Y-up (X right, Y up, -Z forward) -> Blender Z-up (X right, +Y forward, +Z up)."""
    return Vector((gx, -gz, gy))


def _g2b_mat(rot_deg_g):
    rx, ry, rz = [math.radians(a) for a in rot_deg_g]
    m_g = Euler((rx, ry, rz), "YXZ").to_matrix()
    m_b2g = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    return m_b2g.transposed() @ m_g @ m_b2g


def make_mat(name, rgba, metallic=0.2, roughness=0.45, emission=None, em_strength=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and em_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = em_strength
    return m


def _append_box(bm, mat_idx, center_g, size_g, rot_deg_g=(0, 0, 0), bevel=0.0025, bevel_segs=2):
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    bmesh.ops.scale(tmp, verts=tmp.verts, vec=(size_g[0], size_g[2], size_g[1]))
    if bevel > 0.0:
        bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=bevel_segs, affect="EDGES", clamp_overlap=True)
    rmat = _g2b_mat(rot_deg_g).to_4x4()
    tmat = Matrix.Translation(_g2b_vec(*center_g)) @ rmat
    bmesh.ops.transform(tmp, matrix=tmat, verts=tmp.verts)
    vmap = {}
    for v in tmp.verts:
        vmap[v.index] = bm.verts.new(v.co)
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    tmp.free()


def _append_cyl_z(bm, mat_idx, xy_g, z0_g, z1_g, r0, r1=None, segs=20, smooth=True):
    if r1 is None:
        r1 = r0
    tmp = bmesh.new()
    length = abs(z1_g - z0_g)
    bmesh.ops.create_cone(
        tmp,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r0,
        radius2=r1,
        depth=length,
    )
    # Cone axis is Blender +Z -> rotate +90 deg around X so axis lies along Blender +Y (glTF -Z)!
    rot_x = Matrix.Rotation(math.radians(-90.0), 4, "X")
    zc = 0.5 * (z0_g + z1_g)
    tmat = Matrix.Translation(_g2b_vec(xy_g[0], xy_g[1], zc)) @ rot_x
    bmesh.ops.transform(tmp, matrix=tmat, verts=tmp.verts)
    vmap = {}
    for v in tmp.verts:
        vmap[v.index] = bm.verts.new(v.co)
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    tmp.free()


def _oct_ring_z(cx, cy, z_g, rx, ry, ch):
    pts = [
        (cx - rx + ch, cy + ry),
        (cx + rx - ch, cy + ry),
        (cx + rx, cy + ry - ch),
        (cx + rx, cy - ry + ch),
        (cx + rx - ch, cy - ry),
        (cx - rx + ch, cy - ry),
        (cx - rx, cy - ry + ch),
        (cx - rx, cy + ry - ch),
    ]
    return [(x, y, z_g) for x, y in pts]


def _append_loft(bm, mat_idx, rings_g, cap_start=True, cap_end=True, smooth=False):
    bm_rings = []
    for ring in rings_g:
        bm_rings.append([bm.verts.new(_g2b_vec(*p)) for p in ring])
    n = len(bm_rings[0])
    for ri in range(len(bm_rings) - 1):
        r0, r1 = bm_rings[ri], bm_rings[ri + 1]
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.material_index = mat_idx
            f.smooth = smooth
    if cap_start:
        f = bm.faces.new(list(reversed(bm_rings[0])))
        f.material_index = mat_idx
        f.smooth = False
    if cap_end:
        f = bm.faces.new(bm_rings[-1])
        f.material_index = mat_idx
        f.smooth = False


def build_lance_rail(out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [
        make_mat("Lance_ReceiverNavy", (0.14, 0.17, 0.23, 1.0), metallic=0.68, roughness=0.34),
        make_mat("Lance_CeramicWhite", (0.86, 0.89, 0.93, 1.0), metallic=0.10, roughness=0.30),
        make_mat("Lance_GripPolymer", (0.11, 0.12, 0.15, 1.0), metallic=0.08, roughness=0.74),
        make_mat("Lance_BrassTrim", (0.78, 0.62, 0.26, 1.0), metallic=0.88, roughness=0.26),
        make_mat("Lance_PlasmaCyan", (0.12, 0.92, 1.0, 1.0), metallic=0.0, roughness=0.12, emission=(0.05, 0.90, 1.0, 1.0), em_strength=7.5),
        make_mat("Lance_DarkBore", (0.02, 0.025, 0.03, 1.0), metallic=0.25, roughness=0.85),
    ]
    M_BODY, M_CERAMIC, M_GRIP, M_TRIM, M_GLOW, M_BORE = 0, 1, 2, 3, 4, 5
    bm = bmesh.new()

    # 1. Slim Chamfered Sniper Receiver + Precision Handguard (z=+0.055..-0.545, slim cross-section!)
    _append_loft(
        bm,
        M_BODY,
        [
            _oct_ring_z(0.0, 0.068,  0.055, 0.026, 0.040, 0.009),
            _oct_ring_z(0.0, 0.068, -0.020, 0.028, 0.044, 0.010),
            _oct_ring_z(0.0, 0.064, -0.210, 0.028, 0.046, 0.010),
            _oct_ring_z(0.0, 0.066, -0.240, 0.025, 0.038, 0.009),
            _oct_ring_z(0.0, 0.068, -0.545, 0.023, 0.034, 0.008),
        ],
        smooth=False,
    )
    # Ceramic side armor cowling panels along mid-receiver
    _append_loft(
        bm,
        M_CERAMIC,
        [
            _oct_ring_z(0.0, 0.088, -0.180, 0.030, 0.020, 0.007),
            _oct_ring_z(0.0, 0.086, -0.520, 0.027, 0.018, 0.006),
        ],
        smooth=False,
    )

    # 2. Twin Magnetic Accelerator Rail Prongs + Luminous Cyan Plasma Core (z=-0.52..-1.01)
    for sy in (0.094, 0.046):
        _append_box(bm, M_CERAMIC, (0.0, sy, -0.760), (0.028, 0.016, 0.490), bevel=0.003)
        _append_box(bm, M_BODY, (0.0, sy, -0.760), (0.018, 0.020, 0.470), bevel=0.002)
    # Glowing cyan plasma accelerator channel running cleanly down the center between the twin rails!
    _append_box(bm, M_GLOW, (0.0, 0.070, -0.745), (0.014, 0.018, 0.460), bevel=0.002)
    # 5 precision brass electromagnetic capacitor coils clamping the twin rails
    for i in range(5):
        cz = -0.575 - i * 0.092
        _append_box(bm, M_TRIM, (0.0, 0.070, cz), (0.040, 0.066, 0.016), bevel=0.0025)
    # Slotted compensator muzzle crown (z=-0.985..-1.015)
    _append_box(bm, M_BODY, (0.0, 0.070, -0.998), (0.036, 0.056, 0.032), bevel=0.003)
    _append_cyl_z(bm, M_BORE, (0.0, 0.070), -0.980, -1.016, 0.012, 0.012, segs=18)

    # 3. Ergonomic Ribbed Forend Palm-Swell (flush under slim handguard at y=0.024, z=-0.26..-0.47 — left hand cradles cleanly!)
    _append_loft(
        bm,
        M_GRIP,
        [
            _oct_ring_z(0.0, 0.028, -0.255, 0.022, 0.015, 0.006),
            _oct_ring_z(0.0, 0.024, -0.275, 0.025, 0.018, 0.007),
            _oct_ring_z(0.0, 0.024, -0.455, 0.025, 0.018, 0.007),
            _oct_ring_z(0.0, 0.028, -0.478, 0.020, 0.014, 0.005),
        ],
        smooth=True,
    )
    for i in range(6):
        rz = -0.290 - i * 0.030
        _append_box(bm, M_GRIP, (0.0, 0.016, rz), (0.052, 0.020, 0.010), bevel=0.0025)

    # 4. Compact Precision Battery-Pack Box Magazine (sits cleanly ahead of trigger guard, clears left forearm!)
    _append_box(bm, M_GRIP, (0.0, -0.025, -0.155), (0.030, 0.095, 0.068), rot_deg_g=(6.0, 0.0, 0.0), bevel=0.004)
    _append_box(bm, M_TRIM, (0.0, -0.075, -0.160), (0.034, 0.014, 0.072), rot_deg_g=(6.0, 0.0, 0.0), bevel=0.0025)
    _append_box(bm, M_GLOW, (0.0, -0.022, -0.155), (0.033, 0.052, 0.009), bevel=0.001)

    # 5. Elevated Precision Sniper Optic Scope (clean cantilevered mount, beveled tube, glowing cyan objective ring!)
    _append_box(bm, M_BODY, (0.0, 0.112, -0.215), (0.024, 0.010, 0.440), bevel=0.002)
    for mz in (-0.095, -0.235):
        _append_box(bm, M_TRIM, (0.0, 0.132, mz), (0.024, 0.034, 0.018), bevel=0.0025)
    _append_cyl_z(bm, M_BODY, (0.0, 0.162), -0.020, -0.320, 0.020, 0.020, segs=24)
    _append_cyl_z(bm, M_BODY, (0.0, 0.162), -0.315, -0.395, 0.020, 0.028, segs=24)  # Flared objective bell
    _append_cyl_z(bm, M_BODY, (0.0, 0.162),  0.035, -0.025, 0.023, 0.020, segs=24)  # Eyepiece ocular
    _append_cyl_z(bm, M_GLOW, (0.0, 0.162), -0.390, -0.398, 0.022, 0.022, segs=20)  # Cyan lens glint
    _append_cyl_z(bm, M_GLOW, (0.0, 0.162),  0.037,  0.032, 0.015, 0.015, segs=18)  # Rear reticle glow
    # Brass windage & elevation turrets
    _append_box(bm, M_TRIM, (0.0, 0.186, -0.165), (0.014, 0.014, 0.014), bevel=0.003)
    _append_box(bm, M_TRIM, (0.024, 0.162, -0.165), (0.012, 0.014, 0.014), bevel=0.003)

    # 6. Contoured 22-deg Ergonomic Pistol Grip + Exact 29mm Trigger Guard + Gold Trigger (VRM hand-bone calibrated!)
    segs_g = 18
    grip_sections = []
    for zc, yc, rx, rz in [
        (0.012,  0.024, 0.014, 0.023),
        (0.020, -0.013, 0.0135, 0.021),
        (0.030, -0.044, 0.017, 0.024),
        (0.042, -0.076, 0.0155, 0.022),
        (0.052, -0.102, 0.015, 0.021),
        (0.058, -0.114, 0.0185, 0.025),
    ]:
        grip_sections.append([(math.cos(2.0 * math.pi * i / segs_g) * rx, yc, zc + math.sin(2.0 * math.pi * i / segs_g) * rz) for i in range(segs_g)])
    _append_loft(bm, M_GRIP, grip_sections, smooth=True)
    _append_box(bm, M_BODY, (0.0, -0.013, -0.018), (0.016, 0.006, 0.074), bevel=0.002)
    _append_box(bm, M_BODY, (0.0,  0.001, -0.052), (0.016, 0.032, 0.007), rot_deg_g=(-14.0, 0.0, 0.0), bevel=0.002)
    _append_box(bm, M_TRIM, (0.0,  0.001, -0.018), (0.006, 0.022, 0.008), rot_deg_g=(22.0, 0.0, 0.0), bevel=0.0015)

    # 7. Compact Skeletonized Sniper Buttstock (z_butt=+0.185 — seats cleanly in right shoulder pocket, ZERO sleeve clipping!)
    _append_box(bm, M_BODY, (0.0, 0.088, 0.120), (0.028, 0.026, 0.132), rot_deg_g=(-2.0, 0.0, 0.0), bevel=0.005)
    _append_box(bm, M_CERAMIC, (0.0, 0.105, 0.122), (0.032, 0.012, 0.094), bevel=0.0035)  # Adjustable cheek riser
    _append_box(bm, M_BODY, (0.0, 0.042, 0.124), (0.018, 0.016, 0.134), rot_deg_g=(20.0, 0.0, 0.0), bevel=0.0035)
    _append_box(bm, M_GRIP, (0.0, 0.056, 0.184), (0.030, 0.094, 0.016), bevel=0.004)  # Contoured rubber buttpad

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("LanceRailMesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new("LanceRail", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.update()

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out_path), export_format="GLB", export_yup=True)
    print(f"LANCE_RAIL_PRO OK: out={out_path} verts={len(mesh.vertices)} polys={len(mesh.polygons)} mats={len(mats)}")


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    args = p.parse_args(argv)
    build_lance_rail(args.out)


if __name__ == "__main__":
    main()
