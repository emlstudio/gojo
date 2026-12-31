# Gojo

Write Godot scripts in [Mojo](https://mojolang.org): compiled, statically typed, and with no
garbage collector. Attach a `.mojo` file to a node, edit its fields in the Inspector, and press
Play. Save a change while the game runs, and the running game picks it up in under two seconds.

Gojo is a plugin for stock Godot. It is at an early stage: see [Limits](#limits).

## A script

```mojo
from std.math import sin

from godot import *


struct Player(Script):
    var node: Sprite2D      # the node this script is attached to
    var speed: Float64      # shown in the Inspector
    var _time: Float64      # a leading underscore hides a field

    def __init__(out self):
        self.node = Sprite2D()
        self.speed = 5.0
        self._time = 0.0

    def process(mut self, delta: Float64):
        self._time += delta
        self.node.set_position(Vector2(sin(self._time) * self.speed, 0))
```

- One `Script` struct per file. Files without one are ordinary modules.
- The type of `node` says which nodes the script can be attached to.
- `ready` and `process` are optional. Call Godot from them, not from `__init__`, which also runs
  outside the game to find the fields' defaults.
- Fields of type `Bool`, `Int`, `Float64`, `String` and `Vector2` appear in the Inspector.
- Scripts import each other from the package `game`: `from game.scripts.player import Player`.
- File and folder names must be valid Mojo names: `sea_gull.mojo`, not `sea-gull.mojo`.

## The Godot API

`from godot import *` gives you Godot's classes, with the method names from Godot's documentation.

```mojo
var timer = Timer.new()
self.node.add_child(timer)
var kid = self.node.get_child(0).cast[Sprite2D]()   # an Optional
if Input.is_action_pressed("jump"): ...
```

Objects are held by ID, not by address. Calling one that has been freed logs an error and returns a
default value, and `is_valid()` tells you beforehand. Reference-counted objects are released when
the last handle goes away. `free()` on a node takes effect at the end of the frame.

`Basis` gives its axes as `basis.x()`, `basis.y()` and `basis.z()`.

A few names differ from Godot's: methods that clash with Mojo keywords or with a handle's own
methods end in an underscore (`Tween.is_valid_`), and Godot's `Script` class is `GodotScript`.

## What a reload keeps

When a new build is ready, the game swaps it in between two frames. Fields of the types listed above
keep their values, hidden ones included. Everything else goes back to what `__init__` sets, and
`ready` isn't called again. If a build fails, the game keeps running the last good one.

## Setup

You need macOS on Apple Silicon, Godot 4.7.2 (standard build), Xcode's command line tools, and
[pixi](https://pixi.sh).

```sh
git clone --recurse-submodules <this repository> && cd Gojo
pixi run build
```

Then open `example/` in Godot. To use Gojo in another project, copy `example/addons/gojo` into its
`addons` folder and install Mojo there with `pixi`, at the version in `pixi.toml`. If Mojo is
somewhere else, set **Project Settings > Gojo > Toolchain > Mojo Path**.

## Limits

- macOS on Apple Silicon only, and no exporting of finished games yet.
- No breakpoints in Godot's script editor. Autocomplete covers Godot's classes, the script itself and
  the common types of Mojo's library, but not your own other `.mojo` files.
- No signals declared in Mojo, no `@tool` scripts, and only `ready` and `process` are called.
- 1,386 of Godot's 14,863 methods are missing, because they use `Variant`, `Array`, `Dictionary`,
  packed arrays, `Callable` or `Signal`, or take a variable number of arguments.
- Call Godot from the main thread only. Nodes with scripts may be made on other threads; the script
  starts when the node enters the scene.
- Unsafe Mojo code can still crash the game. It can't crash the editor, which never loads scripts.

## Working on Gojo

| | |
|---|---|
| `pixi run build` | builds the plugin and installs it into `example/addons/gojo` |
| `pixi run test` | builds, then runs every test, headless |
| `pixi run bindings` | regenerates the Godot API from `extension_api.json`, and checks that it compiles |
| `pixi run std` | updates what autocomplete knows of Mojo's library; run it after updating Mojo |

- `plugin/abi` is the C interface between the plugin and compiled scripts.
- `plugin/core` builds and loads script libraries, and knows nothing of Godot.
- `plugin/godot` is the Godot side: language, instances, editor.
- `godot` is the Mojo package scripts import. `tools/gen_api.py` writes `godot/generated`.

Times on an Apple Silicon Mac, from saving a script to the new build being ready (median of ten):
1.26 s. Each build compiles only the parts of the API that the project's scripts use. With the whole
API it took 1.88 s.
