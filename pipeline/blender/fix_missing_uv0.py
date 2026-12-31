import sys
sys.dont_write_bytecode = True
import argparse
import bpy


def add_missing_uv0(glb_path: str) -> None:
    """Adds clean box-projected UVMap ONLY to meshes missing UV0, preserving all geometry, normals, sockets & transforms."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    fixed = 0
    for obj in bpy.data.objects:
        if obj.type != "MESH" or obj.data is None:
            continue
        mesh = obj.data
        if len(mesh.uv_layers) > 0:
            continue
        mesh.uv_layers.new(name="UVMap")
        uv_layer = mesh.uv_layers.active.data
        for poly in mesh.polygons:
            n = poly.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for li in poly.loop_indices:
                co = mesh.vertices[mesh.loops[li].vertex_index].co
                if az >= ax and az >= ay:
                    uv_layer[li].uv = (co.x * 0.5 + 0.5, co.y * 0.5 + 0.5)
                elif ax >= ay:
                    uv_layer[li].uv = (co.y * 0.5 + 0.5, co.z * 0.5 + 0.5)
                else:
                    uv_layer[li].uv = (co.x * 0.5 + 0.5, co.z * 0.5 + 0.5)
        fixed += 1
    if fixed > 0:
        bpy.ops.export_scene.gltf(
            filepath=glb_path, export_format='GLB', export_yup=True,
            export_texcoords=True, export_normals=True, export_materials='EXPORT',
        )
    print(f"FIX_MISSING_UV0 {glb_path}: fixed_meshes={fixed}")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+")
    args = ap.parse_args(argv)
    for f in args.files:
        add_missing_uv0(f)
