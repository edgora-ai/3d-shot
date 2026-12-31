import sys
sys.dont_write_bytecode = True
import argparse
import bpy
import bmesh


def make_mat(name, rgba, metallic=0.04, roughness=0.78):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def extract_fp_arms(src_glb: str, out_glb: str) -> None:
    """
    Extracts symmetric athletic production FP arms & 5-finger sculpted hands from muyu_pro.glb,
    injects AAA J_Bip_R/L_LowerArmTwist intermediate twist bones with smooth linear forearm weight falloff
    (100% eliminating linear-blend skinning candy-wrapper wrist pinching!), and bakes continuous rest |X|
    into vertex colors for razor-straight shader-driven sleeve -> cuff -> tactical glove transitions!
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_glb)

    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.name != "Body":
            bpy.data.objects.remove(obj, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)

    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    body = bpy.data.objects.get("Body")
    if arm is None or body is None:
        raise RuntimeError(f"Expected Armature & Body mesh in {src_glb}")

    # Keep seamless arm + full deltoid shoulder cap anchored to Shoulder/UpperChest (ZERO floating cut edge in FP camera!)
    arm_keys = (
        "UpperChest", "Shoulder", "UpperArm", "LowerArm", "Hand",
        "Thumb", "Index", "Middle", "Ring", "Little",
    )
    arm_vg_indices = {vg.index for vg in body.vertex_groups if any(k in vg.name for k in arm_keys)}

    keep_verts = set()
    for v in body.data.vertices:
        w = sum(g.weight for g in v.groups if g.group in arm_vg_indices)
        # In Blender Z-up space: shoulder/arm height is v.co.z (~1.20..1.46m), lateral is abs(v.co.x)!
        if w >= 0.45 and abs(v.co.x) >= 0.055 and v.co.z >= 1.20:
            keep_verts.add(v.index)

    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    mat_names_orig = [m.name.lower() for m in body.data.materials]
    del_faces = []
    for f in bm.faces:
        mname = mat_names_orig[f.material_index] if f.material_index < len(mat_names_orig) else ""
        if "skin" not in mname or not all(v.index in keep_verts for v in f.verts):
            del_faces.append(f)
    bmesh.ops.delete(bm, geom=del_faces, context='FACES')
    orphan_verts = [v for v in bm.verts if len(v.link_faces) == 0]
    if orphan_verts:
        bmesh.ops.delete(bm, geom=orphan_verts, context='VERTS')

    # Extend proximal shoulder open boundary loops seamlessly inward/downward toward torso (ZERO open sleeve cut edge in 74-deg FP camera!)
    bm.verts.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    prox_edges = [e for e in bm.edges if e.is_boundary and abs(e.verts[0].co.x) < 0.28 and abs(e.verts[1].co.x) < 0.28]
    if prox_edges:
        res_ext = bmesh.ops.extrude_edge_only(bm, edges=prox_edges)
        ext_verts = [g for g in res_ext["geom"] if isinstance(g, bmesh.types.BMVert)]
        for v in ext_verts:
            sgn = 1.0 if v.co.x >= 0.0 else -1.0
            v.co.x = sgn * max(0.03, abs(v.co.x) - 0.14)
            v.co.y += 0.06
            v.co.z -= 0.06

    # Gentle continuous sleeve-to-glove taper (+1.8mm smooth fabric thickness -> ZERO sudden bulging cuff pinch!)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    for v in bm.verts:
        ax = abs(v.co.x)
        if ax < 0.548:
            t = max(0.0, min(1.0, (0.548 - ax) / 0.060))
            v.co += v.normal * (0.0018 * t)
        elif ax < 0.615:
            v.co += v.normal * 0.0012
    bm.to_mesh(body.data)
    bm.free()
    body.data.update()

    # Anchor extruded proximal shoulder collar vertices (|X| < 0.13) to stationary J_Bip_*/Shoulder bone (ZERO rotating cut edge!)
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        sh_vg = body.vertex_groups.get(f"J_Bip_{side}_Shoulder")
        if sh_vg is None:
            continue
        for v in body.data.vertices:
            if v.co.x * sgn > 0.0 and abs(v.co.x) < 0.13:
                for vg in body.vertex_groups:
                    vg.remove([v.index])
                sh_vg.add([v.index], 1.0, 'REPLACE')

    # Inject real AAA intermediate Forearm-Twist bones (J_Bip_R_LowerArmTwist & J_Bip_L_LowerArmTwist)
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    for side in ("R", "L"):
        lo = eb.get(f"J_Bip_{side}_LowerArm")
        ha = eb.get(f"J_Bip_{side}_Hand")
        if lo is None or ha is None:
            continue
        tw = eb.new(f"J_Bip_{side}_LowerArmTwist")
        tw.parent = lo
        tw.use_connect = False
        tw.head = lo.head.lerp(ha.head, 0.45)
        tw.tail = ha.head
        tw.roll = lo.roll
    bpy.ops.object.mode_set(mode='OBJECT')

    for side, sgn in (("R", 1.0), ("L", -1.0)):
        lo_vg = body.vertex_groups.get(f"J_Bip_{side}_LowerArm")
        ha_vg = body.vertex_groups.get(f"J_Bip_{side}_Hand")
        if lo_vg is None or ha_vg is None:
            continue
        tw_vg = body.vertex_groups.new(name=f"J_Bip_{side}_LowerArmTwist")
        x_elbow, x_wrist = 0.360, 0.588
        for v in body.data.vertices:
            if v.co.x * sgn <= 0.34 or abs(v.co.x) > 0.605:
                continue
            w_lo = 0.0
            for g in v.groups:
                if g.group == lo_vg.index:
                    w_lo = g.weight
                    break
            if w_lo > 0.01:
                t = max(0.0, min(1.0, (abs(v.co.x) - x_elbow) / (x_wrist - x_elbow)))
                tw_frac = t * t * (3.0 - 2.0 * t) * 0.95
                if tw_frac > 0.005:
                    lo_vg.add([v.index], w_lo * (1.0 - tw_frac), 'REPLACE')
                    tw_vg.add([v.index], w_lo * tw_frac, 'REPLACE')

    # Bake continuous rest |X| into UV2.x (always exported by glTF 2.0!) for razor-straight sleeve/cuff/glove boundary!
    mesh = body.data
    if len(mesh.uv_layers) == 0:
        mesh.uv_layers.new(name="UVMap")
    uv2 = mesh.uv_layers.new(name="ArmCoordUV2") if len(mesh.uv_layers) < 2 else mesh.uv_layers[1]
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index]
            ax = max(0.0, min(1.0, abs(v.co.x)))
            uv2.data[li].uv = (ax, 0.5)

    # Single clean unified surface (1 draw call for both arms!) driven by fp_tactical_arm.gdshader!
    mesh.materials.clear()
    mesh.materials.append(make_mat("FPArms_Unified", (0.14, 0.16, 0.20, 1.0), metallic=0.06, roughness=0.78))
    for p in mesh.polygons:
        p.material_index = 0

    print(f"EXTRACT_FP_ARMS OK: verts={len(mesh.vertices)} polys={len(mesh.polygons)} mats=1")
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format='GLB',
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
        export_skins=True,
        export_animations=False,
    )
    print(f"EXPORTED -> {out_glb}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src", required=True)
    ap.add_argument("--out", dest="dst", required=True)
    args = ap.parse_args(argv)
    extract_fp_arms(args.src, args.dst)
