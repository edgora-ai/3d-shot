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
                uv_layer[li].uv = (co.x * 3.0 + 0.5, co.y * 3.0 + 0.5)
            elif ax >= ay:
                uv_layer[li].uv = (co.y * 3.0 + 0.5, co.z * 3.0 + 0.5)
            else:
                uv_layer[li].uv = (co.x * 3.0 + 0.5, co.z * 3.0 + 0.5)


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
    # Un-suppressed heavy brushed-chrome Desert Eagle .50 AE (~27.2cm long, Blender +Y = glTF -Z muzzle!)
    m_chrome = make_mat("Deagle_BrushedChrome", (0.82, 0.85, 0.89, 1.0), metallic=0.92, roughness=0.20)
    m_dark = make_mat("Deagle_DarkSteel", (0.14, 0.16, 0.19, 1.0), metallic=0.72, roughness=0.38)
    m_grip = make_mat("Deagle_RubberGrip", (0.07, 0.08, 0.10, 1.0), metallic=0.04, roughness=0.84)
    m_bore = make_mat("Deagle_BoreBlack", (0.03, 0.03, 0.04, 1.0), metallic=0.20, roughness=0.90)
    m_trit = make_mat("Deagle_TritiumSight", (0.98, 0.72, 0.24, 1.0), metallic=0.0, roughness=0.14,
                      emission=(1.0, 0.76, 0.26, 1.0), emit_strength=3.2)

    objs = []
    # Iconic heavy triangular-profile fixed barrel + top weaver rib (27cm overall!)
    objs.append(add_bevel_box("Barrel_Upper", (0.034, 0.158, 0.038), (0.0, 0.132, 0.092), mat=m_chrome, bevel_w=0.005))
    objs.append(add_bevel_box("Barrel_TopRib", (0.020, 0.154, 0.010), (0.0, 0.132, 0.112), mat=m_chrome, bevel_w=0.002))
    # Twin side barrel flutes
    for sx in (-0.017, 0.017):
        objs.append(add_bevel_box(f"Barrel_Flute_{sx:.2f}", (0.003, 0.112, 0.010), (sx, 0.142, 0.094), mat=m_dark, bevel_w=0.001))
    # Heavy rear slide block + serrations
    objs.append(add_bevel_box("Slide_Rear", (0.036, 0.112, 0.038), (0.0, 0.004, 0.092), mat=m_chrome, bevel_w=0.004))
    for i in range(6):
        objs.append(add_bevel_box(f"Slide_Serr_{i}", (0.038, 0.0045, 0.026), (0.0, -0.040 + i * 0.009, 0.092), mat=m_dark, bevel_w=0.001))
    # Heavy dust cover & lower frame
    objs.append(add_bevel_box("Frame_Lower", (0.032, 0.236, 0.024), (0.0, 0.088, 0.064), mat=m_chrome, bevel_w=0.0035))
    # Big .50 cal muzzle crown bore
    objs.append(add_cyl("Muzzle_Bore", 0.0075, 0.0075, 0.008, (0.0, 0.212, 0.094), rot=(math.radians(90.0), 0.0, 0.0), mat=m_bore, segs=16))
    # Ergonomic heavy pistol grip + wrap-around dark rubberized grip panels
    objs.append(add_bevel_box("Grip_Core", (0.030, 0.048, 0.072), (0.0, -0.008, 0.024), rot=(math.radians(-16.0), 0.0, 0.0), mat=m_chrome, bevel_w=0.005))
    objs.append(add_bevel_box("Grip_Rubber", (0.034, 0.038, 0.060), (0.0, -0.008, 0.023), rot=(math.radians(-16.0), 0.0, 0.0), mat=m_grip, bevel_w=0.004))
    objs.append(add_bevel_box("Mag_Basepad", (0.033, 0.050, 0.011), (0.0, -0.018, -0.014), rot=(math.radians(-16.0), 0.0, 0.0), mat=m_dark, bevel_w=0.0025))
    # Squared combat trigger guard & trigger
    objs.append(add_bevel_box("Guard_Bot", (0.016, 0.060, 0.007), (0.0, 0.048, 0.022), mat=m_chrome, bevel_w=0.002))
    objs.append(add_bevel_box("Guard_Front", (0.016, 0.009, 0.038), (0.0, 0.076, 0.040), rot=(math.radians(10.0), 0.0, 0.0), mat=m_chrome, bevel_w=0.002))
    objs.append(add_bevel_box("Trigger", (0.008, 0.010, 0.025), (0.0, 0.042, 0.044), rot=(math.radians(18.0), 0.0, 0.0), mat=m_dark, bevel_w=0.0015))
    # Exposed combat hammer & safety lever
    objs.append(add_bevel_box("Hammer", (0.010, 0.016, 0.016), (0.0, -0.054, 0.090), rot=(math.radians(-24.0), 0.0, 0.0), mat=m_dark, bevel_w=0.002))
    # Combat dovetail sights + amber tritium dots
    objs.append(add_bevel_box("Sight_RearL", (0.008, 0.014, 0.011), (-0.009, -0.036, 0.116), mat=m_dark, bevel_w=0.001))
    objs.append(add_bevel_box("Sight_RearR", (0.008, 0.014, 0.011), (0.009, -0.036, 0.116), mat=m_dark, bevel_w=0.001))
    objs.append(add_bevel_box("Sight_Front", (0.006, 0.016, 0.013), (0.0, 0.198, 0.121), mat=m_dark, bevel_w=0.001))
    objs.append(add_bevel_box("Trit_L", (0.0024, 0.0022, 0.0024), (-0.009, -0.043, 0.118), mat=m_trit, bevel_w=0.0004))
    objs.append(add_bevel_box("Trit_R", (0.0024, 0.0022, 0.0024), (0.009, -0.043, 0.118), mat=m_trit, bevel_w=0.0004))
    objs.append(add_bevel_box("Trit_F", (0.0024, 0.0022, 0.0024), (0.0, 0.191, 0.123), mat=m_trit, bevel_w=0.0004))

    for o in objs:
        add_uv_box_projection(o)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "DeaglePro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Certified 6-DOF sockets matching CS pistol hand-framing
    add_socket("Socket_GripR", (0.008, -0.022, 0.044), (0, 86, 0))
    add_socket("Socket_GripL", (-0.012, -0.002, 0.018), (0, -112, 0))
    add_socket("Socket_Muzzle", (0.0, 0.218, 0.094), (0, 0, 0))

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
    )
    print(f"BUILD_DEAGLE_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
