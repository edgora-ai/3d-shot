#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd)
engine=${GODOT:-$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}
out_dir=${1:-"$root/build/android"}
apk_name=${APK_NAME:-"Skywake-Android.apk"}
build_mode=${BUILD_MODE:-"release"}
tex_limit=${MOBILE_TEX_LIMIT:-512}
import_cache="$root/build/.android_import_cache"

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

# Dedicated persistent X.509 v3 Release Keystore for com.skywake.windrunner
# (NEVER uses CN=Android Debug v1 cert, which Huawei/Xiaomi/OPPO/vivo OEM installers reject on Release APKs!)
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
stage=$(mktemp -d "${TMPDIR:-/tmp}/skywake_android_stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT

source_dir="$stage/project"
mkdir -p "$source_dir" "$stage/cache"

shopt -s nullglob
cp "$root"/*.gd "$root"/*.gd.uid "$root"/main.tscn "$root"/project.godot "$root"/skywake.svg "$source_dir/"
if [[ -f "$root/skywake.svg.import" ]]; then
    cp "$root/skywake.svg.import" "$source_dir/"
fi
for sub in assets audio core data games platform shaders textures; do
    if [[ -d "$root/$sub" ]]; then
        cp -pR "$root/$sub" "$source_dir/$sub"
    fi
done
rm -rf "$source_dir/assets/dress_up" "$source_dir/data/dress_up" "$source_dir/games/dress_up" "$source_dir/core/labs" "$source_dir/core/qa"
find "$source_dir" -name 'qa_*.gd*' -delete
shopt -u nullglob

# Mobile-only staging texture optimization (NEVER touches workspace .import files!):
# Converts raw lossless desktop PBR textures -> hardware VRAM ETC2 + mobile size cap,
# cutting APK size by ~75-85%, VRAM by ~6x, and eliminating RGB8->RGBA8 CPU boot conversions.
python3 -B - "$source_dir" "$tex_limit" <<'PY'
import os, re, sys

src_dir = sys.argv[1]
tex_limit = int(sys.argv[2])

# Disable S3TC/BPTC in staged project.godot so only Android ETC2/ASTC is generated
pg = os.path.join(src_dir, "project.godot")
with open(pg, "r", encoding="utf-8") as f:
    txt = f.read()
if "import_s3tc_bptc" not in txt:
    txt = txt.replace(
        "textures/vram_compression/import_etc2_astc=true",
        "textures/vram_compression/import_s3tc_bptc=false\ntextures/vram_compression/import_etc2_astc=true",
    )
with open(pg, "w", encoding="utf-8") as f:
    f.write(txt)

patched = 0
for walk_root, _, files in os.walk(os.path.join(src_dir, "assets")):
    for fn in files:
        if not fn.endswith(".import"):
            continue
        if fn == "splash_icon.png.import":
            continue
        fp = os.path.join(walk_root, fn)
        with open(fp, "r", encoding="utf-8", errors="replace") as f:
            c = f.read()
        if 'importer="texture"' not in c:
            continue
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
        st = os.stat(fp)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(c)
        os.utime(fp, (st.st_atime, st.st_mtime))
        patched += 1

wav_patched = 0
for walk_root, _, files in os.walk(os.path.join(src_dir, "audio")):
    for fn in files:
        if not fn.endswith(".wav.import"):
            continue
        fp = os.path.join(walk_root, fn)
        with open(fp, "r", encoding="utf-8", errors="replace") as f:
            c = f.read()
        if re.search(r"^compress/mode=[12]", c, flags=re.M):
            st = os.stat(fp)
            c = re.sub(r"^compress/mode=\d+", "compress/mode=0", c, flags=re.M)
            with open(fp, "w", encoding="utf-8") as f:
                f.write(c)
            os.utime(fp, (st.st_atime, st.st_mtime))
            wav_patched += 1
print(f"[Mobile Optimizer] Patched {patched} textures (-> ETC2 + {tex_limit}px) and {wav_patched} WAVs (-> 16-bit PCM)", flush=True)
PY

# Reuse cached Android ETC2 .godot import directory across rebuilds when available
if [[ -d "$import_cache/.godot" ]]; then
    cp -pR "$import_cache/.godot" "$source_dir/.godot"
fi

# Export unsigned from Godot with an isolated HOME editor_settings pointing to our verified local SDK/JDK,
# then zipalign + sign deterministically with apksigner (v1+v2+v3).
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

raw_apk="$stage/Skywake-unsigned.apk"
aligned_apk="$stage/Skywake-aligned.apk"
final_apk="$out_dir/$apk_name"

echo "[1/4] 导入并压缩安卓 ETC2 资源到临时构建目录..."
HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --import

# Save incremental Android ETC2 import cache for fast subsequent rebuilds
rm -rf "$import_cache/.godot"
cp -pR "$source_dir/.godot" "$import_cache/.godot"

echo "[2/4] 使用 Godot Android 模板导出 arm64-v8a APK (${build_mode})..."
EXP_LOG="$stage/skywake_export.log"
if [[ "$build_mode" == "debug" ]]; then
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --export-debug "Android" "$raw_apk" > "$EXP_LOG" 2>&1
else
    HOME="$stage/home" TMPDIR="$stage/cache" "$engine" --headless --path "$source_dir" --export-release "Android" "$raw_apk" > "$EXP_LOG" 2>&1
fi
if grep -qE "SCRIPT ERROR:|Parse Error:|Compile Error:" "$EXP_LOG"; then
    echo "错误：Godot 导出阶段出现脚本编译错误！" >&2
    grep -nE "SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load" "$EXP_LOG" >&2
    exit 1
fi

if [[ ! -f "$raw_apk" ]]; then
    echo "错误：Godot 导出未生成 $raw_apk" >&2
    tail -n 60 "$EXP_LOG" >&2 || true
    exit 1
fi

echo "[3/4] 清理残留 META-INF 签名条目、执行 16KB/4-byte zipalign 与 X.509 v3 正式签名 (v1+v2+v3)..."
clean_apk="$stage/Skywake-clean.apk"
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

echo "[4/4] 校验 APK 正式签名 (v1+v2+v3)、16KB 对齐与包内容..."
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
if ! grep -q "lib/arm64-v8a/libgodot_android.so" <<< "$apk_list"; then
    echo "错误：APK 缺少 lib/arm64-v8a/libgodot_android.so" >&2
    exit 1
fi
if ! grep -q "assets/project.binary" <<< "$apk_list"; then
    echo "错误：APK 缺少 assets/project.binary" >&2
    exit 1
fi
if ! grep -q "assets/platform/input/mobile_touch_hud.gdc" <<< "$apk_list"; then
    echo "错误：APK 缺少 assets/platform/input/mobile_touch_hud.gdc" >&2
    exit 1
fi
if ! grep -q "assets/platform/ui/game_hub_title.gdc" <<< "$apk_list"; then
    echo "错误：APK 缺少 assets/platform/ui/game_hub_title.gdc" >&2
    exit 1
fi
if ! grep -q "assets/games/cs_defusal/cs_defusal.gdc" <<< "$apk_list"; then
    echo "错误：APK 缺少 assets/games/cs_defusal/cs_defusal.gdc" >&2
    exit 1
fi

(cd "$out_dir" && shasum -a 256 "$apk_name" > "${apk_name%.apk}.sha256")
size_h=$(ls -lh "$final_apk" | awk '{print $5}')
echo ""
echo "安卓 APK 构建与签名校验通过！"
echo "  APK 路径: $final_apk ($size_h)"
echo "  SHA256:   $out_dir/${apk_name%.apk}.sha256"
echo "  真机安装: adb install -r \"$final_apk\""
