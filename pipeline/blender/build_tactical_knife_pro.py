import sys
sys.dont_write_bytecode = True
import argparse
import math
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.1, roughness=0.5):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_uv_box(obj, scale=4.0):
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
                uv_layer[li].uv = (co.x * scale + 0.5, co.y * scale + 0.5)
            elif ax >= ay:
                uv_layer[li].uv = (co.y * scale + 0.5, co.z * scale + 0.5)
            else:
                uv_layer[li].uv = (co.x * scale + 0.5, co.z * scale + 0.5)


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.002):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    if bevel_w > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_w, segments=2, affect='EDGES', clamp_overlap=True)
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


def build(out_path):
    """Builds a real-scale 28.5cm CS tactical combat tanto knife (+Y forward = glTF -Z) with 6-DOF Socket_GripR."""
    clear_scene()
    m_blade = make_mat("Knife_GunmetalBlade", (0.20, 0.23, 0.27, 1.0), metallic=0.86, roughness=0.30)
    m_edge = make_mat("Knife_SatinEdge", (0.76, 0.80, 0.84, 1.0), metallic=0.94, roughness=0.16)
    m_guard = make_mat("Knife_SteelGuard", (0.14, 0.16, 0.19, 1.0), metallic=0.72, roughness=0.42)
    m_grip = make_mat("Knife_PolymerGrip", (0.09, 0.10, 0.12, 1.0), metallic=0.06, roughness=0.82)
    m_ring = make_mat("Knife_GripAccent", (0.36, 0.32, 0.24, 1.0), metallic=0.10, roughness=0.72)

    objs = []
    # Ergonomic tactical handle (Y = -0.065 .. +0.055, length 12.0cm)
    objs.append(add_box("Handle_Core", (0.022, 0.118, 0.030), (0.0, -0.005, 0.0), mat=m_grip, bevel_w=0.005))
    for i in range(5):
        ry = -0.044 + i * 0.019
        objs.append(add_box(f"Handle_Rib_{i}", (0.025, 0.007, 0.032), (0.0, ry, 0.0), mat=m_ring, bevel_w=0.0015))
    # Pommel strike cap
    objs.append(add_box("Pommel_Cap", (0.020, 0.018, 0.026), (0.0, -0.072, 0.0), mat=m_guard, bevel_w=0.003))
    # Asymmetric tactical crossguard (lower finger guard extends -Z)
    objs.append(add_box("Crossguard", (0.026, 0.012, 0.052), (0.0, 0.058, -0.006), mat=m_guard, bevel_w=0.0025))

    # Sculpted geometric tactical tanto blade (Y = 0.064 .. 0.232, length 16.8cm, sharp bevel edge!)
    bm = bmesh.new()
    # Cross-sections along Y (blade length): (y, spine_z, belly_z, mid_z, half_thick)
    secs = [
        (0.062,  0.017, -0.016, 0.002, 0.0032),
        (0.145,  0.016, -0.015, 0.002, 0.0030),
        (0.190,  0.014, -0.013, 0.002, 0.0026),
        (0.228,  0.010,  0.008, 0.009, 0.0005), # tanto tip
    ]
    rings = []
    for (y, sz, bz, mz, ht) in secs:
        v_sp_l = bm.verts.new((-ht, y, sz))
        v_sp_r = bm.verts.new(( ht, y, sz))
        v_md_r = bm.verts.new(( ht, y, mz))
        v_edge = bm.verts.new((0.0, y, bz))
        v_md_l = bm.verts.new((-ht, y, mz))
        rings.append([v_sp_l, v_sp_r, v_md_r, v_edge, v_md_l])
    # End caps
    f0 = bm.faces.new(list(reversed(rings[0])))
    f0.material_index = 0
    f1 = bm.faces.new(rings[-1])
    f1.material_index = 1
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(5):
            nk = (k + 1) % 5
            f = bm.faces.new([r0[k], r0[nk], r1[nk], r1[k]])
            # Lower bevel facets touching sharpened edge get bright satin steel material!
            f.material_index = 1 if k in (2, 3) else 0
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    m_bl = bpy.data.meshes.new("TantoBlade")
    bm.to_mesh(m_bl)
    bm.free()
    o_bl = bpy.data.objects.new("TantoBlade", m_bl)
    bpy.context.collection.objects.link(o_bl)
    o_bl.data.materials.append(m_blade)
    o_bl.data.materials.append(m_edge)
    for p in o_bl.data.polygons:
        p.use_smooth = False
    objs.append(o_bl)

    # Spine jimping notches
    for ji in range(5):
        objs.append(add_box(f"Jimp_{ji}", (0.007, 0.004, 0.003), (0.0, 0.074 + ji * 0.007, 0.018), mat=m_guard, bevel_w=0.0005))

    for o in objs:
        add_uv_box(o)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "TacticalKnifePro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # 6-DOF Right-hand grip socket centered on polymer handle
    empty = bpy.data.objects.new("Socket_GripR", None)
    bpy.context.collection.objects.link(empty)
    empty.empty_display_type = 'ARROWS'
    empty.empty_display_size = 0.04
    empty.location = Vector((0.012, -0.004, 0.000))
    empty.rotation_euler = Euler((0.0, math.radians(86.0), 0.0), 'XYZ')

    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', export_yup=True,
        export_texcoords=True, export_normals=True, export_materials='EXPORT',
    )
    print(f"BUILD_TACTICAL_KNIFE_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
