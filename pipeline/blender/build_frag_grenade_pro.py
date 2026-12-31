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


def add_uv_box(obj, scale=6.0):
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
    """Real-scale M67 tactical fragmentation grenade (0.068m diameter x 0.102m tall, UV0, 6-DOF Socket_GripR)."""
    clear_scene()
    m_olive = make_mat("Grenade_OliveBody", (0.24, 0.30, 0.20, 1.0), metallic=0.22, roughness=0.58)
    m_band = make_mat("Grenade_WarnBand", (0.86, 0.66, 0.14, 1.0), metallic=0.12, roughness=0.44)
    m_steel = make_mat("Grenade_FuseSteel", (0.26, 0.29, 0.33, 1.0), metallic=0.78, roughness=0.36)
    m_brass = make_mat("Grenade_PinBrass", (0.82, 0.72, 0.32, 1.0), metallic=0.90, roughness=0.26)

    objs = []
    # Main M67 spherical-ovoid cast-iron hull resting cleanly on Z=0 (diameter 6.6cm, center Z=0.036m)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=0.033)
    for v in bm.verts:
        v.co.z *= 1.08
        v.co.z += 0.036
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    m_hull = bpy.data.meshes.new("Grenade_Body")
    bm.to_mesh(m_hull)
    bm.free()
    o_hull = bpy.data.objects.new("Grenade_Body", m_hull)
    bpy.context.collection.objects.link(o_hull)
    o_hull.data.materials.append(m_olive)
    for p in o_hull.data.polygons:
        p.use_smooth = True
    objs.append(o_hull)

    # Tactical identification band around upper waist
    objs.append(add_cyl("Grenade_Band", 0.0336, 0.0336, 0.008, (0.0, 0.0, 0.046), mat=m_band, segs=24))
    # Threaded fuse neck & top striker head (Z=0.068..0.098m)
    objs.append(add_cyl("Fuse_Neck", 0.012, 0.014, 0.016, (0.0, 0.0, 0.074), mat=m_steel, segs=18))
    objs.append(add_box("Fuse_Head", (0.022, 0.026, 0.018), (0.0, 0.002, 0.088), mat=m_steel, bevel_w=0.002))
    # Curved safety spoon lever arching down rear/right flank
    objs.append(add_box("Spoon_Top", (0.014, 0.032, 0.004), (0.0, -0.016, 0.094), rot=(math.radians(14.0), 0.0, 0.0), mat=m_olive, bevel_w=0.001))
    objs.append(add_box("Spoon_Arm", (0.013, 0.004, 0.056), (0.0, -0.036, 0.064), rot=(math.radians(-10.0), 0.0, 0.0), mat=m_olive, bevel_w=0.001))
    # Pull-ring (octagonal brass torus)
    bm_r = bmesh.new()
    segs_r = 16
    R_maj, R_min = 0.013, 0.0018
    rings_v = []
    for i in range(segs_r):
        a = (i / segs_r) * math.tau
        cx, cz = math.cos(a) * R_maj, math.sin(a) * R_maj
        ring = []
        for j in range(6):
            b = (j / 6) * math.tau
            rx = (R_maj + math.cos(b) * R_min) * math.cos(a)
            rz = (R_maj + math.cos(b) * R_min) * math.sin(a)
            ry = math.sin(b) * R_min
            ring.append(bm_r.verts.new((-0.020 + rx, ry + 0.004, 0.088 + rz)))
        rings_v.append(ring)
    for i in range(segs_r):
        ni = (i + 1) % segs_r
        for j in range(6):
            nj = (j + 1) % 6
            bm_r.faces.new([rings_v[i][j], rings_v[ni][j], rings_v[ni][nj], rings_v[i][nj]])
    bmesh.ops.recalc_face_normals(bm_r, faces=list(bm_r.faces))
    m_ring = bpy.data.meshes.new("PullRing")
    bm_r.to_mesh(m_ring)
    bm_r.free()
    o_ring = bpy.data.objects.new("PullRing", m_ring)
    bpy.context.collection.objects.link(o_ring)
    o_ring.data.materials.append(m_brass)
    for p in o_ring.data.polygons:
        p.use_smooth = True
    objs.append(o_ring)

    for o in objs:
        add_uv_box(o)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "FragGrenadePro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # 6-DOF Grip Socket on right outer flank of grenade hull for clean gloved palm wrap!
    empty = bpy.data.objects.new("Socket_GripR", None)
    bpy.context.collection.objects.link(empty)
    empty.empty_display_type = 'ARROWS'
    empty.empty_display_size = 0.04
    empty.location = Vector((0.032, -0.006, 0.040))
    empty.rotation_euler = Euler((0.0, math.radians(88.0), 0.0), 'XYZ')

    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', export_yup=True,
        export_texcoords=True, export_normals=True, export_materials='EXPORT',
    )
    print(f"BUILD_FRAG_GRENADE_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
