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
    mat.use_backface_culling = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def add_bevel_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.004, segs=2):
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
        p.use_smooth = False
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
        p.use_smooth = False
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
    clear_scene()
    # Compact B&T MP9 Tactical SMG (~48cm stock-extended, Blender +Y = glTF -Z muzzle!)
    m_poly = make_mat("MP9_PolymerBody", (0.14, 0.16, 0.19, 1.0), metallic=0.14, roughness=0.58)
    m_steel = make_mat("MP9_Gunmetal", (0.24, 0.27, 0.31, 1.0), metallic=0.78, roughness=0.34)
    m_grip = make_mat("MP9_GripMatte", (0.08, 0.09, 0.11, 1.0), metallic=0.05, roughness=0.84)
    m_mag = make_mat("MP9_SmokeMag", (0.19, 0.22, 0.25, 1.0), metallic=0.22, roughness=0.46)
    m_opt = make_mat("MP9_OpticLens", (0.16, 0.86, 0.96, 1.0), metallic=0.10, roughness=0.12,
                     emission=(0.18, 0.92, 1.0, 1.0), emit_strength=2.2)

    objs = []
    # Main compact upper & lower polymer receiver (28cm long)
    objs.append(add_bevel_box("MP9_Upper", (0.044, 0.275, 0.052), (0.0, 0.095, 0.098), mat=m_poly, bevel_w=0.005))
    objs.append(add_bevel_box("MP9_Lower", (0.040, 0.245, 0.036), (0.0, 0.088, 0.064), mat=m_poly, bevel_w=0.004))
    # Top Picatinny rail + compact micro reflex sight
    objs.append(add_bevel_box("MP9_TopRail", (0.022, 0.245, 0.011), (0.0, 0.095, 0.128), mat=m_steel, bevel_w=0.002))
    objs.append(add_bevel_box("MP9_OpticBase", (0.030, 0.048, 0.022), (0.0, 0.072, 0.144), mat=m_steel, bevel_w=0.003))
    objs.append(add_bevel_box("MP9_OpticHood", (0.032, 0.044, 0.028), (0.0, 0.072, 0.164), mat=m_poly, bevel_w=0.003))
    objs.append(add_bevel_box("MP9_OpticLens", (0.022, 0.006, 0.018), (0.0, 0.092, 0.164), mat=m_opt, bevel_w=0.001))
    # Shrouded steel barrel + 3-lug flash hider
    objs.append(add_cyl("MP9_Barrel", 0.010, 0.010, 0.085, (0.0, 0.268, 0.096), rot=(math.radians(90.0), 0.0, 0.0), mat=m_steel, segs=16))
    objs.append(add_cyl("MP9_MuzzleBrake", 0.013, 0.012, 0.028, (0.0, 0.312, 0.096), rot=(math.radians(90.0), 0.0, 0.0), mat=m_steel, segs=16))
    # Pistol grip + long 30-round stick magazine emerging cleanly from grip base!
    objs.append(add_bevel_box("MP9_Grip", (0.032, 0.046, 0.096), (0.0, -0.002, 0.010), rot=(math.radians(-10.0), 0.0, 0.0), mat=m_grip, bevel_w=0.005))
    objs.append(add_bevel_box("MP9_StickMag", (0.024, 0.036, 0.145), (0.0, -0.016, -0.088), rot=(math.radians(-10.0), 0.0, 0.0), mat=m_mag, bevel_w=0.003))
    # Integrated MP9 vertical tactical foregrip (iconic silhouette!)
    objs.append(add_bevel_box("MP9_Foregrip", (0.030, 0.036, 0.095), (0.0, 0.195, 0.008), rot=(math.radians(8.0), 0.0, 0.0), mat=m_grip, bevel_w=0.005))
    # Trigger guard & trigger
    objs.append(add_bevel_box("MP9_GuardBot", (0.018, 0.068, 0.008), (0.0, 0.058, 0.014), mat=m_poly, bevel_w=0.002))
    objs.append(add_bevel_box("MP9_GuardFront", (0.018, 0.010, 0.038), (0.0, 0.090, 0.032), mat=m_poly, bevel_w=0.002))
    objs.append(add_bevel_box("MP9_Trigger", (0.008, 0.010, 0.024), (0.0, 0.052, 0.034), rot=(math.radians(18.0), 0.0, 0.0), mat=m_steel, bevel_w=0.0015))
    # Sleek high-mounted single-rail MP9 folding PDW stock (sits cleanly ABOVE pistol grip web -> 100% clear of FP right wrist!)
    objs.append(add_bevel_box("MP9_StockHinge", (0.036, 0.024, 0.032), (0.0, -0.052, 0.104), mat=m_steel, bevel_w=0.003))
    objs.append(add_bevel_box("MP9_StockTop", (0.015, 0.145, 0.016), (0.0, -0.128, 0.110), mat=m_poly, bevel_w=0.002))
    objs.append(add_bevel_box("MP9_Buttpad", (0.022, 0.016, 0.044), (0.0, -0.200, 0.100), mat=m_grip, bevel_w=0.003))

    for o in objs:
        add_uv_box_projection(o)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "MP9SMGPro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Certified 6-DOF sockets matching pistol grip & integrated vertical foregrip
    add_socket("Socket_GripR", (0.010, -0.010, 0.018), (0, 88, 0))
    add_socket("Socket_GripL", (-0.014, 0.192, 0.010), (0, -88, 0))
    add_socket("Socket_Muzzle", (0.0, 0.328, 0.096), (0, 0, 0))

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
    )
    print(f"BUILD_MP9_SMG_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
