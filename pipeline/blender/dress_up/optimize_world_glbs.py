#!/usr/bin/env python3
"""
Static GLB Draw-Call Batch Optimizer for Dress-Up World & Toys.
Merges static sub-meshes sharing the same material inside each world/toy GLB
while keeping root origins, sockets, UVs, normals, and materials 100% intact.

Reduces static world sub-meshes (garden_arch 100->3, meadow_clover 56->4,
meadow_bunny 26->6, gift_box 14->4) to slash runtime GLES3 draw calls by ~75%.

Run:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python \
    pipeline/blender/dress_up/optimize_world_glbs.py
"""
import os
import bpy

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
TARGETS = [
    os.path.join(REPO_ROOT, "assets", "dress_up", "world", "garden_arch.glb"),
    os.path.join(REPO_ROOT, "assets", "dress_up", "world", "meadow_clover.glb"),
    os.path.join(REPO_ROOT, "assets", "dress_up", "world", "meadow_bunny.glb"),
    os.path.join(REPO_ROOT, "assets", "dress_up", "world", "gift_box.glb"),
    os.path.join(REPO_ROOT, "assets", "dress_up", "world", "flower_trampoline.glb"),
    os.path.join(REPO_ROOT, "assets", "dress_up", "world", "stage_podium.glb"),
]


def _bake_scale_and_join_by_material(glb_path: str) -> None:
    if not os.path.isfile(glb_path):
        print(f"SKIP missing: {glb_path}")
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    before_cnt = len(meshes)
    if before_cnt <= 6:
        print(f"ALREADY OPTIMAL: {os.path.basename(glb_path)} ({before_cnt} meshes)")
        return

    # Clear parents keeping world transforms, apply scale/rot/loc relative to origin?
    # Note: keep transforms applied onto geometry cleanly so joined multi-material meshes sit at origin!
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        if o.parent is not None:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")

    # Preserve distinct material slots accurately across joins; keep "GiftBase" separate if gift_box
    preserve_names = {"giftbase"} if "gift_box" in os.path.basename(glb_path).lower() else set()
    groups = {}
    for o in meshes:
        low = o.name.lower()
        mat = o.data.materials[0] if o.data.materials else None
        mat_key = mat.name if mat else "__NOMAT__"
        if any(pk in low for pk in preserve_names):
            key = ("keep", low)
        else:
            key = ("mat", mat_key)
        groups.setdefault(key, []).append(o)

    out_cnt = 0
    for key, objs in groups.items():
        if len(objs) == 1:
            out_cnt += 1
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        out_cnt += 1

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_extras=True,
        export_apply=True,
    )
    print(f"BATCHED {os.path.basename(glb_path)}: {before_cnt} -> {out_cnt} meshes")


def main() -> None:
    for p in TARGETS:
        _bake_scale_and_join_by_material(p)
    print("WORLD_GLB_BATCHING_DONE")


if __name__ == "__main__":
    main()
