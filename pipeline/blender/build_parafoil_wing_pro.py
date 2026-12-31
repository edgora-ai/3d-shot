import sys
sys.dont_write_bytecode = True
import argparse
import math
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.05, roughness=0.55, emission=None, emit_strength=0.0):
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


def add_tube(name, p0, p1, r, mat, segs=8):
    d = p1 - p0
    length = d.length
    if length < 1e-4:
        return None
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=length)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (p0 + p1) * 0.5
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_uv_box_projection(obj, scale=0.35):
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


def build(out_path):
    """Builds a 9-cell arched aerodynamic tactical ram-air parafoil canopy + suspension risers + harness socket."""
    clear_scene()
    m_main = make_mat("Parafoil_CanopyMain", (0.14, 0.56, 0.86, 1.0), metallic=0.04, roughness=0.52)
    m_trim = make_mat("Parafoil_CenterStripe", (0.94, 0.96, 0.98, 1.0), metallic=0.04, roughness=0.46)
    m_rib = make_mat("Parafoil_CellInterior", (0.09, 0.14, 0.22, 1.0), metallic=0.06, roughness=0.68)
    m_line = make_mat("Parafoil_RigLines", (0.84, 0.88, 0.92, 1.0), metallic=0.22, roughness=0.42)

    # Create thick hollow 9-cell airfoil wing (upper + lower skin + closed trailing edge + open front intake ribs)
    # Harness attachment sits at Z=0.0, canopy hovers cleanly at Z=2.35..3.15m
    bm = bmesh.new()
    cells = 9
    sub_per_cell = 2
    cols = cells * sub_per_cell
    chord_pts = 6
    span_half = 2.45
    chord_len = 1.65

    top_grid = []
    bot_grid = []
    for ci in range(cols + 1):
        u = (float(ci) / float(cols)) * 2.0 - 1.0  # -1..+1
        x = u * span_half
        arch_z = (1.0 - u * u * 0.82) * 0.84 + 2.38
        taper = 1.0 - (u * u) * 0.22
        cell_phase = abs(math.sin(float(ci) / float(sub_per_cell) * math.pi))
        pillow = cell_phase * 0.065
        t_row = []
        b_row = []
        for ri in range(chord_pts + 1):
            v = float(ri) / float(chord_pts)  # 0=leading(+Y), 1=trailing(-Y)
            y = (0.5 - v) * chord_len * taper
            # NACA-like thick parafoil airfoil profile
            thick = math.sin(math.pow(max(0.0, 1.0 - v), 0.72) * math.pi) * 0.24 * taper
            camber = math.sin(v * math.pi) * 0.14 * taper
            z_top = arch_z + camber + thick * 0.65 + pillow
            z_bot = arch_z + camber - thick * 0.35 - pillow * 0.4
            if ri == chord_pts:
                z_bot = z_top - 0.015
            t_row.append(bm.verts.new((x, y, z_top)))
            b_row.append(bm.verts.new((x, y, z_bot)))
        top_grid.append(t_row)
        bot_grid.append(b_row)

    for ci in range(cols):
        cell_idx = ci // sub_per_cell
        mat_idx = 1 if cell_idx in (3, 4, 5) else 0
        for ri in range(chord_pts):
            # Outward +Z top skin: (-Y) x (+X) = +Z
            f1 = bm.faces.new([top_grid[ci][ri], top_grid[ci][ri + 1], top_grid[ci + 1][ri + 1], top_grid[ci + 1][ri]])
            f1.material_index = mat_idx
            # Outward -Z bottom skin: (+X) x (-Y) = -Z
            f2 = bm.faces.new([bot_grid[ci][ri], bot_grid[ci + 1][ri], bot_grid[ci + 1][ri + 1], bot_grid[ci][ri + 1]])
            f2.material_index = 2
        # Close trailing edge facing outward -Y
        ft = bm.faces.new([top_grid[ci][chord_pts], bot_grid[ci][chord_pts], bot_grid[ci + 1][chord_pts], top_grid[ci + 1][chord_pts]])
        ft.material_index = mat_idx
        # Close leading edge ram-air cell face facing outward +Y (clean dark intake mesh, closed positive signed volume!)
        fl = bm.faces.new([top_grid[ci][0], top_grid[ci + 1][0], bot_grid[ci + 1][0], bot_grid[ci][0]])
        fl.material_index = 2

    # Outer stabilizer end-plates facing outward -X (ci==0) and +X (ci==cols)
    for ri in range(chord_pts):
        f_left = bm.faces.new([top_grid[0][ri], bot_grid[0][ri], bot_grid[0][ri + 1], top_grid[0][ri + 1]])
        f_left.material_index = 2
        f_right = bm.faces.new([top_grid[cols][ri], top_grid[cols][ri + 1], bot_grid[cols][ri + 1], bot_grid[cols][ri]])
        f_right.material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))

    mesh = bpy.data.meshes.new("ParafoilCanopy")
    bm.to_mesh(mesh)
    bm.free()
    canopy = bpy.data.objects.new("ParafoilCanopy", mesh)
    bpy.context.collection.objects.link(canopy)
    for m in (m_main, m_trim, m_rib):
        canopy.data.materials.append(m)
    for p in canopy.data.polygons:
        p.use_smooth = True

    objs = [canopy]
    # Dual V-riser suspension lines connecting canopy anchor ribs down to left/right harness risers at Z=0.0..0.45
    riser_l = Vector((-0.24, 0.0, 0.12))
    riser_r = Vector(( 0.24, 0.0, 0.12))
    for side, riser_pt in ((-1.0, riser_l), (1.0, riser_r)):
        for u_abs in (0.28, 0.62, 0.90):
            u = side * u_abs
            x = u * span_half
            arch_z = (1.0 - u * u * 0.82) * 0.84 + 2.34
            for y_off in (0.36, -0.34):
                t_obj = add_tube(f"Line_{side}_{u_abs:.2f}_{y_off:.2f}", riser_pt, Vector((x, y_off, arch_z)), 0.010, m_line, segs=6)
                if t_obj:
                    objs.append(t_obj)

    for o in objs:
        add_uv_box_projection(o)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "ParafoilWingPro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Harness attachment socket at Z=0
    empty = bpy.data.objects.new("Socket_Harness", None)
    bpy.context.collection.objects.link(empty)
    empty.empty_display_type = 'ARROWS'
    empty.location = Vector((0.0, 0.0, 0.0))

    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', export_yup=True,
        export_texcoords=True, export_normals=True, export_materials='EXPORT',
    )
    print(f"BUILD_PARAFOIL_WING_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
