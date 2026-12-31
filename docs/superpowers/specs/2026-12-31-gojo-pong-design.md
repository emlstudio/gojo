# Gojo: Pong design

Status: approved by Eric on 2026-12-31. Nothing here is built yet.

Builds on the [first design](2026-12-31-gojo-design.md). Items marked **(proposed)** are Claude's
calls, not things Eric asked for.

## Why

Eric wants to make games in Mojo instead of GDScript. Today a script can only react to `ready` and
`process`, can't use signals, and can't talk to another script. A small real game shows what is
missing, and proves each addition by using it.

## Goals

- A finished, playable Pong with no GDScript in it.
- It is written the way it would be in GDScript: signals, callbacks and Inspector fields, not
  everything checked each frame in `process`.
- Every feature added to Gojo is one that Pong uses.
- What works now keeps working: saving during play, field values, errors with file and line, and
  autocomplete, which also learns everything added here.

## Not in this project

Arrays, dictionaries, `Variant` and packed arrays; calling any method by name; exporting a game;
`@tool`; breakpoints; `node.position` in place of `get_position()`; calls between Mojo and GDScript
scripts; a second player, menus and saved scores.

## What would make this a failure

- Pong needs a GDScript helper or a workaround.
- Two scripts changing each other can corrupt memory, or ordinary scripts need unsafe code.
- Saving during play loses signal connections or fields.
- Save to running takes more than 2 seconds.

## The game (proposed)

```
        3         :         5
                  :
  █               :
  █        ●      :             █
                  :             █
                  :
```

- The player is on the left, against a simple computer paddle. First to 11 wins.
- W/S or the arrow keys move, Space serves, Esc pauses.
- The ball gets faster with each paddle hit. Where it hits the paddle sets its angle.
- The computer follows the ball at a limited speed, so it can be beaten.
- It lives in its own folder, `pong/`. `example/` is Eric's and is left alone.

| Script | On | Does | Uses |
|---|---|---|---|
| `ball.mojo` | `Area2D` | moves, bounces, announces a score | `physics_process`, `area_entered`, its own signal |
| `paddle.mojo` | `Area2D` | moves by keys or by following the ball | `physics_process`, a node field |
| `main.mojo` | `Node2D` | score, serving, pausing, middle line | `unhandled_input`, `draw`, script and scene fields |

The ball is a scene that `main` creates, so that spawning a scene from Mojo is tested too.

## What scripts can do afterwards

The names and spellings are **(proposed)**. The spike below may change them.

```mojo
from godot import *


struct Ball(Script):
    var node: Area2D
    var speed: Float64
    var velocity: Vector2
    var scored: Signal[Int]          # declares a signal: which side scored

    def __init__(out self):
        self.node = Area2D()
        self.speed = 300
        self.velocity = Vector2()
        self.scored = Signal[Int]()

    def ready(mut self):
        self.node.connect("area_entered", "on_area_entered")

    def serve(mut self, side: Int):
        self.velocity = Vector2(self.speed * side, 0)

    def physics_process(mut self, delta: Float64):
        self.node.translate(self.velocity * delta)
        if self.node.get_position().x < 0:
            self.scored.emit(1)

    def on_area_entered(mut self, area: Area2D):
        self.velocity.x = -self.velocity.x
```

```mojo
struct Main(Script):
    var node: Node2D
    var ball_scene: PackedScene      # drag a scene here in the Inspector
    var score_label: Label           # drag a node here
    var ball: ScriptNode[Ball]       # a node with the Ball script

    def on_scored(mut self, side: Int):
        Godot.print("point for side", side)
        self.ball.serve(side)        # checked when it builds
```

**1. Callbacks and output**

- `physics_process(delta)`, `unhandled_input(event)` and `draw()`, with empty defaults like `ready`.
  Godot calls only those a script defines, so an unused one costs nothing.
- `Godot.print(...)` takes any number of printable values and writes to the Output panel. Mojo's own
  `print()` is not touched.

**2. Signals**

- `connect(signal, method)` on any node connects its signal to a method of the calling script.
- The editor's Signals tab can connect to a Mojo method too. Godot saves that in the scene.
- `Signal[...]` fields declare a signal, which Godot sees like any other, and `emit` sends it.
- A connection to a method that doesn't exist, or that takes the wrong arguments, logs one error
  naming the script, method and signal.
- Arguments can be `Bool`, `Int`, `Float64`, `String`, `Vector2` and Godot objects.

**3. Scripts using each other**

- A field can hold a node with a certain script, and call that script's methods. A misspelled method
  or a wrong argument is a build error, with file and line.
- As with nodes, the handle is an ID, not a pointer. If the node is gone, the call logs an error and
  does nothing.
- Fields of another script are reached through its methods, not directly.

**4. Inspector fields**

- Fields can hold a node, a scene or another resource such as a texture or sound. The Inspector
  accepts only the right type, and the scene file saves the choice.
- An empty field is an invalid handle, so `is_valid()` works on it.

## When a script is called while it is already running

Mojo assumes that while a method with `mut self` runs, nothing else changes that object. In the
example, `Ball` emits `scored`, `Main` hears it, and calls `ball.serve()` while the ball's
`physics_process` is still running. Doing that directly would break Mojo's rule.

**(proposed)** So a call to a script that is busy waits until its current method finishes, and then
runs at once, in the order the calls came. A call to a script that isn't busy runs immediately, as in
GDScript.

- What a person may notice: after such a call, the change hasn't happened yet on the next line.
- A method that returns a value can't wait. Calling one on a busy script logs an error and returns a
  default. Pong doesn't need this.
- If the script is freed or reloaded before its turn, waiting calls to it are dropped.

## How it works

- **Finding methods.** The build already reads each script to list the structs. It will also read
  their method signatures, and write code into the entry file that calls a method by number. The
  description file lists methods and signals, so the editor can show them without loading the library.
- **Connecting.** Godot holds the connection by node and method name, never by an address in the
  library. A swap to a new library therefore leaves connections in place. If a method was renamed,
  the next signal logs an error.
- **Script handles.** For each script the build writes a small type with the script's public methods.
  Each one goes through the plugin, which applies the busy rule above. This is what lets the compiler
  check the calls.
- **Object fields.** They are kept across a swap as object IDs. The editor stores nodes as Godot does
  for GDScript's exported nodes.
- **API trimming** has to keep whatever the written code mentions.

## Approaches

How to go about it:

| | Trade-off |
|---|---|
| **Let Pong lead (picked by Eric)** | Playable soonest, and each feature is used for real. Arrays and most missing methods wait for a second game. |
| Finish the foundation first | More complete, but a lot of work before anything is playable, and Pong would test little of it. |
| Make Pong with today's Gojo | Quickest, but a workaround version of the game. |

How a script is called while it runs **(proposed)**:

| | Trade-off |
|---|---|
| **Wait until its method finishes** | Safe, and rarely noticeable. The order can differ from GDScript. |
| Call it directly, as GDScript does | Familiar, but breaks Mojo's rules, and the compiler may then produce wrong results. |
| Always wait until the end of the frame | Simple and safe, but every signal arrives late. |

## Risks, in the order to tackle them

1. **Calling Mojo methods by name or number, with typed arguments.** Untested. Prove it first with a
   throwaway test: one signal, one argument of each type, and a script handle. If script handles
   can't be written this way, stop and revise this design with Eric.
2. **Scripts that refer to each other.** `Main` uses `Ball`, and `Ball` might use `Main`. Check that
   Mojo accepts it, in the same test.
3. **Reading signatures from the script's text.** Unusual formatting could be misread. A method that
   can't be read is left out, with a warning naming the line, and never called wrongly.
4. **Build time.** The written code adds to every build. The limit stays 2 seconds from save to
   running, measured with Pong.

## Order of work

Each stage ends with something to try, and with the tests passing.

1. The throwaway test for risks 1 and 2.
2. Callbacks and `Godot.print()`: a ball that moves and bounces off the top and bottom, a paddle that
   moves, and the middle line.
3. Signals: the ball bounces off paddles and announces scores.
4. Scripts using each other, and Inspector fields: serving, the computer paddle and the score.
5. Finish the game: speed, angles, pausing and winning.

## Testing

- Core tests for reading signatures and for the code written from them, with memory checking on, as
  now.
- Headless Godot tests, in the tests' own project, for: each callback; Godot and Mojo signals with
  every argument type; a missing method; a script called while busy; a node freed while calls wait;
  and connections and object fields kept over a reload.
- A headless game of Pong: serve, a paddle hit, a point, and a win.
- By hand, by Eric: connecting in the Signals tab, dragging nodes and scenes into fields, and whether
  the game feels right.

## Left to the builder

The names of generated files, how waiting calls are stored, the form of the description file, the
game's sizes, speeds and colours, and how exactly the computer paddle plays.
