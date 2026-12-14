#!/bin/zsh
set -eu
cd -- "${0:A:h}"
for engine in /Applications/Godot.app/Contents/MacOS/Godot /opt/homebrew/bin/godot /usr/local/bin/godot; do
  if [[ -x "$engine" ]]; then exec "$engine" --path "$PWD" "$@"; fi
done
exec godot --path "$PWD" "$@"
