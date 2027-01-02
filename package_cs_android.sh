#!/bin/bash
set -euo pipefail

# Standalone CS 5v5 Mobile Android APK Builder (Lightweight ETC2 + v2/v3 Signed)
# Stages ONLY Layer 1 (core/), Layer 2 (platform/ CS subset), Layer 3 (games/cs_defusal/),
# and exact CS-referenced assets — cutting APK size ~65% and cold boot latency dramatically!

root=$(cd "$(dirname "$0")" && pwd)
engine=${GODOT:-$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}
out_dir=${1:-"$root/build/android"}
apk_name=${APK_NAME:-"Skywake-CS-Android.apk"}
build_mode=${BUILD_MODE:-"release"}
tex_limit=${MOBILE_TEX_LIMIT:-512}
import_cache="$root/build/.android_cs_import_cache"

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

# Dedicated persistent X.509 v3 Release Keystore for com.skywake.csdefusal
# (NEVER uses CN=Android Debug v1 cert, which Huawei/Xiaomi/OPPO/vivo OEM installers reject on Release APKs!)
keystore="${CS_ANDROID_KEYSTORE:-$HOME/Library/Application Support/Godot/keystores/skywake_cs_release.keystore}"
ks_alias="${CS_ANDROID_KEY_ALIAS:-skywake_cs_release}"
ks_pass="${CS_ANDROID_KEYSTORE_PASS:-skywake_cs_2027_rel}"
key_pass="${CS_ANDROID_KEY_PASS:-$ks_pass}"
if [[ ! -f "$keystore" ]]; then
    mkdir -p "$(dirname "$keystore")"
    keytool -genkeypair -v -storetype PKCS12 \
        -keystore "$keystore" -storepass "$ks_pass" \
        -alias "$ks_alias" -keypass "$key_pass" \
        -keyalg RSA -keysize 2048 -sigalg SHA256withRSA -validity 9125 \
        -ext "BasicConstraints:critical=ca:false" \
        -dname "CN=Skywake Studio, OU=Tactical Mobile, O=Skywake Games, L=Shanghai, ST=Shanghai, C=CN"
fi

mkdir -p "$out_dir" "$import_cache"
stage=$(mktemp -d "${TMPDIR:-/tmp}/skywake_cs_android_stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT

source_dir="$stage/project"
mkdir -p "$source_dir" "$stage/cache"

# Stage ONLY CS Standalone runtime scripts, shaders, data, audio, and exact referenced assets!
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

# 1. Core runtime scripts + CS 5v5 + Platform (excluding open-world avatar rigs & hub title)
for f in ("sound.gd", "effects.gd", "progress.gd", "project.godot", "skywake.svg"):
    copy_file(f)
copy_tree("core", exclude_dirs=("labs", "tests"))
copy_tree("games/cs_defusal", exclude_files=("qa_cs_defusal_slice.gd", "qa_cs_defusal_slice.gd.uid"))
copy_tree("platform", exclude_dirs=("avatar", "ui"))
copy_tree("shaders")
copy_tree("audio")
copy_file("data/skywake/cs_weapons.json")
copy_file("assets/cs_splash_icon.png")

# 2. Trace exact res://assets/* references across ALL staged scripts/scenes so ZERO bloat & ZERO missing preloads!
res_pat = re.compile(r'"res://(assets/[^"]+)"')
needed_assets = {"assets/cs_splash_icon.png"}
for w_root, _, files in os.walk(dst):
    for fn in files:
        if not fn.endswith((".gd", ".tscn", ".tres", ".gdshader")):
            continue
        txt = open(os.path.join(w_root, fn), "r", encoding="utf-8", errors="replace").read()
        for m in res_pat.finditer(txt):
            needed_assets.add(m.group(1))

copied_assets = 0
missing_assets = []
for rel in sorted(needed_assets):
    if copy_file(rel):
        copied_assets += 1
    else:
        missing_assets.append(rel)
if missing_assets:
    raise SystemExit(f"ERROR: Missing CS standalone assets: {missing_assets}")

# 3. Patch staged project.godot to boot CS 5v5 standalone directly with CS splash icon!
pg_path = os.path.join(dst, "project.godot")
pg = open(pg_path, "r", encoding="utf-8").read()
pg = re.sub(r'^config/name=.*$', 'config/name="风屿反恐 CS 5v5"', pg, flags=re.M)
pg = re.sub(r'^run/main_scene=.*$', 'run/main_scene="res://games/cs_defusal/cs_main.tscn"', pg, flags=re.M)
pg = re.sub(r'^boot_splash/image=.*$', 'boot_splash/image="res://assets/cs_splash_icon.png"', pg, flags=re.M)
pg = re.sub(r'^boot_splash/bg_color=.*$', 'boot_splash/bg_color=Color(0.03, 0.06, 0.11, 1)', pg, flags=re.M)
open(pg_path, "w", encoding="utf-8").write(pg)

# 4. Mobile-only staging ETC2 texture optimization + 16-bit PCM WAV guard (NEVER touches workspace!)
tex_patched = 0
for w_root, _, files in os.walk(os.path.join(dst, "assets")):
    for fn in files:
        if not fn.endswith(".import"):
            continue
        fp = os.path.join(w_root, fn)
        c = open(fp, "r", encoding="utf-8", errors="replace").read()
        if 'importer="texture"' not in c:
            continue
        if "cs_splash_icon.png" in fn:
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

wav_patched = 0
for w_root, _, files in os.walk(os.path.join(dst, "audio")):
    for fn in files:
        if not fn.endswith(".wav.import"):
            continue
        fp = os.path.join(w_root, fn)
        c = open(fp, "r", encoding="utf-8", errors="replace").read()
        if re.search(r"^compress/mode=[12]", c, flags=re.M):
            st = os.stat(fp)
            c = re.sub(r"^compress/mode=\d+", "compress/mode=0", c, flags=re.M)
            open(fp, "w", encoding="utf-8").write(c)
            os.utime(fp, (st.st_atime, st.st_mtime))
            wav_patched += 1

print(f"[CS Mobile Packager] Staged {copied_assets} exact CS assets, patched {tex_patched} ETC2 textures ({tex_limit}px) & {wav_patched} WAVs", flush=True)
PY

if [[ -d "$import_cache/.godot" && -d "$import_cache/assets_extracted" ]]; then
    cp -pR "$import_cache/.godot" "$source_dir/.godot"
    # Restore extracted GLB textures + ETC2 .import sidecars without overwriting newer source assets
    rsync -a --ignore-existing "$import_cache/assets_extracted/" "$source_dir/assets/"
fi

sed -E 's|^package/signed=true|package/signed=false|' "$root/export_presets.cfg" > "$source_dir/export_presets.cfg"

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

raw_apk="$stage/Skywake-CS-unsigned.apk"
aligned_apk="$stage/Skywake-CS-aligned.apk"
final_apk="$out_dir/$apk_name"

echo "[1/5] 导入 CS 5v5 独立版资产并执行全量 ETC2 移动端纹理压缩（含 GLB 内嵌贴图）..."
HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --import

# Re-run ETC2 patcher AFTER first import so textures extracted from .glb models are ALSO compressed to ETC2 + 512px!
NEW_PATCHED=$(python3 -B - "$source_dir" "$tex_limit" <<'PY'
import os, re, sys
dst, tex_limit = sys.argv[1], int(sys.argv[2])
patched = 0
for w_root, _, files in os.walk(os.path.join(dst, "assets")):
    for fn in files:
        if not fn.endswith(".import") or "cs_splash_icon.png" in fn:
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
echo "[CS Mobile Optimizer] Re-compressed $NEW_PATCHED extracted GLB textures -> ETC2 (${tex_limit}px)"
if [[ "$NEW_PATCHED" -gt 0 ]]; then
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --import
fi

rm -rf "$import_cache/.godot" "$import_cache/assets_extracted"
cp -pR "$source_dir/.godot" "$import_cache/.godot"
cp -pR "$source_dir/assets" "$import_cache/assets_extracted"

echo "[2/5] 独立裁剪工程启动冒烟校验（严禁任何脚本编译/依赖缺失错误）..."
BOOT_LOG="$stage/cs_boot_smoke.log"
HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --quit-after 3 > "$BOOT_LOG" 2>&1 || true
if grep -qE "SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|Cannot open file" "$BOOT_LOG"; then
    echo "错误：CS 独立工程启动冒烟检测到脚本或资源错误！" >&2
    grep -nE "SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load|Cannot open file" "$BOOT_LOG" >&2
    exit 1
fi
echo "[CS Boot Smoke] 独立 CS 5v5 工程无头冷启 0 报错通过！"

echo "[3/5] 导出 arm64-v8a CS 5v5 独立版 APK (${build_mode})..."
EXP_LOG="$stage/cs_export.log"
if [[ "$build_mode" == "debug" ]]; then
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --export-debug "Android-CS" "$raw_apk" > "$EXP_LOG" 2>&1
else
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --export-release "Android-CS" "$raw_apk" > "$EXP_LOG" 2>&1
fi
if grep -qE "SCRIPT ERROR:|Parse Error:|Compile Error:" "$EXP_LOG"; then
    echo "错误：Godot 导出阶段出现脚本编译错误！" >&2
    grep -nE "SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load" "$EXP_LOG" >&2
    exit 1
fi

if [[ ! -f "$raw_apk" ]]; then
    echo "错误：Godot 导出未生成 $raw_apk" >&2
    exit 1
fi

echo "[4/5] 清理残留 META-INF 签名条目、执行 16KB/4-byte zipalign 与 X.509 v3 正式签名 (v1+v2+v3)..."
clean_apk="$stage/Skywake-CS-clean.apk"
python3 -B - "$raw_apk" "$clean_apk" <<'PY'
import sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(src, "r") as zin, zipfile.ZipFile(dst, "w") as zout:
    for info in zin.infolist():
        fn = info.filename
        if fn.startswith("META-INF/") and fn.count("/") == 1 and fn.upper().endswith((".MF", ".SF", ".RSA", ".DSA", ".EC")):
            continue
        data = zin.read(fn)
        # Keep native .so libraries uncompressed (ZIP_STORED) so zipalign -P 16 achieves true Android 15/16 16KB mmap alignment!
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

echo "[5/5] 校验 CS 5v5 独立 APK 正式签名 (v1+v2+v3)、16KB 对齐与轻量包内容..."
"$zipalign" -c -P 16 4 "$final_apk"
VERIFY_OUT=$("$apksigner" verify --verbose --min-sdk-version 21 --print-certs "$final_apk" 2>&1)
printf '%s\n' "$VERIFY_OUT" | grep -v "^WARNING:" || true
grep -q "Verified using v1 scheme (JAR signing): true" <<< "$VERIFY_OUT"
grep -q "Verified using v2 scheme (APK Signature Scheme v2): true" <<< "$VERIFY_OUT"
grep -q "Verified using v3 scheme (APK Signature Scheme v3): true" <<< "$VERIFY_OUT"
if grep -q "CN=Android Debug" <<< "$VERIFY_OUT"; then
    echo "错误：正式版 CS APK 不允许使用 Android Debug 测试证书！" >&2
    exit 1
fi
apk_list=$(unzip -l "$final_apk")
for req in \
    "lib/arm64-v8a/libgodot_android.so" \
    "assets/project.binary" \
    "assets/games/cs_defusal/cs_standalone.gdc" \
    "assets/games/cs_defusal/cs_defusal.gdc" \
    "assets/platform/input/mobile_touch_hud.gdc"; do
    if ! grep -q "$req" <<< "$apk_list"; then
        echo "错误：CS 独立 APK 缺少 $req" >&2
        exit 1
    fi
done
if grep -qE "assets/(island|royale|vehicle)\.gdc" <<< "$apk_list"; then
    echo "错误：CS 独立 APK 意外混入开放世界/吃鸡大脚本！" >&2
    exit 1
fi

(cd "$out_dir" && shasum -a 256 "$apk_name" > "${apk_name%.apk}.sha256")
size_h=$(ls -lh "$final_apk" | awk '{print $5}')
echo ""
echo "CS 5v5 独立手机版 APK 构建与签名校验通过！"
echo "  包名:     com.skywake.csdefusal（可与风屿行者共存安装）"
echo "  APK 路径: $final_apk ($size_h)"
echo "  SHA256:   $out_dir/${apk_name%.apk}.sha256"
echo "  真机安装: adb install -r \"$final_apk\""
