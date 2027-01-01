#!/bin/sh
# Exports tests/pong/ and runs the app where it can't reach Mojo or this repository.
# Slow, so it isn't part of `pixi run test`: run `pixi run sh tests/export.sh` after changing how games
# are exported. It needs Godot's export templates for this system in build/godot_templates/: macos.zip, or
# linux_release and linux_debug with .x86_64 or .arm64 after them.
set -e
case "$(uname -m)" in x86_64) machine=x86_64 other=arm64 other_id=183;; *) machine=arm64 other=x86_64 other_id=62;; esac
if [ "$(uname)" = Darwin ]; then
    mac=1 system=macOS
    GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
    # An exported game is one folder on macOS. These are the places in it of the program, its libraries and the rest.
    GAME=Pong.app PROGRAMS=Contents/MacOS LIBRARIES=Contents/Frameworks LIBRARY=game.dylib RESOURCES=Contents/Resources
    RELEASE="$PWD/build/godot_templates/macos.zip" DEBUG="$PWD/build/godot_templates/macos.zip"
else
    mac="" system=Linux
    GODOT="${GODOT:-godot}"
    GAME=Pong PROGRAMS=. LIBRARIES=. LIBRARY=game.so RESOURCES=.
    RELEASE="$PWD/build/godot_templates/linux_release.$machine" DEBUG="$PWD/build/godot_templates/linux_debug.$machine"
fi
for template in "$RELEASE" "$DEBUG"; do
    [ -f "$template" ] || { echo "put Godot 4.7.2's export template $(basename "$template") in build/godot_templates/"; exit 1; }
done
P=build/export/project
OUT="$(mktemp -d "${TMPDIR:-/tmp}/gojo export.XXXXXX")"
trap 'rm -rf "$OUT"' EXIT

rm -rf build/export
mkdir -p "$P/addons" "$P/.godot"
(cd tests/pong && tar cf - --exclude ./addons --exclude ./.godot .) | tar xf - -C "$P"
cp -R build/addon "$P/addons/gojo"
echo "res://addons/gojo/gojo.gdextension" > "$P/.godot/extension_list.cfg"
sed -i.old 's|^config/name=.*|config/name="Gojo export test"|' "$P/project.godot"
grep -q import_etc2_astc "$P/project.godot" || printf 'textures/vram_compression/import_etc2_astc=true\n' >> "$P/project.godot"
sed -i.old 's|^    def ready(mut self):|&\
        Godot.print("PONG READY")\
        Godot.after(0.1, self.node, "oops")|' "$P/scripts/main.mojo"
# A mistake, which ends this script but not the game.
awk '/^    def ready\(mut self\):/ { print "    def oops(self):\n        var list: List[Int] = [1]\n        Godot.print(list[self.node.get_child_count() + 500])\n" } { print }' "$P/scripts/main.mojo" > "$P/main.txt"
mv "$P/main.txt" "$P/scripts/main.mojo"
rm "$P"/*.old "$P"/scripts/*.old
sed -e "s|@RELEASE@|$RELEASE|" -e "s|@DEBUG@|$DEBUG|" -e "s|@MACHINE@|$machine|" "tests/export_presets.$system.cfg" > "$P/export_presets.cfg"

# run_app <game> <folder>: runs it moved to that folder, on macOS unable to read this repository, Mojo or pixi's cache
run_app() {
    there="$OUT/$2"
    mkdir -p "$there"
    cp -R "$1" "$there/$GAME"
    bin="$(ls "$there/$GAME/$PROGRAMS/"* | grep -v '\.so$' | grep "/Pong$\|/MacOS/" | head -1)"
    if [ "$mac" ]; then
        printf '(version 1)(allow default)(deny file-read* (subpath "%s") (subpath "%s"))' "$(dirname "$PWD")" "$HOME/Library/Caches/rattler" > "$there/deny.sb"
        ! sandbox-exec -f "$there/deny.sb" cat "$PWD/README.md" > /dev/null 2>&1 || { echo "FAILED: the sandbox lets the app read this repository"; return 1; }
        (cd / && exec sandbox-exec -f "$there/deny.sb" "$bin" --headless --quit-after 300) > "$there/run.txt" 2>&1 &
    else
        (cd / && exec "$bin" --headless --quit-after 300) > "$there/run.txt" 2>&1 &
    fi
    app=$!
    # Everything it loaded, apart from the system's own files. It takes a moment to start.
    loaded_files() {
        if [ "$mac" ]; then lsof -a -p $app -d txt -Fn | sed -n 's/^n//p' | grep -vE '^/(usr/|System/|Library/Apple/|private/var/db/|private/var/folders/[^/]+/[^/]+/0/com\.apple\.LaunchServices)' > "$there/loaded.txt"
        else sed -n 's|^[^/]*/|/|p' /proc/$app/maps | sort -u | grep -vE '^/(usr/|lib|var/cache/fontconfig/|dev/|memfd:|proc/|SYSV)' > "$there/loaded.txt"; fi
    }
    tries=0
    while [ $tries -lt 100 ] && kill -0 $app 2> /dev/null; do
        loaded_files
        grep -q "/$LIBRARY" "$there/loaded.txt" && break
        tries=$((tries + 1))
        sleep 0.1
    done
    sleep 0.5  # and look again, for what comes after the scripts
    kill -0 $app 2> /dev/null && loaded_files
    wait $app || { cat "$there/run.txt"; echo "FAILED: the app stopped with an error"; return 1; }
    grep -q "PONG READY" "$there/run.txt" || { cat "$there/run.txt"; echo "FAILED: its scripts didn't run"; return 1; }
    grep -q "/$LIBRARY" "$there/loaded.txt" || { cat "$there/loaded.txt"; echo "FAILED: couldn't see what it loaded"; return 1; }
    ! grep -v "/$2/$GAME/" "$there/loaded.txt" || { echo "FAILED: it loaded files from outside the app"; return 1; }
    grep -qE "^ERROR: res://scripts/main.mojo:[0-9]+: index 50[0-9] is out of bounds" "$there/run.txt" || { cat "$there/run.txt"; echo "FAILED: it doesn't say where the mistake is"; return 1; }
    ! grep -E "^(SCRIPT |USER )?ERROR" "$there/run.txt" | grep -vE "is out of bounds|(still in use|were leaked) at exit" || { echo "FAILED: it logged errors"; return 1; }
}

# export_to <project> <release|debug> <game>: exports without a window, logging beside the game
export_to() {
    target="$PWD/$3"
    [ "$mac" ] || { mkdir -p "$target"; target="$target/Pong"; }
    "$GODOT" --headless --path "$1" "--export-$2" "$system" "$target" > "$3.txt" 2>&1
}

# check_app <release|debug>: what an export has to be
check_app() {
    app="build/export/$1/$GAME"
    ! grep -E "ERROR|WARNING" "$app.txt" || { echo "FAILED: the $1 export logged problems"; return 1; }
    run_app "$app" "moved $1" || return 1
    app="build/export/$1/$GAME"
    if [ "$mac" ]; then
        codesign --verify --deep --strict "$app" || { echo "FAILED: the $1 app's signature"; return 1; }
        for file in "$app/$LIBRARIES/"*; do
            needs="$(otool -l "$file" | sed -n 's/^ *minos //p' | head -1)"
            [ "${needs%%.*}" -le 13 ] || { echo "FAILED: $file needs macOS $needs"; return 1; }
        done
    else
        # Where Mojo is on this computer says who made the game.
        ! grep -aqF "$CONDA_PREFIX" "$app/$LIBRARY" || { echo "FAILED: $LIBRARY names a folder of this computer"; return 1; }
    fi
    for file in GOJO_LICENSE.txt MAX_LICENSE.txt Third-Party-Notices.txt; do
        cmp "plugin/licenses/$file" "$app/$RESOURCES/licenses/$file" || { echo "FAILED: $file is missing"; return 1; }
    done
    # `POINTS_TO_WIN` is only in the source, `on_scored` is also in the description.
    ! grep -aq "POINTS_TO_WIN" "$app/$RESOURCES/"*.pck || { echo "FAILED: the source code is in the game"; return 1; }
    ! grep -aq "gojo_host_box_list" "$app/$RESOURCES/"*.pck || { echo "FAILED: Gojo's own Mojo files are in the game"; return 1; }
    grep -aq "on_scored" "$app/$RESOURCES/"*.pck || { echo "FAILED: the description is missing"; return 1; }
    echo "ok: the $1 export runs"
}

# refuses <name> <text>: exports the project build/export/<name>, which has to fail with that error, once
refuses() {
    app="build/export/$1.app"
    ! export_to "build/export/$1" release "$app" || { echo "FAILED: $1 was exported"; return 1; }
    [ "$(grep -cF "$2" "$app.txt")" = 1 ] || { cat "$app.txt"; echo "FAILED: $1 should log once: $2"; return 1; }
    echo "ok: $1 is refused"
}

for name in broken other plain; do cp -R "$P" "build/export/$name"; done
printf '\ndef unused():\n    nope()\n' >> build/export/broken/scripts/ball.mojo
# The template only has to look like a Linux program: the export has to fail before it matters.
python3 -c 'import struct, sys; sys.stdout.buffer.write(b"\x7fELF\x02\x01\x01" + bytes(9) + struct.pack("<HH", 2, int(sys.argv[1])) + bytes(100))' $other_id > build/export/other_template
template="$PWD/build/export/other_template"
sed -e "s|@RELEASE@|$template|" -e "s|@DEBUG@|$template|" -e "s|@MACHINE@|$other|" tests/export_presets.Linux.cfg > build/export/other/export_presets.cfg
if [ "$mac" ]; then
    sed -i.old 's/^name="Linux"/name="macOS"/' build/export/other/export_presets.cfg  # the name that export_to uses
    cp -R "$P" build/export/intel
    sed -i.old 's/architecture="universal"/architecture="x86_64"/' build/export/intel/export_presets.cfg
fi
# A project without Mojo scripts exports as usual.
rm -r build/export/plain/scripts build/export/plain/*.tscn
sed -i.old '/^run\/main_scene/d' build/export/plain/project.godot

# Godot signs in one shared temporary folder, so exports take turns. Only the finished games run at once.
pids=""
failed=0
for kind in release debug; do
    mkdir -p build/export/$kind
    if export_to "$P" $kind "build/export/$kind/$GAME"; then
        check_app $kind & pids="$pids $!"
    else
        cat "build/export/$kind/$GAME.txt"; echo "FAILED: the $kind export"; failed=1
    fi
done
refuses broken "The scripts don't build, so the game can't be exported" || failed=1
[ -z "$mac" ] || refuses intel "Gojo can only export for Apple Silicon: set Architecture to universal" || failed=1
refuses other "Gojo can only export for the kind of computer that the editor runs on" || failed=1
mkdir -p build/export/out
plain=build/export/out/plain.app
if export_to build/export/plain release $plain && [ ! -e "$plain/$LIBRARIES/$LIBRARY" ]; then
    echo "ok: a project without Mojo scripts is left alone"
else
    cat $plain.txt; echo "FAILED: a project without Mojo scripts"; failed=1
fi
for pid in $pids; do wait $pid || failed=1; done
exit $failed
