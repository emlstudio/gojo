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
- `__init__` is optional. Without it, fields start at 0, `False`, empty text or an empty handle. Write
  one when a field should start as something else; it then has to set every field, `node` included.
- Godot calls these methods, if a script has them: `ready`, `process(delta)`,
  `physics_process(delta)`, `unhandled_input(event)` and `draw`. Call Godot from a script's methods,
  not from `__init__`, which also runs outside the game to find the fields' defaults.
- Fields of type `Bool`, `Int`, `Float64`, `String` and `Vector2` appear in the Inspector. So do
  fields for nodes and resources, such as `Label`, `Texture2D` and `PackedScene`: drag one in.
- `Godot.print(...)` writes to Godot's Output panel. Mojo's own `print` only reaches the terminal.
- Scripts import each other from the package `game`: `from game.scripts.player import Player`.
- File and folder names must be valid Mojo names: `sea_gull.mojo`, not `sea-gull.mojo`.

## Signals

```mojo
struct Ball(Script):
    var node: Area2D
    var scored: Signal[Int]     # a signal of the script's own, which sends an Int

    def ready(mut self):
        self.node.connect("area_entered", "on_area_entered")

    def on_area_entered(mut self, area: Area2D):
        self.scored.emit(1)
```

(`__init__` is left out here.) `connect` joins a signal of any object to a method of the script that
is running. Godot's Signals tab can connect to a script's methods too. A connection that doesn't fit
its method logs an error.

## Scripts using each other

Every script gets a type for other scripts to use, named after it. It has the methods of the
script's node and the script's own methods, but not its fields:

```mojo
from game.nodes import BallNode

struct Main(Script):
    var node: Node2D
    var ball: BallNode          # a node with the Ball script; drag it in, or cast[BallNode]()

    def start(mut self):
        self.ball.serve(1)
```

A script's methods never run inside each other. A call to a script that is still running one, also
through a signal, waits until that method ends. A call that needs a result can't wait, so it logs an
error and returns 0, an empty text or an empty handle.

Signals and calls between scripts can pass `Bool`, `Int`, `Float64`, `String`, `Vector2` and objects.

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
keep their values, hidden ones included, and connections stay. Everything else goes back to what `__init__` sets, and
`ready` isn't called again. If a build fails, the game keeps running the last good one.

## Setup

You need macOS on Apple Silicon, Godot 4.7.2 (standard build), Xcode's command line tools, and
[pixi](https://pixi.sh).

```sh
git clone --recurse-submodules <this repository> && cd Gojo
pixi run build
```

Then open `example/` in Godot, or `pong/`, a small game written only in Mojo. To use Gojo in another project, copy `example/addons/gojo` into its
`addons` folder and install Mojo there with `pixi`, at the version in `pixi.toml`. If Mojo is
somewhere else, set **Project Settings > Gojo > Toolchain > Mojo Path**.

## Limits

- macOS on Apple Silicon only, and no exporting of finished games yet.
- No breakpoints in Godot's script editor. Autocomplete covers Godot's classes, the script itself,
  the other scripts' nodes and the common types of Mojo's library, but not your own modules.
- No `@tool` scripts, and no other callbacks than those listed above.
- 1,386 of Godot's 14,863 methods are missing, because they use `Variant`, `Array`, `Dictionary`,
  packed arrays, `Callable` or `Signal`, or take a variable number of arguments.
- Call Godot from the main thread only. Nodes with scripts may be made on other threads; the script
  starts when the node enters the scene.
- Unsafe Mojo code can still crash the game. It can't crash the editor, which never loads scripts.

## Working on Gojo

| | |
|---|---|
| `pixi run build` | builds the plugin and installs it into `example/` and `pong/` |
| `pixi run pong` | the same, for `pong/` only |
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
