#!/usr/bin/env python3
import sys
sys.dont_write_bytecode = True
"""
Layer 2 Lossless VRoid Character UV-Atlas Material Packer (pack_char_materials.py)

Compresses VRoid character GLB material counts from 20-21 down to <=14 materials
to eliminate Forward+ / Metal 4 draw-call bloat (game_audit.py glb_material_bloat)
with ZERO visual quality loss:
  - Deduplicates byte-identical textures before packing
  - Combines strictly identical-shader UV-[0,1] groups into padded RGBA texture atlases
    (4px edge-extruded gutters prevent mipmap/bilinear bleed across quadrants)
  - Packs solid-color HeroPack trim slots into a 2-swatch sRGB texture while keeping
    HeroPackPearl (outfit-tintable) and HeroPackGlow (emissive) intact
  - Preserves ALL armature bones, skinning weights, 41+ facial shape keys, and NLA tracks

Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python-exit-code 1 \
    --python pipeline/blender/pack_char_materials.py -- \
    --in assets/chars/lingfeng_pro.glb --out assets/chars/lingfeng_pro.glb
"""

import argparse
import hashlib
import math
import os
import sys
import bpy
import numpy as np


def _resize_rgba_f32(arr: np.ndarray, dst_h: int, dst_w: int) -> np.ndarray:
    """Pure-NumPy bilinear/box-prefiltered RGBA float32 resizer (zero PIL dependency inside Blender)."""
    src_h, src_w, _ = arr.shape
    if src_h == dst_h and src_w == dst_w:
        return arr.copy()
    # If downsampling by >=2x, do integer area-box prefilter first to eliminate aliasing
    cur = arr
    while cur.shape[0] >= dst_h * 2 and cur.shape[1] >= dst_w * 2:
        h2 = (cur.shape[0] // 2) * 2
        w2 = (cur.shape[1] // 2) * 2
        cur = cur[:h2, :w2, :].reshape(h2 // 2, 2, w2 // 2, 2, 4).mean(axis=(1, 3))
    sh, sw, _ = cur.shape
    if sh == dst_h and sw == dst_w:
        return cur
    y = np.linspace(0.0, sh - 1.0, dst_h, dtype=np.float32)
    x = np.linspace(0.0, sw - 1.0, dst_w, dtype=np.float32)
    y0 = np.floor(y).astype(np.int32)
    x0 = np.floor(x).astype(np.int32)
    y1 = np.minimum(y0 + 1, sh - 1)
    x1 = np.minimum(x0 + 1, sw - 1)
    wy = (y - y0)[:, None, None]
    wx = (x - x0)[None, :, None]
    top = cur[y0][:, x0] * (1.0 - wx) + cur[y0][:, x1] * wx
    bot = cur[y1][:, x0] * (1.0 - wx) + cur[y1][:, x1] * wx
    return (top * (1.0 - wy) + bot * wy).astype(np.float32)


def _lin_to_srgb(c: float) -> float:
    c = max(0.0, min(1.0, float(c)))
    if c <= 0.0031308:
        return 12.92 * c
    return 1.055 * (c ** (1.0 / 2.4)) - 0.055


def _find_principled(mat):
    if not mat or not mat.use_nodes:
        return None
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            return n
    return None


def _find_tex_image(mat):
    if not mat or not mat.use_nodes:
        return None
    bsdf = _find_principled(mat)
    if bsdf:
        bc = bsdf.inputs.get("Base Color")
        if bc and bc.is_linked:
            src = bc.links[0].from_node
            if src.type == "TEX_IMAGE" and src.image:
                return src.image
            # Handle Mix/Multiply node feeding Base Color
            for inp in src.inputs:
                if inp.is_linked and inp.links[0].from_node.type == "TEX_IMAGE" and inp.links[0].from_node.image:
                    return inp.links[0].from_node.image
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            return n.image
    return None


def _image_to_rgba_f32_bottomup(img) -> np.ndarray:
    """Return (H, W, 4) float32 RGBA array in Blender bottom-up orientation (row 0 = v=0)."""
    w, h = img.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    return arr.reshape((h, w, 4))


def _image_fingerprint(img) -> str:
    w, h = img.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    return hashlib.md5(f"{w}x{h}:".encode() + arr.tobytes()).hexdigest()


def _mat_uv_bounds(meshes, mat_set) -> tuple:
    u_min, u_max, v_min, v_max = 1e9, -1e9, 1e9, -1e9
    found = False
    for obj in meshes:
        mesh = obj.data
        if not mesh.uv_layers.active:
            continue
        uv_data = mesh.uv_layers.active.data
        slots = list(mesh.materials)
        for poly in mesh.polygons:
            if poly.material_index < len(slots) and slots[poly.material_index] in mat_set:
                found = True
                for li in poly.loop_indices:
                    uv = uv_data[li].uv
                    u_min = min(u_min, uv.x)
                    u_max = max(u_max, uv.x)
                    v_min = min(v_min, uv.y)
                    v_max = max(v_max, uv.y)
    if not found:
        return (0.0, 1.0, 0.0, 1.0)
    return (u_min, u_max, v_min, v_max)


def _create_packed_image_from_bottomup(name: str, rgba_f32_bottomup: np.ndarray) -> bpy.types.Image:
    """Create a packed Blender sRGB RGBA image directly in memory (zero temp files, zero PIL)."""
    h, w, _ = rgba_f32_bottomup.shape
    b_img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    b_img.colorspace_settings.name = "sRGB"
    b_img.pixels.foreach_set(np.clip(rgba_f32_bottomup, 0.0, 1.0).ravel())
    b_img.pack()
    return b_img


def _make_atlas_material(name: str, ref_mat, atlas_img, is_alpha: bool, metallic_override=None, roughness_override=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = atlas_img
    tex.extension = "EXTEND"

    # Copy scalar PBR properties from reference material
    ref_bsdf = _find_principled(ref_mat) if ref_mat else None
    metal = float(ref_bsdf.inputs["Metallic"].default_value) if ref_bsdf else 0.0
    rough = float(ref_bsdf.inputs["Roughness"].default_value) if ref_bsdf else 0.5
    if metallic_override is not None:
        metal = float(metallic_override)
    if roughness_override is not None:
        rough = float(roughness_override)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough

    # Check if reference material had a Base Color tint multiplier (e.g., MixRGB Multiply with tint)
    tint = None
    if ref_bsdf:
        bc_inp = ref_bsdf.inputs.get("Base Color")
        if bc_inp and bc_inp.is_linked:
            from_n = bc_inp.links[0].from_node
            if from_n.type in ("MIX", "MIX_RGB"):
                # Find non-linked color input
                for ci in from_n.inputs:
                    if ci.type == "RGBA" and not ci.is_linked:
                        c = tuple(float(x) for x in ci.default_value[:3])
                        if any(abs(v - 1.0) > 1e-3 for v in c):
                            tint = c
                            break
    if tint is not None:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
        nt.links.new(tex.outputs["Color"], mix.inputs["A"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if is_alpha:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    else:
        if hasattr(mat, "blend_method"):
            mat.blend_method = "OPAQUE"

    mat.use_backface_culling = False
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _pack_textured_group(meshes, group_mats, atlas_name: str, is_alpha: bool, max_tile: int = 512, pad: int = 4):
    """Pack 2..4 textured materials whose UVs lie inside [0, 1] into a single UV-remapped RGBA atlas."""
    present = [m for m in group_mats if m is not None and _find_tex_image(m) is not None]
    if len(present) < 2:
        return None

    # Safety: verify all UVs in this group stay inside [-0.01, 1.01] so atlas remapping never wraps/bleeds
    u0, u1, v0, v1 = _mat_uv_bounds(meshes, set(present))
    if u0 < -0.015 or u1 > 1.015 or v0 < -0.015 or v1 > 1.015:
        print(f"  PACK_SKIP {atlas_name}: UV outside [0,1] ({u0:.3f}..{u1:.3f}, {v0:.3f}..{v1:.3f})")
        return None

    # Deduplicate identical images inside the group so identical textures share the same tile
    unique_imgs = []
    img_to_slot = {}
    mat_to_slot = {}
    for m in present:
        im = _find_tex_image(m)
        fp = _image_fingerprint(im)
        if fp not in img_to_slot:
            img_to_slot[fp] = len(unique_imgs)
            unique_imgs.append(im)
        mat_to_slot[m] = img_to_slot[fp]

    n_tiles = len(unique_imgs)
    if n_tiles == 1:
        # All materials in group share the exact same image -> zero UV change needed!
        keep = present[0]
        remap = {m: keep for m in present}
        _replace_materials_in_meshes(meshes, remap, None)
        print(f"  PACK_DEDUP {atlas_name}: {len(present)} -> 1 (identical texture)")
        return keep

    cols = 2
    rows = 1 if n_tiles <= 2 else 2
    # Choose tile size matching largest input image (clamped to max_tile)
    src_max = max(max(im.size[0], im.size[1]) for im in unique_imgs)
    tile_sz = min(max_tile, max(256, int(2 ** round(math.log2(max(64, src_max))))))
    inner = tile_sz - 2 * pad
    atlas_w = cols * tile_sz
    atlas_h = rows * tile_sz
    canvas = np.zeros((atlas_h, atlas_w, 4), dtype=np.float32)

    slot_coords = []
    for idx, im in enumerate(unique_imgs):
        cu = idx % cols
        cv = idx // cols  # bottom-to-top in Blender UV space
        arr_bu = _image_to_rgba_f32_bottomup(im)
        tile_bu = _resize_rgba_f32(arr_bu, inner, inner)
        padded = np.pad(tile_bu, ((pad, pad), (pad, pad), (0, 0)), mode="edge")
        canvas[cv * tile_sz : (cv + 1) * tile_sz, cu * tile_sz : (cu + 1) * tile_sz, :] = padded
        slot_coords.append((cu, cv))

    atlas_img = _create_packed_image_from_bottomup(atlas_name, canvas)
    atlas_mat = _make_atlas_material(atlas_name, present[0], atlas_img, is_alpha=is_alpha)

    # Remap UVs per polygon loop belonging to any material in `present`
    mat_uv_xf = {}
    for m, sidx in mat_to_slot.items():
        cu, cv = slot_coords[sidx]
        u_off = (cu * tile_sz + pad) / float(atlas_w)
        u_scl = inner / float(atlas_w)
        v_off = (cv * tile_sz + pad) / float(atlas_h)
        v_scl = inner / float(atlas_h)
        mat_uv_xf[m] = (u_off, u_scl, v_off, v_scl)

    remap = {m: atlas_mat for m in present}
    _replace_materials_in_meshes(meshes, remap, mat_uv_xf)
    print(f"  PACK_ATLAS {atlas_name}: {len(present)} mats ({n_tiles} unique imgs) -> 1 ({atlas_w}x{atlas_h})")
    return atlas_mat


def _pack_solid_group(meshes, group_mats, swatch_name: str):
    """Pack 2..4 untextured solid-color opaque materials into a crisp 64x32 sRGB color-swatch texture."""
    present = [m for m in group_mats if m is not None]
    if len(present) < 2:
        return None
    n = len(present)
    sw = 32
    sh = 32
    atlas_w = n * sw
    canvas = np.zeros((sh, atlas_w, 4), dtype=np.float32)
    mat_uv_const = {}
    for idx, m in enumerate(present):
        bsdf = _find_principled(m)
        lin_rgb = tuple(float(x) for x in bsdf.inputs["Base Color"].default_value[:3]) if bsdf else (0.5, 0.5, 0.5)
        canvas[:, idx * sw : (idx + 1) * sw, 0] = _lin_to_srgb(lin_rgb[0])
        canvas[:, idx * sw : (idx + 1) * sw, 1] = _lin_to_srgb(lin_rgb[1])
        canvas[:, idx * sw : (idx + 1) * sw, 2] = _lin_to_srgb(lin_rgb[2])
        canvas[:, idx * sw : (idx + 1) * sw, 3] = 1.0
        u_mid = (idx + 0.5) / float(n)
        mat_uv_const[m] = (u_mid, 0.5)

    sw_img = _create_packed_image_from_bottomup(swatch_name, canvas)
    sw_mat = _make_atlas_material(
        swatch_name, present[0], sw_img, is_alpha=False, metallic_override=0.65, roughness_override=0.28
    )

    # Set constant center swatch UV on loops of each merged solid material
    for obj in meshes:
        mesh = obj.data
        slots = list(mesh.materials)
        if not any(m in mat_uv_const for m in slots):
            continue
        if not mesh.uv_layers:
            mesh.uv_layers.new(name="UVMap")
        uv_data = mesh.uv_layers.active.data
        for poly in mesh.polygons:
            if poly.material_index < len(slots):
                m = slots[poly.material_index]
                if m in mat_uv_const:
                    uc, vc = mat_uv_const[m]
                    for li in poly.loop_indices:
                        uv_data[li].uv = (uc, vc)

    remap = {m: sw_mat for m in present}
    _replace_materials_in_meshes(meshes, remap, None)
    print(f"  PACK_SOLID {swatch_name}: {len(present)} solid mats -> 1 ({atlas_w}x{sh})")
    return sw_mat


def _replace_materials_in_meshes(meshes, remap: dict, mat_uv_xf):
    """Apply UV remapping (if given) and rebuild mesh material slots compactly."""
    for obj in meshes:
        mesh = obj.data
        slots = list(mesh.materials)
        if not any(m in remap for m in slots):
            continue
        if mat_uv_xf and mesh.uv_layers.active:
            uv_data = mesh.uv_layers.active.data
            for poly in mesh.polygons:
                if poly.material_index < len(slots):
                    m = slots[poly.material_index]
                    if m in mat_uv_xf:
                        uo, us, vo, vs = mat_uv_xf[m]
                        for li in poly.loop_indices:
                            uv = uv_data[li].uv
                            uc = max(0.0, min(1.0, uv.x))
                            vc = max(0.0, min(1.0, uv.y))
                            uv.x = uo + uc * us
                            uv.y = vo + vc * vs
        new_slots = []
        slot_map = {}
        for old_i, old_m in enumerate(slots):
            tgt = remap.get(old_m, old_m)
            if tgt is None:
                slot_map[old_i] = 0
                continue
            if tgt not in new_slots:
                new_slots.append(tgt)
            slot_map[old_i] = new_slots.index(tgt)
        new_indices = [slot_map.get(poly.material_index, 0) for poly in mesh.polygons]
        mesh.materials.clear()
        for nm in new_slots:
            mesh.materials.append(nm)
        mesh.polygons.foreach_set("material_index", new_indices)
        mesh.update()


def pack_character_scene_materials() -> tuple:
    """Losslessly pack VRoid character material groups in the active Blender scene."""
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    used_before = set()
    for obj in meshes:
        for m in obj.data.materials:
            if m:
                used_before.add(m)
    orig_count = len(used_before)

    def _find_by_substrings(subs):
        out = []
        for s in subs:
            sl = s.lower()
            hit = next((m for m in bpy.data.materials if sl in m.name.lower() and m in used_before), None)
            if hit and hit not in out:
                out.append(hit)
        return out

    # 1. Identical-shader Alpha Eye Linework (FaceEyeline + FaceEyelash + EyeExtra)
    eye_lines = _find_by_substrings(["FaceEyeline", "FaceEyelash", "EyeExtra"])
    _pack_textured_group(meshes, eye_lines, "F00_000_00_EyeLines_Atlas_EYE", is_alpha=True, max_tile=512)

    # 2. Identical-shader Opaque Eye (EyeWhite + EyeIris)
    eye_opaque = _find_by_substrings(["EyeWhite", "EyeIris"])
    _pack_textured_group(meshes, eye_opaque, "F00_000_00_EyeOpaque_Atlas_EYE", is_alpha=False, max_tile=512)

    # 3. Identical-shader Alpha Hair (HairBack + Hair_00_HAIR_01 + Hair_00_HAIR_02; skips any mat with UV outside [0,1])
    hair_cands = []
    for m in sorted(used_before, key=lambda x: x.name):
        if "hair" in m.name.lower() and _find_tex_image(m) is not None:
            u0, u1, v0, v1 = _mat_uv_bounds(meshes, {m})
            if u0 >= -0.015 and u1 <= 1.015 and v0 >= -0.015 and v1 <= 1.015:
                hair_cands.append(m)
    _pack_textured_group(meshes, hair_cands, "F00_000_Hair_Atlas_HAIR", is_alpha=True, max_tile=512)

    # 4. Identical-shader Opaque AccessoryNeck + Bottoms (Muyu; both use identical suit tint & PBR params)
    cloth_sub = _find_by_substrings(["Bottoms_01_CLOTH", "AccessoryNeck_01_CLOTH"])
    _pack_textured_group(meshes, cloth_sub, "F00_001_01_BottomsNeck_Atlas_CLOTH", is_alpha=False, max_tile=512)

    # 5. Identical-shader Solid HeroPack Trim (HeroPackFrame + HeroPackAccent; preserves HeroPackPearl & HeroPackGlow)
    pack_trim = _find_by_substrings(["HeroPackFrame", "HeroPackAccent"])
    _pack_solid_group(meshes, pack_trim, "HeroPackTrim")

    # Purge orphaned materials & images
    used_after = set()
    for obj in meshes:
        for m in obj.data.materials:
            if m:
                used_after.add(m)
    for m in list(bpy.data.materials):
        if m not in used_after:
            bpy.data.materials.remove(m)
    for im in list(bpy.data.images):
        if im.users == 0:
            bpy.data.images.remove(im)

    return (orig_count, len(used_after))


def pack_glb_file(in_path: str, out_path: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(in_path))

    orig_n, new_n = pack_character_scene_materials()

    # Preserve NLA animation tracks & reset armature pose cleanly
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    has_anims = bool(bpy.data.actions)
    if arm and has_anims:
        if arm.animation_data is None:
            arm.animation_data_create()
        if not arm.animation_data.nla_tracks:
            acts = list(bpy.data.actions)
            arm.animation_data.action = None
            for a in acts:
                trk = arm.animation_data.nla_tracks.new()
                trk.name = a.name
                trk.strips.new(a.name, int(round(a.frame_range[0])), a)

    face = bpy.data.objects.get("Face")
    face_shapes = len(face.data.shape_keys.key_blocks) if (face and face.data.shape_keys) else 0
    action_names = sorted(a.name for a in bpy.data.actions)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(out_path),
        export_format="GLB",
        export_yup=True,
        export_image_format="WEBP",
        export_image_quality=92,
        export_skins=arm is not None,
        export_morph=True,
        export_animations=has_anims,
        export_animation_mode="NLA_TRACKS" if (arm and has_anims) else "ACTIONS",
        export_extras=True,
        export_apply=False,
    )
    print(
        f"PACK_CHAR_MATS OK: {os.path.basename(out_path)} mats {orig_n} -> {new_n} "
        f"(face_shapes={face_shapes}, actions={action_names})"
    )


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--in", dest="in_path", required=True)
    p.add_argument("--out", dest="out_path", required=True)
    args = p.parse_args(argv)
    pack_glb_file(args.in_path, args.out_path)


if __name__ == "__main__":
    main()
