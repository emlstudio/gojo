#!/bin/sh
# Runs every test suite. Run it through `pixi run test`, which builds first.
set -e
export MODULAR_HOME="$CONDA_PREFIX/share/max"

# library <name> <script.mojo:Struct>...: compiles build/stage/<name>/game into build/fixtures/<name>.dylib
library() {
    name=$1; shift
    find "build/stage/$name/game" -type d -exec touch {}/__init__.mojo \;
    python3 tests/fixtures/make_entry.py "build/stage/$name/entry.mojo" "$@"
    mojo build --emit shared-lib -I . -I "build/stage/$name" "build/stage/$name/entry.mojo" \
        -o "build/fixtures/$name.dylib" -Xlinker -undefined -Xlinker dynamic_lookup
}

# project <name>: a copy of the example project for one test, so tests can run side by side
project() {
    mkdir -p "build/projects/$1/.godot/gojo/build"
    cp -R example/. "build/projects/$1/"
    echo "res://addons/gojo/gojo.gdextension" > "build/projects/$1/.godot/extension_list.cfg"
}

# install <library> <project> <number>: makes a library that project's build <number>.
# The helper loads the final file, as in a real build: macOS checks a new library for
# about 100 ms the first time it is loaded, and that must not happen in the game.
install() {
    cp "build/fixtures/$1.dylib" "build/projects/$2/.godot/gojo/build/game_$3.dylib"
    build/gojo_describe "build/projects/$2/.godot/gojo/build/game_$3.dylib" "build/projects/$2/.godot/gojo/build/game_$3.json"
}

# Independent pieces run side by side; `finish` waits for them and fails if any failed.
pids=""
finish() {
    for pid in $pids; do wait "$pid"; done
    pids=""
}

rm -rf build/stage build/fixtures build/projects
mkdir -p build/stage/example/game build/fixtures
cp -R tests/fixtures/player_v1 tests/fixtures/player_v2 build/stage/
cp -R example/scripts build/stage/example/game/scripts
for name in player_v1 player_v2 example; do
    library $name scripts/player.mojo:Player & pids="$pids $!"
done
for name in a b renamed gone; do
    mkdir -p "build/stage/$name/game"
    cp -R "tests/fixtures/reload/$name" "build/stage/$name/game/scripts"
    others="scripts/enemy.mojo:Enemy scripts/quitter.mojo:Quitter"
    [ $name = gone ] && others=""
    library $name $others scripts/player.mojo:Player & pids="$pids $!"
done
finish

project attach
install example attach 1
printf 1 > build/projects/attach/.godot/gojo/build/current

project reload
cp tests/fixtures/reload/a/*.mojo build/projects/reload/scripts/
install a reload 1; install b reload 2; install renamed reload 3; install gone reload 4
cp build/projects/reload/.godot/gojo/build/game_1.json build/projects/reload/.godot/gojo/build/game_5.json
head -c 4096 /dev/urandom > build/projects/reload/.godot/gojo/build/game_5.dylib
printf 1 > build/projects/reload/.godot/gojo/build/current

[ "$1" = prepare ] && exit 0
build/core_tests & pids="$pids $!"
python3 tests/godot/run.py 30 build/projects/attach --script res://tests/attach.gd & pids="$pids $!"
python3 tests/godot/run.py 60 build/projects/reload --script res://tests/reload.gd & pids="$pids $!"
finish
