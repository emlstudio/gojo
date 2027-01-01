#!/bin/sh
# Checks what a build makes for tool scripts. tests/run.sh runs it when the projects have been compiled.
builds=build/projects/tools/.godot/gojo/build
[ "$(uname)" = Darwin ] && ending=dylib || ending=so
[ -f $builds/tools_1.$ending ] && grep -q '"tool": true' $builds/tools_1.json || { echo "FAILED: a tool script gets a library of its own"; exit 1; }
! grep -q Plain $builds/tools_1.json && grep -q Plain $builds/game_1.json && grep -q Grid $builds/game_1.json || { echo "FAILED: with only the tool scripts"; exit 1; }
! ls build/projects/attach/.godot/gojo/build | grep -q tools_ || { echo "FAILED: a project without them has none"; exit 1; }
out="$(build/gojo_build build/projects/crash "$CONDA_PREFIX/bin/mojo" build/addon/mojo/godot build/gojo_describe 2>&1)" && { echo "FAILED: a crash in __init__ fails the build"; exit 1; }
[ "$out" = "scripts/bad.mojo:8:1: error: the script crashed in __init__" ] || { echo "FAILED: naming the script, not: $out"; exit 1; }
! ls build/projects/crash/.godot/gojo/build | grep . || { echo "FAILED: a failed build leaves files behind"; exit 1; }
echo "ok: tool scripts are built apart, and a crash in __init__ names its script"

# Two editors with one project open notice a save at the same moment.
rm -rf build/projects/two && cp -R build/projects/attach build/projects/two
builds=build/projects/two/.godot/gojo/build
for i in 1 2 3; do
    echo "# $i" >> build/projects/two/scripts/player.mojo
    for n in a b; do build/gojo_build build/projects/two "$CONDA_PREFIX/bin/mojo" build/addon/mojo/godot build/gojo_describe > build/projects/two/$n.txt 2>&1 & done
    wait
    numbers="$(cat build/projects/two/a.txt build/projects/two/b.txt | grep -o 'build [0-9]*' | sort -u | wc -l | tr -d ' ')"
    [ "$numbers" = 2 ] && [ -f "$builds/game_$(cat $builds/current).$ending" ] || { cat build/projects/two/?.txt; echo "FAILED: two builds at once get their own numbers"; exit 1; }
done

# A compiler that fails without saying where, for a script that only has a warning.
odd=build/projects/odd
mkdir -p $odd/bin $odd/scripts
printf 'from godot import *\n\nstruct Odd(Script):\n    var node: Node\n\n    def on_hit(mut self, *all: Int):\n        pass\n' > $odd/scripts/odd.mojo
printf '#!/bin/sh\ncase "$*" in *entry.mojo*) echo "ld: no space left"; exit 1;; esac\n' > $odd/bin/mojo
chmod +x $odd/bin/mojo
out="$(build/gojo_build $odd $odd/bin/mojo build/addon/mojo/godot build/gojo_describe 2>&1)"
echo "$out" | grep -q "warning: on_hit" && echo "$out" | grep -q "error: the Mojo compiler failed" && echo "$out" | grep -q "no space left" || { echo "FAILED: a build that fails says why, not only a warning: $out"; exit 1; }
echo "ok: builds side by side, and failures without a place"
