import sys
sys.dont_write_bytecode = True
import argparse
import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.1, roughness=0.5, emission=None, emit_strength=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if alpha < 0.99:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = 'BLEND' if hasattr(mat, 'blend_method') else None
    if emission is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def add_uv_box_projection(obj):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[li].uv = (v.x * 2.5 + 0.5, v.y * 2.5 + 0.5)
            elif ax >= ay and ax >= az:
                uv_layer[li].uv = (v.y * 2.5 + 0.5, v.z * 2.5 + 0.5)
            else:
                uv_layer[li].uv = (v.x * 2.5 + 0.5, v.z * 2.5 + 0.5)


def add_bevel_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.008, segs=2, smooth=False):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    if bevel_w > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_w, segments=segs, affect='EDGES', clamp_overlap=True)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, 'XYZ')
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    return obj


def add_cyl(name, r1, r2, h, loc, rot=(0, 0, 0), mat=None, segs=20, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, 'XYZ')
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    return obj


def add_lathe(name, profile_rz, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, segs=24, smooth=True):
    """Build a watertight revolved mesh in Blender Z-up from (radius, z) profile points."""
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    # Cap bottom & top
    if profile_rz[0][0] > 0.001:
        bm.faces.new(list(reversed(rings[0])))
    if profile_rz[-1][0] > 0.001:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, 'XYZ')
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    return obj


def add_socket(name, loc_godot, rot_deg=(0, 0, 0)):
    """Author 6-DOF socket in Godot Y-up coords converted cleanly to Blender Z-up."""
    # Godot (x, y, z) -> Blender (x, -z, y) so glTF export_yup=True maps back identically!
    gx, gy, gz = loc_godot
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = 'ARROWS'
    emp.empty_display_size = 0.04
    emp.location = Vector((gx, -gz, gy))
    emp.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), 'XYZ')
    bpy.context.collection.objects.link(emp)
    return emp


def join_and_export(objs, name, out_path, ground_origin=False):
    for o in objs:
        add_uv_box_projection(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if ground_origin:
        min_z = min(v.co.z for v in merged.data.vertices)
        for v in merged.data.vertices:
            v.co.z -= min_z
        for o in bpy.data.objects:
            if o.type == 'EMPTY':
                o.location.z -= min_z
        merged.data.update()
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
    )
    tris = sum(max(1, len(p.vertices) - 2) for p in merged.data.polygons)
    print(f"BUILT {name} -> {out_path} | mats={len(merged.data.materials)} tris={tris}")


def build_molotov(out_path):
    clear_scene()
    m_glass = make_mat("MolotovGlass", (0.26, 0.42, 0.22, 1.0), metallic=0.05, roughness=0.14)
    m_fuel = make_mat("MolotovFuel", (0.88, 0.46, 0.08, 1.0), metallic=0.0, roughness=0.22, emission=(0.85, 0.36, 0.04, 1.0), emit_strength=0.45)
    m_label = make_mat("MolotovLabel", (0.82, 0.72, 0.52, 1.0), metallic=0.0, roughness=0.78)
    m_rag = make_mat("MolotovRag", (0.76, 0.68, 0.58, 1.0), metallic=0.0, roughness=0.92)
    m_flame = make_mat("MolotovEmber", (1.0, 0.54, 0.12, 1.0), metallic=0.0, roughness=0.25, emission=(1.0, 0.48, 0.08, 1.0), emit_strength=3.8)

    objs = []
    # Sculpted bottle silhouette (Blender Z-up, height ~0.26m)
    bottle_prof = [
        (0.036, 0.000), (0.041, 0.008), (0.042, 0.115),
        (0.039, 0.142), (0.028, 0.172), (0.016, 0.198),
        (0.015, 0.244), (0.018, 0.252), (0.016, 0.258),
    ]
    objs.append(add_lathe("BottleGlass", bottle_prof, mat=m_glass, segs=24))
    # Glowing amber fuel band & weathered bottle label wrap
    objs.append(add_cyl("FuelBand", 0.0426, 0.0426, 0.055, (0, 0, 0.048), mat=m_fuel, segs=24))
    objs.append(add_cyl("PaperLabel", 0.0432, 0.0432, 0.042, (0, 0, 0.095), mat=m_label, segs=24))
    # Twisted cloth rag wick emerging from neck and curling sideward
    objs.append(add_cyl("WickStem", 0.013, 0.016, 0.058, (0, 0, 0.278), rot=(0.18, 0.12, 0.0), mat=m_rag, segs=14))
    objs.append(add_bevel_box("WickTail", (0.024, 0.014, 0.068), (0.016, -0.010, 0.292), rot=(0.45, 0.62, 0.2), mat=m_rag, bevel_w=0.005, smooth=True))
    # Lit glowing wick ember crown
    objs.append(add_cyl("WickFlame", 0.018, 0.004, 0.044, (0.022, -0.014, 0.326), rot=(0.24, 0.25, 0.0), mat=m_flame, segs=14))

    add_socket("Socket_GripR", (0.0, 0.095, 0.0), (0, 0, 0))
    add_socket("Socket_FlameTip", (0.022, 0.342, 0.014), (0, 0, 0))
    join_and_export(objs, "MolotovBottlePro", out_path, ground_origin=True)


def build_flashbang(out_path):
    clear_scene()
    m_body = make_mat("FlashBody", (0.28, 0.32, 0.27, 1.0), metallic=0.62, roughness=0.38)
    m_steel = make_mat("FlashSteel", (0.58, 0.62, 0.66, 1.0), metallic=0.86, roughness=0.28)
    m_stripe = make_mat("FlashStripe", (0.92, 0.78, 0.14, 1.0), metallic=0.15, roughness=0.42)
    m_brass = make_mat("FlashBrass", (0.84, 0.66, 0.24, 1.0), metallic=0.88, roughness=0.26)
    m_port = make_mat("FlashPort", (0.07, 0.08, 0.09, 1.0), metallic=0.40, roughness=0.72)

    objs = []
    # M84 Stun Grenade cylindrical steel hull with octagonal end caps
    objs.append(add_cyl("FlashCanister", 0.024, 0.024, 0.118, (0, 0, 0.064), mat=m_body, segs=20))
    objs.append(add_cyl("FlashCapBot", 0.027, 0.027, 0.014, (0, 0, 0.007), mat=m_steel, segs=8, smooth=False))
    objs.append(add_cyl("FlashCapTop", 0.027, 0.027, 0.016, (0, 0, 0.122), mat=m_steel, segs=8, smooth=False))
    objs.append(add_cyl("FlashBand", 0.0246, 0.0246, 0.014, (0, 0, 0.092), mat=m_stripe, segs=20))
    # 6 radial flash emission vents around body
    for i in range(6):
        a = i * math.tau / 6.0
        for hz in (0.042, 0.072):
            objs.append(add_cyl(f"Port_{i}_{hz:.2f}", 0.0062, 0.0062, 0.006,
                                (math.cos(a) * 0.023, math.sin(a) * 0.023, hz),
                                rot=(0.0, math.pi * 0.5, a), mat=m_port, segs=12))
    # Fuse assembly, curved safety spoon & brass pull ring
    objs.append(add_cyl("FuseHead", 0.012, 0.011, 0.024, (0, 0, 0.140), mat=m_steel, segs=12))
    objs.append(add_bevel_box("SpoonTop", (0.014, 0.032, 0.008), (0.0, 0.016, 0.146), mat=m_body, bevel_w=0.002))
    objs.append(add_bevel_box("SpoonArm", (0.012, 0.005, 0.092), (0.0, 0.031, 0.098), rot=(0.08, 0.0, 0.0), mat=m_body, bevel_w=0.0015))
    # Pull ring
    bm = bmesh.new()
    segs = 18
    R, r = 0.013, 0.0022
    rings = []
    for i in range(segs):
        a = i * math.tau / segs
        c = Vector((math.cos(a) * R, 0.0, math.sin(a) * R))
        rad = Vector((math.cos(a), 0.0, math.sin(a)))
        ring = []
        for j in range(8):
            b = j * math.tau / 8.0
            p = c + rad * (math.cos(b) * r) + Vector((0.0, math.sin(b) * r, 0.0))
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for i in range(segs):
        r0, r1 = rings[i], rings[(i + 1) % segs]
        for j in range(8):
            jn = (j + 1) % 8
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rm = bpy.data.meshes.new("PullRing")
    bm.to_mesh(rm)
    bm.free()
    ring_obj = bpy.data.objects.new("PullRing", rm)
    bpy.context.collection.objects.link(ring_obj)
    ring_obj.location = Vector((-0.022, 0.0, 0.138))
    ring_obj.data.materials.append(m_brass)
    objs.append(ring_obj)

    add_socket("Socket_GripR", (0.0, 0.064, 0.0), (0, 0, 0))
    join_and_export(objs, "FlashbangPro", out_path, ground_origin=True)


def build_helmet(out_path):
    """PUBG Iconic Level 3 Spetsnaz Altyn Ballistic Helmet sized cleanly for hero head (Y_min=0)."""
    clear_scene()
    m_shell = make_mat("HelmetShell", (0.14, 0.16, 0.18, 1.0), metallic=0.38, roughness=0.44)
    m_visor = make_mat("HelmetVisor", (0.20, 0.23, 0.26, 1.0), metallic=0.58, roughness=0.34)
    m_glass = make_mat("HelmetSlitGlass", (0.06, 0.14, 0.20, 1.0), metallic=0.45, roughness=0.08, emission=(0.12, 0.62, 0.85, 1.0), emit_strength=0.45)
    m_rim = make_mat("HelmetRim", (0.07, 0.08, 0.09, 1.0), metallic=0.15, roughness=0.72)
    m_bolt = make_mat("HelmetBolt", (0.64, 0.68, 0.72, 1.0), metallic=0.88, roughness=0.24)
    m_accent = make_mat("HelmetAccent", (0.86, 0.66, 0.22, 1.0), metallic=0.45, roughness=0.35)

    objs = []
    # Main ballistic dome shell (sculpted partial ellipsoid open cleanly at bottom & face front)
    # Blender coords: +Y is forward? Wait: Godot -Z forward -> Blender +Y forward!
    # So front face shield sits at +Y in Blender (which exports to -Z in Godot!).
    bm = bmesh.new()
    u_segs, v_segs = 28, 14
    rings = []
    for vi in range(v_segs + 1):
        # phi from -0.22*pi (ear/nape skirt) to +0.5*pi (crown apex)
        t = vi / v_segs
        phi = -0.20 * math.pi + t * (0.70 * math.pi)
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for ui in range(u_segs):
            a = ui * math.tau / u_segs
            ca, sa = math.cos(a), math.sin(a)
            # Slightly deeper in rear (-Y Blender = +Z Godot) to clear anime hair cleanly!
            rx = 0.152
            ry = 0.152 if sa >= 0.0 else 0.172
            rz = 0.145
            # Cut front brow arch slightly higher so eyes/face & visor align crisply
            brow_lift = 0.048 * max(0.0, sa) * (1.0 - t)
            x = ca * cp * rx
            y = sa * cp * ry - 0.012
            z = sp * rz + 0.145 + brow_lift
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for vi in range(v_segs):
        r0, r1 = rings[vi], rings[vi + 1]
        for ui in range(u_segs):
            un = (ui + 1) % u_segs
            bm.faces.new((r0[ui], r0[un], r1[un], r1[ui]))
    # Solidify outer ballistic shell by 9mm so interior never looks paper-thin
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BallisticDome")
    bm.to_mesh(mesh)
    bm.free()
    dome = bpy.data.objects.new("BallisticDome", mesh)
    bpy.context.collection.objects.link(dome)
    dome.data.materials.append(m_shell)
    for p in dome.data.polygons:
        p.use_smooth = True
    mod = dome.modifiers.new("Solidify", 'SOLIDIFY')
    mod.thickness = 0.010
    mod.offset = -1.0
    bpy.context.view_layer.objects.active = dome
    bpy.ops.object.modifier_apply(modifier="Solidify")
    objs.append(dome)

    # Iconic Hinged Altyn Armored Face Visor (raised slightly at 18 deg tactical combat angle so anime eyes stay readable OR framing brow!)
    # Sculpted curved ballistic brow shield + armored eye-slit frame at +Y (Godot -Z front!)
    objs.append(add_bevel_box("VisorBrowPlate", (0.235, 0.024, 0.052), (0.0, 0.142, 0.194), rot=(-0.22, 0.0, 0.0), mat=m_visor, bevel_w=0.008, smooth=True))
    objs.append(add_bevel_box("VisorLowerLip", (0.215, 0.018, 0.022), (0.0, 0.150, 0.144), rot=(-0.10, 0.0, 0.0), mat=m_visor, bevel_w=0.005, smooth=True))
    objs.append(add_bevel_box("VisorBallisticGlass", (0.188, 0.014, 0.032), (0.0, 0.146, 0.166), rot=(-0.15, 0.0, 0.0), mat=m_glass, bevel_w=0.004, smooth=True))
    for sx in (-1.0, 1.0):
        # Side pivot hinge arms & steel bolts
        objs.append(add_bevel_box(f"VisorArm_{sx}", (0.016, 0.120, 0.028), (sx * 0.148, 0.088, 0.168), rot=(-0.14, 0.0, sx * -0.18), mat=m_rim, bevel_w=0.004))
        objs.append(add_cyl(f"HingeBolt_{sx}", 0.016, 0.014, 0.020, (sx * 0.156, 0.032, 0.158), rot=(0.0, math.pi * 0.5, 0.0), mat=m_bolt, segs=16))
        # Tactical side ARC rail & comms headset ear cup
        objs.append(add_bevel_box(f"SideRail_{sx}", (0.014, 0.105, 0.024), (sx * 0.154, -0.025, 0.132), mat=m_rim, bevel_w=0.003))
    # Front NVG shroud bracket & gold tactical rank chevron on crown
    objs.append(add_bevel_box("NVGShroud", (0.052, 0.018, 0.044), (0.0, 0.132, 0.236), rot=(-0.48, 0.0, 0.0), mat=m_rim, bevel_w=0.004))
    objs.append(add_bevel_box("CrownStripe", (0.024, 0.145, 0.012), (0.0, -0.015, 0.288), mat=m_accent, bevel_w=0.004))
    # Rear counterweight battery pack
    objs.append(add_bevel_box("RearPack", (0.095, 0.032, 0.052), (0.0, -0.175, 0.118), rot=(0.24, 0.0, 0.0), mat=m_rim, bevel_w=0.006))

    add_socket("Socket_HeadMount", (0.0, 0.06, 0.0), (0, 0, 0))
    join_and_export(objs, "TacticalHelmetPro", out_path, ground_origin=True)


def build_vest(out_path):
    """PUBG Level 3 Ballistic Plate Carrier Vest with MOLLE mag pouches & trauma plates."""
    clear_scene()
    m_carrier = make_mat("VestCordura", (0.16, 0.19, 0.22, 1.0), metallic=0.08, roughness=0.78)
    m_plate = make_mat("VestPlate", (0.10, 0.12, 0.15, 1.0), metallic=0.42, roughness=0.45)
    m_pouch = make_mat("VestPouch", (0.22, 0.25, 0.24, 1.0), metallic=0.06, roughness=0.82)
    m_strap = make_mat("VestStrap", (0.09, 0.10, 0.11, 1.0), metallic=0.12, roughness=0.74)
    m_buckle = make_mat("VestBuckle", (0.72, 0.58, 0.24, 1.0), metallic=0.78, roughness=0.30)

    objs = []
    # Front & Back Ballistic SAPI Plate Pockets (Blender +Y = front / Godot -Z, -Y = back / Godot +Z)
    objs.append(add_bevel_box("FrontPlate", (0.245, 0.042, 0.295), (0.0, 0.118, 0.168), rot=(-0.05, 0.0, 0.0), mat=m_carrier, bevel_w=0.014, smooth=True))
    objs.append(add_bevel_box("FrontArmorCore", (0.195, 0.018, 0.155), (0.0, 0.136, 0.225), rot=(-0.05, 0.0, 0.0), mat=m_plate, bevel_w=0.008))
    objs.append(add_bevel_box("BackPlate", (0.240, 0.040, 0.295), (0.0, -0.118, 0.168), rot=(0.05, 0.0, 0.0), mat=m_carrier, bevel_w=0.014, smooth=True))
    # 3 Front MOLLE Rifle Mag Pouches + Retention Tabs
    for idx, mx in enumerate((-0.072, 0.0, 0.072)):
        objs.append(add_bevel_box(f"MagPouch_{idx}", (0.060, 0.036, 0.115), (mx, 0.148, 0.092), mat=m_pouch, bevel_w=0.006))
        objs.append(add_bevel_box(f"MagFlap_{idx}", (0.054, 0.010, 0.028), (mx, 0.166, 0.144), mat=m_strap, bevel_w=0.003))
    # Upper Velcro Admin Patch + Gold Level-3 Tactical Insignia
    objs.append(add_bevel_box("AdminPatch", (0.118, 0.010, 0.046), (0.0, 0.148, 0.245), mat=m_strap, bevel_w=0.003))
    objs.append(add_bevel_box("RankBar", (0.068, 0.008, 0.016), (0.0, 0.154, 0.245), mat=m_buckle, bevel_w=0.002))
    # Padded Shoulder Straps & Quick-Release Buckles + Side Cummerbunds
    for sx in (-1.0, 1.0):
        objs.append(add_bevel_box(f"ShoulderPad_{sx}", (0.056, 0.255, 0.026), (sx * 0.094, 0.0, 0.326), mat=m_strap, bevel_w=0.008, smooth=True))
        objs.append(add_bevel_box(f"ShoulderBuckle_{sx}", (0.044, 0.026, 0.018), (sx * 0.094, 0.118, 0.285), mat=m_buckle, bevel_w=0.003))
        objs.append(add_bevel_box(f"Cummerbund_{sx}", (0.028, 0.235, 0.118), (sx * 0.132, 0.0, 0.095), mat=m_carrier, bevel_w=0.008))
        objs.append(add_bevel_box(f"SidePouch_{sx}", (0.024, 0.072, 0.090), (sx * 0.148, -0.020, 0.092), mat=m_pouch, bevel_w=0.005))
    # Neck Collar Guard (iconic Lv3 ballistic gorget)
    objs.append(add_bevel_box("FrontCollar", (0.138, 0.022, 0.046), (0.0, 0.112, 0.332), rot=(-0.22, 0.0, 0.0), mat=m_plate, bevel_w=0.006))

    add_socket("Socket_ChestMount", (0.0, 0.165, 0.0), (0, 0, 0))
    join_and_export(objs, "TacticalVestPro", out_path, ground_origin=True)


def build_backpack(out_path):
    """PUBG Level 3 Tactical Assault Rucksack with bedroll, MOLLE pouches & compression buckles."""
    clear_scene()
    m_pack = make_mat("PackCanvas", (0.21, 0.24, 0.20, 1.0), metallic=0.05, roughness=0.84)
    m_trim = make_mat("PackTrim", (0.10, 0.11, 0.12, 1.0), metallic=0.14, roughness=0.72)
    m_roll = make_mat("PackBedroll", (0.48, 0.38, 0.24, 1.0), metallic=0.02, roughness=0.88)
    m_metal = make_mat("PackBuckle", (0.68, 0.62, 0.42, 1.0), metallic=0.82, roughness=0.30)

    objs = []
    # Main rucksack body (Blender -Y = rear away from back -> Godot +Z)
    objs.append(add_bevel_box("MainHull", (0.275, 0.145, 0.355), (0.0, -0.078, 0.185), mat=m_pack, bevel_w=0.024, segs=3, smooth=True))
    # Top storm hood flap
    objs.append(add_bevel_box("TopLid", (0.268, 0.158, 0.078), (0.0, -0.082, 0.356), rot=(0.08, 0.0, 0.0), mat=m_pack, bevel_w=0.018, segs=3, smooth=True))
    # Lower zippered admin pocket + upper MOLLE pouch
    objs.append(add_bevel_box("LowerPocket", (0.228, 0.058, 0.132), (0.0, -0.162, 0.118), mat=m_trim, bevel_w=0.012, smooth=True))
    objs.append(add_bevel_box("UpperPocket", (0.195, 0.048, 0.105), (0.0, -0.158, 0.258), mat=m_pack, bevel_w=0.010, smooth=True))
    # Rolled tactical bedroll strapped across top lid
    objs.append(add_cyl("TopBedroll", 0.046, 0.046, 0.295, (0.0, -0.074, 0.424), rot=(0.0, math.pi * 0.5, 0.0), mat=m_roll, segs=18))
    # Twin side canteen/utility pouches
    for sx in (-1.0, 1.0):
        objs.append(add_bevel_box(f"SidePocket_{sx}", (0.058, 0.092, 0.168), (sx * 0.156, -0.078, 0.145), mat=m_trim, bevel_w=0.010, smooth=True))
        # Compression straps & anodized buckles
        objs.append(add_bevel_box(f"VertStrap_{sx}", (0.022, 0.014, 0.340), (sx * 0.074, -0.188, 0.210), mat=m_trim, bevel_w=0.003))
        objs.append(add_bevel_box(f"RollStrap_{sx}", (0.022, 0.108, 0.108), (sx * 0.074, -0.074, 0.424), mat=m_trim, bevel_w=0.004))
        objs.append(add_bevel_box(f"Buckle_{sx}", (0.028, 0.020, 0.026), (sx * 0.074, -0.194, 0.295), mat=m_metal, bevel_w=0.003))
        # Padded back bolster cushion (flush against character back)
        objs.append(add_bevel_box(f"BackPad_{sx}", (0.076, 0.022, 0.285), (sx * 0.072, -0.008, 0.185), mat=m_trim, bevel_w=0.006))

    add_socket("Socket_BackMount", (0.0, 0.205, 0.0), (0, 0, 0))
    join_and_export(objs, "TacticalBackpackPro", out_path, ground_origin=True)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", default="assets/props")
    args = ap.parse_args(argv)
    build_molotov(os.path.join(args.out_dir, "molotov_bottle_pro.glb"))
    build_flashbang(os.path.join(args.out_dir, "flashbang_pro.glb"))
    build_helmet(os.path.join(args.out_dir, "tactical_helmet_pro.glb"))
    build_vest(os.path.join(args.out_dir, "tactical_vest_pro.glb"))
    build_backpack(os.path.join(args.out_dir, "tactical_backpack_pro.glb"))
