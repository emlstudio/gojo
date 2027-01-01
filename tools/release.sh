#!/bin/sh
# Makes build/gojo.zip from build/addon, with addons/gojo in it: unzip it in a Godot project.
# For one zip for every system, first put what the others have in build/addon/bin into build/other_systems.
set -e
rm -rf build/release build/gojo.zip
mkdir -p build/release/addons
cp -R build/addon build/release/addons/gojo
cp LICENSE build/release/addons/gojo/
# Without the names of this computer's folders, which are only for debuggers.
for file in build/release/addons/gojo/bin/*; do
    strip -S "$file" 2> /dev/null
    [ "$(uname)" != Darwin ] || codesign --force --sign - "$file" 2> /dev/null
done
[ ! -d build/other_systems ] || cp build/other_systems/* build/release/addons/gojo/bin/
if grep -rlF "$HOME" build/release; then
    echo "these still name a folder of this computer"
    exit 1
fi
(cd build/release && zip -qry ../gojo.zip addons)
ls -lh build/gojo.zip
