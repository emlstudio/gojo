# Gojo: design

Status: approved by Eric on 2026-12-31.

Items marked **(proposed)** are Claude's calls, not things Eric asked for.

## Why

Eric wants to write game code quickly in a powerful, compiled, safe language with no garbage
collector, and to work in the Godot editor while doing it, much as Godot-Mono works for C#.

## Goals

- Attach a `.mojo` file to a node as its script.
- See and edit its variables in the Inspector.
- Save, and have the change built and running about a second later.
- See build errors in the editor, with file and line.
- Run on stock Godot, with no engine fork.

## First slice

One script on one node:

1. Attach `player.mojo` to a `Sprite2D`.
2. Edit `speed` in the Inspector. The value is saved with the scene.
3. Press Play. `process` moves the node.
4. Change the code and save while the game runs. The new code takes over without a restart.
5. Save a file with a mistake. The error appears in the editor, and the game keeps running the last
   good build.

**Success (proposed):** all five work on this Mac, step 4 takes under 2 seconds from save to new
behaviour, and 100 reloads in a row cause no crash.

## Not in the first slice

Autocomplete in Godot's script editor, breakpoints, exporting a finished game, scripts that run
inside the editor (`@tool`), custom signals, Windows and Linux. Mojo ships a language server and a
debugger, so the first two have a starting point. Before promising game export, check the terms for
redistributing Mojo's runtime library.

## What would make this a failure

- Saving a script can take down the editor.
- Builds slow down enough that people stop saving often.
- Ordinary scripts need pointers or other unsafe code.

## Constraints

- Godot 4.7.2 stable, macOS on Apple Silicon.
- Mojo 1.3.0, pinned, the same version as MojoGame.
- Mojo is compiled ahead of time, so every change needs a build.

## Approaches

| | Trade-off |
|---|---|
| **A. C++ language layer, Mojo scripts and API (picked by Eric)** | Builds on godot-cpp, and the C++ side is little affected by Mojo releases. Some C++ to maintain. |
| B. Everything in Mojo | One language, but needs a Mojo replacement for godot-cpp first, and complicates reloading. |
| C. Mojo classes registered as node types | Least work, but no attached scripts and weaker reloading. |

Forking the engine was ruled out: it would mean rebuilding Godot for every release. Building on
MojoGameDevs/mojot was ruled out: it is a port of Godot's C example on an old Mojo nightly.

## What a script looks like (proposed)

```mojo
from godot import *

struct Player(Script):
    var node: Sprite2D      # the node this script is attached to
    var speed: Float64      # shown in the Inspector
    var _time: Float64      # leading underscore: hidden

    def __init__(out self):
        self.node = Sprite2D()
        self.speed = 5.0
        self._time = 0.0

    def process(mut self, delta: Float64):
        self._time += delta
        self.node.set_position(Vector2(sin(self._time) * self.speed, 0))
```

- One `Script` struct per file.
- The type of `node` says which nodes the script can attach to. The plugin fills it in before `ready`.
- `ready` and `process` have empty defaults, so a script defines only the ones it needs.
- Fields without a leading underscore appear in the Inspector if their type is supported. The first
  slice supports `Bool`, `Int`, `Float64`, `String` and `Vector2`. Mojo's own source has internal
  support for field annotations, so an explicit export marker may be possible later.

## How it works

```
 Godot editor process                     Game process (Play)
 ────────────────────                     ───────────────────
 C++ language layer                       C++ language layer
   on save: runs the build                  loads game library N
   reads the description file               sees library N+1, swaps between frames
   fills in the Inspector                 Your scripts + Godot API (Mojo)
   never loads your code
```

**Parts**

- `plugin/`: C++ on godot-cpp. Registers the language, the script resource and its loader and saver,
  script instances, the build runner, and the reloader.
- `godot/`: the Mojo package that scripts import. Mostly generated from Godot's
  `extension_api.json`, plus the hand-written `Script` trait and object handles.
- `tools/`: the API generator, in Python as in MojoGame, and the description helper.
- `example/`: a small Godot project that shows the first slice and doubles as the test project.

**Build.** All scripts in a project compile into one library, so they can share types. The plugin
writes a small entry file that lists the scripts. Each build gets a new filename, because replacing
a library that is loaded is unsafe. Builds run in the background. Old ones are cleaned up.

**Description file.** After a build, a separate helper process loads the library and writes out each
script's fields, types and defaults. The editor reads only that file. Broken script code can
therefore crash the helper or the game, but not the editor. (`@tool` scripts would later need an
exception to this.)

**Reload.** The game checks for a finished build and swaps between frames:

1. Save each instance's fields that can be converted to a Godot value, hidden ones included.
2. Destroy the instances with the old library's own code, then unload it.
3. Load the new library, create the instances, and restore fields that match by name and type.

Other fields return to their defaults, and `ready` is not called again. If the new library fails to
load, the game goes back to the old one. If a build fails, nothing is swapped.

**Object safety.** Godot owns nodes and can free them at any time. A node handle stores Godot's
instance ID, not a pointer, and looks the node up on each call. If the node is gone, the call logs an
error and returns a default value, and `is_valid()` lets a script check first. Reference-counted
objects are retained when a handle is copied and released when it is destroyed, so there is no
garbage collector. In the first slice, Godot calls are supported only from the main thread.

## What was tested on 2026-12-31

Throwaway tests with Mojo 1.3.0 on this Mac:

- A tiny library builds in about 0.7 s after an edit.
- Reflection lists a struct's field names and types at compile time.
- A trait can supply default `ready` and `process` methods.
- Two versions of a library were swapped 200 times in a small C program. Each gave the right result,
  and the unloads that were checked (the first four) really removed the library.

Not tested: any of this inside Godot, or with background Mojo threads or live objects during a swap.

## Risks, in the order to tackle them

1. **Reloading inside a running Godot game.** Prove it first with a hand-written script, before
   building the generator. If it fails, fall back to restarting the game on save.
2. **Build time with the full Godot API** (1,036 classes, 16,822 methods). Measure early. If it is
   too slow, precompile the API package or generate only the classes a project uses.
3. **Mojo language changes.** Keep the version pinned and upgrade on purpose.

## Testing (proposed)

- Generator: unit tests on a small sample of the API.
- Example project: headless Godot runs that check attaching, Inspector values, movement, freed-node
  handling, a failed build, and 100 reloads.
- Eric checks the editor experience by hand.

## Left to the builder

File layout inside each part, the format of the description file, how the plugin finds the Mojo
toolchain (default: the project's pixi environment), and where build files live inside `.godot/`.
