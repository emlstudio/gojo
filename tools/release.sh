#!/bin/sh
# Makes build/gojo.zip from build/addon, with addons/gojo in it: unzip it in a Godot project.
set -e
rm -rf build/release build/gojo.zip
mkdir -p build/release/addons
cp -R build/addon build/release/addons/gojo
cp LICENSE build/release/addons/gojo/
# Without the names of this computer's folders, which are only for debuggers.
for file in build/release/addons/gojo/bin/*; do
    strip -S "$file" 2> /dev/null
    codesign --force --sign - "$file" 2> /dev/null
done
if grep -rlF "$HOME" build/release; then
    echo "these still name a folder of this computer"
    exit 1
fi
(cd build/release && zip -qry ../gojo.zip addons)
ls -lh build/gojo.zip
