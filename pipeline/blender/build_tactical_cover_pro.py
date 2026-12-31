import sys
sys.dont_write_bytecode = True
import argparse
import math
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.08, roughness=0.65):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_bevel_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.015, segs=2):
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


def add_uv_box_projection(obj, scale=0.65):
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


def build_tactical_crate(out_path):
    """Builds a 1.6x1.6x1.6m bombsite military timber + steel corner-braced cargo crate resting on Z=0."""
    clear_scene()
    m_wood = make_mat("Crate_TimberBase", (0.48, 0.35, 0.21, 1.0), metallic=0.02, roughness=0.78)
    m_plank = make_mat("Crate_TimberTrim", (0.56, 0.42, 0.25, 1.0), metallic=0.02, roughness=0.72)
    m_steel = make_mat("Crate_SteelCorner", (0.20, 0.23, 0.26, 1.0), metallic=0.78, roughness=0.40)
    m_stencil = make_mat("Crate_HazardAmber", (0.88, 0.62, 0.14, 1.0), metallic=0.06, roughness=0.48)

    objs = []
    # Main recessed timber core (1.46m cube elevated on pallet runners)
    objs.append(add_bevel_box("Crate_Core", (1.46, 1.46, 1.42), (0.0, 0.0, 0.80), mat=m_wood, bevel_w=0.015))
    # Bottom heavy hardwood forklift pallet skids (Z=0..0.10)
    for sx in (-0.60, 0.0, 0.60):
        objs.append(add_bevel_box(f"Pallet_Skid_{sx:.1f}", (0.16, 1.54, 0.10), (sx, 0.0, 0.05), mat=m_plank, bevel_w=0.01))
    # Exterior 4-face structural frame battens + diagonal cross-braces
    for face_i in range(4):
        ang = face_i * math.pi * 0.5
        dx, dy = math.sin(ang), math.cos(ang)
        rx, ry = math.cos(ang), -math.sin(ang)
        off = 0.745
        for z_bar in (0.17, 1.47):
            objs.append(add_bevel_box(
                f"Frame_H_{face_i}_{z_bar:.2f}", (1.56, 0.07, 0.13),
                (dx * off, dy * off, z_bar), rot=(0, 0, -ang), mat=m_plank, bevel_w=0.01
            ))
        for s_x in (-0.70, 0.70):
            objs.append(add_bevel_box(
                f"Frame_V_{face_i}_{s_x:.2f}", (0.13, 0.07, 1.42),
                (dx * off + rx * s_x, dy * off + ry * s_x, 0.82), rot=(0, 0, -ang), mat=m_plank, bevel_w=0.01
            ))
        # Diagonal brace bar
        objs.append(add_bevel_box(
            f"Brace_Diag_{face_i}", (1.58, 0.055, 0.11),
            (dx * (off - 0.006), dy * (off - 0.006), 0.82),
            rot=(0.0, math.radians(42.0), -ang), mat=m_plank, bevel_w=0.008
        ))
        # Tactical amber stencil plaque
        objs.append(add_bevel_box(
            f"Stencil_{face_i}", (0.34, 0.02, 0.11),
            (dx * (off + 0.015) + rx * 0.36, dy * (off + 0.015) + ry * 0.36, 1.24),
            rot=(0, 0, -ang), mat=m_stencil, bevel_w=0.004
        ))
    # Top lid overhang slats
    objs.append(add_bevel_box("Crate_TopLid", (1.58, 1.58, 0.08), (0.0, 0.0, 1.55), mat=m_plank, bevel_w=0.012))
    # 8 bolted heavy steel corner guards
    for sx in (-0.76, 0.76):
        for sy in (-0.76, 0.76):
            for sz in (0.17, 1.50):
                objs.append(add_bevel_box(
                    f"Corner_{sx:.1f}_{sy:.1f}_{sz:.1f}", (0.15, 0.15, 0.16),
                    (sx, sy, sz), mat=m_steel, bevel_w=0.012
                ))

    for o in objs:
        add_uv_box_projection(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "TacticalCratePro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', export_yup=True,
        export_texcoords=True, export_normals=True, export_materials='EXPORT',
    )
    print(f"BUILD_TACTICAL_CRATE_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


def build_jersey_barrier(out_path):
    """Builds a 2.60m wide x 1.12m high x 0.68m base authentic sloped concrete tactical jersey barrier."""
    clear_scene()
    m_conc = make_mat("Barrier_Concrete", (0.64, 0.62, 0.58, 1.0), metallic=0.02, roughness=0.86)
    m_dark = make_mat("Barrier_BaseTrim", (0.34, 0.35, 0.36, 1.0), metallic=0.05, roughness=0.88)
    m_warn = make_mat("Barrier_HazardYellow", (0.90, 0.68, 0.14, 1.0), metallic=0.04, roughness=0.45)

    # Extrude true Jersey-barrier trapezoidal cross-section along X (-1.30 .. +1.30)
    bm = bmesh.new()
    prof = [
        (-0.34, 0.00), (-0.34, 0.14), (-0.18, 0.36), (-0.11, 1.12),
        ( 0.11, 1.12), ( 0.18, 0.36), ( 0.34, 0.14), ( 0.34, 0.00),
    ]
    v_left = [bm.verts.new((-1.30, y, z)) for (y, z) in prof]
    v_right = [bm.verts.new((1.30, y, z)) for (y, z) in prof]
    bm.faces.new(list(reversed(v_left)))
    bm.faces.new(v_right)
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v_left[i], v_left[j], v_right[j], v_right[i]])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.018, segments=2, affect='EDGES', clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new("BarrierBody")
    bm.to_mesh(mesh)
    bm.free()
    body = bpy.data.objects.new("BarrierBody", mesh)
    bpy.context.collection.objects.link(body)
    body.data.materials.append(m_conc)
    for p in body.data.polygons:
        p.use_smooth = False

    objs = [body]
    # Reflective hazard chevron stripes flush-tilted onto +/-5.26 deg concrete batter slope!
    slope_rad = math.atan2(0.07, 0.76)
    for sy_sign in (-1.0, 1.0):
        sy = sy_sign * 0.132
        tilt_x = -sy_sign * slope_rad
        for sx in (-0.84, -0.28, 0.28, 0.84):
            objs.append(add_bevel_box(
                f"Stripe_{sy_sign:.0f}_{sx:.2f}", (0.24, 0.010, 0.15),
                (sx, sy, 0.88), rot=(tilt_x, 0.0, 0.0), mat=m_warn if int((sx + 1.0) * 2) % 2 == 0 else m_dark, bevel_w=0.002
            ))
    for sx in (-0.75, 0.75):
        objs.append(add_bevel_box(f"LiftNotch_{sx:.2f}", (0.26, 0.70, 0.08), (sx, 0.0, 0.04), mat=m_dark, bevel_w=0.008))

    for o in objs:
        add_uv_box_projection(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "JerseyBarrierPro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', export_yup=True,
        export_texcoords=True, export_normals=True, export_materials='EXPORT',
    )
    print(f"BUILD_JERSEY_BARRIER_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--crate-out", required=True)
    ap.add_argument("--barrier-out", required=True)
    args = ap.parse_args(argv)
    build_tactical_crate(args.crate_out)
    build_jersey_barrier(args.barrier_out)
