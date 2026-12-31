# Gojo: Whole Games in Mojo Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make, export and extend a real game (Pong) in Mojo with no GDScript, by adding what Gojo lacks: events, script-to-script calls, Godot's value types, exporting and `@tool` scripts.

**Architecture:** The build already reads every script. It will also read method signatures, and write the code that calls a method by number and the typed handles that scripts use for each other. Everything still crosses one small C interface, whose value type grows from five plain types to objects (Part 1) and any Godot value (Part 2). Exported games load a fixed library from inside the app, and `@tool` scripts go in a second library, the only one the editor loads.

**Tech Stack:** Godot 4.7.2, godot-cpp, SCons, C++17, Mojo 1.3.0 through pixi, Python 3 (`unittest`), doctest.

**Spec:** Part 1: `docs/superpowers/specs/2026-12-31-gojo-pong-design.md` (approved). Parts 2 to 4 have no design of their own. Each starts with a short **Design** section, which is Claude's proposal and is approved together with this plan.

## Progress

> **Every agent working on this plan must keep its checkboxes current.** This applies to the main session, subagents, and anyone resuming later.
>
> - Change `- [ ]` to `- [x]` in this file right after you check a step's result, before you start the next step.
> - When a task's last step is ticked, tick the task in the list below. Tick a part only after its review, fixes and Eric's try-out are done.
> - Never tick a step that was skipped, failed or not run. Leave it open and add a short note beside it saying why.
> - If you hand work to another agent, include these rules in its prompt.
> - When resuming, start at the first open box, and check that the ticked work before it really exists.

One review at the end of each part, not per task. **Stop after each part** for Eric to try it, and go on when they say so.

- [ ] **Part 1: Pong**
  - [x] Task 1: Throwaway test (gate)
  - [x] Task 2: Call any script method, all callbacks, `Godot.print`
  - [x] Task 3: Signals
  - [x] Task 4: Object fields in the Inspector
  - [x] Task 5: Scripts using each other
  - [x] Task 6: The Pong game
  - [ ] Review, fix, Eric tries it
- [ ] **Part 2: Arrays, dictionaries and `Variant`**
  - [x] Task 7: Any Godot value in Mojo (build-time gate)
  - [x] Task 8: The missing methods and Godot's global functions
  - [x] Task 9: Lists and dictionaries as script fields
  - [x] Task 10: Pong uses them
  - [ ] Review, fix, Eric tries it
- [x] **Part 3: Exporting**
  - [x] Task 11: Prove an exported game runs without Mojo (gate)
  - [x] Task 12: Export from Godot's Export window
  - [x] Review, fix, Eric tries it
- [x] **Part 4: `@tool` scripts**
  - [x] Task 13: A separate library for tool scripts
  - [x] Task 14: Run them in the editor, safely
  - [x] Review, fix, Eric tries it

## Before starting

- Autocomplete is finished but not committed. Settle that with Eric first, so this work starts from a clean tree.
- `example/` is Eric's. Never edit, build into or commit anything in it, except through `pixi run build` when Eric runs it or asks for it.

## Global Constraints

- Everything in the first plan's Global Constraints still holds, except its list of field types: stock Godot 4.7.2, macOS on Apple Silicon, `mojo = "==1.3.0"`, the pinned godot-cpp, no unsafe code in scripts, Godot calls on the main thread only.
- The editor never loads a script library, except the tool library of Part 4.
- Save to new behaviour in the running game stays under 2 s, measured by `tests/godot/slice.py`.
- A wrong name, type or missing object logs one error naming the script, and never crashes.
- Don't commit without Eric's permission, no co-author or tool attribution, and never undo files with `git checkout`, `git reset` or `git restore`.
- Don't add anything to Gojo that isn't in this plan without asking Eric.
- Never capture the screen. Run Godot only with `--headless`; Eric checks what things look like. A crash opens a window on Eric's screen, so run tests that could crash Godot only when they are expected to pass.
- Tests use their own projects under `build/projects/`.

## Review Focus

1. A callback such as `process` is added to a script while the game runs: Godot starts calling it, without a restart. (Task 2)
2. A script is freed or reloaded while calls to it wait: the calls are dropped, with no use of freed memory. (Tasks 3 and 5)
3. A method is renamed or changes its arguments after a signal was connected to it: one error naming both, and the game goes on. (Task 3)
4. A resource held in a field, list or dictionary over many reloads: never freed too early, never leaked. (Tasks 4, 7 and 9)
5. An exported game is moved to another folder, or to a Mac with no Mojo: it still runs. (Task 11)

## Files

- `plugin/core/stage.*`: reads methods and signals (through `read_api` in `complete.*`), writes `entry.mojo` and `game/nodes.mojo`.
- `plugin/abi/gojo_abi.h`, `godot/runtime.mojo`, `godot/host.mojo`: both sides of the C interface.
- `plugin/godot/values.{h,cpp}` (new): converts between `GojoValue` and `Variant`. Moves out of `description.*` and `instance.cpp`.
- `plugin/godot/instance.*`, `host.*`: calling, waiting calls, connections.
- `godot/signal.mojo`, `godot/variant.mojo` (new): `Signal`, `Variant`, `Dictionary`, `Callable`.
- `plugin/godot/export_plugin.{h,cpp}` (new): Part 3.
- `pong/` (new): the game. `tests/pong.gd` (new): plays it headless.

---

# Part 1: Pong

### Task 1: Throwaway test (gate)

Nothing from this task is kept except its answers. Work in a temporary folder outside the repo.

**Produces:** answers to the five questions below, written into this task. Later tasks use the spelling marked *first choice*, or the fallback if it failed.

- [x] **Step 1: Write one Mojo package with two scripts, `ball` and `main`, an entry file, and a C program that loads it,** and try:

  1. The entry file calls `on_hit(self, area: Area2D, power: Float64)` by method number, with arguments read from an array of `GojoValue`.
  2. *First choice* `Signal[Int]`, `Signal[String, Vector2]` and `Signal[]` as one variadic struct whose fields `reflect` can recognise and fill in. *Fallback:* `Signal0`, `Signal1[T]`, `Signal2[A, B]`.
  3. A written struct `BallNode(Area2DMethods)` that adds `def serve(self, side: Int)`, and `var ball: BallNode` in `main`. The design spelled this `ScriptNode[Ball]`; Mojo has to know the methods when it compiles, so the build writes one type for each script instead.
  4. `ball` has a `MainNode` field and `main` has a `BallNode` field, in the same build.
  5. A field of any handle type is recognised as one while compiling, and set from an ID so that the old reference is released and the new one kept.

- [x] **Step 2: Compile with `mojo precompile`, then build and run it.** Expected: every call arrives with the right values. `self.ball.serv(1)` and `self.ball.serve("x")` are compile errors in the script's own file, with a line number.
- [x] **Step 3: Write the answers here.** If 1, 3 or 5 fails with no fallback, stop and revise the design with Eric.

**Answers (2026-12-31).** Everything worked with the first choice:

1. Works for `Area2D`, `Float64`, `String` and `Int`, and for a result.
2. `Signal[*Ts: Copyable]` with `emit(self, *args: *Self.Ts)` works for none, one and two types. `reflect[F].base_name()` is `"Signal"`, but the types themselves can't be read back by reflection, so the build has to take them from the script's text.
3. `BallNode` works. The mistakes give `game/main.mojo:14:18: error: 'BallNode' value has no attribute 'serv'` and `game/main.mojo:14:25: error: invalid call to 'serve'`.
4. Works: `game/nodes.mojo` mentions only Godot types, so nothing imports in a circle.
5. `comptime if conforms_to(T, Handle):` makes `T` usable as a handle inside, with no cast. Assigning through a function that takes `[H: Handle](mut field: H, id: UInt64)` released the old reference and kept the new one.

Seen on the way: a method called while another method of the same script was still running read an old value of a field (0 instead of 1). The busy rule is therefore needed for right results, not only for tidiness.

### Task 2: Call any script method, all callbacks, `Godot.print`

**Files:** Modify `plugin/abi/gojo_abi.h`, `plugin/core/{stage,complete,library}.*`, `plugin/describe/host_stubs.cpp`, `plugin/godot/{instance,host,description,calls,language}.*`, `godot/{runtime,host,script,__init__}.mojo`. Create `plugin/godot/values.*`. Test: `tests/core/test_stage.cpp`, `tests/project/tests/callbacks.gd`, `tests/fixtures/callbacks/scripts/caller.mojo`.

**Interfaces:**
- Consumes: `read_api(Api &, const std::string &code)` and `Member` from `complete.h`. `Member` gains `int line`.
- Produces, C interface: `GOJO_OBJECT = 24` in `GojoValue`, with the instance ID in `i`. The library function `uint8_t call(int32_t script, void *instance, int32_t method, const GojoValue *args, int32_t count, GojoValue *ret)` replaces `ready` and `process`. The host function `void gojo_host_print(const GojoValue *text)`.
- Produces, C++: `struct ScriptMethod { std::string name; std::vector<std::string> types; std::string returns; int line; }` and `std::vector<ScriptMethod> script_methods(const std::string &text, const std::string &script, std::vector<Diagnostic> &warnings)` in `stage.h`. `struct Method { int index; StringName name; std::vector<GojoType> types; GojoType returns; }` in `ScriptInfo::methods`, where `GojoType` is `{ Variant::Type type; StringName class_name; }`.
- Produces, C++: `Variant GojoInstance::call_method(const Method &, const std::vector<Variant> &args)`. `values.h`: `GojoValue to_gojo(const Variant &, CharString &text)` and `Variant to_variant(const GojoValue &)`.
- Produces, Mojo: `Script` gains `physics_process(mut self, delta: Float64)`, `unhandled_input(mut self, event: InputEvent)` and `draw(mut self)`. `Godot.print[*Ts: Writable](*values: *Ts, sep: String = " ")`.

- [x] **Step 1: Write the failing core tests in `test_stage.cpp`:**
  - `script_methods` finds `def on_hit(mut self, area: Area2D, power: Float64)` as `{"on_hit", {"Area2D", "Float64"}, "", 7}`, and one whose arguments go over three lines.
  - It leaves out `__init__`, static methods, names starting with `_`, and methods with type parameters.
  - A method taking `List[Int]` is left out with no warning, unless its name starts with `on_`. Then the warning is `on_hit can't be called by a signal, because Gojo can't pass a List[Int]`, at its line.
- [x] **Step 2: Write the failing test `callbacks.gd`** with a script that counts its calls:
  - `physics_process` gets 1/60. `unhandled_input` gets an `InputEventKey` pushed with `Input.parse_input_event`, and `event.cast[InputEventKey]()` works. `draw` runs once, and again after `queue_redraw`.
  - A script that defines only `ready` has `is_processing() == false`.
  - After a reload that adds `process` and `draw`, both run. After one that removes `process`, `is_processing()` is false.
  - `Godot.print("a", 1, 2.5)` reaches a `Logger` added with `OS.add_logger` as `a 1 2.5`, and Mojo's `print` doesn't.
- [x] **Step 3: Run them.** `pixi run test`. Expected: FAIL, because `script_methods` and the callbacks don't exist.
- [x] **Step 4: Implement.** `entry.mojo` gets one `call` with a branch for each script and method, and each script's methods go in its description. `GojoInstance::has_method` answers from the description, using `_ready`→`ready`, `_process`→`process`, `_physics_process`→`physics_process`, `_unhandled_input`→`unhandled_input`, `_draw`→`draw`, and always true for `_ready`, which nodes made on other threads need. After a swap, call `set_process`, `set_physics_process` and `set_process_unhandled_input` to match, and `queue_redraw` if there is a `draw`.
- [x] **Step 5: Add the three callbacks to autocomplete after `def`,** with a case for each in `test_complete.cpp`, and `Godot.|` suggesting `print(`.
- [x] **Step 6: Run everything.** `pixi run test`. Expected: exit 0, including all earlier tests.

### Task 3: Signals

**Files:** Create `godot/signal.mojo`. Modify `gojo_abi.h`, `godot/{runtime,host}.mojo`, `plugin/godot/{instance,host,script,language,calls}.*`, `plugin/core/{stage,complete}.*`. Test: `tests/project/tests/signals.gd`, `tests/fixtures/signals/scripts/{speaker,listener}.mojo`.

**Interfaces:**
- Produces, Mojo: `Signal[*Ts]` with `emit(self, *args: *Ts)`. On every handle: `connect(self, signal: String, method: String)` and `disconnect` with the same arguments. The method belongs to the script that is running, wherever the signal comes from.
- Produces, C interface: `void gojo_host_connect(uint64_t source, const GojoValue *signal, const GojoValue *method, uint8_t connect)` and `void gojo_host_emit(uint64_t owner, const GojoValue *signal, const GojoValue *args, int32_t count)`.
- Produces, C++: `ScriptInfo::signals`. `static GojoInstance *GojoInstance::running()`. `struct WaitingCall { StringName method; std::vector<Variant> args; }` in `GojoInstance`.

- [x] **Step 1: Write the failing test `signals.gd`:**
  - `self.node.connect("visibility_changed", "on_seen")` in `ready` calls `on_seen` later. A signal from another node reaches the script that connected it.
  - A Mojo signal is seen by Godot: `has_signal("scored")` is true, a GDScript lambda receives `[1]`, and `get_signal_list()` gives its argument types.
  - Each argument type arrives unchanged: `Bool`, `Int`, `Float64`, `"é"`, `Vector2`, a node, and a `RefCounted` that nothing else holds.
  - A connection saved in a `.tscn` works.
  - **Busy rule:** A emits, B's handler makes A emit again to itself: A's handler starts only after A's first method ends, and three such calls run in order. A call to a script that isn't busy runs before `emit` returns.
  - A node freed with `free()` while calls to it wait: they are dropped, and the game goes on.
  - Errors, one each: connecting to a missing method (`res://scripts/listener.mojo has no method on_nothing, so visibility_changed can't be connected to it`), a wrong argument type, and an unknown signal.
  - After 20 reloads each signal still arrives once. After a reload that renames `on_seen`, the next signal logs one error naming the script, method and signal.
- [x] **Step 2: Run it.** `pixi run test`. Expected: FAIL, because `connect` and `Signal` don't exist.
- [x] **Step 3: Implement.** Connect with `Callable(owner, method)`, so nothing points into the library. `create` fills in each `Signal` field with its owner and name, as it does for `node`. `call_method` queues if the instance is already running, and the outermost call empties the queue before it returns, checking after each call whether the instance was deleted. `stop` clears the queue.
- [x] **Step 4: Make the editor's Signals tab work.** `_get_script_signal_list`, `_get_script_method_list`, `_has_method` and `_get_method_info` answer from the description. `_can_make_function` returns true. `_make_function` returns `\n\tdef on_x(mut self, area: Area2D):\n\t\tpass\n`, using Godot types as Mojo spells them, and the file's own indentation. `_find_function` returns the line of the `def`. Test all of them headless in `editor_driver`.
- [x] **Step 5: Autocomplete:** `self.scored.` suggests `emit(`, and its argument hint shows the signal's types. Test in `test_complete.cpp`.
- [x] **Step 6: Run everything.** `pixi run test`. Expected: exit 0. Run `signals.gd` 10 times: 10 passes.

### Task 4: Object fields in the Inspector

**Files:** Modify `godot/runtime.mojo`, `plugin/godot/{description,instance,script,values}.*`. Test: `tests/project/tests/objects.gd`, `tests/fixtures/objects/scripts/holder.mojo`, `editor_driver`.

**Interfaces:**
- Produces: a field of any handle type has type `GOJO_OBJECT` and a `class_name` in the description. `Field` gains `StringName class_name` and `PropertyHint hint() const`: `PROPERTY_HINT_NODE_TYPE` for nodes, `PROPERTY_HINT_RESOURCE_TYPE` for resources, both with the class as hint string. The `node` field stays special and hidden.

- [x] **Step 1: Write the failing test `objects.gd`:**
  - A scene file that gives `holder.mojo` a `Label` (as Godot saves an exported node), a `Texture2D` and a `PackedScene`: all three are valid in `ready`, and `instantiate()` works.
  - Setting a `Node2D` on the `Label` field changes nothing and logs one error.
  - An empty field has `is_valid() == False`. So does one whose node was freed.
  - Over 50 reloads, a texture that only the field holds stays alive, and its `get_reference_count()` doesn't grow. Setting the field to null then frees it.
- [x] **Step 2: Extend `editor_driver`:** the Inspector's property list shows the right hint for each. Assigning a node, saving and reopening the scene keeps it, and the `.tscn` holds a `NodePath`.
- [x] **Step 3: Run them.** Expected: FAIL, because such fields aren't in the description.
- [x] **Step 4: Implement,** with the answer to question 5 of Task 1. While a script isn't running, kept values hold resources as `Variant`, and nodes through `get_validated_object`.
- [x] **Step 5: Run everything.** `pixi run test`. Expected: exit 0.

### Task 5: Scripts using each other

**Files:** Modify `plugin/core/{stage,build,trim,complete}.*`, `plugin/godot/{calls,language,instance}.*`, `gojo_abi.h`, `godot/host.mojo`. Test: `tests/core/test_stage.cpp`, `tests/project/tests/together.gd`, `tests/fixtures/together/scripts/{ball,main}.mojo`.

**Interfaces:**
- Produces: `game/nodes.mojo`, with a struct `<Script>Node(<Base>Methods)` for each script, holding its public methods from `script_methods`. Scripts use it with `from game.nodes import BallNode`.
- Produces, C interface: `uint8_t gojo_host_call_script(uint64_t target, const GojoValue *method, const GojoValue *args, int32_t count, GojoValue *ret)`.

- [x] **Step 1: Write the failing core tests.** `make_stage` with `ball.mojo` and `main.mojo` gives a `game/nodes.mojo` holding `struct BallNode(Area2DMethods)` and `def serve(self, side: Int)`. A script method with the name of one of its node's own methods is left out, with a warning at its line. A project file `nodes.mojo` in the root folder is an error naming it, because Gojo needs that name.
- [x] **Step 2: Write the failing test `together.gd`:**
  - `self.ball.serve(1)` changes the ball. `self.ball.set_position(...)` works on the same field. A method that returns an `Int` gives it back.
  - The two scripts refer to each other in one build.
  - Calling a busy script waits. Calling a method with a result on a busy script logs one error and gives 0.
  - A freed ball, an empty field, and a node without the script log one error each and do nothing.
  - Build errors with the right file and line: `self.ball.serv(1)` and `self.ball.serve("x")`.
- [x] **Step 3: Run them.** Expected: FAIL, because `game.nodes` doesn't exist.
- [x] **Step 4: Implement.** `trim_api` also gets the names in `game/nodes.mojo`.
- [x] **Step 5: Autocomplete** reads `game/nodes.mojo` after each build, so `self.ball.` suggests `serve(` and `from game.nodes import ` lists the handles. Test both.
- [x] **Step 6: Run everything, and measure.** `pixi run test`. Expected: exit 0, and `slice.py`'s median is under 2 s.

### Task 6: The Pong game

**Files:** Create `pong/project.godot`, `pong/{main,ball}.tscn`, `pong/scripts/{ball,paddle,main}.mojo`, `tests/pong.gd`. Modify `SConstruct` (alias `pong` installs the addon into `pong/addons/gojo`), `pixi.toml` (`pong = "scons -Q -j10 pong"`), `.gitignore`, `tests/run.sh`, `README.md`.

**Values:** window 1152×648. Paddles 16×96, 40 from the edges. Ball 16×16. Ball speed 400 px/s, ×1.05 for each paddle hit, at most 900. A hit at a paddle's end leaves at 60°, one in the middle straight. The player moves at 450 px/s, the computer at 320. First to 11.

**Layout:** `main.tscn` has two `Area2D` paddles, two score `Label`s, a message `Label`, and `Main` with process mode Always, so that Esc still works when paused. Keys use `Input.is_physical_key_pressed` with `Key.KEY_W` and so on.

- [x] **Step 1: Write the failing test `tests/pong.gd`,** run on a copy of `pong/`:
  - Space serves. Without a serve the ball stays in the middle.
  - The ball bounces off the top and bottom. Hitting a paddle turns it round and makes it 1.05 times faster, and 60 hits leave it at 900.
  - A ball at top speed never passes through a paddle: 200 hits at different heights.
  - Leaving on the right gives the player a point, shows it, and puts the ball back in the middle.
  - W moves the player's paddle up, and it stops at the edge. The computer's paddle never moves faster than 320 px/s.
  - Esc stops everything, and Esc again goes on. At 11 points the message shows the winner, and Space starts over at 0 : 0.
  - After saving a change to `ball.mojo` during play, the score is kept and the next hit still counts once.
- [x] **Step 2: Run it.** Expected: FAIL, because `pong/` doesn't exist.
- [x] **Step 3: Write the game,** with the scripts' jobs as in the design's table. `main` creates the ball from a `PackedScene` field and connects its `scored` signal.
- [x] **Step 4: Run everything.** `pixi run test`. Expected: exit 0. `find pong -name '*.gd' -not -path '*/addons/*'` finds nothing.
- [x] **Step 5: Update the README** with callbacks, signals, `from game.nodes import`, object fields, `Godot.print` and the busy rule, and take what now works out of Limits.

### Part 1 review

- [x] Review Part 1 against the design and Review Focus lines 1 to 4. Fix what matters, each with a test that failed first. `pixi run test` exits 0 here and in a clean copy.
- [ ] Eric plays Pong, connects a signal in the Signals tab, and drags a node and a scene into fields. **Stop here until they say to go on.** *(Eric played Pong on 2026-12-31, with Part 2's changes: it works. Still open: the Signals tab, and dragging a node and a scene into fields.)*

---

# Part 2: Arrays, dictionaries and `Variant`

### Design

**(proposed)**

- **Lists are copied.** A Godot array becomes a Mojo `List`, and the other way round: `get_children()` gives a `List[Node]`, and `PackedVector2Array` is a `List[Vector2]`. An array without a type is a `List[Variant]`. Changing the copy doesn't change Godot's array. This keeps lists ordinary Mojo.
- **`Variant` and `Dictionary` are boxes.** The plugin makes the Godot value, and Mojo owns it: copying makes another reference, as in GDScript, and the last one to go destroys it. Dictionaries are therefore shared, not copied.

  ```mojo
  var save = Dictionary()
  save["wins"] = 3
  var wins = save.get[Int]("wins").or_else(0)   # None if it is missing or not an Int
  var tween = self.node.create_tween()
  _ = tween.tween_property(self.label, "scale", Vector2(2, 2), 0.2)
  ```

- Numbers, text, `Vector2`, handles and lists turn into a `Variant` by themselves when a method wants one.
- **`Callable("on_done")`** is a method of the running script, like `connect`.
- **Godot's global functions** are on `Godot`: `Godot.randf_range(1, 2)`, `Godot.push_error("...")`. Those that Mojo has under the same name, such as `max`, are left out.
- Not included: the 3 methods that take raw pointers, and `Tween.tween_await`, which takes a `Signal`.

Rejected: a live `Array` type sharing Godot's own array. It avoids copies, but each element would be a call into Godot, and scripts would have two kinds of list.

### Task 7: Any Godot value in Mojo (build-time gate)

**Files:** Create `godot/variant.mojo`. Modify `gojo_abi.h`, `plugin/describe/host_stubs.cpp`, `plugin/godot/values.*`, `godot/{runtime,signal,__init__}.mojo`. Test: `tests/project/tests/values.gd`, `tests/fixtures/values/scripts/values.mojo`.

**Interfaces:**
- Produces, C interface: `GOJO_BOX = -1`, a `GojoValue` whose `i` is the address of a `Variant` that the receiver owns. Host functions: `uint64_t gojo_host_box(const GojoValue *)`, `uint64_t gojo_host_box_copy(uint64_t)`, `void gojo_host_box_free(uint64_t)`, `uint8_t gojo_host_unbox(uint64_t box, int32_t type, GojoValue *out)`, `uint64_t gojo_host_box_list(int32_t type, const GojoValue *class_name, const void *items, int64_t count)`, `int64_t gojo_host_list_read(uint64_t box, void *items, int64_t capacity)`, `uint64_t gojo_host_box_get(uint64_t box, uint64_t key)`, `void gojo_host_box_set(uint64_t box, uint64_t key, uint64_t value)`.
- Produces, Mojo: `Variant` (implicit from every supported type), with `get[T](self) -> Optional[T]`, `type_name(self) -> String` and `is_null(self) -> Bool`. `Dictionary` with `__getitem__`, `__setitem__`, `__contains__`, `__len__`, `get[T](self, key: Variant) -> Optional[T]`, `keys(self) -> List[Variant]` and `erase(self, key: Variant)`. `Callable(method: String)` and `Callable(node, method)`.

- [x] **Step 1: Write the failing test `values.gd`:**
  - Each type goes to Godot and back unchanged as a `Variant`: the five plain ones, every type in `values.mojo`, a node, a resource, a list, a dictionary in a dictionary, and null.
  - `get[Int]` on text is `None`. On `2.0` it is 2, as fields convert.
  - A dictionary passed to GDScript and changed there is changed in Mojo. A list isn't.
  - 100,000 `Vector2`s go each way in under 20 ms.
  - Creating, copying and dropping 10,000 of each leaves `Performance.OBJECT_COUNT` as it was, and a resource held only by a dictionary goes with it.
  - They work as arguments of signals and script methods.
- [x] **Step 2: Run it.** Expected: FAIL, because there is no `Variant`.
- [x] **Step 3: Implement.** Plain numbers and vectors in lists are copied in one block, and the rest one at a time.
- [x] **Step 4: Gate.** `pixi run test`. Expected: exit 0, and `slice.py`'s median is under 2 s. If it is over, find what `variant.mojo` costs with `tests/project/tests/time_builds.gd` before going on.

### Task 8: The missing methods and Godot's global functions

**Files:** Modify `tools/gen_api.py`, `plugin/godot/calls.cpp`, `plugin/core/{trim,complete}.*`, and the generated files. Test: `tests/tools/{test_gen_api.py,api_sample.json}`, `tests/project/tests/api.gd`.

**Interfaces:**
- Produces: `kind()` gives `"b"` (boxed) for `Variant`, `Dictionary`, `Callable`, `Array`, `typedarray::T` and packed arrays, and `mojo_type()` their Mojo type. A method with a variable number of arguments takes `*args: Variant` last. `Godot`'s functions are generated into `godot/generated/functions.mojo`.

- [x] **Step 1: Write the failing generator tests.** From the sample: `get_children(self, include_internal: Bool = False) -> List[Node]`, `set_shader_parameter(self, param: String, value: Variant)`, `call(self, method: String, *args: Variant) -> Variant`. A default of `[]`, `{}` or `null` is kept. `tween_await` is skipped.
- [x] **Step 2: Write the failing cases in `api.gd`:** `get_children`, `get_nodes_in_group`, `tween_property`, `set_shader_parameter`, `Polygon2D.set_polygon` and `get_polygon`, `call_deferred`, `Callable` with `tween_callback`, `JSON.parse_string` and `stringify`, and `Godot.randf_range`. `Godot.push_error("x")` logs an error.
- [x] **Step 3: Run them.** Expected: FAIL, because these methods are skipped.
- [x] **Step 4: Implement, then `pixi run bindings`.** Expected: 4 methods skipped, and the whole package compiles.
- [x] **Step 5: Autocomplete:** `self.node.get_children()[0].` suggests `Node`'s methods, and `Godot.` the functions. Test both.
- [x] **Step 6: Run everything.** `pixi run test`. Expected: exit 0, with the median still under 2 s.

### Task 9: Lists and dictionaries as script fields

**Files:** Modify `godot/runtime.mojo`, `plugin/godot/{description,instance,values}.*`. Test: `tests/project/tests/objects.gd`, `editor_driver`.

- [x] **Step 1: Write the failing tests.** Fields of type `List[T]`, where `T` is a plain field type, any type in `values.mojo` or a handle, and `Dictionary` fields:
  - They show in the Inspector as a typed array (`PROPERTY_HINT_TYPE_STRING`) or a dictionary, are saved in the scene, and keep their default otherwise.
  - They survive a reload, hidden ones included. A `List[Int]` changed to `List[Float64]` converts; one changed to `List[String]` takes its default.
  - 50 reloads don't change the reference count of a texture in a `List[Texture2D]`.
  - `Color`, `Vector2i`, `Vector3`, `Rect2` and the other types in `values.mojo` also work as plain fields.
- [x] **Step 2: Run them.** Expected: FAIL, because such fields aren't in the description.
- [x] **Step 3: Implement, and run everything.** `pixi run test`. Expected: exit 0.

### Task 10: Pong uses them

**Files:** Modify `pong/scripts/main.mojo`, `pong/main.tscn`, `tests/pong.gd`, `README.md`.

- [x] **Step 1: Write the failing cases in `pong.gd`:** a point makes the score's scale jump to 1.5 and back within 0.3 s, with a tween. Wins and losses are kept in `user://pong.json`, shown before the first serve, and survive a restart. A damaged file counts as 0 and 0.
- [x] **Step 2: Run it.** Expected: FAIL, because neither exists.
- [x] **Step 3: Implement, and run everything.** `pixi run test`. Expected: exit 0. Update the README's Limits.

### Part 2 review

- [x] Review Part 2 against its Design and Review Focus line 4, and fix as in Part 1.
- [ ] Eric tries it. **Stop here until they say to go on.** *(Eric played Pong and said "Looks good. Continue" on 2026-12-31. They haven't said whether they tried a list field in the Inspector.)*

---

# Part 3: Exporting

### Design

**(proposed)**

- Export from Godot's own Export window, for macOS on Apple Silicon only. This needs Godot's export template for macOS, which is `universal` only and wasn't installed on this Mac. The tests use a copy in `build/godot_templates/`.
- The game gets the script library, its description, and the four Mojo runtime files it needs: `libKGENCompilerRTShared.dylib`, `libAsyncRTRuntimeGlobals.so`, `libMSupportGlobals.dylib` and `libLLVMSupport.dylib`. It doesn't watch for new builds.
- `.mojo` files are exported empty, so the source code isn't handed out.
- **Licence.** Section 1.2 of the MAX License that comes with Mojo 1.3.0 allows shipping "certain portions" inside an application, with a copy of the terms, but doesn't list which. The export therefore always includes `MAX_LICENSE` and `Third-Party-Notices`, and the README says what is unclear and links to [modular/modular#8163](https://github.com/modular/modular/issues/8163). Read that issue again when starting this part. Building the runtime from Modular's Apache-licensed source is the fallback; it isn't part of this plan.
- Not included: other platforms, Intel Macs, the App Store, and notarizing, which needs Eric's Apple account.

### Task 11: Prove an exported game runs without Mojo (gate)

**Files:** Modify `plugin/godot/host.*`, `SConstruct` (also build `libgojo.release.dylib`), `plugin/gojo.gdextension` (`macos.debug` and `macos.release`). Test: `tests/export.sh`.

**Interfaces:**
- Produces: in an exported game (`OS::has_feature("template")`), `ScriptHost::load_current` loads `game.dylib` from the app's `Contents/Frameworks`, found from `OS::get_executable_path()`, and its description from `res://.gojo/game.json`, and `poll` does nothing.

- [x] **Step 1: Write `tests/export.sh`.** It exports a copy of `pong/` with `--headless --export-release`, moves the app to a new folder with a space in its name, and runs it with `--headless` under `sandbox-exec`, with a profile that denies reading `the home folder` and the rattler cache. The game's first script prints `PONG READY`.
- [x] **Step 2: Run it.** Expected: FAIL, because the app has no script library.
- [x] **Step 3: Get it to pass by hand first:** copy the files into the app, set their search path with `install_name_tool -add_rpath @loader_path`, and sign them and then the app with `codesign --force --sign -`.
- [x] **Step 4: Check that nothing outside is used.** `DYLD_PRINT_LIBRARIES=1` lists only files inside the app and in `/usr/lib` and `/System`. Write here which files were really needed. If it can't be made to run, stop and tell Eric. *(Needed: `game.dylib`, the four runtime files named in the Design, `libgojo.release.dylib` and the description; nothing else outside `/usr/lib` and `/System`. macOS removes `DYLD_PRINT_LIBRARIES` for signed apps, so the test asks `lsof` instead.)*

### Task 12: Export from Godot's Export window

**Files:** Create `plugin/godot/export_plugin.*`. Modify `plugin/godot/{register,editor_plugin,builder}.*`, `SConstruct` (copy the licence files into the addon as `licenses/`), `README.md`. Test: `tests/export.sh`.

**Interfaces:**
- Produces: `class GojoExportPlugin : EditorExportPlugin`, registered by `GojoEditorPlugin`. `static String GojoExportPlugin::prepare(const String &folder)` puts the library and runtime files there with their search paths set and signed, and returns an error or nothing.

- [x] **Step 1: Extend `export.sh`,** which now does nothing by hand. Expected results: the app contains both licence files where a person can open them; no `.mojo` source text is in the `.pck`; `codesign --verify --deep` passes; debug and release exports both run.
- [x] **Step 2: Add the failing cases,** each stopping the export with one clear error: a script that doesn't build; a preset for `x86_64` (`Gojo can only export for Apple Silicon: set Architecture to universal`; Godot's template for macOS is `universal` only); another platform.
- [x] **Step 3: Run it.** Expected: FAIL, because there is no export plugin.
- [x] **Step 4: Implement.** `_export_begin` builds and calls `prepare`, then `add_shared_object` for each library. `_export_file` replaces `.mojo` files with empty ones. The licences go in `Contents/Resources/licenses`; if Godot can't put them there, in a `licenses` folder beside the export, and say so in the README.
- [x] **Step 5: Run everything.** `pixi run test`, then `sh tests/export.sh`. Expected: both exit 0. The export test stays out of `pixi run test`, because it is slow; the README says when to run it.

### Part 3 review

- [x] Review Part 3 against its Design and Review Focus line 5, and fix as in Part 1. *(Found on the way: values of new fields were lost when a scene opened before the first build had finished. Fixed, with the test project `stale`.)*
- [x] Eric exports Pong from the Export window and plays it, if possible also on a Mac without Mojo. **Stop here until they say to go on.** *("It exported and runs", 2026-12-31. Not tried on another Mac.)*

---

# Part 4: `@tool` scripts

### Design

**(proposed)**

- A script opts in by its type: `struct Grid(ToolScript):` instead of `(Script)`. It then runs in the editor as well as in the game. `Engine.is_editor_hint()` tells it where it is.
- Tool scripts are compiled a second time into their own library, `tools_<N>.dylib`. It is the only one the editor loads, and it swaps after each build as in the game. A project without tool scripts loads nothing, as now.
- **The risk is real:** a mistake in a tool script can close the editor and lose unsaved work. Two things limit it:
  - The helper process loads the library and runs each `__init__` first, so a crash there never reaches the editor.
  - Before loading, the editor writes `.godot/gojo/tools_running`, and removes it when it closes normally. If the file is there at start, tool scripts stay off, and a warning says so. **Project > Tools > Run Mojo tool scripts** turns them on again. The editor is therefore always able to open.

Rejected: running them in another process, which can't draw in or change the scene being edited.

### Task 13: A separate library for tool scripts

**Files:** Modify `plugin/core/{stage,build}.*`, `plugin/tool/main.cpp`, `godot/{script,__init__}.mojo`, `plugin/godot/description.*`. Test: `tests/core/test_stage.cpp`, `tests/run.sh`.

**Interfaces:**
- Produces: `trait ToolScript(Script)`. `Stage::files["tools_entry.mojo"]`, present only if there are tool scripts. `tools_<N>.dylib` and `tools_<N>.json` beside the game's. `ScriptInfo::tool`.

- [x] **Step 1: Write the failing tests:** with one `Script` and one `ToolScript`, `tools_entry.mojo` imports only the second and `entry.mojo` both. Without one there is no such file, and the build makes no `tools_` files. An `__init__` that crashes fails the build, with the script named.
- [x] **Step 2: Run them.** Expected: FAIL, because `ToolScript` doesn't exist.
- [x] **Step 3: Implement.** Build the two libraries side by side. `current` changes only when both are done.
- [x] **Step 4: Measure.** `slice.py` with one tool script: median under 2 s. Without one: no slower than before.

### Task 14: Run them in the editor, safely

**Files:** Modify `plugin/godot/{host,script,instance,editor_plugin}.*`, `pong/main.tscn`, `README.md`. Create `pong/scripts/court.mojo`. Test: `editor_driver`, `tests/godot/tools.py`.

- [x] **Step 1: Write the failing tests in a headless editor:**
  - A tool script's `ready`, `process` and `draw` run in the editor, and an ordinary script's don't. The tool script's fields can still be edited, and are saved.
  - Saving a change swaps it in within 2 s. A save that doesn't build leaves the old one running.
  - Changing `Script` to `ToolScript`, and back, takes effect after the build without reopening the scene.
  - In a project without tool scripts, the existing check that the editor loads no script library still passes.
  - With `tools_running` left behind, the editor opens, runs no tool script, and logs one warning. The menu item starts them. Closing normally removes the file. Leave the file by writing it, not by crashing Godot.
  - 50 swaps in the editor leave `Performance.OBJECT_COUNT` as it was.
- [x] **Step 2: Run them.** Expected: FAIL, because the editor uses only placeholders.
- [x] **Step 3: Implement.** `_is_tool` and `_can_instantiate` answer from the tool library's description. In the editor `ScriptHost` loads only `tools_<N>`.
- [x] **Step 4: Use it in Pong.** `court.mojo`, a `ToolScript`, draws the middle line instead of `main`, so it is visible while editing. Its `dash` and `gap` fields change it at once.
- [x] **Step 5: Run everything.** `pixi run test` and `sh tests/export.sh`. Expected: both exit 0. The README explains `ToolScript`, its risk, and the menu item.

### Part 4 review

- [x] Give the whole branch to one fresh reviewer, with this plan, the Pong design and all five Review Focus lines. Fix what matters, each with a test that failed first. *(6 important findings, all fixed with tests. Eric also asked for autoloads and the callbacks `input`, `gui_input`, `enter_tree` and `exit_tree`; both are in.)*
- [x] Eric changes `dash` in the editor and sees the line change. Then ask how to merge the work. *("it works, commit part 4 and merge into main", 2026-12-31.)*
