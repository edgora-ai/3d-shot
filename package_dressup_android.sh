#!/bin/bash
set -euo pipefail

# Standalone Starlight Dress-Up (《星梦换装乐园》) Mobile Android APK Builder
# Stages ONLY Layer 1 (core/), Layer 2 (platform/ lightweight runtime), Layer 3 (games/dress_up/),
# dress-up shaders/data/assets, and builds a compact ETC2-compressed arm64-v8a APK cleanly
# WITHOUT modifying any workspace files (project.godot, export_presets.cfg, or original games).

root=$(cd "$(dirname "$0")" && pwd)
engine=${GODOT:-$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}
out_dir=${1:-"$root/build/android"}
apk_name=${APK_NAME:-"StarlightDressUp-Android.apk"}
build_mode=${BUILD_MODE:-"release"}
tex_limit=${MOBILE_TEX_LIMIT:-512}
import_cache="$root/build/.android_dressup_import_cache"

if [[ ! -x "$engine" ]]; then
    echo "错误：未找到 Godot 可执行文件（GODOT=$engine）。" >&2
    exit 2
fi

if [[ -d "/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home" ]]; then
    export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home}"
    export PATH="$JAVA_HOME/bin:$PATH"
elif [[ -d "/opt/homebrew/opt/openjdk" ]]; then
    export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk}"
    export PATH="$JAVA_HOME/bin:$PATH"
fi

sdk_root="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Application Support/Godot/android-sdk}}"
if [[ ! -d "$sdk_root/build-tools" && -d "$HOME/Library/Application Support/Godot/android-sdk/build-tools" ]]; then
    sdk_root="$HOME/Library/Application Support/Godot/android-sdk"
fi

bt_dir=""
if [[ -d "$sdk_root/build-tools" ]]; then
    bt_dir=$(ls -d "$sdk_root"/build-tools/* 2>/dev/null | sort -V | tail -n 1 || true)
fi
apksigner="${bt_dir:+$bt_dir/apksigner}"
zipalign="${bt_dir:+$bt_dir/zipalign}"

if [[ -z "$apksigner" || ! -x "$apksigner" || ! -x "$zipalign" ]]; then
    echo "错误：未找到 Android build-tools (apksigner / zipalign)。请检查 ANDROID_SDK_ROOT=$sdk_root" >&2
    exit 2
fi

if [[ ! -x "$sdk_root/platform-tools/adb" ]] && command -v adb >/dev/null 2>&1; then
    mkdir -p "$sdk_root/platform-tools"
    ln -sf "$(command -v adb)" "$sdk_root/platform-tools/adb"
fi

# Dedicated persistent X.509 v3 Release Keystore (Huawei/Xiaomi/OPPO/vivo OEM installers reject CN=Android Debug!)
keystore="${ANDROID_KEYSTORE:-$HOME/Library/Application Support/Godot/keystores/skywake_release.keystore}"
ks_alias="${ANDROID_KEY_ALIAS:-skywake_release}"
ks_pass="${ANDROID_KEYSTORE_PASS:-skywake_rel_2027_key}"
key_pass="${ANDROID_KEY_PASS:-$ks_pass}"
if [[ ! -f "$keystore" ]]; then
    mkdir -p "$(dirname "$keystore")"
    keytool -genkeypair -v -storetype PKCS12 \
        -keystore "$keystore" -storepass "$ks_pass" \
        -alias "$ks_alias" -keypass "$key_pass" \
        -keyalg RSA -keysize 2048 -sigalg SHA256withRSA -validity 9125 \
        -ext "BasicConstraints:critical=ca:false" \
        -dname "CN=Skywake Studio, OU=Skywake Mobile, O=Skywake Games, L=Shanghai, ST=Shanghai, C=CN"
fi

mkdir -p "$out_dir" "$import_cache"
stage=$(mktemp -d "${TMPDIR:-/tmp}/starlight_dressup_android.XXXXXX")
trap 'rm -rf "$stage"' EXIT

source_dir="$stage/project"
mkdir -p "$source_dir" "$stage/cache"

# Stage ONLY Starlight Dress-Up runtime scripts, shaders, data, and referenced assets
python3 -B - "$root" "$source_dir" "$tex_limit" <<'PY'
import os, re, shutil, sys

root, dst, tex_limit = sys.argv[1], sys.argv[2], int(sys.argv[3])

def copy_file(rel):
    src_p = os.path.join(root, rel)
    dst_p = os.path.join(dst, rel)
    if not os.path.isfile(src_p):
        return False
    os.makedirs(os.path.dirname(dst_p), exist_ok=True)
    shutil.copy2(src_p, dst_p)
    for ext in (".uid", ".import"):
        side = src_p + ext
        if os.path.isfile(side):
            shutil.copy2(side, dst_p + ext)
    return True

def copy_tree(rel, exclude_dirs=(), exclude_files=()):
    src_d = os.path.join(root, rel)
    if not os.path.isdir(src_d):
        return
    for w_root, dirs, files in os.walk(src_d):
        dirs[:] = [d for d in dirs if d not in exclude_dirs]
        rel_dir = os.path.relpath(w_root, root)
        for fn in files:
            if fn in exclude_files or fn.endswith(".pyc"):
                continue
            rel_f = os.path.join(rel_dir, fn)
            dst_f = os.path.join(dst, rel_f)
            os.makedirs(os.path.dirname(dst_f), exist_ok=True)
            shutil.copy2(os.path.join(w_root, fn), dst_f)

copy_file("project.godot")
copy_file("skywake.svg")
copy_file("assets/dress_up/dressup_icon.png")
copy_tree("core", exclude_dirs=("labs", "tests"))
copy_tree("platform", exclude_dirs=("avatar", "ui"))
copy_tree("games/dress_up", exclude_files=("qa_dressup_slice.gd", "qa_dressup_slice.gd.uid"))
copy_tree("data/dress_up")
copy_tree("assets/dress_up")
copy_file("shaders/anime_char.gdshader")
copy_file("shaders/anime_char_opaque.gdshader")

# Trace exact additional res://assets/* & res://shaders/* references across staged files (incl. JSON!)
res_pat = re.compile(r'"res://((?:assets|shaders)/[^"]+)"')
needed = set()
for w_root, _, files in os.walk(dst):
    for fn in files:
        if not fn.endswith((".gd", ".tscn", ".tres", ".gdshader", ".json")):
            continue
        txt = open(os.path.join(w_root, fn), "r", encoding="utf-8", errors="replace").read()
        for m in res_pat.finditer(txt):
            rel_m = m.group(1)
            if "%" not in rel_m and not rel_m.endswith("/"):
                needed.add(rel_m)

copied = 0
missing = []
for rel in sorted(needed):
    if os.path.isfile(os.path.join(dst, rel)):
        continue
    if copy_file(rel):
        copied += 1
    else:
        missing.append(rel)
if missing:
    raise SystemExit(f"ERROR: Missing Dress-Up assets: {missing}")

# Patch staged project.godot for standalone portrait mobile boot
pg_path = os.path.join(dst, "project.godot")
pg = open(pg_path, "r", encoding="utf-8").read()
pg = re.sub(r'^config/name=.*$', 'config/name="星梦换装乐园"', pg, flags=re.M)
pg = re.sub(r'^run/main_scene=.*$', 'run/main_scene="res://games/dress_up/dress_up.tscn"', pg, flags=re.M)
pg = re.sub(r'^boot_splash/image=.*$', 'boot_splash/image="res://assets/dress_up/dressup_icon.png"', pg, flags=re.M)
pg = re.sub(r'^boot_splash/bg_color=.*$', 'boot_splash/bg_color=Color(0.99, 0.90, 0.95, 1)', pg, flags=re.M)
pg = re.sub(r'^window/handheld/orientation=.*$', 'window/handheld/orientation=1', pg, flags=re.M)
pg = re.sub(r'^window/size/viewport_width=.*$', 'window/size/viewport_width=540', pg, flags=re.M)
pg = re.sub(r'^window/size/viewport_height=.*$', 'window/size/viewport_height=960', pg, flags=re.M)
if "import_s3tc_bptc" not in pg:
    pg = pg.replace(
        "textures/vram_compression/import_etc2_astc=true",
        "textures/vram_compression/import_s3tc_bptc=false\ntextures/vram_compression/import_etc2_astc=true",
    )
open(pg_path, "w", encoding="utf-8").write(pg)

# Patch mobile ETC2 texture compression (NEVER touches workspace!)
tex_patched = 0
for w_root, _, files in os.walk(os.path.join(dst, "assets")):
    for fn in files:
        if not fn.endswith(".import") or "dressup_icon.png" in fn or "splash_icon.png" in fn:
            continue
        fp = os.path.join(w_root, fn)
        c = open(fp, "r", encoding="utf-8", errors="replace").read()
        if 'importer="texture"' not in c:
            continue
        st = os.stat(fp)
        is_hdr = fn.endswith(".hdr.import")
        limit = 1024 if is_hdr else tex_limit
        if not is_hdr:
            c = re.sub(r"^compress/mode=\d+", "compress/mode=2", c, flags=re.M)
            c = re.sub(r"^compress/high_quality=\w+", "compress/high_quality=false", c, flags=re.M)
            c = re.sub(r"^mipmaps/generate=\w+", "mipmaps/generate=true", c, flags=re.M)
        if re.search(r"^process/size_limit=\d+", c, flags=re.M):
            c = re.sub(r"^process/size_limit=\d+", f"process/size_limit={limit}", c, flags=re.M)
        else:
            c = c.rstrip() + f"\nprocess/size_limit={limit}\n"
        open(fp, "w", encoding="utf-8").write(c)
        os.utime(fp, (st.st_atime, st.st_mtime))
        tex_patched += 1

print(f"[DressUp Packager] Staged {copied} extra deps, patched {tex_patched} ETC2 textures ({tex_limit}px)", flush=True)
PY

if [[ -d "$import_cache/.godot" && -d "$import_cache/assets_extracted" ]]; then
    cp -pR "$import_cache/.godot" "$source_dir/.godot"
    rsync -a --ignore-existing "$import_cache/assets_extracted/" "$source_dir/assets/"
fi

# Generate staged export_presets.cfg dedicated to Android-DressUp (NEVER touches repo export_presets.cfg!)
cat > "$source_dir/export_presets.cfg" <<'EOF'
[preset.0]

name="Android-DressUp"
platform="Android"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="build/android/StarlightDressUp-Android.apk"
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
gradle_build/use_gradle_build=false
gradle_build/export_format=0
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=3
version/name="1.2.0"
package/unique_name="com.skywake.starlightdressup"
package/name="星梦换装乐园"
package/signed=false
launcher_icons/main_192x192="res://assets/dress_up/dressup_icon.png"
screen/immersive_mode=true
screen/edge_to_edge=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
permissions/internet=false
permissions/vibrate=true
EOF

godot_app_dir="$stage/home/Library/Application Support/Godot"
mkdir -p "$godot_app_dir"
ln -s "$HOME/Library/Application Support/Godot/export_templates" "$godot_app_dir/export_templates"
if [[ -d "$HOME/Library/Application Support/Godot/keystores" ]]; then
    ln -s "$HOME/Library/Application Support/Godot/keystores" "$godot_app_dir/keystores"
fi

cat > "$godot_app_dir/editor_settings-4.7.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "${JAVA_HOME:-}"
export/android/android_sdk_path = "${sdk_root}"
export/android/debug_keystore = "${keystore}"
export/android/debug_keystore_user = "${ks_alias}"
export/android/debug_keystore_pass = "${ks_pass}"
EOF

raw_apk="$stage/StarlightDressUp-unsigned.apk"
aligned_apk="$stage/StarlightDressUp-aligned.apk"
final_apk="$out_dir/$apk_name"

echo "[1/5] 导入星梦换装独立资产并执行 ETC2 移动端纹理压缩（含 GLB 内嵌贴图）..."
HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --import

NEW_PATCHED=$(python3 -B - "$source_dir" "$tex_limit" <<'PY'
import os, re, sys
dst, tex_limit = sys.argv[1], int(sys.argv[2])
patched = 0
for w_root, _, files in os.walk(os.path.join(dst, "assets")):
    for fn in files:
        if not fn.endswith(".import") or "dressup_icon.png" in fn or "splash_icon.png" in fn:
            continue
        fp = os.path.join(w_root, fn)
        c = open(fp, "r", encoding="utf-8", errors="replace").read()
        if 'importer="texture"' not in c:
            continue
        is_hdr = fn.endswith(".hdr.import")
        limit = 1024 if is_hdr else tex_limit
        orig = c
        if not is_hdr:
            c = re.sub(r"^compress/mode=\d+", "compress/mode=2", c, flags=re.M)
            c = re.sub(r"^compress/high_quality=\w+", "compress/high_quality=false", c, flags=re.M)
            c = re.sub(r"^mipmaps/generate=\w+", "mipmaps/generate=true", c, flags=re.M)
        if re.search(r"^process/size_limit=\d+", c, flags=re.M):
            c = re.sub(r"^process/size_limit=\d+", f"process/size_limit={limit}", c, flags=re.M)
        else:
            c = c.rstrip() + f"\nprocess/size_limit={limit}\n"
        if c != orig:
            open(fp, "w", encoding="utf-8").write(c)
            patched += 1
print(patched)
PY
)
echo "[DressUp Optimizer] Re-compressed $NEW_PATCHED extracted GLB textures -> ETC2 (${tex_limit}px)"
if [[ "$NEW_PATCHED" -gt 0 ]]; then
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --import
fi

rm -rf "$import_cache/.godot" "$import_cache/assets_extracted"
cp -pR "$source_dir/.godot" "$import_cache/.godot"
cp -pR "$source_dir/assets" "$import_cache/assets_extracted"

echo "[2/5] 独立裁剪工程无头冷启动冒烟测试（0 脚本/资源报错校验）..."
BOOT_LOG="$stage/dressup_boot_smoke.log"
HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --rendering-method gl_compatibility --path "$source_dir" --quit-after 3 > "$BOOT_LOG" 2>&1 || true
if grep -qE "SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|Cannot open file|ERROR:" "$BOOT_LOG"; then
    echo "错误：DressUp 独立工程冷启动冒烟检测到脚本或资源错误！" >&2
    cat "$BOOT_LOG" >&2
    exit 1
fi
echo "[DressUp Boot Smoke] 独立儿童换装工程 gl_compatibility 无头冷启 0 报错通过！"

echo "[3/5] 导出 arm64-v8a 儿童换装独立 APK (${build_mode})..."
EXP_LOG="$stage/dressup_export.log"
if [[ "$build_mode" == "debug" ]]; then
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --export-debug "Android-DressUp" "$raw_apk" > "$EXP_LOG" 2>&1
else
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --export-release "Android-DressUp" "$raw_apk" > "$EXP_LOG" 2>&1
fi
if grep -qE "SCRIPT ERROR:|Parse Error:|Compile Error:" "$EXP_LOG"; then
    echo "错误：Godot 导出阶段出现脚本编译错误！" >&2
    cat "$EXP_LOG" >&2
    exit 1
fi
if [[ ! -f "$raw_apk" ]]; then
    echo "错误：Godot 导出未生成 $raw_apk" >&2
    cat "$EXP_LOG" >&2
    exit 1
fi

echo "[4/5] 清理残留 META-INF 签名条目、执行 16KB/4-byte zipalign 与 X.509 v3 正式签名 (v1+v2+v3)..."
clean_apk="$stage/StarlightDressUp-clean.apk"
python3 -B - "$raw_apk" "$clean_apk" <<'PY'
import sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(src, "r") as zin, zipfile.ZipFile(dst, "w") as zout:
    for info in zin.infolist():
        fn = info.filename
        if fn.startswith("META-INF/") and fn.count("/") == 1 and fn.upper().endswith((".MF", ".SF", ".RSA", ".DSA", ".EC")):
            continue
        data = zin.read(fn)
        # Keep native .so libraries uncompressed (ZIP_STORED) for true Android 15/16 16KB mmap alignment!
        ctype = zipfile.ZIP_STORED if fn.endswith(".so") else info.compress_type
        zi = zipfile.ZipInfo(fn, date_time=info.date_time)
        zi.compress_type = ctype
        zi.external_attr = info.external_attr
        zout.writestr(zi, data, compress_type=ctype)
PY
"$zipalign" -f -P 16 4 "$clean_apk" "$aligned_apk"
rm -f "${final_apk}.idsig"
"$apksigner" sign \
    --ks "$keystore" \
    --ks-key-alias "$ks_alias" \
    --ks-pass "pass:$ks_pass" \
    --key-pass "pass:$key_pass" \
    --v1-signing-enabled true \
    --v2-signing-enabled true \
    --v3-signing-enabled true \
    --v4-signing-enabled false \
    --v1-signer-name SKYWAKE \
    --out "$final_apk" \
    "$aligned_apk"

echo "[5/5] 校验 APK 正式签名 (v1+v2+v3)、16KB 对齐与独立包内容..."
"$zipalign" -c -P 16 4 "$final_apk"
VERIFY_OUT=$("$apksigner" verify --verbose --min-sdk-version 21 --print-certs "$final_apk" 2>&1)
printf '%s\n' "$VERIFY_OUT" | grep -v "^WARNING:" || true
grep -q "Verified using v1 scheme (JAR signing): true" <<< "$VERIFY_OUT"
grep -q "Verified using v2 scheme (APK Signature Scheme v2): true" <<< "$VERIFY_OUT"
grep -q "Verified using v3 scheme (APK Signature Scheme v3): true" <<< "$VERIFY_OUT"
if grep -q "CN=Android Debug" <<< "$VERIFY_OUT"; then
    echo "错误：正式版 APK 不允许使用 Android Debug 测试证书！" >&2
    exit 1
fi
apk_list=$(unzip -l "$final_apk")
for req in \
    "lib/arm64-v8a/libgodot_android.so" \
    "assets/project.binary" \
    "assets/games/dress_up/dress_up.tscn" \
    "assets/games/dress_up/dress_up_main.gdc" \
    "assets/games/dress_up/dress_up_input.gdc" \
    "assets/games/dress_up/dress_up_play_controller.gdc" \
    "assets/games/dress_up/dress_up_rhythm.gdc" \
    "assets/games/dress_up/dress_up_audio.gdc" \
    "assets/games/dress_up/dress_up_avatar.gdc" \
    "assets/data/dress_up/wardrobe_catalog.json" \
    "assets/assets/dress_up/audio/bgm_lobby.wav.import" \
    "assets/assets/dress_up/audio/song_starlight.wav.import" \
    "assets/assets/dress_up/chars/dressup_muyu.glb"; do
    if ! grep -q "$req" <<< "$apk_list"; then
        echo "错误：DressUp APK 缺少必需资源: $req" >&2
        exit 1
    fi
done
if grep -qE "assets/games/(cs_defusal|skywake|battle_royale)/" <<< "$apk_list"; then
    echo "错误：DressUp 独立 APK 意外混入了原游戏模式脚本！" >&2
    exit 1
fi

(cd "$out_dir" && shasum -a 256 "$apk_name" > "${apk_name%.apk}.sha256")
size_h=$(ls -lh "$final_apk" | awk '{print $5}')
echo ""
echo "儿童换装游戏安卓 APK 打包、签名与包体校验全部通过！"
echo "  APK 路径: $final_apk ($size_h)"
echo "  SHA256:   $out_dir/${apk_name%.apk}.sha256"
echo "  真机安装: adb install -r \"$final_apk\""
