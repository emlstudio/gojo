# Closer to GDScript: design and plan

**Goal:** close the gaps between Mojo scripts and GDScript that a game would notice.
**Asked for:** "write up the other gaps and fix them" (Eric, 2026-12-31).
**Rules:** as in `2026-12-31-gojo-whole-games.md`: tests first, tick only what is done and checked, stop
after each part for Eric to try it, commit only when Eric says so, never touch `example/`.

## What was tried first (Mojo 1.3.0)

| Idea | Result |
|---|---|
| Decorators on fields, `@export_range(0, 10)` | error: decorators not supported on this statement |
| The same in a comment | compiles, and editors such as Neovim have no complaint |
| `async def` and `await` | compiles with a warning: experimental, unstable, not for production |
| A struct that extends a struct | error: structs only conform to traits |
| A trait with a `var` | error: traits do not support 'var' fields |

## Part 1: Inspector options and global classes

Options are comments above a field, with GDScript's names, or at the end of its line:

```mojo
# @global_class
# @icon("res://enemy.svg")
struct Enemy(Script):
    var node: Node2D

    # @export_group("Movement")
    # @export_range(0, 500, 10, "suffix:px/s")
    var speed: Float64

    var kind: Int  # @export_enum("Walker", "Flyer")
```

- Fields: `export_range`, `export_enum`, `export_flags`, `export_flags_2d_physics` and the other layer
  names, `export_file`, `export_dir`, `export_global_file`, `export_global_dir`, `export_multiline`,
  `export_placeholder`, `export_exp_easing`, `export_color_no_alpha`, `export_storage`.
  On a `List` they are for what is in it.
- Headings: `export_category`, `export_group`, `export_subgroup`.
- A misspelt option, or one that doesn't suit the field's type, is a warning at its line. The build goes on.
- The editor reads these from the file, so they need no build. The game doesn't need them.
- `@global_class` puts a script in Add Node or New Resource under its struct's name. It is opt-in, as in
  C#, because two global classes can't share a name. A field for such a script (`EnemyNode`) then takes only that script.

- [x] Task 1: Read options from the code, with warnings
- [x] Task 2: Show them in the Inspector, also for tool scripts
- [x] Task 3: `@global_class` and `@icon`
- [ ] Eric tries it

## Part 2: Callbacks and waiting

- Every method that Godot lets a script override on the script's kind of node, by its name without `_`:
  `shortcut_input`, `integrate_forces` on a RigidBody2D, `get_drag_data` on a Control and so on. Gojo takes
  the list and the types from `extension_api.json`. Today such a method only runs if someone calls it.
  - Risk: a name that a script uses for its own method now may be one of these. Only an exact match of types counts; otherwise Gojo warns and doesn't connect it.
- `notification(what: Int)`.
- `Godot.after(seconds, self.node, "method")` instead of `await`. Real waiting inside a method isn't safe:
  besides Mojo's own warning, Mojo may assume that nothing else changes `self` until the method returns,
  and a save would swap the code while the method is half done.

- [x] Task 4: Overridable methods
- [x] Task 5: `notification`
- [x] Task 6: `Godot.after`
- [ ] Eric tries it

## Part 3: Multiplayer

`# @rpc("any_peer", "call_local", "reliable")` above a method, with GDScript's words. Called with Godot's
own `self.node.rpc("method", ...)`.

- [x] Task 7: `@rpc`, tested with two running games
- [ ] Eric tries it

## Part 4: Breakpoints

Godot's debugger asks a language to stop itself, so compiled code has to check at each line. Gojo would add
those checks to its own copy of the code, only in builds for running from the editor, never in exports.

- [x] Task 8: Experiment first: what the checks cost in speed, and whether errors keep their line numbers. **Stop and ask Eric if a loop gets more than 10% slower.**
  Measured (best of 5 or 7 runs, same twice), with a check on each line while no breakpoint is set:

  | Loop | Without | With | |
  |---|---|---|---|
  | simple sum | 0.56 ns | 0.56 ns | the same |
  | mixed arithmetic | 1.22-1.26 ns | 1.32-1.33 ns | 5-8% slower |
  | changes the script's own fields | 1.6 ns | 3.8 ns | 2.4 times as long |
  | changes every number in a List | 0.23 ns | 0.51-0.71 ns | 2.3 to 3 times as long |

  Over the 10%, so Eric chose: the checks are there only while the project has a breakpoint. As built, a
  game's loop over its fields then takes 7 times as long (0.55 to 3.9 ns), and one over a List 4.4 times
  (0.22 to 0.97 ns). Errors keep their line numbers, because a build that fails is done again without checks.
- [x] Task 9: Stop at breakpoints, step, and show the script's fields and which methods are running. Local variables probably won't be visible.
- [ ] Eric tries it

## Part 5: Gaps found on the way

Each started with a short experiment (Mojo 1.3.0).

- [x] Task 10: Local variables in the debugger, for the method where the game stopped. Each line's check passes on
  the variables that surely have a value there; nothing reads them until the game stops, and the time for a
  loop and for a build stayed the same. If Mojo refuses them in some code, Gojo builds without them and says so.
- [x] Task 11: Autocomplete for the project's own modules: folders and files after `from game.` and `from .`, their
  names after `import`, and the members and arguments of what is imported.
- [x] Task 12: The fields of a struct of one's own in the Inspector, as `stats/health`, up to two structs deep.
  They are saved with the scene under that name. When the struct changes, fields that stay keep their values.
  Only structs from the project: Mojo's own types have fields that aren't for the Inspector.
- [x] Task 13: Crashes. Mojo ends the program with a trap, after writing the script and line. Gojo catches the trap,
  logs that, and stops only that node's script until the next build, also in exported games. It costs about 6 ns for
  each call into a script. Wrong pointers, `__init__` and other threads can still close the game.
- [ ] Task 14: Phones, as an experiment: one Mojo script running in the iPhone simulator, then decide.
  - [x] It runs, in the simulator with iOS 18.4: fields, `String`, `List`, calls and `print`, from a small C++
    program without Godot. The three functions it needs from Mojo's library took five lines of C++.
  - [ ] Decide with Eric. Not tried: a real phone, Godot itself there, Android beyond compiling. Still needed:
    the plugin built for phones, exporting and signing. I found no promise from Modular to support phones, so a
    Mojo update could break it.
- [ ] Eric tries it

## Part 6: What the station, ocean and town games showed

Asked for: "Fix all" (Eric, 2027-01-01), after a list of five gaps. Tried first (Mojo 1.3.0):

| Idea | Result |
|---|---|
| `ball.speed` for another script's field | works: Mojo calls `__getattr__`, which can have one version for each name, each with its own type |
| A script on a resource | saves, loads and runs already, but is never freed; loaded on another thread it never starts; another script's handle doesn't keep it alive |

- [x] Task 15: Lists of numbers, vectors and colours go to and from Godot's packed arrays in one piece.
  By themselves where a Godot method takes a packed array; `PackedVector3Array(points)` and so on, GDScript's names, inside a `Variant`.
- [x] Task 16: Scripts read and set each other's fields: `self.ball.speed = 5`, with the types checked when building.
  Not those that start with `_`. A field set while that script is busy changes when its method ends, as from GDScript.
- [x] Task 17: Godot's maths for `Vector3i`, `Vector4`, `Vector4i`, `Quaternion`, `Basis`, `Transform2D` and `Transform3D`.
- [x] Task 18: A project setting for rounding as C# and GDScript do, without combining a multiplication and an addition.
- [x] Task 19: Scripts on resources: freed when nobody uses them, loaded on any thread, kept alive by other scripts.
- [x] Task 20: Godot's maths for `Rect2`, `Rect2i`, `AABB`, `Plane`, `Color` and `Projection`, color names and HTML codes included.
- [x] Task 21: A script's signals and methods are properties from GDScript: `ball.hit.connect(...)`, `button.pressed.connect(ball.serve)`.
  The node's own property of the same name comes first.
- [x] Task 22: `is_valid`, `get_id` and comparisons for `RID`.
- [ ] Eric tries it

## Not planned

- **Inheritance.** Mojo has none. Shared code goes in a struct used as a field, or in a trait's methods.
- **Web:** thought impossible with Mojo, but not tested. **Linux:** works on ARM; Intel and AMD are untested. **Windows:** through WSL, untested.
