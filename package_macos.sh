#!/bin/bash
set -euo pipefail
umask 077
root=$(cd "$(dirname "$0")" && pwd)
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
destination=${1:?请指定一个不存在的绝对输出目录}
template=${2:-}
if [[ "$destination" != /* || -e "$destination" || -L "$destination" ]]; then
    echo "输出目录须为全新的绝对路径，不覆盖已有构建。" >&2
    exit 2
fi
if [[ ! -x "$engine" || ( -n "$template" && ! -f "$template" ) ]]; then
    echo "请检查 GODOT 和 macos.zip 模板路径。" >&2
    exit 2
fi
mkdir "$destination"
source_dir="$destination/project"
image_dir="$destination/install"
mkdir "$source_dir" "$source_dir/shaders" "$image_dir" "$destination/cache"
shopt -s nullglob
cp "$root"/*.gd "$root"/*.gd.uid "$root"/main.tscn "$root"/project.godot "$root"/skywake.svg "$source_dir/"
cp "$root"/shaders/*.gdshader "$root"/shaders/*.gdshader.uid "$source_dir/shaders/"
if [[ -d "$root/assets" ]]; then cp -R "$root/assets" "$source_dir/assets"; fi
if [[ -d "$root/core" ]]; then cp -R "$root/core" "$source_dir/core"; fi
if [[ -d "$root/games" ]]; then cp -R "$root/games" "$source_dir/games"; fi
if [[ -d "$root/data" ]]; then cp -R "$root/data" "$source_dir/data"; fi
shopt -u nullglob
if [[ -n "$template" ]]; then
    cp "$template" "$source_dir/.macos.zip"
    sed -E 's|^(custom_template/[a-z]+)=""|\1="res://.macos.zip"|' "$root/export_presets.cfg" > "$source_dir/export_presets.cfg"
else
    cp "$root/export_presets.cfg" "$source_dir/"
fi
app="$image_dir/风屿行者.app"
TMPDIR="$destination/cache" "$engine" --headless --path "$source_dir" --import
TMPDIR="$destination/cache" "$engine" --headless --path "$source_dir" --export-release macOS "$app"
binary=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")
codesign --verify --deep --strict "$app"
lipo "$app/Contents/MacOS/$binary" -verify_arch arm64 x86_64
(cd "$image_dir" && "$app/Contents/MacOS/$binary" --headless --quit-after 10) > "$destination/smoke.log" 2>&1
if ! grep -q 'Skywake | ready' "$destination/smoke.log" || grep -q 'ERROR:' "$destination/smoke.log"; then
    cat "$destination/smoke.log" >&2
    exit 1
fi
ln -s /Applications "$image_dir/Applications"
hdiutil create -quiet -volname '风屿行者' -srcfolder "$image_dir" -format UDZO "$destination/Skywake.dmg"
hdiutil verify "$destination/Skywake.dmg"
(cd "$destination" && shasum -a 256 Skywake.dmg > Skywake.sha256)
echo "已验证：$destination/Skywake.dmg"
