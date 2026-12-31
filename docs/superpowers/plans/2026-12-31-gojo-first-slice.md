# Gojo First Slice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Attach a `.mojo` script to a Godot node, edit its fields in the Inspector, and have saved changes take over in the running game in under 2 seconds.

**Architecture:** A C++ GDExtension registers Mojo as a Godot script language. All project scripts compile into one numbered library, which only the game process and a small helper process load. The library talks to the plugin through a small C interface in both directions, so Mojo holds no Godot pointers and no global state.

**Tech Stack:** Godot 4.7.2, godot-cpp, SCons, C++17, Mojo 1.3.0 through pixi, Python 3 (`unittest`), doctest.

**Spec:** `docs/superpowers/specs/2026-12-31-gojo-design.md`

## Progress

> **Every agent working on this plan must keep its checkboxes current.** This applies to the main session, subagents, and anyone resuming later.
>
> - Change `- [ ]` to `- [x]` in this file right after you check a step's result, before you start the next step.
> - When a task's last step is ticked, tick the task in the list below. Tick a section only after its review, fixes and commit are done.
> - Never tick a step that was skipped, failed or not run. Leave it open and add a short note beside it saying why.
> - If you hand work to another agent, include these rules in its prompt.
> - When resuming, start at the first open box, and check that the ticked work before it really exists.

Execution: native, in one session. Tick each step as soon as its result is checked. Each section ends with one review and one commit. Sections A and B are reviewed by the session doing the work; a fresh reviewer checks the whole branch at the end of Section C.

- [x] **Section A: Scripts run and reload in a game**
  - [x] Task 1: Mojo runtime, C interface and swappable library
  - [x] Task 2: Mojo as a Godot script language
  - [x] Task 3: Reload in the running game (gate)
  - [x] Review, fix, commit
- [ ] **Section B: Editor workflow**
  - [x] Task 4: Build on save
  - [ ] Task 5: Editor integration (only Eric's hands-on check is left)
  - [x] Review, fix, commit
- [ ] **Section C: Full Godot API and finish**
  - [x] Task 6: Generated Godot API (build-time gate)
  - [ ] Task 7: The whole slice, end to end (only Eric's walk-through is left)
  - [x] Review, fix, commit

## Global Constraints

- Godot 4.7.2 stable, macOS on Apple Silicon. No engine fork.
- `mojo = "==1.3.0"`, channels `https://conda.modular.com/max` and `conda-forge`, platform `osx-arm64`.
- godot-cpp is a submodule pinned to `ed79ed472127e86f619d0ecc1274a943278d5257`, built with `custom_api_file=extension_api.json` (from Godot 4.7.2).
- The editor process never loads a script library.
- Script authors never need pointers or unsafe code.
- Supported field types: `Bool`, `Int`, `Float64`, `String`, `Vector2`. A leading underscore hides a field.
- Godot calls from scripts are supported only on the main thread.
- Commit and review once per section, not per task (see Progress). Eric has approved those commits. No `Co-Authored-By` or tool attribution in messages. Never undo files with `git checkout`, `git reset` or `git restore`.
- Never capture the screen. Editor visuals are checked by Eric.

## Facts established by testing (Mojo 1.3.0, this Mac)

- `mojo build` **does not report errors in code that nothing calls**, even syntax errors. `mojo precompile <package dir> -o x.mojoc` does, in about 0.3 s. Always run it first.
- Diagnostics look like `path/player.mojo:9:13: error: message`, on stderr, with a non-zero exit code.
- `reflect[T].field_count()`, `.field_names()[i]`, `.field_types()[i]` and `.field_ref[i](value)` work inside `comptime for`. Bind names to a `comptime` value before using them at run time.
- The `Script` trait must include `Deinitable`, or generic code cannot destroy scripts.
- A library linked with `-Xlinker -undefined -Xlinker dynamic_lookup` can call functions exported by the plugin that loads it. Old and new libraries can be loaded together, and the new one works after the old is closed.
- `mojo` was run with `CONDA_PREFIX=<env>` and `MODULAR_HOME=<env>/share/max` set. The built library gets an rpath to `<env>/lib`.

## Review Focus

1. A field is renamed or changes type between builds, or a scene holds a stale value: that field takes its default, the others keep their values, no crash. (Task 3)
2. A script file is deleted or renamed while the game runs: its instances go quiet with one logged error, and other scripts keep running. (Task 3)
3. A node frees itself inside its own `process`: no use of freed memory. (Task 3)
4. A file is saved again during a build: one more build runs afterwards with the latest text, never two at once. (Task 4)
5. A file name is not a valid Mojo module name (`my-player.mojo`), or Mojo is not installed: one clear error naming the file or the missing path, and valid scripts still build. (Task 4)

## Files

| Path | Responsibility |
|---|---|
| `plugin/abi/gojo_abi.h` | The C interface, both directions |
| `plugin/core/` | Godot-free C++: library loading, description parsing, staging, diagnostics |
| `plugin/godot/` | Language, script, instance, loader/saver, builder, editor plugin, host calls |
| `plugin/describe/main.cpp` | Helper that prints a library's description |
| `godot/` | Mojo package: `script.mojo`, `runtime.mojo`, `values.mojo`, `host.mojo`, `generated/` |
| `tools/gen_api.py` | Writes `godot/generated/` and `plugin/generated/methods.inc` |
| `example/` | Godot project, both demo and test project; the built addon lands in `example/addons/gojo/` |
| `tests/` | `core/` (doctest), `mojo/`, `tools/` (unittest), `godot/run.sh` (headless runs with a kill timer) |

`pixi run build` builds everything and installs the addon. `pixi run test` runs every suite.

---

### Task 1: Mojo runtime, C interface and swappable library

**Files:**
- Create: `pixi.toml`, `.gitignore`, `SConstruct`, `plugin/abi/gojo_abi.h`, `plugin/core/library.{h,cpp}`, `plugin/describe/main.cpp`, `godot/{__init__,script,runtime,values,host}.mojo`
- Test: `tests/core/test_library.cpp`, `tests/fixtures/{player_v1,player_v2}/`

**Interfaces — Produces:**

```c
// gojo_abi.h. Type numbers match Godot's Variant types.
enum { GOJO_NIL = 0, GOJO_BOOL = 1, GOJO_INT = 2, GOJO_FLOAT = 3, GOJO_STRING = 4, GOJO_VECTOR2 = 5 };
typedef struct {
    int32_t type;
    int32_t length;                 // bytes, strings only
    union { int64_t i; double f; float v2[2]; const char *s; };  // UTF-8, borrowed
} GojoValue;                        // 16 bytes

// Exported by every script library
uint64_t gojo_api_hash(void);       // must equal the plugin's own
int64_t gojo_describe(char *out, int64_t capacity);     // returns the full length
void *gojo_create(int32_t script, uint64_t owner_id);   // default fields, then node = owner
void  gojo_destroy(int32_t script, void *instance);
uint8_t gojo_get(int32_t script, void *instance, int32_t field, GojoValue *out);
uint8_t gojo_set(int32_t script, void *instance, int32_t field, const GojoValue *value);
void  gojo_ready(int32_t script, void *instance);
void  gojo_process(int32_t script, void *instance, double delta);
```

A string from `gojo_get` is valid until the instance is next touched, so callers copy it at once. `gojo_set` copies, and returns 0 without changes on a type mismatch.

Description JSON; `script` and `field` numbers are positions in these arrays. `node` and unsupported fields are left out of `fields`, and each listed field has an `index`:

```json
{"api": "<hash>", "scripts": [{"path": "scripts/player.mojo", "name": "Player", "base": "Sprite2D",
  "fields": [{"index": 1, "name": "speed", "type": 3, "default": 5.0, "hidden": false}]}]}
```

```cpp
struct Library {   // move-only; closes in its destructor
    static std::optional<Library> open(const std::string &path, uint64_t api_hash, std::string &error);
    // one public function pointer per exported function, named without the gojo_ prefix
};
```

```mojo
trait Script(Defaultable, Movable, Deinitable):
    def ready(mut self): pass
    def process(mut self, delta: Float64): pass
# runtime.mojo: create[T], destroy[T], get[T], set[T], ready[T], process[T], describe[T](path)
```

- [x] **Step 1:** Write the fixtures. Each has `game/scripts/player.mojo` and a hand-written `entry.mojo` whose exports dispatch with `if script == 0: ...[Player]`. `Player` has `node: Node2D`, `speed: Float64 = 5.0`, `title: String = "gull"`, `_time: Float64 = 0.0`. `process` adds `delta * speed` to `_time` in v1 and `delta * speed * 100` in v2. For now `Node2D` is a hand-written struct in `host.mojo` holding only `id: UInt64`.
- [x] **Step 2:** Write the failing tests in `test_library.cpp`:
  - `describe`: parsed JSON has base `Node2D` and fields `speed` (type 3, default 5.0), `title` (type 4, `"gull"`), `_time` (hidden true), and no `node`.
  - `get and set`: set `speed` to 2.0, `process(0.5)`, then `_time == 1.0`. Set `title` to `"été 🌊"` and read the same bytes back. Setting `speed` with a `GOJO_STRING` returns 0 and leaves 2.0.
  - `swap 200 times`: alternate v1 and v2, opening the new library before closing the old. `_time` after `process(1.0)` is 5.0 or 500.0 to match.
  - `wrong hash`: `open` returns nothing, and `error` contains `built for a different version of Gojo`.
- [x] **Step 3:** Run `pixi run test`. Expected: the core suite fails to build because `Library` is missing.
- [x] **Step 4:** Implement the runtime, `Library` (`dlopen` with `RTLD_NOW | RTLD_LOCAL`) and the helper: `gojo_describe <library> <output.json>`, exit code 1 with the reason on stderr if it cannot load.
- [x] **Step 5:** Run `pixi run test`. Expected: all pass. Also run the helper on v1 and check that the file matches the `describe` test.

### Task 2: Mojo as a Godot script language

**Files:**
- Create: `plugin/godot/{register,language,script,instance,resource_format,host}.{h,cpp}`, `plugin/core/description.{h,cpp}`, `example/project.godot`, `example/scripts/player.mojo`, `example/main.tscn`, `tests/project/tests/attach.gd`, `tests/godot/run.py`
- Modify: `SConstruct`, `godot/host.mojo`

**Interfaces:**
- Consumes: `Library`, the description JSON.
- Produces:
  - `GojoLanguage : ScriptLanguageExtension` (name `Mojo`, extension `mojo`), `GojoScript : ScriptExtension`, `GojoInstance` built on `script_instance_create3`.
  - `class ScriptHost { bool load_current(); void poll(); const Description *description() const; void add(GojoInstance *); void remove(GojoInstance *); }`, one per game process.
  - Build folder `.godot/gojo/build/`: `game_<N>.dylib`, `game_<N>.json`, and `current`, a text file holding `N`. `current` is written last, by renaming a temporary file.
  - Exported by the plugin for Mojo to call: `void gojo_host_call(int32_t method, uint64_t object_id, const void *const *args, void *ret);` and `void gojo_host_log(int32_t level, const char *text, int64_t length);`. `method` indexes a table of class, name and hash, which holds only `Node2D.set_position` and `Node2D.get_position` for now.

- [x] **Step 1:** Write `run.py <seconds> <project> <godot args>`, for tests without a window: runs headless on `example/`, kills on timeout, and fails on a non-zero exit or any `SCRIPT ERROR` line.
- [x] **Step 2:** Write the failing test `attach.gd`. A test script builds the example library by hand into build 1. The scene has a `Sprite2D` with `player.mojo` and `speed = 3.0` stored in the scene. Assert:
  - `node.get_script() is GojoScript` and `node.get("speed") == 3.0`
  - `node.position.x` changes over 10 frames
  - `_time` is absent from the properties with `PROPERTY_USAGE_EDITOR`
  - attaching the script to a plain `Node` fails with an error containing `needs a Sprite2D`
- [x] **Step 3:** Run it. Expected: FAIL, no loader for `player.mojo`.
- [x] **Step 4:** Implement. All 56 required language methods and 32 required script methods need an override; those outside this slice return empty values. `GojoInstance` turns on processing for its node. If a description or library is missing, scripts are inert and one error is logged.
- [x] **Step 5:** Run `pixi run test`. Expected: all pass.

### Task 3: Reload in the running game — GATE

**Files:**
- Modify: `plugin/godot/{language,instance,host}.cpp`
- Create: `tests/project/tests/reload.gd`, `tests/fixtures/reload/` (script variants, prebuilt by the test runner)

**Interfaces:**
- Consumes: `ScriptHost`, `Library`.
- Produces: `ScriptHost::poll()`, called from `GojoLanguage::_frame()`, checks `current` at most every 100 ms.

Order for a swap: open the new library and check its hash; copy every supported field of each instance, hidden ones included, into C++ values; destroy the instances with the old library; create them with the new one; restore fields whose name and type both match; close the old library. If opening fails, the old library was never touched and keeps running. This opens the new library earlier than the spec's list does, which makes the fallback simpler.

- [x] **Step 1:** Write the failing tests in `reload.gd`:
  - `100 swaps` between two variants with 50 nodes: `speed` and `_time` carry over each time, the new `process` is in effect by the next poll, and `ready` ran once per node.
  - `renamed and retyped`: v2 renames `speed` to `pace` and turns `title` into an `Int`. Both take their v2 defaults, `_time` carries over.
  - `script removed`: v2 lacks `enemy.mojo`. Its nodes stop moving, exactly one error names `enemy.mojo`, players keep moving.
  - `bad library`: `current` points to a file of random bytes. One error, the old code keeps running.
  - `free inside process`: a script whose `process` frees its own node, through a test-only `Object.free` entry in the method table. 100 such nodes, no crash. Destruction waits until `process` returns.
- [x] **Step 2:** Run them. Expected: FAIL, the old behaviour stays in effect.
- [x] **Step 3:** Implement.
- [x] **Step 4:** Run `pixi run test`, then the reload test 10 times in a row. Expected: all pass, no crash.
- [x] **Step 5: Gate.** If crashes remain that cannot be explained and fixed, stop and bring Eric the evidence and the spec's fallback (restart the game on save). Do not start Task 4 without a decision.

### Task 4: Build on save

**Files:**
- Create: `plugin/core/{stage,diagnostics}.{h,cpp}`, `plugin/godot/builder.{h,cpp}`, `tests/core/{test_stage,test_diagnostics}.cpp`, `tests/project/tests/build.gd`

**Interfaces — Produces:**

```cpp
struct ScriptSource { std::string path, text; };            // path relative to res://
struct Diagnostic { std::string path; int line, column; std::string message; };
struct Stage { std::map<std::string, std::string> files; std::vector<Diagnostic> errors; };
Stage make_stage(const std::vector<ScriptSource> &sources);
std::vector<Diagnostic> parse_diagnostics(const std::string &stderr_text, const std::string &stage_dir);

class GojoBuilder {   // editor process only
    void poll();                     // looks for changed .mojo files every 250 ms, starts builds
    bool build_and_wait();           // true if the latest text built
    const std::vector<Diagnostic> &errors() const;
};
```

`make_stage` mirrors scripts into package `game` (`scripts/player.mojo` becomes `game/scripts/player.mojo`, with an `__init__.mojo` in every folder) and writes `entry.mojo`. Scripts therefore import each other with `from game.scripts.player import Player`. A script struct is found with `^struct\s+(\w+)\s*\(([^)]*\bScript\b[^)]*)\)`. A file with none is an ordinary module.

Build steps, run on a worker thread: precompile `godot` into `.godot/gojo/cache/` (only when its source or the Mojo version changes); write the stage to `.godot/gojo/stage/`; `mojo precompile` `game`; `mojo build --emit shared-lib` of `entry.mojo`; run `gojo_describe`; replace `current`. Keep the newest 3 builds. Run the helper on the library at its final path: macOS checks a new file for about 100 ms on first load, and this way the game never waits for that.

Mojo is found through the project setting `gojo/toolchain/mojo_path`, or else `.pixi/envs/default/bin/mojo` in the project folder or the nearest parent that has it.

- [x] **Step 1:** Write the failing core tests:
  - `stage`: two scripts in different folders give the expected file list, and `entry.mojo` numbers them in path order.
  - `two Script structs in one file`: error on the second one's line, `only one Script per file`.
  - `my-player.mojo`: error `file and folder names must be valid Mojo names`, and the other script is still staged.
  - `diagnostics`: `<stage>/game/scripts/player.mojo:9:13: error: 'Player' value has no attribute 'speeed'` parses to `{"scripts/player.mojo", 9, 13, ...}`. Notes, carets and `mojo: error:` summary lines are ignored, unless no located error exists; then the summary is reported.
- [x] **Step 2:** Write the failing test `build.gd`, which drives `GojoBuilder` headless on a temporary copy of the project:
  - a good script gives build 1, and `current` is `1`
  - an undefined name in a function **that nothing calls** is reported with its line, and `current` is unchanged
  - three saves during one build lead to exactly one more build, holding the last text
  - an invalid Mojo path gives one error containing the path and `pixi`
- [x] **Step 3:** Run them. Expected: FAIL, missing symbols.
- [x] **Step 4:** Implement. Skip `addons/`, `.godot/` and any folder with `.gdignore`.
- [x] **Step 5:** Run `pixi run test`. Expected: all pass.

### Task 5: Editor integration

**Files:**
- Create: `plugin/godot/editor_plugin.{h,cpp}`, `tests/project/tests/editor.gd`
- Modify: `plugin/godot/{language,script,register}.cpp`

**Interfaces:**
- Consumes: `GojoBuilder`, the description JSON.
- Produces: `GojoEditorPlugin : EditorPlugin`, registered at the editor level. Its `_build()` returns `build_and_wait()`, so Play waits for the current text and does not start on a failed build.

In the editor, instances are placeholders filled from `game_<N>.json`. After each successful build, the plugin refreshes all placeholders. Errors go to the Output panel as `res://scripts/player.mojo:9:13: message`. `_validate` returns the last build's errors for a file while its text is unchanged, which marks the line in Godot's script editor. New scripts start from a template: the spec's `Player` example with the class name, base type and body reduced to empty `ready` and `process`.

- [x] **Step 1:** Write the failing test `editor.gd`, run with `--headless --editor`:
  - the placeholder lists `speed` with default 5.0 and does not list `_time`
  - setting `speed` to 9.0, saving and reloading the scene keeps 9.0
  - adding a field `lift: Float64` and saving makes it appear without reopening the scene
  - after a failed build, the old fields and values remain
  - no `game_*.dylib` is loaded in the editor process (checked through a debug-only method that lists loaded images)
- [x] **Step 2:** Run it. Expected: FAIL, no properties on the placeholder.
- [x] **Step 3:** Implement, then run `pixi run test`. Expected: all pass.
- [ ] **Step 4:** (waiting for Eric; the automated steps are done) Ask Eric to check by hand: attach through the Inspector, edit `speed`, press Play, save a change during play, save a mistake and see the marked line.

### Task 6: Generated Godot API — build-time GATE

**Files:**
- Create: `tools/gen_api.py`, `tests/tools/test_gen_api.py`, `tests/tools/api_sample.json`, `tests/mojo/api.mojo`, `tests/project/tests/api.gd`
- Modify: `godot/__init__.mojo`, `plugin/godot/host.cpp`, `pixi.toml` (task `bindings`)

**Interfaces:**
- Consumes: `gojo_host_call`.
- Produces: `godot/generated/*.mojo`, `plugin/generated/methods.inc`, and an API hash compiled into both sides.

Covers methods whose arguments and return value are `bool`, `int`, `float`, enums, `String`, `StringName`, `NodePath`, objects, or plain-data types (`Vector2`, `Vector3`, `Color`, `Rect2`, `Transform2D` and similar). Methods that use `Variant`, `Array`, `Dictionary`, packed arrays, `Callable` or `Signal`, or take variable arguments, are skipped, and the generator prints how many.

Shape of the output:

- For each class, a trait whose default methods hold the calls, inheriting the parent's trait (`trait Node2DMethods(CanvasItemMethods)`), and a small handle struct (`struct Node2D(Node2DMethods)`). This avoids repeating inherited methods for every class.
- Object arguments accept any subclass: `def add_child[T: NodeMethods](self, child: T)`.
- `node.cast[Sprite2D]()` returns an `Optional`. `is_valid()` is on every handle.
- Singletons are called on the type: `Input.is_action_pressed("jump")`.
- Names that clash with Mojo keywords get a trailing underscore. Simple literal defaults are kept; other arguments with defaults are required.
- Handles of `RefCounted` classes call `gojo_host_retain(uint64_t)` on copy and `gojo_host_release(uint64_t)` on destruction.

The plugin converts strings and object IDs using argument types in `methods.inc`. A call on a freed or empty handle logs `Class.method called on a freed object`, and the Mojo side returns the type's default value.

- [x] **Step 1:** Write the failing generator tests on a sample with `Object`, `RefCounted`, `Node`, `Node2D` and `Input`: exact expected text for `Node2D.set_position`, a singleton method, a keyword clash and a default argument; the skipped count; and identical output from two runs.
- [x] **Step 2:** Write the failing test `api.gd`, with a script that sets and reads `position`, reads `get_name()`, adds a child, and calls a freed node. Assert the values, one freed-object error, and that a `RefCounted` object's reference count returns to its starting value after 1,000 handle copies.
- [x] **Step 3:** Run them. Expected: FAIL, `gen_api.py` missing.
- [x] **Step 4:** Implement, starting with those five classes, then generate everything.
- [x] **Step 5: Gate.** With the full API, time 10 edits of `player.mojo` from save to `current` changing. Target: median under 1.5 s, which leaves room for the reload. If it is slower, generate only the classes that scripts name plus their parents, and measure again. Record both numbers in the README. (Result: 1.88 s with the full API, 1.26 s with only the parts scripts use, which is what builds now do.) If it is still slower, stop and bring Eric the numbers.
- [x] **Step 6:** Run `pixi run test`. Expected: all pass, with the hand-written `Node2D` from Task 1 gone.

### Task 7: The whole slice, end to end

**Files:**
- Create: `README.md`, `tests/project/tests/slice_game.gd`, `tests/godot/slice.py`
- Modify: `example/scripts/player.mojo` (the spec's sample script)

- [x] **Step 1:** Write `slice.py`: a headless editor and a headless game run on the same temporary project copy. It edits `player.mojo`, and the game prints a timestamp when the new behaviour starts. Assert:
  - save to new behaviour is under 2 seconds (median of 5)
  - after a broken save, the game keeps moving and the editor log has the file and line
  - after the fix, the next change takes over
- [x] **Step 2:** Run it. Fix what it finds, adding a test to the task that owns the code. Expected in the end: PASS.
- [x] **Step 3:** Write the README: what Gojo is, setup, a first script, how reload treats fields, current limits, and measured build and reload times.
- [x] **Step 4:** Run `pixi run test` from a fresh clone in a temporary folder. Expected: all pass.
- [ ] **Step 5:** (waiting for Eric) Ask Eric to walk through the spec's five first-slice steps in the editor.
