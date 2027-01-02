#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Blender 5.2 Production Asset Builder for Starlight Dress-Up Accessories, Wings, Props & Stage.
All meshes are smoothly subdivided/beveled, UV-mapped (TEXCOORD_0), oriented in standard glTF
(+X right, +Z_blender -> +Y_gltf up, +Y_blender -> -Z_gltf forward), with 6-DOF Socket_* empties.

Run:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python-exit-code 1 \
    --python pipeline/blender/dress_up/build_dressup_accessories.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


OUT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "assets", "dress_up"))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic=0.0, roughness=0.38, emit=None, emit_strength=0.0, alpha=1.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (rgba[0], rgba[1], rgba[2], alpha)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if alpha < 0.99:
            bsdf.inputs["Alpha"].default_value = alpha
            m.blend_method = "BLEND" if hasattr(m, "blend_method") else "OPAQUE"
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
            ax = abs(n.x)
            ay = abs(n.y)
            az = abs(n.z)
            for l in f.loops:
                co = l.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * 2.5 + 0.5, co.y * 2.5 + 0.5
                elif ay >= ax:
                    u, v = co.x * 2.5 + 0.5, co.z * 2.5 + 0.5
                else:
                    u, v = co.y * 2.5 + 0.5, co.z * 2.5 + 0.5
                l[uv_layer].uv = (u, v)
        bm.to_mesh(mesh)
        bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()


def add_socket(name: str, loc=(0.0, 0.0, 0.0), rot_xyz=(0.0, 0.0, 0.0)):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = "PLAIN_AXES"
    empty.empty_display_size = 0.05
    empty.location = Vector(loc)
    empty.rotation_mode = "XYZ"
    empty.rotation_euler = Euler(rot_xyz, "XYZ")
    bpy.context.scene.collection.objects.link(empty)
    return empty


def export_glb(rel_path: str):
    full = os.path.join(OUT_ROOT, rel_path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    for o in bpy.context.scene.objects:
        ensure_uvs_and_smooth(o)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=full,
        export_format="GLB",
        export_yup=True,
        export_extras=True,
        export_apply=True,
    )
    print("EXPORTED:", rel_path)


def new_mesh_obj(name: str, bm: bmesh.types.BMesh, mat, loc=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.scale = Vector(scale)
    if mat is not None:
        obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def make_curve_tube(name: str, pts, radii, mat, cyclic=False, bevel_res=6, res_u=16):
    curve_data = bpy.data.curves.new(name + "_curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.resolution_u = res_u
    curve_data.bevel_depth = 1.0
    curve_data.bevel_resolution = bevel_res
    curve_data.use_fill_caps = not cyclic
    spline = curve_data.splines.new("NURBS")
    spline.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        spline.points[i].co = (p[0], p[1], p[2], 1.0)
        spline.points[i].radius = radii[i] if isinstance(radii, (list, tuple)) else radii
    spline.use_cyclic_u = cyclic
    spline.use_endpoint_u = not cyclic
    spline.order_u = min(4, len(pts))
    c_obj = bpy.data.objects.new(name, curve_data)
    bpy.context.scene.collection.objects.link(c_obj)
    bpy.context.view_layer.objects.active = c_obj
    c_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    m_obj = bpy.context.active_object
    m_obj.select_set(False)
    if mat is not None:
        m_obj.data.materials.append(mat)
    return m_obj


def make_headband_arc(name: str, mat, width_x=0.108, arch_z=0.055, thick=0.0085, tilt_y=-0.012):
    # U-shaped elastic headband hugging head crown cleanly: center sits at (0, 0, 0.006), ends hug temples at z ~ -0.095
    pts = []
    radii = []
    n = 11
    for i in range(n):
        t = (i / (n - 1)) * 2.0 - 1.0  # -1..1
        ang = t * math.pi * 0.44
        x = math.sin(ang) * width_x
        z = (math.cos(ang) - 1.0) * (width_x * 0.96) + 0.006
        y = tilt_y + (1.0 - t * t) * 0.012
        pts.append((x, y, z))
        radii.append(thick * (0.65 + 0.35 * (1.0 - abs(t))))
    return make_curve_tube(name, pts, radii, mat, cyclic=False, bevel_res=5, res_u=10)


def make_star_mesh(name: str, mat, r_outer=0.035, r_inner=0.016, depth=0.010, points=5, loc=(0, 0, 0), rot=(0, 0, 0)):
    bm = bmesh.new()
    top_v = bm.verts.new((0.0, 0.0, depth * 0.5))
    bot_v = bm.verts.new((0.0, 0.0, -depth * 0.5))
    ring = []
    for i in range(points * 2):
        ang = math.pi * 0.5 + i * math.pi / points
        r = r_outer if i % 2 == 0 else r_inner
        ring.append(bm.verts.new((math.cos(ang) * r, math.sin(ang) * r, 0.0)))
    n = len(ring)
    for i in range(n):
        bm.faces.new((top_v, ring[i], ring[(i + 1) % n]))
        bm.faces.new((bot_v, ring[(i + 1) % n], ring[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_mesh_obj(name, bm, mat, loc=loc, rot=rot)


def make_sphere_bm(radius=0.02, segs=20, rings=12, scale=(1.0, 1.0, 1.0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    return bm


def make_bow(prefix: str, mat_ribbon, mat_pearl, center=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    objs = []
    # Center knot
    bm_k = make_sphere_bm(0.018 * scale, 16, 12, (1.1, 0.85, 0.95))
    objs.append(new_mesh_obj(prefix + "_Knot", bm_k, mat_ribbon, loc=center, rot=rot))
    # Pearl brooch
    bm_p = make_sphere_bm(0.011 * scale, 16, 12, (1.0, 0.65, 1.0))
    c_off = Euler(rot, "XYZ").to_matrix() @ Vector((0.0, 0.016 * scale, 0.0))
    objs.append(new_mesh_obj(prefix + "_Pearl", bm_p, mat_pearl, loc=Vector(center) + c_off, rot=rot))
    # Two sculpted loops + flowing tails
    m_rot = Euler(rot, "XYZ").to_matrix()
    for side in (-1.0, 1.0):
        lpts = [
            (0.008 * side * scale, 0.0, 0.0),
            (0.042 * side * scale, 0.016 * scale, 0.028 * scale),
            (0.072 * side * scale, 0.006 * scale, 0.004 * scale),
            (0.044 * side * scale, -0.010 * scale, -0.024 * scale),
            (0.008 * side * scale, 0.0, -0.004 * scale),
        ]
        lpts_w = [tuple(Vector(center) + m_rot @ Vector(p)) for p in lpts]
        objs.append(make_curve_tube(f"{prefix}_Loop_{int(side)}", lpts_w, [0.009 * scale, 0.017 * scale, 0.022 * scale, 0.017 * scale, 0.009 * scale], mat_ribbon, cyclic=True, bevel_res=5, res_u=12))
        tpts = [
            (0.008 * side * scale, -0.003 * scale, -0.006 * scale),
            (0.032 * side * scale, -0.012 * scale, -0.040 * scale),
            (0.056 * side * scale, -0.020 * scale, -0.078 * scale),
        ]
        tpts_w = [tuple(Vector(center) + m_rot @ Vector(p)) for p in tpts]
        objs.append(make_curve_tube(f"{prefix}_Tail_{int(side)}", tpts_w, [0.008 * scale, 0.013 * scale, 0.006 * scale], mat_ribbon, cyclic=False, bevel_res=4, res_u=8))
    return objs


def make_blossom(prefix: str, mat_petal, mat_center, center=(0, 0, 0), rot=(0, 0, 0), radius=0.022):
    m_rot = Euler(rot, "XYZ").to_matrix()
    objs = []
    bm_c = make_sphere_bm(radius * 0.28, 12, 8, (1.0, 1.0, 0.65))
    objs.append(new_mesh_obj(prefix + "_Pistil", bm_c, mat_center, loc=center, rot=rot))
    for i in range(5):
        ang = i * (2.0 * math.pi / 5.0)
        p_loc = Vector(center) + m_rot @ Vector((math.cos(ang) * radius * 0.56, math.sin(ang) * radius * 0.56, -radius * 0.06))
        p_rot = (m_rot @ Euler((0.28, 0.0, ang + math.pi * 0.5), "XYZ").to_matrix()).to_euler("XYZ")
        bm_p = make_sphere_bm(radius * 0.44, 12, 8, (0.72, 1.05, 0.28))
        objs.append(new_mesh_obj(f"{prefix}_Petal_{i}", bm_p, mat_petal, loc=p_loc, rot=p_rot))
    return objs


# ────────────────────────────── 8 HAIR ACCESSORIES ──────────────────────────────

def build_acc_tiara():
    clear_scene()
    m_gold = make_mat("TiaraGold", (1.0, 0.84, 0.44), metallic=0.86, roughness=0.18)
    m_pearl = make_mat("TiaraPearl", (1.0, 0.97, 0.99), metallic=0.10, roughness=0.16)
    m_gem = make_mat("TiaraPinkGem", (1.0, 0.34, 0.68), metallic=0.18, roughness=0.06, emit=(1.0, 0.38, 0.72), emit_strength=0.95)
    m_aqua = make_mat("TiaraAquaGem", (0.56, 0.90, 1.0), metallic=0.18, roughness=0.06, emit=(0.56, 0.90, 1.0), emit_strength=0.72)

    # Regal fairytale crown hugging front AND slender curved back band so rear views never show a floating gap!
    pts = []
    radii = []
    for i in range(24):
        ang = (i / 24.0) * (2.0 * math.pi)
        t_fr = max(0.0, math.cos(ang))
        x = math.sin(ang) * (0.084 if t_fr > 0.2 else 0.080)
        y = math.cos(ang) * 0.068 - 0.008
        z = -0.006 + (t_fr ** 1.4) * 0.016 - (1.0 - t_fr) * 0.008
        pts.append((x, y, z))
        radii.append(0.0050 if t_fr > 0.3 else 0.0034)
    make_curve_tube("TiaraBase", pts, radii, m_gold, cyclic=True, bevel_res=5, res_u=16)

    peaks = [(-0.82, 0.044), (-0.42, 0.066), (0.0, 0.094), (0.42, 0.066), (0.82, 0.044)]
    for idx, (ang, h) in enumerate(peaks):
        t_fr = max(0.0, math.cos(ang))
        bx = math.sin(ang) * 0.083
        by = math.cos(ang) * 0.067 - 0.008
        bz = -0.005 + (t_fr ** 1.4) * 0.015
        a_pts = [
            (bx - 0.014 * math.cos(ang), by + 0.005, bz),
            (bx * 0.90, by + 0.013, bz + h),
            (bx + 0.014 * math.cos(ang), by + 0.005, bz),
        ]
        make_curve_tube(f"TiaraArch_{idx}", a_pts, [0.0036, 0.0046, 0.0036], m_gold, cyclic=False, bevel_res=4, res_u=10)
        bm_prl = make_sphere_bm(0.0088 if idx == 2 else 0.0064, 14, 10)
        new_mesh_obj(f"TiaraPearl_{idx}", bm_prl, m_pearl, loc=(bx * 0.90, by + 0.013, bz + h + 0.005))
        if idx in (1, 3):
            bm_aq = make_sphere_bm(0.0095, 10, 8, (0.9, 0.6, 1.25))
            new_mesh_obj(f"TiaraSideGem_{idx}", bm_aq, m_aqua, loc=(bx * 0.94, by + 0.011, bz + h * 0.45))

    # Sparkling center jewel
    bm_g = make_sphere_bm(0.0185, 10, 8, (0.95, 0.60, 1.28))
    new_mesh_obj("TiaraCenterGem", bm_g, m_gem, loc=(0.0, 0.068, 0.036))

    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_tiara_crown.glb")


def build_acc_bunny_ears():
    clear_scene()
    m_band = make_mat("BunnyPlush", (1.0, 0.78, 0.88), roughness=0.68)
    m_inner = make_mat("BunnyInner", (1.0, 0.48, 0.68), roughness=0.55)
    m_bow = make_mat("BunnyBow", (1.0, 0.34, 0.62), roughness=0.35)
    m_pearl = make_mat("BunnyPearl", (1.0, 0.96, 0.98), metallic=0.1, roughness=0.18)

    # Visible plush velvet headband sitting cleanly on top of crown
    make_headband_arc("BunnyBand", m_band, width_x=0.088, arch_z=0.050, thick=0.012, tilt_y=0.004)
    for side in (-1.0, 1.0):
        # Adorable bent floppy lop-bunny ears curving out & gently drooping (never cropped off top!)
        ear_pts = [
            (0.048 * side, 0.002, 0.004),
            (0.078 * side, 0.006, 0.068),
            (0.118 * side, 0.022, 0.098),
            (0.146 * side, 0.036, 0.056),
            (0.152 * side, 0.040, 0.018),
        ]
        make_curve_tube(f"BunnyEar_{int(side)}", ear_pts, [0.013, 0.022, 0.024, 0.020, 0.010], m_band, cyclic=False, bevel_res=6, res_u=14)
        in_pts = [
            (0.050 * side, 0.012, 0.014),
            (0.080 * side, 0.016, 0.068),
            (0.118 * side, 0.030, 0.092),
            (0.144 * side, 0.042, 0.056),
        ]
        make_curve_tube(f"BunnyInner_{int(side)}", in_pts, [0.007, 0.012, 0.013, 0.008], m_inner, cyclic=False, bevel_res=5, res_u=10)

    make_bow("BunnyBow", m_bow, m_pearl, center=(0.0, 0.020, 0.020), rot=(0.18, 0.0, 0.0), scale=0.72)
    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_bunny_ears.glb")


def build_acc_big_bow():
    clear_scene()
    m_band = make_mat("BowBand", (1.0, 0.78, 0.88), roughness=0.45)
    m_bow = make_mat("BigBowSatin", (1.0, 0.38, 0.64), roughness=0.30)
    m_pearl = make_mat("BigBowPearl", (1.0, 0.96, 0.98), metallic=0.15, roughness=0.16)

    make_headband_arc("BowHeadband", m_band, width_x=0.088, arch_z=0.050, thick=0.0085, tilt_y=0.0)
    make_bow("CrownBigBow", m_bow, m_pearl, center=(0.0, 0.012, 0.026), rot=(0.10, 0.0, 0.0), scale=1.42)
    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_big_bow.glb")


def build_acc_cat_ears():
    clear_scene()
    m_band = make_mat("CatBand", (0.98, 0.76, 0.86), roughness=0.45)
    m_ear = make_mat("CatEarOuter", (1.0, 0.94, 0.97), roughness=0.55)
    m_inner = make_mat("CatEarPink", (1.0, 0.52, 0.74), roughness=0.46)
    m_gold = make_mat("CatBellGold", (1.0, 0.84, 0.34), metallic=0.88, roughness=0.18)

    make_headband_arc("CatHeadband", m_band, width_x=0.088, arch_z=0.050, thick=0.010, tilt_y=0.0)
    for side in (-1.0, 1.0):
        # 1.25x cute plush cat ears with rounded profile & rosy pink inner lining
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=18, radius1=0.037, radius2=0.007, depth=0.084)
        for v in bm.verts:
            v.co.y *= 0.44
        new_mesh_obj(f"CatEar_{int(side)}", bm, m_ear, loc=(0.062 * side, 0.008, 0.028), rot=(0.08, -0.34 * side, 0.0))

        bm_in = bmesh.new()
        bmesh.ops.create_cone(bm_in, cap_ends=True, cap_tris=False, segments=16, radius1=0.023, radius2=0.004, depth=0.060)
        for v in bm_in.verts:
            v.co.y *= 0.38
        new_mesh_obj(f"CatInner_{int(side)}", bm_in, m_inner, loc=(0.063 * side, 0.015, 0.026), rot=(0.08, -0.34 * side, 0.0))

    bm_bell = make_sphere_bm(0.014, 14, 10)
    new_mesh_obj("CatBell", bm_bell, m_gold, loc=(-0.056, 0.024, 0.002))
    make_bow("CatBellBow", m_inner, m_gold, center=(-0.056, 0.028, 0.014), rot=(0.15, -0.25, 0.0), scale=0.35)
    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_cat_ears.glb")


def build_acc_flower_crown():
    clear_scene()
    m_vine = make_mat("WreathVine", (0.46, 0.84, 0.54), roughness=0.52)
    m_sakura = make_mat("WreathSakura", (1.0, 0.72, 0.86), roughness=0.38)
    m_daisy = make_mat("WreathDaisy", (1.0, 0.96, 0.82), roughness=0.40)
    m_gold = make_mat("WreathGold", (1.0, 0.84, 0.34), roughness=0.30, emit=(1.0, 0.86, 0.38), emit_strength=0.28)

    pts = []
    for i in range(20):
        a = i * (2.0 * math.pi / 20.0)
        side_droop = (math.sin(a) ** 2) * 0.018
        pts.append((math.sin(a) * 0.092, math.cos(a) * 0.098 - 0.008, -0.026 + math.cos(a) * 0.010 - side_droop))
    make_curve_tube("FlowerWreathVine", pts, 0.0080, m_vine, cyclic=True, bevel_res=5, res_u=16)

    for i in range(10):
        a = (i - 4.5) * (2.0 * math.pi / 10.0)
        side_droop = (math.sin(a) ** 2) * 0.018
        fx = math.sin(a) * 0.096
        fy = math.cos(a) * 0.102 - 0.008
        fz = -0.022 + math.cos(a) * 0.010 - side_droop
        mat_p = m_sakura if i % 2 == 0 else m_daisy
        make_blossom(f"WreathFlower_{i}", mat_p, m_gold, center=(fx, fy, fz), rot=(math.pi * 0.5 - 0.34, 0.0, -a), radius=0.025 if i % 2 == 0 else 0.021)

    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_flower_crown.glb")


def build_acc_star_clips():
    clear_scene()
    m_gold = make_mat("ClipGold", (1.0, 0.84, 0.34), metallic=0.85, roughness=0.18, emit=(1.0, 0.85, 0.4), emit_strength=0.20)
    m_gem = make_mat("ClipGemPink", (1.0, 0.45, 0.78), metallic=0.25, roughness=0.12, emit=(1.0, 0.48, 0.8), emit_strength=0.45)

    # Twin star clips resting smoothly on exterior right temple bangs (clear of eye/eyebrow)
    make_star_mesh("StarClipBig", m_gold, r_outer=0.028, r_inner=0.013, depth=0.007, loc=(0.010, 0.022, 0.012), rot=(math.pi * 0.5, 0.0, -0.58))
    bm_g1 = make_sphere_bm(0.008, 12, 8)
    new_mesh_obj("StarGemBig", bm_g1, m_gem, loc=(0.014, 0.026, 0.012))
    make_star_mesh("StarClipSmall", m_gold, r_outer=0.020, r_inner=0.0095, depth=0.006, loc=(0.030, 0.009, -0.016), rot=(math.pi * 0.5, 0.0, -0.82))
    bm_g2 = make_sphere_bm(0.006, 10, 8)
    new_mesh_obj("StarGemSmall", bm_g2, m_gem, loc=(0.035, 0.013, -0.016))

    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_star_clips.glb")


def build_acc_beret_hat():
    clear_scene()
    m_felt = make_mat("BeretFelt", (1.0, 0.62, 0.78), roughness=0.72)
    m_trim = make_mat("BeretTrim", (0.98, 0.92, 0.95), roughness=0.45)
    m_bow = make_mat("BeretBow", (0.96, 0.34, 0.58), roughness=0.36)
    m_pearl = make_mat("BeretPearl", (1.0, 0.96, 0.98), metallic=0.1, roughness=0.2)

    # Snugly seated French artist beret hugging crown & bangs contour with ZERO left air gap!
    tilt = Euler((-0.10, 0.14, 0.0), "XYZ")
    bm_dome = make_sphere_bm(0.114, 28, 16, (1.08, 1.12, 0.42))
    new_mesh_obj("BeretCrown", bm_dome, m_felt, loc=(0.012, -0.006, -0.004), rot=tilt)
    bm_rim = bmesh.new()
    bmesh.ops.create_cone(bm_rim, cap_ends=False, cap_tris=False, segments=28, radius1=0.089, radius2=0.095, depth=0.028)
    new_mesh_obj("BeretRim", bm_rim, m_trim, loc=(0.008, -0.006, -0.018), rot=tilt)
    bm_stem = make_sphere_bm(0.013, 14, 10, (1.0, 1.0, 1.25))
    new_mesh_obj("BeretPom", bm_stem, m_trim, loc=(0.022, -0.012, 0.048), rot=tilt)
    make_bow("BeretSideBow", m_bow, m_pearl, center=(-0.064, 0.046, -0.008), rot=(0.20, 0.0, 0.58), scale=0.56)

    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_beret_hat.glb")


def build_acc_angel_halo():
    clear_scene()
    m_halo = make_mat("AngelHaloGold", (1.0, 0.88, 0.42), metallic=0.65, roughness=0.18, emit=(1.0, 0.86, 0.42), emit_strength=0.85)
    m_wing = make_mat("AngelMiniWing", (1.0, 0.96, 1.0), roughness=0.30, emit=(0.95, 0.92, 1.0), emit_strength=0.20)

    # Gently tilted halo + front mini star so it reads clearly from front & side angles
    tilt_h = Euler((-0.36, 0.0, 0.0), "XYZ").to_matrix()
    pts = []
    for i in range(20):
        a = i * (2.0 * math.pi / 20.0)
        p = tilt_h @ Vector((math.cos(a) * 0.094, math.sin(a) * 0.094, 0.0)) + Vector((0.0, -0.012, 0.068))
        pts.append(tuple(p))
    make_curve_tube("HaloRing", pts, 0.0082, m_halo, cyclic=True, bevel_res=5, res_u=14)
    front_star_loc = tilt_h @ Vector((0.0, 0.094, 0.0)) + Vector((0.0, -0.012, 0.068))
    make_star_mesh("HaloFrontStar", m_halo, r_outer=0.022, r_inner=0.010, depth=0.007, loc=tuple(front_star_loc), rot=(math.pi * 0.5 - 0.36, 0.0, 0.0))
    for side in (-1.0, 1.0):
        for f_i in range(3):
            w_pts = [
                (0.092 * side, -0.016, 0.066 - f_i * 0.008),
                ((0.128 - f_i * 0.010) * side, -0.026, 0.090 - f_i * 0.012),
                ((0.145 - f_i * 0.014) * side, -0.032, 0.104 - f_i * 0.018),
            ]
            make_curve_tube(f"HaloWing_{int(side)}_{f_i}", w_pts, [0.005, 0.007, 0.003], m_wing, cyclic=False, bevel_res=4, res_u=8)

    add_socket("Socket_HeadMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("hair_acc/acc_angel_halo.glb")


# ────────────────────────────── 3 BACK WINGS / RIBBONS ──────────────────────────────

def build_wing_butterfly():
    clear_scene()
    m_frame = make_mat("ButterflyGold", (1.0, 0.84, 0.42), metallic=0.72, roughness=0.24)
    m_wing_u = make_mat("ButterflyMembraneU", (0.58, 0.92, 1.0), roughness=0.20, emit=(0.58, 0.92, 1.0), emit_strength=0.45, alpha=0.82)
    m_wing_l = make_mat("ButterflyMembraneL", (1.0, 0.66, 0.88), roughness=0.22, emit=(1.0, 0.66, 0.88), emit_strength=0.40, alpha=0.82)

    for side in (-1.0, 1.0):
        # Upper wing frame + translucent sculpted lobe (sweeps backward -Y_blender = +Z_gltf & outward)
        u_pts = [
            (0.015 * side, -0.01, 0.02),
            (0.22 * side, -0.11, 0.20),
            (0.38 * side, -0.19, 0.16),
            (0.32 * side, -0.16, -0.03),
            (0.04 * side, -0.02, -0.01),
        ]
        make_curve_tube(f"BflyRimU_{int(side)}", u_pts, 0.007, m_frame, cyclic=True, bevel_res=4, res_u=12)
        bm_u = make_sphere_bm(0.16, 16, 12, (1.15, 0.06, 0.72))
        new_mesh_obj(f"BflyPaneU_{int(side)}", bm_u, m_wing_u, loc=(0.19 * side, -0.10, 0.09), rot=(0.0, -0.26 * side, 0.44 * side))

        l_pts = [
            (0.015 * side, -0.01, -0.02),
            (0.26 * side, -0.13, -0.05),
            (0.22 * side, -0.12, -0.24),
            (0.05 * side, -0.04, -0.18),
        ]
        make_curve_tube(f"BflyRimL_{int(side)}", l_pts, 0.006, m_frame, cyclic=True, bevel_res=4, res_u=10)
        bm_l = make_sphere_bm(0.12, 16, 10, (0.98, 0.06, 0.85))
        new_mesh_obj(f"BflyPaneL_{int(side)}", bm_l, m_wing_l, loc=(0.14 * side, -0.08, -0.12), rot=(0.0, 0.28 * side, 0.44 * side))

    add_socket("Socket_BackMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("wings/wing_butterfly.glb")


def build_wing_angel():
    clear_scene()
    m_feather = make_mat("AngelFeather", (1.0, 0.98, 1.0), roughness=0.38, emit=(0.98, 0.96, 1.0), emit_strength=0.16)
    m_gold = make_mat("AngelWingGold", (1.0, 0.85, 0.42), metallic=0.80, roughness=0.22)

    for side in (-1.0, 1.0):
        # Upper arch bone
        arch = [
            (0.02 * side, -0.01, 0.01),
            (0.16 * side, -0.08, 0.14),
            (0.35 * side, -0.15, 0.12),
        ]
        make_curve_tube(f"AngelArch_{int(side)}", arch, [0.012, 0.014, 0.008], m_gold, cyclic=False, bevel_res=4, res_u=10)
        for fi in range(7):
            u = fi / 6.0
            px = (0.08 + u * 0.26) * side
            py = -0.05 - u * 0.09
            pz = 0.08 - u * 0.16
            flen = 0.22 - u * 0.08
            bm_f = make_sphere_bm(1.0, 12, 8, (0.026, 0.012, flen * 0.5))
            new_mesh_obj(f"AngelFeather_{int(side)}_{fi}", bm_f, m_feather, loc=(px, py, pz - flen * 0.25), rot=(-0.22, (-0.38 + u * 0.22) * side, 0.32 * side))

    add_socket("Socket_BackMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("wings/wing_angel.glb")


def build_wing_back_bow():
    clear_scene()
    m_bow = make_mat("BackBowRibbon", (1.0, 0.44, 0.68), roughness=0.34)
    m_pearl = make_mat("BackBowPearl", (1.0, 0.94, 0.96), metallic=0.15, roughness=0.18)
    # Face backward (-Y_blender = +Z_gltf)
    make_bow("BackDressBow", m_bow, m_pearl, center=(0.0, -0.032, -0.06), rot=(0.12, 0.0, math.pi), scale=2.15)
    add_socket("Socket_BackMount", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    export_glb("wings/wing_back_bow.glb")


# ────────────────────────────── 3 HANDHELD CUTE PROPS ──────────────────────────────

def build_prop_star_wand():
    clear_scene()
    m_shaft = make_mat("WandPearlPink", (1.0, 0.80, 0.90), roughness=0.26)
    m_gold = make_mat("WandGold", (1.0, 0.84, 0.36), metallic=0.86, roughness=0.18)
    m_star = make_mat("WandStarCrystal", (1.0, 0.92, 0.44), metallic=0.20, roughness=0.08, emit=(1.0, 0.88, 0.40), emit_strength=1.70)
    m_bow = make_mat("WandBow", (1.0, 0.36, 0.64), roughness=0.32)

    make_curve_tube("WandShaft", [(0, 0, -0.08), (0, 0, 0.36)], [0.010, 0.0115], m_shaft, cyclic=False, bevel_res=5, res_u=10)
    for bz in (0.16, 0.30):
        new_mesh_obj(f"WandGoldBead_{int(bz*100)}", make_sphere_bm(0.014, 14, 10), m_gold, loc=(0, 0, bz))
    c_pts = []
    for i in range(11):
        a = -math.pi * 0.78 + i * (math.pi * 1.56 / 10.0)
        c_pts.append((math.sin(a) * 0.056, 0.0, 0.40 + math.cos(a) * 0.056))
    make_curve_tube("WandCrescent", c_pts, 0.0072, m_gold, cyclic=False, bevel_res=5, res_u=12)
    make_star_mesh("WandTopStar", m_star, r_outer=0.064, r_inner=0.029, depth=0.022, loc=(0, 0, 0.41), rot=(math.pi * 0.5, 0.0, 0.0))
    make_bow("WandCollarBow", m_bow, m_gold, center=(0, 0.014, 0.28), rot=(0.0, 0.0, 0.0), scale=0.78)

    add_socket("Socket_GripR", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH":
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            for v in o.data.vertices:
                # Rotate +Z shaft -> +X_blender (+X_palm thumb-up) & tuck handle 2.2cm deep into closed palm grip
                v.co = Vector((v.co.z, v.co.y, -v.co.x - 0.022))
            o.data.update()
            o.select_set(False)
    export_glb("props/prop_star_wand.glb")


def build_prop_bunny_plush():
    clear_scene()
    m_fur = make_mat("PlushFur", (1.0, 0.92, 0.96), roughness=0.74)
    m_inner = make_mat("PlushEarInner", (1.0, 0.64, 0.78), roughness=0.60)
    m_pink = make_mat("PlushPink", (1.0, 0.50, 0.70), roughness=0.55)
    m_eye = make_mat("PlushEye", (0.12, 0.10, 0.16), roughness=0.14)
    m_eye_hi = make_mat("PlushEyeSparkle", (1.0, 1.0, 1.0), roughness=0.10, emit=(1.0, 1.0, 1.0), emit_strength=0.65)
    m_bow = make_mat("PlushRibbon", (1.0, 0.36, 0.62), roughness=0.32)

    new_mesh_obj("PlushCradleWrap", make_sphere_bm(0.036, 14, 8, (1.15, 0.95, 0.75)), m_bow, loc=(0.0, 0.008, 0.002))
    new_mesh_obj("PlushBody", make_sphere_bm(0.070, 20, 14, (0.95, 0.85, 1.12)), m_fur, loc=(0.0, 0.022, 0.058))
    new_mesh_obj("PlushHead", make_sphere_bm(0.068, 20, 14, (1.08, 0.96, 0.96)), m_fur, loc=(0.0, 0.028, 0.160))
    new_mesh_obj("PlushMuzzle", make_sphere_bm(0.026, 14, 10, (1.25, 0.62, 0.85)), m_fur, loc=(0.0, 0.082, 0.150))
    new_mesh_obj("PlushNose", make_sphere_bm(0.0075, 12, 8, (1.2, 0.7, 0.85)), m_pink, loc=(0.0, 0.097, 0.158))
    new_mesh_obj("PlushCottonTail", make_sphere_bm(0.022, 12, 8), m_fur, loc=(0.0, -0.044, 0.045))
    for s in (-1.0, 1.0):
        make_curve_tube(f"PlushEar_{int(s)}", [(0.032 * s, 0.024, 0.212), (0.054 * s, 0.014, 0.285), (0.068 * s, 0.034, 0.242)], [0.017, 0.024, 0.014], m_fur, bevel_res=5, res_u=12)
        make_curve_tube(f"PlushInnerEar_{int(s)}", [(0.033 * s, 0.033, 0.214), (0.054 * s, 0.026, 0.278), (0.066 * s, 0.042, 0.244)], [0.009, 0.013, 0.007], m_inner, bevel_res=4, res_u=10)
        new_mesh_obj(f"PlushEye_{int(s)}", make_sphere_bm(0.0095, 12, 10, (0.95, 0.68, 1.05)), m_eye, loc=(0.025 * s, 0.086, 0.172))
        new_mesh_obj(f"PlushEyeHi_{int(s)}", make_sphere_bm(0.0032, 8, 6), m_eye_hi, loc=(0.022 * s, 0.092, 0.176))
        new_mesh_obj(f"PlushCheek_{int(s)}", make_sphere_bm(0.013, 12, 8, (1.15, 0.42, 0.80)), m_pink, loc=(0.040 * s, 0.078, 0.151))
        new_mesh_obj(f"PlushArm_{int(s)}", make_sphere_bm(0.021, 12, 8, (0.85, 0.85, 1.3)), m_fur, loc=(0.060 * s, 0.040, 0.095), rot=(0.4, 0.4 * s, 0.0))
        new_mesh_obj(f"PlushFoot_{int(s)}", make_sphere_bm(0.025, 12, 8, (0.9, 1.35, 0.75)), m_fur, loc=(0.035 * s, 0.054, 0.006))
    make_bow("PlushNeckBow", m_bow, m_fur, center=(0.0, 0.072, 0.112), rot=(0.12, 0.0, 0.0), scale=0.74)

    add_socket("Socket_GripR", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH":
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            for v in o.data.vertices:
                # Cradle Bunny snugly INSIDE palm & inner forearm so thumb+4 fingers wrap its ribbon waist!
                v.co = Vector((v.co.z * 0.82 - 0.014, v.co.y * 0.82 + 0.032, -v.co.x * 0.82 - 0.022))
            o.data.update()
            o.select_set(False)
    export_glb("props/prop_bunny_plush.glb")


def build_prop_lace_parasol():
    clear_scene()
    m_ivory = make_mat("ParasolIvory", (1.0, 0.96, 0.92), roughness=0.26)
    m_canopy = make_mat("ParasolPink", (1.0, 0.72, 0.86), roughness=0.38, emit=(1.0, 0.76, 0.88), emit_strength=0.14)
    m_stripe = make_mat("ParasolCream", (1.0, 0.96, 0.98), roughness=0.36, emit=(1.0, 0.96, 0.98), emit_strength=0.14)
    m_lace = make_mat("ParasolLace", (1.0, 0.98, 0.99), roughness=0.40)
    m_gold = make_mat("ParasolGold", (1.0, 0.84, 0.36), metallic=0.82, roughness=0.20)

    make_curve_tube("ParasolGripSleeve", [(0, 0, -0.038), (0, 0, 0.062)], 0.0155, m_gold, bevel_res=5, res_u=8)
    make_curve_tube("ParasolShaft", [(0, 0, -0.058), (0, 0, 0.72)], 0.0095, m_ivory, bevel_res=5, res_u=8)
    j_pts = [(0, 0, -0.058), (0, -0.018, -0.095), (0, -0.044, -0.072)]
    make_curve_tube("ParasolHandle", j_pts, 0.011, m_gold, bevel_res=5, res_u=8)
    bm_dome = bmesh.new()
    bmesh.ops.create_cone(bm_dome, cap_ends=False, cap_tris=False, segments=20, radius1=0.33, radius2=0.02, depth=0.15)
    for v in bm_dome.verts:
        if v.co.z < 0.0:
            ang = math.atan2(v.co.y, v.co.x)
            v.co.z -= 0.024 * abs(math.sin(ang * 5.0))
    dome_obj = new_mesh_obj("ParasolCanopy", bm_dome, m_canopy, loc=(0, 0, 0.65))
    dome_obj.data.materials.append(m_stripe)
    for f in dome_obj.data.polygons:
        ang = math.atan2(f.center.y, f.center.x)
        f.material_index = 1 if int(math.floor((ang + math.pi) / (math.pi * 0.2))) % 2 == 0 else 0
    r_pts = []
    for i in range(44):
        a = i * (2.0 * math.pi / 44.0)
        r_pts.append((math.cos(a) * 0.332, math.sin(a) * 0.332, 0.576 - 0.022 * abs(math.sin(a * 5.0))))
    make_curve_tube("ParasolLaceRim", r_pts, 0.013, m_lace, cyclic=True, bevel_res=3, res_u=8)
    make_bow("ParasolTopBow", m_canopy, m_gold, center=(0, 0.012, 0.735), scale=0.76)
    new_mesh_obj("ParasolFinial", make_sphere_bm(0.014, 12, 10), m_gold, loc=(0, 0, 0.752))

    add_socket("Socket_GripR", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH":
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            for v in o.data.vertices:
                # Rotate +Z shaft -> +X_blender (+X_palm thumb-up) & tuck handle 2.2cm deep into closed palm grip
                v.co = Vector((v.co.z, v.co.y, -v.co.x - 0.022))
            o.data.update()
            o.select_set(False)
    export_glb("props/prop_lace_parasol.glb")


# ────────────────────────────── 4 WORLD PLAYGROUND PROPS ──────────────────────────────

def build_world_stage_podium():
    clear_scene()
    m_marble = make_mat("StageMarble", (1.0, 0.94, 0.97), roughness=0.22)
    m_pink = make_mat("StagePinkTier", (1.0, 0.68, 0.84), roughness=0.26)
    m_gold = make_mat("StageGoldTrim", (1.0, 0.83, 0.36), metallic=0.82, roughness=0.22)

    bm1 = bmesh.new()
    bmesh.ops.create_cone(bm1, cap_ends=True, cap_tris=False, segments=36, radius1=1.80, radius2=1.72, depth=0.12)
    new_mesh_obj("StageBase", bm1, m_pink, loc=(0, 0, 0.06))
    bm2 = bmesh.new()
    bmesh.ops.create_cone(bm2, cap_ends=True, cap_tris=False, segments=36, radius1=1.48, radius2=1.45, depth=0.12)
    new_mesh_obj("StageTop", bm2, m_marble, loc=(0, 0, 0.18))
    rim_pts = [(math.cos(i * math.pi / 16.0) * 1.47, math.sin(i * math.pi / 16.0) * 1.47, 0.24) for i in range(32)]
    make_curve_tube("StageGoldRim", rim_pts, 0.022, m_gold, cyclic=True, bevel_res=4, res_u=16)

    add_socket("Socket_StageCenter", (0.0, 0.0, 0.24), (0.0, 0.0, 0.0))
    export_glb("world/stage_podium.glb")


def build_world_flower_trampoline():
    clear_scene()
    m_pad = make_mat("FlowerCenter", (1.0, 0.86, 0.36), roughness=0.45, emit=(1.0, 0.84, 0.32), emit_strength=0.18)
    m_petal = make_mat("FlowerPetal", (1.0, 0.70, 0.86), roughness=0.38)
    m_stem = make_mat("FlowerStem", (0.48, 0.86, 0.56), roughness=0.52)

    bm_s = bmesh.new()
    bmesh.ops.create_cone(bm_s, cap_ends=True, cap_tris=False, segments=24, radius1=1.18, radius2=1.10, depth=0.16)
    new_mesh_obj("FlowerBase", bm_s, m_stem, loc=(0, 0, 0.08))
    for i in range(6):
        ang = i * (2.0 * math.pi / 6.0)
        bm_p = make_sphere_bm(0.58, 16, 10, (0.92, 1.15, 0.28))
        new_mesh_obj(f"TrampolinePetal_{i}", bm_p, m_petal, loc=(math.cos(ang) * 0.92, math.sin(ang) * 0.92, 0.18), rot=(0.0, 0.0, ang))
    bm_c = make_sphere_bm(0.72, 24, 12, (1.0, 1.0, 0.34))
    new_mesh_obj("FlowerCushion", bm_c, m_pad, loc=(0, 0, 0.22))

    add_socket("Socket_BounceCenter", (0.0, 0.0, 0.42), (0.0, 0.0, 0.0))
    export_glb("world/flower_trampoline.glb")


def build_world_garden_arch():
    clear_scene()
    m_arch = make_mat("ArchCream", (1.0, 0.96, 0.92), roughness=0.32)
    m_pink = make_mat("ArchBlossom", (1.0, 0.68, 0.84), roughness=0.40)
    m_gold = make_mat("ArchGold", (1.0, 0.84, 0.36), metallic=0.78, roughness=0.24)
    m_leaf = make_mat("ArchVine", (0.48, 0.84, 0.56), roughness=0.52)

    pts = []
    for i in range(17):
        t = i / 16.0
        a = t * math.pi
        pts.append((math.cos(a) * 1.95, 0.0, 0.15 + math.sin(a) * 3.15))
    # Extend straight posts down to z=0
    pts = [(1.95, 0.0, 0.0)] + pts + [(-1.95, 0.0, 0.0)]
    make_curve_tube("GardenArchBeam", pts, 0.12, m_arch, cyclic=False, bevel_res=5, res_u=16)

    for s in (-1.0, 1.0):
        bm_p = bmesh.new()
        bmesh.ops.create_cone(bm_p, cap_ends=True, cap_tris=False, segments=16, radius1=0.28, radius2=0.22, depth=0.35)
        new_mesh_obj(f"ArchPlinth_{int(s)}", bm_p, m_gold, loc=(1.95 * s, 0.0, 0.175))

    for i in range(1, 16, 2):
        p = pts[i]
        make_blossom(f"ArchFlower_{i}", m_pink, m_gold, center=(p[0], p[1] + 0.14, p[2]), rot=(math.pi * 0.5, 0.0, 0.0), radius=0.22)
        make_blossom(f"ArchFlowerB_{i}", m_pink, m_gold, center=(p[0], p[1] - 0.14, p[2]), rot=(-math.pi * 0.5, 0.0, 0.0), radius=0.22)
    make_star_mesh("ArchCrownStar", m_gold, r_outer=0.28, r_inner=0.13, depth=0.07, loc=(0.0, 0.0, 3.48), rot=(math.pi * 0.5, 0.0, 0.0))

    export_glb("world/garden_arch.glb")


def build_world_star_collectible():
    clear_scene()
    m_star = make_mat("CandyStarGold", (1.0, 0.88, 0.34), metallic=0.35, roughness=0.14, emit=(1.0, 0.85, 0.32), emit_strength=0.95)
    m_halo = make_mat("CandyStarRing", (1.0, 0.62, 0.86), metallic=0.30, roughness=0.20, emit=(1.0, 0.62, 0.86), emit_strength=0.60)
    make_star_mesh("CandyStar", m_star, r_outer=0.34, r_inner=0.16, depth=0.14, loc=(0.0, 0.0, 0.42), rot=(math.pi * 0.5, 0.0, 0.0))
    ring_pts = [(math.cos(i * math.pi / 12.0) * 0.42, math.sin(i * math.pi / 12.0) * 0.42, 0.42) for i in range(24)]
    make_curve_tube("CandyStarHalo", ring_pts, 0.018, m_halo, cyclic=True, bevel_res=3, res_u=8)
    export_glb("world/star_collectible.glb")


def build_world_meadow_butterfly():
    clear_scene()
    m_body = make_mat("BflyBody", (0.36, 0.24, 0.38), roughness=0.45)
    m_wu = make_mat("BflyWingUpper", (1.0, 0.58, 0.84), roughness=0.24, emit=(1.0, 0.58, 0.84), emit_strength=0.28)
    m_wl = make_mat("BflyWingLower", (0.58, 0.88, 1.0), roughness=0.24, emit=(0.58, 0.88, 1.0), emit_strength=0.24)
    make_curve_tube("BflyTorso", [(0.0, -0.14, 0.0), (0.0, 0.0, 0.02), (0.0, 0.14, 0.04)], [0.022, 0.030, 0.026], m_body, bevel_res=4, res_u=8)
    for side in (-1.0, 1.0):
        make_curve_tube(f"BflyAntenna_{int(side)}", [(0.01 * side, 0.14, 0.04), (0.045 * side, 0.24, 0.11)], [0.004, 0.003], m_body, bevel_res=3, res_u=6)
        bm_u = make_sphere_bm(0.18, 14, 10, (1.15, 0.72, 0.06))
        new_mesh_obj(f"MeadowWingU_{int(side)}", bm_u, m_wu, loc=(0.18 * side, 0.05, 0.06), rot=(0.08, -0.35 * side, 0.22 * side))
        bm_l = make_sphere_bm(0.13, 12, 8, (0.95, 0.85, 0.06))
        new_mesh_obj(f"MeadowWingL_{int(side)}", bm_l, m_wl, loc=(0.13 * side, -0.09, 0.03), rot=(-0.06, -0.25 * side, -0.18 * side))
    export_glb("world/meadow_butterfly.glb")


def build_world_meadow_clover():
    clear_scene()
    m_leaf = make_mat("CloverFreshGreen", (0.44, 0.86, 0.46), roughness=0.48)
    m_stem = make_mat("CloverStem", (0.36, 0.76, 0.38), roughness=0.52)
    m_daisy = make_mat("MeadowDaisy", (1.0, 0.96, 0.98), roughness=0.38)
    m_pink = make_mat("MeadowSakuraPetal", (1.0, 0.74, 0.88), roughness=0.38)
    m_gold = make_mat("MeadowBlossomCore", (1.0, 0.86, 0.34), roughness=0.32, emit=(1.0, 0.86, 0.34), emit_strength=0.22)

    for ci in range(7):
        a0 = ci * (2.0 * math.pi / 7.0) + 0.2
        r0 = 0.06 if ci == 0 else (0.14 + (ci % 2) * 0.08)
        cx = math.cos(a0) * r0
        cy = math.sin(a0) * r0
        h = 0.14 + (ci % 3) * 0.045
        make_curve_tube(f"CloverStem_{ci}", [(cx * 0.5, cy * 0.5, 0.0), (cx, cy, h)], [0.008, 0.006], m_stem, bevel_res=3, res_u=6)
        for li in range(4):
            la = a0 + li * (math.pi * 0.5)
            bm_l = make_sphere_bm(0.068, 12, 8, (1.15, 0.92, 0.18))
            new_mesh_obj(f"CloverLeaf_{ci}_{li}", bm_l, m_leaf, loc=(cx + math.cos(la) * 0.055, cy + math.sin(la) * 0.055, h + 0.005), rot=(0.12, 0.0, la))
    for fi in range(3):
        fa = fi * (2.0 * math.pi / 3.0) + 0.5
        fx, fy = math.cos(fa) * 0.13, math.sin(fa) * 0.13
        fh = 0.24 + fi * 0.04
        make_curve_tube(f"DaisyStem_{fi}", [(fx * 0.6, fy * 0.6, 0.0), (fx, fy, fh)], [0.007, 0.005], m_stem, bevel_res=3, res_u=6)
        make_blossom(f"MeadowDaisy_{fi}", m_pink if fi % 2 == 0 else m_daisy, m_gold, center=(fx, fy, fh + 0.015), rot=(0.18, 0.0, fa), radius=0.068)
    export_glb("world/meadow_clover.glb")


def build_world_meadow_bunny():
    clear_scene()
    m_fur = make_mat("MeadowBunnyFur", (1.0, 0.94, 0.97), roughness=0.72)
    m_cream = make_mat("MeadowBunnyBelly", (1.0, 0.98, 0.99), roughness=0.74)
    m_pink = make_mat("MeadowBunnyPink", (1.0, 0.56, 0.76), roughness=0.52)
    m_eye = make_mat("MeadowBunnyEye", (0.12, 0.10, 0.16), roughness=0.14)
    m_eye_hi = make_mat("MeadowBunnySparkle", (1.0, 1.0, 1.0), roughness=0.10, emit=(1.0, 1.0, 1.0), emit_strength=0.75)
    m_gold = make_mat("MeadowBunnyGold", (1.0, 0.84, 0.36), roughness=0.28)

    new_mesh_obj("BunnyFootBaseL", make_sphere_bm(0.088, 16, 10, (0.85, 1.38, 0.58)), m_fur, loc=(-0.11, 0.12, 0.048))
    new_mesh_obj("BunnyFootBaseR", make_sphere_bm(0.088, 16, 10, (0.85, 1.38, 0.58)), m_fur, loc=(0.11, 0.12, 0.048))
    new_mesh_obj("BunnyBody", make_sphere_bm(0.22, 24, 16, (0.94, 1.04, 1.12)), m_fur, loc=(0.0, 0.0, 0.22))
    new_mesh_obj("BunnyBelly", make_sphere_bm(0.15, 18, 12, (0.88, 0.65, 1.05)), m_cream, loc=(0.0, 0.12, 0.22))
    new_mesh_obj("BunnyTail", make_sphere_bm(0.072, 14, 10), m_cream, loc=(0.0, -0.22, 0.14))
    new_mesh_obj("BunnyHead", make_sphere_bm(0.19, 24, 16, (1.08, 0.96, 0.96)), m_fur, loc=(0.0, 0.05, 0.48))
    new_mesh_obj("BunnyMuzzle", make_sphere_bm(0.068, 16, 10, (1.28, 0.62, 0.82)), m_cream, loc=(0.0, 0.20, 0.45))
    new_mesh_obj("BunnyNose", make_sphere_bm(0.022, 12, 8, (1.2, 0.7, 0.8)), m_pink, loc=(0.0, 0.242, 0.475))
    for s in (-1.0, 1.0):
        make_curve_tube(f"MBunnyEar_{int(s)}", [(0.075 * s, 0.02, 0.63), (0.115 * s, -0.02, 0.88), (0.145 * s, 0.05, 0.81)], [0.042, 0.056, 0.032], m_fur, bevel_res=6, res_u=14)
        make_curve_tube(f"MBunnyInner_{int(s)}", [(0.076 * s, 0.048, 0.64), (0.115 * s, 0.015, 0.86), (0.142 * s, 0.065, 0.81)], [0.022, 0.032, 0.016], m_pink, bevel_res=5, res_u=12)
        new_mesh_obj(f"MBunnyEye_{int(s)}", make_sphere_bm(0.026, 14, 10, (0.95, 0.65, 1.08)), m_eye, loc=(0.074 * s, 0.212, 0.515))
        new_mesh_obj(f"MBunnyEyeHi_{int(s)}", make_sphere_bm(0.009, 8, 6), m_eye_hi, loc=(0.066 * s, 0.228, 0.528))
        new_mesh_obj(f"MBunnyCheek_{int(s)}", make_sphere_bm(0.038, 12, 8, (1.18, 0.42, 0.80)), m_pink, loc=(0.116 * s, 0.192, 0.455))
        new_mesh_obj(f"MBunnyPaw_{int(s)}", make_sphere_bm(0.056, 14, 10, (0.85, 0.90, 1.28)), m_fur, loc=(0.145 * s, 0.16, 0.29), rot=(0.45, 0.25 * s, 0.0))
    make_blossom("BunnyEarFlower", m_pink, m_gold, center=(-0.122, 0.052, 0.680), rot=(0.35, 0.0, 0.35), radius=0.062)
    export_glb("world/meadow_bunny.glb")


def build_world_pastel_bird():
    clear_scene()
    m_sky = make_mat("CandyBirdSky", (0.56, 0.86, 1.0), roughness=0.38)
    m_belly = make_mat("CandyBirdBelly", (1.0, 0.97, 0.98), roughness=0.45)
    m_beak = make_mat("CandyBirdBeak", (1.0, 0.78, 0.28), roughness=0.28)
    m_cheek = make_mat("CandyBirdCheek", (1.0, 0.64, 0.78), roughness=0.46)
    m_eye = make_mat("CandyBirdEye", (0.12, 0.10, 0.16), roughness=0.14)

    new_mesh_obj("BirdBody", make_sphere_bm(0.16, 20, 14, (0.92, 1.22, 0.88)), m_sky, loc=(0.0, 0.0, 0.14))
    new_mesh_obj("BirdBelly", make_sphere_bm(0.13, 18, 12, (0.86, 1.05, 0.72)), m_belly, loc=(0.0, 0.02, 0.10))
    new_mesh_obj("BirdHead", make_sphere_bm(0.12, 18, 12), m_sky, loc=(0.0, 0.14, 0.22))
    bm_bk = bmesh.new()
    bmesh.ops.create_cone(bm_bk, cap_ends=True, cap_tris=False, segments=12, radius1=0.030, radius2=0.004, depth=0.062)
    new_mesh_obj("BirdBeak", bm_bk, m_beak, loc=(0.0, 0.265, 0.215), rot=(math.pi * 0.5, 0.0, 0.0))
    for s in (-1.0, 1.0):
        new_mesh_obj(f"BirdWing_{int(s)}", make_sphere_bm(0.19, 14, 10, (1.42, 0.68, 0.12)), m_sky, loc=(0.24 * s, 0.01, 0.18), rot=(0.08, -0.18 * s, 0.24 * s))
        new_mesh_obj(f"BirdEye_{int(s)}", make_sphere_bm(0.018, 10, 8), m_eye, loc=(0.062 * s, 0.23, 0.245))
        new_mesh_obj(f"BirdCheek_{int(s)}", make_sphere_bm(0.024, 10, 8, (1.1, 0.45, 0.9)), m_cheek, loc=(0.082 * s, 0.21, 0.205))
    new_mesh_obj("BirdTail", make_sphere_bm(0.11, 12, 8, (0.68, 1.25, 0.14)), m_sky, loc=(0.0, -0.22, 0.16), rot=(-0.22, 0.0, 0.0))
    export_glb("world/pastel_bird.glb")


def build_world_sky_cloud():
    clear_scene()
    m_cloud = make_mat("MarshmallowCloud", (1.0, 0.97, 0.99), roughness=0.72, emit=(1.0, 0.96, 0.98), emit_strength=0.35)
    puffs = [
        (0.0, 0.0, 0.55, 0.72, (1.28, 0.95, 0.85)),
        (-0.68, 0.06, 0.42, 0.52, (1.05, 0.92, 0.82)),
        (0.68, -0.04, 0.44, 0.55, (1.08, 0.94, 0.82)),
        (-0.34, 0.36, 0.48, 0.44, (1.0, 1.0, 0.85)),
        (0.38, -0.32, 0.46, 0.46, (1.0, 1.0, 0.85)),
        (0.0, 0.0, 0.26, 0.48, (2.10, 1.25, 0.52)),
    ]
    for i, (px, py, pz, r, sc) in enumerate(puffs):
        new_mesh_obj(f"CloudPuff_{i}", make_sphere_bm(r, 20, 14, sc), m_cloud, loc=(px, py, pz))
    export_glb("world/sky_cloud.glb")


def build_world_gift_box():
    clear_scene()
    m_box = make_mat("GiftBoxBody", (1.0, 0.66, 0.84), roughness=0.34, emit=(1.0, 0.66, 0.84), emit_strength=0.14)
    m_lid = make_mat("GiftBoxLid", (1.0, 0.88, 0.94), roughness=0.30, emit=(1.0, 0.88, 0.94), emit_strength=0.12)
    m_gold = make_mat("GiftGoldRibbon", (1.0, 0.84, 0.36), metallic=0.65, roughness=0.22, emit=(1.0, 0.84, 0.36), emit_strength=0.22)
    m_bow = make_mat("GiftBowSilk", (1.0, 0.36, 0.64), roughness=0.28, emit=(1.0, 0.36, 0.64), emit_strength=0.18)

    bm_b = bmesh.new()
    bmesh.ops.create_cube(bm_b, size=1.0)
    bmesh.ops.bevel(bm_b, geom=list(bm_b.edges), offset=0.05, segments=2, affect="EDGES")
    for v in bm_b.verts:
        v.co = Vector((v.co.x * 0.56, v.co.y * 0.56, (v.co.z + 0.5) * 0.44))
    new_mesh_obj("GiftBase", bm_b, m_box)

    bm_l = bmesh.new()
    bmesh.ops.create_cube(bm_l, size=1.0)
    bmesh.ops.bevel(bm_l, geom=list(bm_l.edges), offset=0.05, segments=2, affect="EDGES")
    for v in bm_l.verts:
        v.co = Vector((v.co.x * 0.62, v.co.y * 0.62, 0.42 + (v.co.z + 0.5) * 0.14))
    new_mesh_obj("GiftLid", bm_l, m_lid)

    for ax in range(2):
        bm_r = bmesh.new()
        bmesh.ops.create_cube(bm_r, size=1.0)
        bmesh.ops.bevel(bm_r, geom=list(bm_r.edges), offset=0.03, segments=1, affect="EDGES")
        for v in bm_r.verts:
            if ax == 0:
                v.co = Vector((v.co.x * 0.64, v.co.y * 0.11, 0.285 + v.co.z * 0.57))
            else:
                v.co = Vector((v.co.x * 0.11, v.co.y * 0.64, 0.285 + v.co.z * 0.57))
        new_mesh_obj(f"GiftRibbon_{ax}", bm_r, m_gold)

    make_bow("GiftTopBow", m_bow, m_gold, center=(0.0, 0.0, 0.58), rot=(0.0, 0.0, 0.0), scale=2.1)
    for i in range(4):
        ang = i * (math.pi * 0.5) + math.pi * 0.25
        new_mesh_obj(f"GiftCornerGem_{i}", make_sphere_bm(0.028, 10, 8), m_gold, loc=(math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0.56))
    export_glb("world/gift_box.glb")


def main():
    build_acc_tiara()
    build_acc_bunny_ears()
    build_acc_big_bow()
    build_acc_cat_ears()
    build_acc_flower_crown()
    build_acc_star_clips()
    build_acc_beret_hat()
    build_acc_angel_halo()
    build_wing_butterfly()
    build_wing_angel()
    build_wing_back_bow()
    build_prop_star_wand()
    build_prop_bunny_plush()
    build_prop_lace_parasol()
    build_world_stage_podium()
    build_world_flower_trampoline()
    build_world_garden_arch()
    build_world_star_collectible()
    build_world_meadow_butterfly()
    build_world_meadow_clover()
    build_world_meadow_bunny()
    build_world_pastel_bird()
    build_world_sky_cloud()
    build_world_gift_box()
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import optimize_world_glbs
    optimize_world_glbs.main()
    print("ALL_DRESSUP_ACCESSORIES_COMPLETE")


if __name__ == "__main__":
    main()
