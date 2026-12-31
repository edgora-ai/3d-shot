import sys
sys.dont_write_bytecode = True
import argparse
import math
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.1, roughness=0.7):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.012):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]; v.co.y *= size[1]; v.co.z *= size[2]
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
        p.use_smooth = True
    return obj


def add_uvs(obj, scale=0.5):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv[li].uv = (co.x * scale + 0.5, co.y * scale + 0.5)
            elif ax >= ay:
                uv[li].uv = (co.y * scale + 0.5, co.z * scale + 0.5)
            else:
                uv[li].uv = (co.x * scale + 0.5, co.z * scale + 0.5)


def build(out_path):
    """Builds a 2.3m wide x 3.2m tall Dust2-style weathered hardwood + forged-iron fortified tactical door leaf."""
    clear_scene()
    m_plank_a = make_mat("Door_WeatheredOak", (0.42, 0.28, 0.17, 1.0), metallic=0.04, roughness=0.80)
    m_plank_b = make_mat("Door_DarkOak", (0.34, 0.22, 0.13, 1.0), metallic=0.04, roughness=0.84)
    m_iron = make_mat("Door_ForgedIron", (0.15, 0.17, 0.19, 1.0), metallic=0.84, roughness=0.44)
    m_brass = make_mat("Door_Rivets", (0.64, 0.50, 0.24, 1.0), metallic=0.88, roughness=0.34)

    objs = []
    # 7 vertical grooved timber planks (width 2.24m along Y, thickness 0.18m along X, height 3.20m along Z)
    for i in range(7):
        py = -0.96 + i * 0.32
        objs.append(add_box(f"Plank_{i}", (0.15, 0.305, 3.16), (0.0, py, 1.58), mat=m_plank_a if i % 2 == 0 else m_plank_b, bevel_w=0.012))
    # Heavy perimeter wood/iron frame stiles & cross-battens on both faces
    for sx in (-0.095, 0.095):
        for bz in (0.34, 1.60, 2.86):
            objs.append(add_box(f"IronStrap_{sx:.2f}_{bz:.2f}", (0.04, 2.26, 0.18), (sx, 0.0, bz), mat=m_iron, bevel_w=0.008))
            for ry in (-0.95, -0.45, 0.0, 0.45, 0.95):
                objs.append(add_box(f"Rivet_{sx:.2f}_{bz:.2f}_{ry:.2f}", (0.06, 0.05, 0.05), (sx * 1.15, ry, bz), mat=m_brass, bevel_w=0.008))
        # Diagonal timber Z-braces
        objs.append(add_box(f"DiagBot_{sx:.2f}", (0.035, 2.18, 0.16), (sx * 0.85, 0.0, 0.96), rot=(math.radians(28.0), 0.0, 0.0), mat=m_plank_b, bevel_w=0.008))
        objs.append(add_box(f"DiagTop_{sx:.2f}", (0.035, 2.18, 0.16), (sx * 0.85, 0.0, 2.24), rot=(math.radians(-28.0), 0.0, 0.0), mat=m_plank_b, bevel_w=0.008))
    # Forged iron vertical side posts + heavy ring handle
    for sy in (-1.14, 1.14):
        objs.append(add_box(f"EdgeBand_{sy:.2f}", (0.24, 0.08, 3.22), (0.0, sy, 1.61), mat=m_iron, bevel_w=0.01))
    objs.append(add_box("TopCap", (0.24, 2.34, 0.09), (0.0, 0.0, 3.20), mat=m_iron, bevel_w=0.01))

    for o in objs:
        add_uvs(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "TacticalDoorLeafPro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', export_yup=True,
        export_texcoords=True, export_normals=True, export_materials='EXPORT',
    )
    print(f"BUILD_TACTICAL_DOORS_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
