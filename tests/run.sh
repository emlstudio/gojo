#!/bin/sh
# Runs every test suite. Run it through `pixi run test`, which builds first.
# `sh tests/run.sh prepare` only sets up build/projects, for running one test by hand.
set -e
[ "$(uname)" = Darwin ] && ending=dylib || ending=so

# take_turn <command>: runs it, but no more than $JOBS at once, for a computer with little memory
take_turn() {
    while :; do
        turn=1
        while [ $turn -le "${JOBS:-99}" ]; do
            mkdir "build/turns/$turn" 2> /dev/null && break 2
            turn=$((turn + 1))
        done
        sleep 0.1
    done
    result=0
    "$@" || result=$?
    rmdir "build/turns/$turn"
    return $result
}

# compile <project> [breakpoints]: builds a project's scripts, as the editor does on save
compile() { take_turn build/gojo_build "$1" "$CONDA_PREFIX/bin/mojo" build/addon/mojo/godot build/gojo_describe $2; }

# project <name>: a copy of tests/project for one test, so tests can run side by side
project() {
    mkdir -p "build/projects/$1"
    cp -R tests/project/. "build/projects/$1/"
    mkdir -p "build/projects/$1/addons"
    cp -R build/addon "build/projects/$1/addons/gojo"
    mkdir -p "build/projects/$1/.godot/gojo/build"
    echo "res://addons/gojo/gojo.gdextension" > "build/projects/$1/.godot/extension_list.cfg"
}

# play <folder> <name>: a copy of a game in this repository, with its test
play() {
    mkdir -p "build/projects/$2/addons" "build/projects/$2/tests" "build/projects/$2/.godot"
    (cd "$1" && tar cf - --exclude ./addons --exclude ./.godot .) | tar xf - -C "build/projects/$2"
    # Its own name, because user:// goes by that: a test must not touch what someone's own game has saved.
    sed 's|^config/name=.*|config/name="Gojo test of '"$2"'"|' "$1/project.godot" > "build/projects/$2/project.godot"
    cp -R build/addon "build/projects/$2/addons/gojo"
    cp "tests/$2.gd" "build/projects/$2/tests/"
    echo "res://addons/gojo/gojo.gdextension" > "build/projects/$2/.godot/extension_list.cfg"
}

# install <fixture> <number>: makes a fixture's library the reload project's build <number>.
# The helper loads the final file, as in a real build: macOS checks a new library for
# about 100 ms the first time it is loaded, and that must not happen in the game.
install() {
    to="build/projects/reload/.godot/gojo/build/game_$2"
    cp "build/fixtures/$1/.godot/gojo/build/game_1.$ending" "$to.$ending"
    build/gojo_describe "$to.$ending" "$to.json" > /dev/null
}

# Independent pieces run side by side; `finish` waits for them and fails if any failed.
pids=""
others=""
finish() {
    failed=0
    for pid in $pids; do wait "$pid" || failed=1; done
    pids=""
    return $failed
}

rm -rf build/fixtures build/projects build/turns
mkdir -p build/fixtures build/turns
project attach
project reload
project build
project api
project spawn
project threads
project callbacks
project signals
project objects
project together
project values
project fields
play tests/pong pong
cp tests/fixtures/spawn/scripts/*.mojo build/projects/spawn/scripts/
cp tests/fixtures/callbacks/scripts/*.mojo build/projects/callbacks/scripts/
printf '\n[autoload]\n\nKeeper="*res://scripts/keeper.mojo"\n' >> build/projects/callbacks/project.godot
cp -R tests/fixtures/signals/. build/projects/signals/
cp -R tests/fixtures/objects/. build/projects/objects/
cp tests/fixtures/together/scripts/*.mojo build/projects/together/scripts/
cp tests/fixtures/fields/scripts/*.mojo build/projects/fields/scripts/
cp tests/fixtures/values/scripts/*.mojo build/projects/values/scripts/
cp tests/fixtures/api/scripts/*.mojo build/projects/api/scripts/
project editor
rm -rf build/projects/editor/.godot/gojo
cp -R tests/fixtures/editor_driver/addons/editor_driver build/projects/editor/addons/
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/editor_driver/plugin.cfg")\n' >> build/projects/editor/project.godot
project stale
cp -R tests/fixtures/stale/. build/projects/stale/
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/stale_driver/plugin.cfg")\n' >> build/projects/stale/project.godot
project tools
cp -R tests/fixtures/tools/. build/projects/tools/
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/tools_driver/plugin.cfg")\n' >> build/projects/tools/project.godot
printf '\n[autoload]\n\nPlain="*res://scripts/plain.mojo"\n' >> build/projects/tools/project.godot
project debug
cp -R tests/fixtures/debug/. build/projects/debug/
project breakpoints
cp -R tests/fixtures/debug/scripts tests/fixtures/breakpoints/. build/projects/breakpoints/
# The game that the editor starts must not open a window. Either of these is enough for that.
printf '\n[display]\n\ndisplay_server/driver="headless"\ndisplay_server/driver.macos="headless"\ndisplay_server/driver.linuxbsd="headless"\n\n[editor]\n\nrun/main_run_args="--headless"\n' >> build/projects/breakpoints/project.godot
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/breakpoints_driver/plugin.cfg")\n' >> build/projects/breakpoints/project.godot
project net
cp -R tests/fixtures/net/. build/projects/net/
project vectors
cp -R tests/fixtures/vectors/. build/projects/vectors/
project resources
cp -R tests/fixtures/resources/. build/projects/resources/
project maths
cp -R tests/fixtures/maths/. build/projects/maths/
project parts
cp -R tests/fixtures/parts/. build/projects/parts/
project mistakes
cp -R tests/fixtures/mistakes/. build/projects/mistakes/
project options
cp -R tests/fixtures/options/. build/projects/options/
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/options_driver/plugin.cfg")\n' >> build/projects/options/project.godot
mkdir -p build/projects/crash
cp -R tests/fixtures/crash/. build/projects/crash/
compile build/projects/tools & pids="$pids $!"
compile build/projects/stale & pids="$pids $!"
compile build/projects/mistakes & pids="$pids $!"
compile build/projects/parts & pids="$pids $!"
compile build/projects/vectors & pids="$pids $!"
compile build/projects/resources & pids="$pids $!"
compile build/projects/maths & pids="$pids $!"
compile build/projects/net & pids="$pids $!"
compile build/projects/debug breakpoints & pids="$pids $!"
compile build/projects/options & pids="$pids $!"
compile build/projects/threads & pids="$pids $!"
compile build/projects/attach & pids="$pids $!"
compile build/projects/callbacks & pids="$pids $!"
compile build/projects/signals & pids="$pids $!"
compile build/projects/objects & pids="$pids $!"
compile build/projects/together & pids="$pids $!"
compile build/projects/pong & pids="$pids $!"
compile build/projects/fields & pids="$pids $!"
compile build/projects/values & pids="$pids $!"
compile build/projects/api & pids="$pids $!"
for name in player_v1 player_v2 reload/a reload/b reload/renamed reload/gone; do
    cp -R "tests/fixtures/$name" build/fixtures/
    compile "build/fixtures/$(basename $name)" & pids="$pids $!"
done
finish

cp build/fixtures/a/scripts/*.mojo build/projects/reload/scripts/
install a 1; install b 2; install renamed 3; install gone 4
reload=build/projects/reload/.godot/gojo/build
cp $reload/game_1.json $reload/game_5.json
head -c 4096 /dev/urandom > $reload/game_5.$ending
printf 1 > $reload/current

# The stale project's script gains fields that its build doesn't have.
printf '    var label: Label\n    var labels: List[Label]\n    var power: Int\n    var words: List[String]\n' >> build/projects/stale/scripts/keeper.mojo
cp -R build/projects/attach build/projects/slice
cp tests/fixtures/broken/scripts/painter.mojo build/projects/stale/scripts/
cp -R build/projects/stale build/projects/broken
cp tests/fixtures/broken/scripts/*.mojo build/projects/broken/scripts/
touch build/projects/broken/broken
cp -R build/projects/tools build/projects/crashed
rm -rf build/projects/slice/.godot/gojo

[ "$1" = prepare ] && exit 0
godot_test() { name=$1; shift; take_turn python3 tests/godot/run.py 60 "build/projects/$name" "$@" --script "res://tests/$name.gd"; }
godot_test reload & long="$!"  # these are long, but mostly waiting
godot_test objects & long="$long $!"
take_turn python3 tests/godot/tools.py build/projects/tools build/projects/crashed & long="$long $!"
godot_test fields & long="$long $!"
take_turn python3 tests/godot/debug.py build/projects/debug & long="$long $!"
take_turn python3 tests/godot/net.py build/projects/net & long="$long $!"
take_turn python3 tests/godot/run.py 60 build/projects/breakpoints --editor & long="$long $!"
take_turn build/core_tests -ns & pids="$pids $!"
take_turn sh tests/tools.sh & pids="$pids $!"
take_turn python3 tests/tools/test_gen_api.py & pids="$pids $!"
for name in attach api build spawn threads callbacks signals together values mistakes parts vectors maths resources; do
    godot_test $name & pids="$pids $!"
done
godot_test pong --fixed-fps 60 & pids="$pids $!"
take_turn python3 tests/godot/run.py 60 build/projects/editor --editor & pids="$pids $!"
take_turn python3 tests/godot/run.py 60 build/projects/stale --editor & pids="$pids $!"
take_turn python3 tests/godot/run.py 60 build/projects/broken --editor & pids="$pids $!"
take_turn python3 tests/godot/run.py 60 build/projects/options --editor & pids="$pids $!"
finish || others=failed
# This one measures time, so it waits for the tests that compile.
take_turn python3 tests/godot/slice.py build/projects/slice & pids="$long $!"
finish && [ -z "$others" ]
