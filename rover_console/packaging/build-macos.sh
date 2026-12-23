#!/bin/bash
# Build a standalone Apple Silicon zip. Run from the activated packaging environment.
set -euo pipefail
cd "$(dirname "$0")/.."
src="$PWD"
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
mkdir -p build dist
stage="$(mktemp -d "$src/build/.stage.XXXXXX")"
app="$stage/Rover Console.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
export PYINSTALLER_CONFIG_DIR="$src/build/pyinstaller-cache"
python -m PyInstaller --onefile --target-arch arm64 --noconfirm --name RoverUSB \
  --specpath "$src/build/spec" --workpath "$src/build/pyinstaller" \
  --distpath "$app/MacOS" "$src/project/usb_bridge.py"
cp packaging/Info.plist "$app/"
cp packaging/Rover.icns "$app/Resources/"
lipo "$engine" -thin arm64 -output "$app/MacOS/RoverConsole"
chmod +x "$app/MacOS/RoverConsole"
"$engine" --headless --path "$src/project" --editor --import
"$engine" --headless --path "$src/project" --export-pack 'Rover macOS' "$app/Resources/RoverConsole.pck"
"$engine" --headless --path "$src/project" --script "$src/packaging/licenses.gd" -- "$app/Resources/Godot notices.txt"
cp packaging/pyserial-LICENSE.txt "$app/Resources/"
cp "$(python -c 'import sysconfig; print(sysconfig.get_path("stdlib"))')/LICENSE.txt" "$app/Resources/Python-LICENSE.txt"
cp "$(python -c 'from importlib.metadata import distribution; d=distribution("pyinstaller"); print(next(p.locate() for p in d.files if p.name=="COPYING.txt"))')" "$app/Resources/PyInstaller-COPYING.txt"
codesign --force --sign - "$app/MacOS/RoverUSB"
codesign --force --sign - "$stage/Rover Console.app"
codesign --verify --deep --strict "$stage/Rover Console.app"
"$app/MacOS/RoverConsole" --headless --quit-after 1800 --script "$src/tests/verify.gd" > "$stage/check.log" 2>&1
grep ROVER_V2_VERIFIED "$stage/check.log"
if grep -q 'SCRIPT ERROR' "$stage/check.log"; then
    cat "$stage/check.log"
    exit 1
fi
file=Rover-Console-2.0.0-macOS-arm64.zip
(cd "$stage" && zip -q -X -r "$file" "Rover Console.app")
mv "$stage/$file" "$src/dist/$file"
(cd "$src/dist" && shasum -a 256 "$file" > "$file.sha256")
printf 'Built %s\n' "$src/dist/$file"
