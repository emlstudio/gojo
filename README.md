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
  `physics_process(delta)`, `input(event)`, `unhandled_input(event)`, `gui_input(event)`, `enter_tree`,
  `exit_tree` and `draw`. It also calls the others that it has for the kind of node, by their names without
  the `_`: `pressed` on a button, `integrate_forces` on a `RigidBody2D`, `get_drag_data` on a `Control`. After
  `def`, autocomplete lists them. Their arguments have to be exactly Godot's, or else Gojo warns and Godot
  doesn't call them. `notification(what)` gets everything else, such as `Node.NOTIFICATION_WM_CLOSE_REQUEST`
  when the player closes the window. Call Godot from a script's methods,
  not from `__init__`, which also runs outside the game to find the fields' defaults.
- Fields of type `Bool`, `Int`, `Float64`, `String`, `Dictionary` and Godot's own values, such as
  `Vector2` and `Color`, appear in the Inspector. So do fields for nodes and resources, such as `Label`,
  `Texture2D` and `PackedScene`: drag one in. So does a `List` of any of these.
- A field whose type is a struct of your own shows that struct's fields, as `stats/health`, up to two structs
  deep. They are saved with the scene. Comments for the Inspector don't work on them yet.
- Comments above a field, or at the end of its line, say how the Inspector shows it, with GDScript's
  names: `# @export_range(0, 100, 5)`, `# @export_enum("Walker", "Flyer")`, `# @export_file("*.png")`,
  `# @export_multiline`, and `# @export_group("Movement")` for a heading. On a `List` they are for what is
  in it. A mistake in one is a warning. Every field is shown without any, except those that start with `_`.
- `# @global_class` above the struct puts the script in Add Node, or in New Resource if its `node` is a
  `Resource`, and `# @icon("res://enemy.svg")` gives it an icon there.
- `Godot.after(2.0, self.node, "come_back")` calls a method without arguments two seconds later. There is no
  `await`. The time stops while the game is paused, unless the node runs then too, and nothing happens if the
  node is gone by then.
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
is running. Godot's Signals tab can connect to a script's methods too, and adds the method if it isn't
there. Methods that start with `_` are private to the script, except those that start with `_on_`, the
names that Godot suggests. A connection that doesn't fit its method logs an error.

## Scripts using each other

Every script gets a type for other scripts to use, named after it. It has the methods of the
script's node, and the script's own methods and fields:

```mojo
from game.nodes import BallNode

struct Main(Script):
    var node: Node2D
    var ball: BallNode          # a node with the Ball script; drag it in, or cast[BallNode]()

    def start(mut self):
        self.ball.serve(1)
        self.ball.speed += 2
        self.ball.trail.append(Vector2(3, 4))
```

Fields that start with `_`, signals, and fields of types that can't be passed, such as your own structs, stay
private. A wrong name or type is an error when building. A list comes as a copy and goes back whole, so to change one item, take the list into
a variable, change it there, and set the field to it.

A script's methods never run inside each other. A call to a script that is still running one, also
through a signal, waits until that method ends. A call that needs a result can't wait, so it logs an
error and returns 0, an empty text or an empty handle. A field can be read at any time; one that is set while its
script is running a method changes when that method ends.

Signals and calls between scripts can pass every type listed above, `Variant` and `Callable`.

## Scripts on resources

A script whose `node` is a `Resource`, or a class that inherits it, goes on resources, as with `extends Resource` in GDScript.
Its fields are saved in the `.tres` file, resources in them included.

```mojo
struct Stats(Script):
    var node: Resource
    var health: Int

struct Hero(Script):            # in another file
    var node: Node2D
    var stats: StatsNode        # keeps the resource as long as the script does
```

There is no `ready`; `__init__` sets the fields. The script of a resource that was loaded on another thread starts when the main thread
first uses it.

## Arrays, dictionaries and `Variant`

```mojo
for kid in self.node.get_children():        # a List[Node]
    kid.set_name("kid")

var save = Dictionary()
save["wins"] = 3
var wins = save.get[Int]("wins").or_else(0)     # None if it is missing or not a number

var tween = self.node.create_tween()
_ = tween.tween_property(self.node, "position", Vector2(100, 0), 0.5)
_ = tween.tween_callback(Callable("on_done"))   # a method of this script
```

- Godot's arrays, packed ones too, are Mojo `List`s, and always copies: changing the list doesn't
  change Godot's array. An array of anything is a `List[Variant]`.
- Copies of a `Dictionary` share what is in it, as in GDScript.
- A `Variant` holds any value. Numbers, text, objects and lists turn into one by themselves, and
  `value.get[Int]()` turns it back, or gives `None`.
- A list inside a `Variant` is an ordinary array. Where Godot wants a packed one there, as in the
  arrays of a mesh, use its name from GDScript: `arrays[0] = PackedVector3Array(corners)`. Methods that take a packed array take a `List`
  as it is. Either way, numbers, vectors and colours go in one piece, which is quick for long lists.
- Godot's global functions are on `Godot`: `Godot.randf_range(1, 2)`, `Godot.push_error("...")`. For
  those Mojo has itself, such as `max` and `sin`, use Mojo's.

## Multiplayer

```mojo
def host(self):
    var peer = ENetMultiplayerPeer.new()
    _ = peer.create_server(7000)                     # create_client("127.0.0.1", 7000) to join
    self.node.get_multiplayer().set_multiplayer_peer(peer)

def shoot(self):
    _ = self.node.rpc("hit", 10)                     # or rpc_id(1, "hit", 10), for only the server

# @rpc("any_peer", "call_local")
def hit(mut self, damage: Int):
    var sender = self.node.get_multiplayer().get_remote_sender_id()
```

`# @rpc` above a method, or behind its `def` line, lets the other games call it. It takes GDScript's words,
in any order: `"any_peer"` or `"authority"`, `"call_local"` or `"call_remote"`, `"reliable"`,
`"unreliable"` or `"unreliable_ordered"`, and a channel's number. Without any it is GDScript's default: only
the node's authority, normally the server, may call it, and it isn't called in the game that sends it. The
rest is Godot's, so [its guide](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html)
applies. Every game needs the same `@rpc` methods, so after changing one, start them all again.

With `"call_local"`, the script's own call comes when the method that sent it has ended, like any call to a
script that is running.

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

The vectors, rectangles and boxes, `Plane`, `Color`, `Quaternion`, `Basis`, the transforms and `Projection` have Godot's methods, operators and constants:
`way.normalized()`, `a.distance_to(b)`, `way * delta`, `Vector2.UP`, `transform * point`, `Transform3D().looking_at(goal)`. Their numbers are
`Float32`, or `Int32` in `Vector2i`, `Vector3i` and `Vector4i`.
```mojo
var box = self.node.get_rect().grow(4)
if box.has_point(mouse): ...
self.node.set_modulate(Color("sky blue").lerp(Color.RED, 0.5))
var hit = floor.intersects_ray(eye, way)        # an Optional[Vector3]
```

Properties that Godot works out are methods here, with a `set_` one to change them: `rect.end()` and `rect.set_end(corner)`, and for a color
`h`, `s`, `v`, `ok_hsl_h` and so on, and `r8` to `a8`.

`Basis` gives its axes as `basis.x()`, `basis.y()` and `basis.z()`. Unlike Godot while you test, these don't
check what they are given: an axis that isn't of length 1 gives a wrong turn, not an error.

A few names differ from Godot's: methods that clash with Mojo keywords or with a handle's own
methods end in an underscore (`Tween.is_valid_`), and Godot's `Script` class is `GodotScript`.

## What a reload keeps

When a new build is ready, the game swaps it in between two frames. Fields of the types listed above
keep their values, hidden ones included, and connections stay. Everything else goes back to what `__init__` sets, and
`ready` isn't called again. If a build fails, the game keeps running the last good one.

## Scripts that run in the editor

Write `ToolScript` instead of `Script`, and the script also runs in the editor, on the nodes of the scene
that is open. It is what `@tool` is in GDScript. Pong's [`court.mojo`](tests/pong/scripts/court.mojo) draws the line down the middle that way.

```mojo
struct Court(ToolScript):
    var node: Node2D
    var dash: Float64

    def draw(mut self): ...
```

- A save that builds takes effect at once, and so does changing `Script` to `ToolScript` or back.
- A field changed in the Inspector redraws the node.
- `Engine.is_editor_hint()` is true in the editor. What a script changes there, such as a node's position,
  is saved with the scene.
- It can call only other `ToolScript`s: ordinary scripts don't run in the editor.

**Some mistakes can crash the editor here.** Reading past the end of a list only stops the script (see
[Mistakes](#mistakes)), but wrong use of pointers, for example, can close Godot. Save your work first. Each build
runs `__init__` in a separate process beforehand, so a crash there is only an error. After any other crash, Godot opens with tool scripts off and says so. Correct the script, then
turn them on again with **Project > Tools > Run Mojo Tool Scripts**. This also happens after Godot is forced
to quit.

## Setup

Gojo runs where Mojo does. You need Godot 4.7.2 (standard build), [pixi](https://pixi.sh), and one of these:

- **Linux**, as new as Ubuntu 22.04, with a C compiler such as `gcc`. Tested on ARM; Intel and AMD aren't tested yet.
- **Windows**, through [WSL](https://learn.microsoft.com/windows/wsl/install), with Linux's Godot. Untested.
- **macOS** on Apple Silicon, with Xcode's command line tools.

Make a project in Godot, close Godot, and run this in the project's folder:

```sh
pixi init . -c https://conda.modular.com/max -c conda-forge
pixi add "mojo==1.3.0"
gh release download --repo emlstudio/gojo --pattern gojo.zip
unzip gojo.zip && rm gojo.zip
```

Open the project again, and choose **Mojo** as the language when you attach a script. If it isn't there, use **Project > Reload
Current Project** once. If Mojo is somewhere else, set **Project Settings > Gojo > Toolchain > Mojo Path**.

- Instead of using [`gh`](https://cli.github.com), you can download `gojo.zip` from the
  [releases](https://github.com/emlstudio/gojo/releases). On a Mac, macOS may then refuse to load it, because Apple hasn't checked it.
- To update, close Godot, delete `addons/gojo`, and download it again.
- [`tests/pong`](tests/pong) is a small game written only in Mojo.

Mojo may turn a multiplication and an addition into one operation, which is quicker and rounds once instead of twice. Long
calculations then drift from what the same code gives in GDScript or C#. **Exact Rounding**, in the same place, turns that off.

## Breakpoints

Click left of a line's number in Godot's script editor and press Play. The game stops before that line
runs, and the Debugger panel shows the method's variables, the script's fields and which methods are
running. Step Into, Step Over and Continue work as with GDScript.

Variables are shown for the method where the game stopped, not for those that called it. Left out are a
`ref`, a variable that may have no value there or was given away with `^`, and types that neither Godot nor
`print` can show.

Compiled code can't stop by itself, so while any `.mojo` file has a breakpoint, Gojo builds the scripts
with a check on each line. Tight loops then take 4 to 7 times as long, and a method that is called very
often may take longer still. Without breakpoints, and in exported games, there are no checks. A
breakpoint on an empty line, a comment, `else` or a method's first line (`def`) does nothing.

## Mistakes

Reading past the end of a list, `value()` of an empty `Optional`, `abort()` and a method that calls itself
without end would normally close a Mojo program. Gojo ends only the method, and logs the script, the
line and what was wrong. If you started the game from the editor, it also stops there, as at a breakpoint.

The script on that node then stays stopped, because what it was changing may be half done: its methods do
nothing, and it starts again with the next build, or when the scene is loaded again. Other nodes go on. What
the script held, such as textures, isn't freed. This works in exported games too.

Some mistakes still close the game: wrong use of pointers, a mistake in `__init__`, and one on another
thread than the main one.

## Exporting a game

Export from **Project > Export**, as for any Godot game. Gojo builds the scripts and puts them in the game,
together with the parts of Mojo that they need, so players don't need Mojo. Mojo compiles for the kind of
computer it runs on, so export the Linux game on Linux and the macOS game on a Mac.

- Install Godot's export templates first (**Editor > Manage Export Templates**).
- If a script doesn't build, the export stops and says why.
- The game contains the names of your scripts, their fields and methods, but not their source code.

On **Linux**:

- Set **Architecture** to your computer's.
- The game is a folder: keep its files together. It needs a Linux as new as Ubuntu 22.04.

On **macOS**:

- Leave **Architecture** at `universal`, which Godot's own template needs. The game still runs only on
  Apple Silicon, from macOS 13 on.
- Turn on **Project Settings > Rendering > Textures > VRAM Compression > Import ETC2 ASTC**, which Godot
  wants for Apple Silicon. Searching for `etc2` finds it.
- Apple blocks downloaded apps that it hasn't checked. To give a game to others, sign and notarize it
  with an Apple developer account, in the same preset. Gojo hasn't been tested with that.

**Licences.** The game contains four libraries of Mojo, which belong to Modular. Their licence and notices
are in its `licenses` folder, which a macOS app has in `Contents/Resources`; keep them there. The licence isn't
clear about giving these libraries to others, and [Modular hasn't answered that yet](https://github.com/modular/modular/issues/8163).
Read it, or ask Modular, before you sell or publish a game.

## Limits

- It runs where Mojo does: Linux, Windows through WSL (untested), and macOS on Apple Silicon. Exporting
  for phones and the web is untested.
- Autocomplete covers Godot's classes, the script itself, the other scripts' nodes, the common types of Mojo's
  library, and your own modules as they were last saved, if they are imported with `from ... import`.
- Playing sound and video works as usual. What a script can't do is be a new kind of `AudioStream`,
  `AudioEffect`, `VideoStream` or `CompositorEffect`, because Godot runs those on other threads.
- 4 of Godot's 14,863 methods are missing: `Tween.tween_await`, which takes a `Signal`, and three for
  C++ plugins, which take addresses.
- The Inspector shows a `Dictionary` or `Variant` field, and a list of those, as empty until the scene
  sets it, also when `__init__` puts something in it.
- Call Godot from the main thread only. Nodes with scripts may be made on other threads; the script
  starts when the node enters the scene.
- Unsafe Mojo code can still crash the game: see [Mistakes](#mistakes). In the editor only a `ToolScript` can do that.

## Working on Gojo

```sh
git clone --recurse-submodules https://github.com/emlstudio/gojo && cd gojo
pixi run test
```

| | |
|---|---|
| `pixi run build` | builds the plugin, and installs it into `example/` and `pong/`, if you have projects there |
| `pixi run test` | builds, then runs every test, headless |
| `pixi run release` | runs the tests, then makes `build/gojo.zip` for a release |
| `pixi run sh tests/export.sh` | exports Pong and runs it cut off from Mojo; run it after changing how Gojo exports or loads scripts. It needs some of Godot's export templates in `build/godot_templates`, and says which |
| `pixi run bindings` | regenerates the Godot API from `extension_api.json`, and checks that it compiles |
| `pixi run std` | updates what autocomplete knows of Mojo's library; run it after updating Mojo |

- `plugin/abi` is the C interface between the plugin and compiled scripts.
- `plugin/core` builds and loads script libraries, and knows nothing of Godot.
- `plugin/godot` is the Godot side: language, instances, editor.
- `godot` is the Mojo package scripts import. `tools/gen_api.py` writes `godot/generated`.

Times on an Apple Silicon Mac, from saving a script to the new build being ready (median of ten):
1.26 s. Each build compiles only the parts of the API that the project's scripts use. With the whole
API it took 1.88 s.

## Licence

Gojo is under the [MIT licence](LICENSE). What it uses of others is in [`plugin/licenses`](plugin/licenses). The Mojo logo, which marks
Mojo scripts in the editor, is from [Modular's repository](https://github.com/modular/modular), under the
[Apache License 2.0 with LLVM Exceptions](plugin/licenses/APACHE_LICENSE.txt). Mojo is a trademark of Modular Inc. Gojo isn't made or endorsed by Modular or the Godot project.
