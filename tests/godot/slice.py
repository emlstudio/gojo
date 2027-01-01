"""The whole workflow: an editor and a game run on the same project while a script is edited.

slice.py <project>
"""
import os
import queue
import subprocess
import sys
import threading
import time

GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot" if sys.platform == "darwin" else "godot")
project = sys.argv[1]
script = os.path.join(project, "scripts/player.mojo")
current = os.path.join(project, ".godot/gojo/build/current")

SOURCE = """from godot import *


struct Player(Script):
    var node: Sprite2D
    var speed: Float64
    var _time: Float64

    def __init__(out self):
        self.node = Sprite2D()
        self.speed = 5.0
        self._time = 0.0

    def process(mut self, delta: Float64):
        self._time += delta
        self.node.set_position(Vector2({}, 0))
"""


class Godot:
    def __init__(self, *args):
        self.process = subprocess.Popen([GODOT, "--headless", "--path", project] + list(args), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.lines, self.log = queue.Queue(), []
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for raw in self.process.stdout:
            line = raw.decode(errors="replace").rstrip()
            self.log.append(line)
            self.lines.put(line)

    def wait_for(self, text, seconds):
        """The first new line containing the text, or None."""
        end = time.time() + seconds
        while time.time() < end:
            try:
                line = self.lines.get(timeout=0.02)
            except queue.Empty:
                continue
            if text in line:
                return line
        return None


def save(text):
    with open(script, "w") as f:
        f.write(text)
    return time.time()


failures = []


def check(ok, what):
    print(("ok: " if ok else "FAILED: ") + what)
    if not ok:
        failures.append(what)


save(SOURCE.format(1))
editor = Godot("--editor")
game = None
try:
    end = time.time() + 30
    while not os.path.exists(current) and time.time() < end:
        time.sleep(0.05)
    check(os.path.exists(current), "opening the editor builds the scripts")
    game = Godot("--script", "res://tests/slice_game.gd")
    check(game.wait_for("x=1", 10), "the game runs them")

    times = []
    for x in range(2, 7):
        start = save(SOURCE.format(x))
        seen = game.wait_for("x={}".format(x), 6)
        times.append(time.time() - start if seen else 99)
        time.sleep(0.3 + 0.07 * x)
    times.sort()
    check(times[2] < 2, "a saved change reaches the running game in under 2 s: median {:.2f}, worst {:.2f}".format(times[2], times[-1]))

    save(SOURCE.format("nope"))
    check(editor.wait_for("res://scripts/player.mojo:16:", 6), "a mistake is shown with its file and line")
    while not game.lines.empty():
        game.lines.get()
    before, after = game.wait_for("beat", 2), game.wait_for("beat", 2)
    check(before and after and before != after, "the game keeps running the last good build: {} then {}".format(before, after))

    save(SOURCE.format(9))
    check(game.wait_for("x=9", 6), "the next good save takes over")
    check(float(game.wait_for("beat", 2).split("=")[1]) > 5, "_time carried over through every reload")
    for name, run in (("editor", editor), ("game", game)):
        check(run.process.poll() is None, "the {} is still running".format(name))
        errors = [line for line in run.log if line.startswith(("ERROR", "SCRIPT ERROR")) and "player.mojo:16:" not in line]
        check(not errors, "the {} logged no other errors {}".format(name, errors or ""))
finally:
    for run in (editor, game):
        if run:
            run.process.terminate()
            try:
                run.process.wait(5)
            except subprocess.TimeoutExpired:
                run.process.kill()
sys.exit(1 if failures else 0)
