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


def add_bevel_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.008, segs=2):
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


def add_cyl(name, r, h, loc, rot=(0, 0, 0), mat=None, segs=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=h)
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
    # Blender coords: +X right, +Y forward (maps to -Z in glTF), +Z up (+Y in glTF)
    m_block = make_mat("C4_ExplosiveTan", (0.58, 0.53, 0.41, 1.0), metallic=0.05, roughness=0.72)
    m_strap = make_mat("C4_WebbingDark", (0.11, 0.13, 0.15, 1.0), metallic=0.08, roughness=0.82)
    m_case = make_mat("C4_KeypadHousing", (0.16, 0.19, 0.22, 1.0), metallic=0.45, roughness=0.38)
    m_brass = make_mat("C4_BrassDetonator", (0.82, 0.66, 0.28, 1.0), metallic=0.88, roughness=0.26)
    m_wire_r = make_mat("C4_WireRed", (0.82, 0.14, 0.12, 1.0), metallic=0.12, roughness=0.45)
    m_lcd = make_mat("C4_ScreenGlow", (0.04, 0.18, 0.12, 1.0), metallic=0.05, roughness=0.22,
                     emission=(0.14, 0.78, 0.46, 1.0), emit_strength=1.15)
    m_led = make_mat("C4_ArmedLED", (0.94, 0.10, 0.08, 1.0), metallic=0.0, roughness=0.14,
                     emission=(1.0, 0.14, 0.08, 1.0), emit_strength=2.8)

    objs = []
    # Twin military C4 brick blocks resting cleanly on Z=0
    objs.append(add_bevel_box("C4_BrickL", (0.115, 0.195, 0.058), (-0.060, 0.0, 0.031), mat=m_block, bevel_w=0.009))
    objs.append(add_bevel_box("C4_BrickR", (0.115, 0.195, 0.058), (0.060, 0.0, 0.031), mat=m_block, bevel_w=0.009))
    # Wrapping ballistic webbing straps
    for sy in (-0.062, 0.062):
        objs.append(add_bevel_box(f"C4_Strap_{sy:.2f}", (0.244, 0.026, 0.064), (0.0, sy, 0.032), mat=m_strap, bevel_w=0.003))
    # Top tactical timer/keypad module
    objs.append(add_bevel_box("C4_TimerBody", (0.142, 0.126, 0.028), (-0.012, 0.0, 0.070), mat=m_case, bevel_w=0.005))
    objs.append(add_bevel_box("C4_LCD", (0.112, 0.036, 0.006), (-0.012, 0.034, 0.084), mat=m_lcd, bevel_w=0.001))
    # 3x4 keypad tactile buttons
    for r in range(3):
        for c in range(4):
            bx = -0.052 + c * 0.026
            by = -0.006 - r * 0.020
            objs.append(add_bevel_box(f"C4_Key_{r}_{c}", (0.018, 0.014, 0.008), (bx, by, 0.085), mat=m_strap, bevel_w=0.002))
    # Compact realistic 11mm crimson armed LED diode + dark brass bezel
    objs.append(add_cyl("C4_LEDBezel", 0.0085, 0.007, (0.044, 0.042, 0.085), mat=m_brass, segs=16))
    objs.append(add_cyl("C4_LEDDome", 0.0055, 0.008, (0.044, 0.042, 0.090), mat=m_led, segs=16))
    # Brass blasting cap inserts & red detonator jumper leads routed cleanly on TOP-FRONT bezel (100% clear of right grip flank!)
    for idx, cx in enumerate((0.022, 0.056)):
        objs.append(add_cyl(f"C4_Cap_{idx}", 0.0085, 0.030, (cx, 0.072, 0.068), rot=(math.radians(90.0), 0.0, 0.0), mat=m_brass, segs=12))
        objs.append(add_cyl(f"C4_Wire_{idx}", 0.0038, 0.044, (cx - 0.014, 0.068, 0.078), rot=(math.radians(74.0), 0.16, 0.24), mat=m_wire_r, segs=10))
    # Short rubber tactical antenna
    objs.append(add_cyl("C4_Antenna", 0.0045, 0.078, (-0.068, 0.054, 0.114), rot=(0.12, -0.08, 0.0), mat=m_strap, segs=10))

    for o in objs:
        add_uv_box_projection(o)

    # Join mesh cleanly into one static prop (7 materials <= 16)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = "C4ChargePro"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # 6-DOF sockets: dual side-flank grips for natural two-hand keypad entry + armed LED socket
    add_socket("Socket_GripR", (0.118, -0.014, 0.032), (0, 88, 0))
    add_socket("Socket_GripL", (-0.118, -0.014, 0.032), (0, -88, 0))
    add_socket("Socket_LED", (0.044, 0.042, 0.098), (0, 0, 0))

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
    )
    print(f"BUILD_C4_CHARGE_PRO OK -> {out_path} | mats={len(merged.data.materials)} tris={sum(len(p.vertices)-2 for p in merged.data.polygons)}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    args = ap.parse_args(argv)
    build(args.out)
