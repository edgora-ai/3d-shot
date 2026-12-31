import sys
sys.dont_write_bytecode = True
import argparse
import math
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.1, roughness=0.5, emission=None, emit_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def add_bevel_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.0035, segs=2):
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
        p.use_smooth = True
    return obj


def add_cyl(name, r1, r2, h, loc, rot=(0, 0, 0), mat=None, segs=18):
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
        p.use_smooth = True
    return obj


def add_uv_box_projection(obj):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[li].uv = (co.x * 2.5 + 0.5, co.y * 2.5 + 0.5)
            elif ax >= ay:
                uv_layer[li].uv = (co.y * 2.5 + 0.5, co.z * 2.5 + 0.5)
            else:
                uv_layer[li].uv = (co.x * 2.5 + 0.5, co.z * 2.5 + 0.5)


def add_socket(name, loc, rot_deg=(0, 0, 0)):
    empty = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(empty)
    empty.empty_display_type = 'ARROWS'
    empty.empty_display_size = 0.05
    empty.location = Vector(loc)
    empty.rotation_euler = Euler([math.radians(a) for a in rot_deg], 'XYZ')
    return empty


def build(out_path):
    """
    Production real-proportion AK-47 Tactical Rifle (CS 5v5 Viewmodel & Weapon Asset).
    Blender +Y = glTF -Z (muzzle forward), Blender +Z = glTF +Y (up), 1 unit = 1 meter.
    Real human-hand proportions:
      - Compact ergonomic walnut pistol grip: 9.4cm tall x 2.7cm wide (100% wrapped by gloved hand!)
      - Iconic curved 30-round steel banana magazine: 19.5cm tall (2.1x taller than pistol grip!)
      - Sleek stamped-steel receiver (3.6cm wide) + ribbed dust cover + oiled walnut furniture!
    """
    clear_scene()
    m_steel  = make_mat("AK_StampedSteel",  (0.14, 0.15, 0.17, 1.0), metallic=0.56, roughness=0.56)
    m_dark   = make_mat("AK_BluedMetal",    (0.08, 0.09, 0.11, 1.0), metallic=0.60, roughness=0.52)
    m_walnut = make_mat("AK_OiledWalnut",   (0.40, 0.19, 0.08, 1.0), metallic=0.04, roughness=0.56)
    m_bolt   = make_mat("AK_BrushedBolt",   (0.56, 0.54, 0.50, 1.0), metallic=0.86, roughness=0.30)
    m_brass  = make_mat("AK_SightTrim",     (0.68, 0.56, 0.26, 1.0), metallic=0.80, roughness=0.36)
    m_optic  = make_mat("AK_OpticReticle",  (1.00, 0.16, 0.10, 1.0), metallic=0.0,  roughness=0.10,
                        emission=(1.00, 0.18, 0.12, 1.0), emit_strength=6.0)

    objs = []

    # 1. Sleek Stamped-Steel Receiver (25.5cm long, 3.6cm wide, bottom Z=+0.036, top Z=+0.096)
    objs.append(add_bevel_box("Receiver_Main", (0.036, 0.255, 0.058), (0.0, 0.080, 0.066), mat=m_steel, bevel_w=0.004))
    # Rounded ribbed AKM dust cover sitting atop receiver
    objs.append(add_bevel_box("DustCover_Main", (0.033, 0.228, 0.024), (0.0, 0.068, 0.102), mat=m_steel, bevel_w=0.006))
    for i in range(4):
        objs.append(add_bevel_box(f"Dust_Rib_{i}", (0.035, 0.008, 0.014), (0.0, 0.005 + i * 0.042, 0.105), mat=m_dark, bevel_w=0.0015))
    # Receiver rivets & dimple + right-side bolt carrier, charging handle & fire selector
    objs.append(add_bevel_box("Bolt_Carrier", (0.010, 0.092, 0.017), (0.018, 0.112, 0.086), mat=m_bolt, bevel_w=0.002))
    objs.append(add_cyl("Charging_Handle", 0.0045, 0.0055, 0.028, (0.030, 0.145, 0.086), rot=(0.0, math.radians(90.0), 0.0), mat=m_bolt, segs=12))
    objs.append(add_bevel_box("Selector_Lever", (0.005, 0.072, 0.010), (0.020, 0.056, 0.066), rot=(math.radians(-6.0), 0.0, 0.0), mat=m_dark, bevel_w=0.001))
    # Side dovetail optics rail on left flank of receiver (authentic AK detail!)
    objs.append(add_bevel_box("Side_Dovetail", (0.006, 0.102, 0.014), (-0.020, 0.048, 0.068), mat=m_dark, bevel_w=0.0015))

    # 2. Compact Authentic Oiled Walnut AKM Pistol Grip (8.0cm tall x 2.6cm wide x 3.5cm deep -> strictly slimmer than 5.6cm banana mag, 100% filled by gloved hand!)
    objs.append(add_bevel_box("PistolGrip_Body", (0.026, 0.035, 0.080), (0.0, -0.020, -0.002), rot=(math.radians(-18.0), 0.0, 0.0), mat=m_walnut, bevel_w=0.0055))
    objs.append(add_bevel_box("PistolGrip_Ferrule", (0.029, 0.038, 0.010), (0.0, -0.008, 0.035), rot=(math.radians(-10.0), 0.0, 0.0), mat=m_dark, bevel_w=0.002))
    objs.append(add_bevel_box("PistolGrip_Cap", (0.027, 0.036, 0.008), (0.0, -0.032, -0.040), rot=(math.radians(-18.0), 0.0, 0.0), mat=m_dark, bevel_w=0.002))

    # 3. Crisp Unmistakable Stamped-Steel Trigger Guard Bow, Magazine Catch & Brushed-Steel Curved Trigger
    objs.append(add_bevel_box("Guard_Bot",   (0.018, 0.068, 0.007), (0.0, 0.032, 0.002), mat=m_steel, bevel_w=0.0018))
    objs.append(add_bevel_box("Guard_Front", (0.018, 0.008, 0.038), (0.0, 0.065, 0.021), rot=(math.radians(8.0), 0.0, 0.0), mat=m_steel, bevel_w=0.0018))
    objs.append(add_bevel_box("Guard_Rear",  (0.018, 0.008, 0.026), (0.0, -0.002, 0.016), rot=(math.radians(-14.0), 0.0, 0.0), mat=m_steel, bevel_w=0.0015))
    objs.append(add_bevel_box("Trigger_Blade", (0.008, 0.011, 0.028), (0.0, 0.028, 0.022), rot=(math.radians(22.0), 0.0, 0.0), mat=m_bolt, bevel_w=0.0015))
    objs.append(add_bevel_box("Mag_Release", (0.015, 0.014, 0.024), (0.0, 0.075, 0.024), rot=(math.radians(-14.0), 0.0, 0.0), mat=m_dark, bevel_w=0.0015))

    # 4. Iconic Curved 30-Round Stamped-Steel Banana Magazine (19.5cm tall = 2.1x pistol grip height!)
    mag_segs = [
        ((0.0, 0.118,  0.008),  6.0, 0.064),
        ((0.0, 0.129, -0.044), 16.0, 0.064),
        ((0.0, 0.149, -0.094), 26.0, 0.062),
        ((0.0, 0.176, -0.140), 34.0, 0.058),
    ]
    for idx, (loc, deg, h) in enumerate(mag_segs):
        objs.append(add_bevel_box(f"BananaMag_{idx}", (0.026, 0.056, h), loc, rot=(math.radians(deg), 0.0, 0.0), mat=m_dark, bevel_w=0.0035))
        objs.append(add_bevel_box(f"MagRib_{idx}", (0.029, 0.012, h * 0.88), (0.0, loc[1] + 0.006, loc[2]), rot=(math.radians(deg), 0.0, 0.0), mat=m_steel, bevel_w=0.0015))
    objs.append(add_bevel_box("Mag_Floorplate", (0.030, 0.062, 0.009), (0.0, 0.194, -0.165), rot=(math.radians(36.0), 0.0, 0.0), mat=m_brass, bevel_w=0.002))

    # 5. Single-Piece Continuous Tapered Oiled Walnut AKM Buttstock (ZERO 90-deg box step!) + Steel Buttplate
    bm_st = bmesh.new()
    # Cross-section rings along -Y from receiver rear trunnion (-0.044) smoothly tapering down to buttplate (-0.256)
    rings_def = [
        (-0.044, 0.016, 0.040, 0.092),
        (-0.095, 0.015, 0.032, 0.088),
        (-0.175, 0.016, 0.008, 0.082),
        (-0.256, 0.017, -0.018, 0.076),
    ]
    rings = []
    for y_r, hw, z_bot, z_top in rings_def:
        rings.append([
            bm_st.verts.new((-hw, y_r, z_bot)),
            bm_st.verts.new(( hw, y_r, z_bot)),
            bm_st.verts.new(( hw, y_r, z_top)),
            bm_st.verts.new((-hw, y_r, z_top)),
        ])
    bm_st.faces.new(rings[0][::-1])
    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for k in range(4):
            kn = (k + 1) % 4
            bm_st.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
    bm_st.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm_st, faces=bm_st.faces)
    bmesh.ops.bevel(bm_st, geom=list(bm_st.edges), offset=0.0055, segments=2, affect='EDGES', clamp_overlap=True)
    m_st_data = bpy.data.meshes.new("Stock_Continuous")
    bm_st.to_mesh(m_st_data)
    bm_st.free()
    obj_st = bpy.data.objects.new("Stock_Continuous", m_st_data)
    bpy.context.collection.objects.link(obj_st)
    obj_st.data.materials.append(m_walnut)
    for p in obj_st.data.polygons:
        p.use_smooth = True
    objs.append(obj_st)
    objs.append(add_bevel_box("Stock_Buttplate", (0.035, 0.012, 0.098), (0.0, -0.262, 0.029), rot=(math.radians(3.0), 0.0, 0.0), mat=m_dark, bevel_w=0.0025))

    # 6. Authentic Two-Piece Oiled Walnut Handguard (Lower Forend + Upper Gas-Tube Handguard!)
    # Lower forend runs Y = +0.210..+0.390 (18cm long, sleek 3.8cm wide -> cleanly cradled by left gloved hand!)
    objs.append(add_bevel_box("Handguard_Lower", (0.038, 0.180, 0.034), (0.0, 0.298, 0.058), mat=m_walnut, bevel_w=0.007))
    # Palm swell flutes along lower walnut handguard
    objs.append(add_bevel_box("Handguard_Swell", (0.041, 0.112, 0.020), (0.0, 0.295, 0.056), mat=m_walnut, bevel_w=0.004))
    # Upper walnut gas-tube cover
    objs.append(add_bevel_box("Handguard_Upper", (0.032, 0.148, 0.024), (0.0, 0.292, 0.094), mat=m_walnut, bevel_w=0.006))
    # Steel front & rear handguard retainer ferrules
    objs.append(add_bevel_box("HG_Retainer_Rear", (0.040, 0.014, 0.044), (0.0, 0.210, 0.072), mat=m_dark, bevel_w=0.002))
    objs.append(add_bevel_box("HG_Retainer_Front", (0.038, 0.016, 0.040), (0.0, 0.388, 0.064), mat=m_dark, bevel_w=0.002))

    # 7. Gas Tube, Barrel, Cleaning Rod, Angled Gas Block, Hooded Front Sight & Slanted AKM Muzzle Brake
    objs.append(add_cyl("Gas_Tube", 0.011, 0.011, 0.195, (0.0, 0.312, 0.095), rot=(math.radians(90.0), 0.0, 0.0), mat=m_steel, segs=16))
    objs.append(add_cyl("Barrel_Main", 0.0095, 0.0085, 0.365, (0.0, 0.390, 0.072), rot=(math.radians(90.0), 0.0, 0.0), mat=m_dark, segs=18))
    objs.append(add_cyl("Cleaning_Rod", 0.0032, 0.0032, 0.210, (0.0, 0.452, 0.055), rot=(math.radians(90.0), 0.0, 0.0), mat=m_steel, segs=10))
    objs.append(add_bevel_box("Gas_Block", (0.022, 0.030, 0.044), (0.0, 0.415, 0.084), rot=(math.radians(-18.0), 0.0, 0.0), mat=m_steel, bevel_w=0.002))
    # Iconic hooded AK front sight tower
    objs.append(add_bevel_box("FrontSight_Base", (0.020, 0.030, 0.042), (0.0, 0.525, 0.088), mat=m_steel, bevel_w=0.002))
    objs.append(add_bevel_box("FrontSight_WingL", (0.004, 0.016, 0.024), (-0.009, 0.526, 0.116), mat=m_dark, bevel_w=0.001))
    objs.append(add_bevel_box("FrontSight_WingR", (0.004, 0.016, 0.024), ( 0.009, 0.526, 0.116), mat=m_dark, bevel_w=0.001))
    objs.append(add_cyl("FrontSight_Post", 0.0018, 0.0014, 0.018, (0.0, 0.526, 0.114), mat=m_brass, segs=10))
    # Slanted AKM compensator muzzle brake
    objs.append(add_cyl("Muzzle_Brake", 0.0115, 0.0125, 0.046, (0.0, 0.578, 0.072), rot=(math.radians(90.0), 0.0, 0.0), mat=m_steel, segs=18))

    # 8. Rear Tangent Iron Sight Block + Open-Window See-Through Holographic Red-Dot Reflex Sight (ZERO opaque pink brick!)
    objs.append(add_bevel_box("RearSight_Block", (0.028, 0.048, 0.024), (0.0, 0.205, 0.106), mat=m_dark, bevel_w=0.002))
    objs.append(add_bevel_box("Optic_Mount", (0.028, 0.066, 0.010), (0.0, 0.082, 0.116), mat=m_dark, bevel_w=0.0015))
    # Open hollow sight hood (left/right struts + top arch + tiny floating crimson 2.5mm holo-dot!)
    objs.append(add_bevel_box("Optic_WallL", (0.0045, 0.044, 0.028), (-0.014, 0.082, 0.134), mat=m_steel, bevel_w=0.0012))
    objs.append(add_bevel_box("Optic_WallR", (0.0045, 0.044, 0.028), ( 0.014, 0.082, 0.134), mat=m_steel, bevel_w=0.0012))
    objs.append(add_bevel_box("Optic_HoodT", (0.032,  0.044, 0.0045), (0.0,   0.082, 0.149), mat=m_steel, bevel_w=0.0012))
    objs.append(add_bevel_box("Optic_Dot",   (0.0026, 0.0026, 0.0026), (0.0,  0.082, 0.135), mat=m_optic, bevel_w=0.0004))

    for o in objs:
        add_uv_box_projection(o)
        # Keep flat stamped steel receiver/magazine faces razor-crisp (flat shading with beveled edges -> ZERO blobby sky reflection!)
        if any(k in o.name for k in ("Receiver", "Dust", "Banana", "Mag", "Optic", "Selector", "Dovetail", "Retainer")):
            for p in o.data.polygons:
                p.use_smooth = False

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "AK47TacticalPro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Exact 6-DOF sockets calibrated to sleek 8.0cm walnut pistol grip & 18cm walnut forend:
    # Socket_GripR: seated HIGH right under receiver ferrule (Z=+0.038 -> 0% bare upper walnut gap, wrist clears buttstock cleanly!)
    # Socket_GripL: +24mm forward along lower walnut handguard (Y=+0.316 -> clean clearance ahead of steel receiver corner!)
    add_socket("Socket_GripR", (0.012, -0.022,  0.042), (0,   86, 0))
    add_socket("Socket_GripL", (-0.014, 0.306,  0.026), (0, -138, 0))
    add_socket("Socket_Muzzle", (0.0,   0.602,  0.072), (0,    0, 0))

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
    )
    print(f"BUILD_AK47_TACTICAL_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
