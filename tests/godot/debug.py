"""Breakpoints, through the debugger that Godot has for the terminal: debug.py <project>"""
import re
import subprocess
import sys
import threading

from run import GODOT, problems

project = sys.argv[1]
script = "res://scripts/walker.mojo"
source = open(project + "/scripts/walker.mojo").read().split("\n")
failed = []


def line(mark):
    return next(i for i, text in enumerate(source, 1) if text.endswith("# " + mark))


def debug(marks, commands, *more):
    """What is shown after each command, first what is shown when the game stops."""
    places = ",".join("{}:{}".format(script, line(mark)) for mark in marks)
    command = [GODOT, "--headless", "--path", project, "-d"] + (["-b", places] if places else []) + ["--script", "res://tests/debug.gd", "--"] + list(more)
    run = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    timer = threading.Timer(30, run.kill)
    timer.start()
    output = run.communicate("".join(c + "\n" for c in commands).encode())[0].decode(errors="replace")
    timer.cancel()
    if more:
        output = "EXPECT_ERROR res://scripts/walker.mojo:{}: index 7 is out of bounds\n".format(line("MISTAKE")) + output
    failed.extend(problems(output, run.returncode))
    parts = output.split("debug> ")
    check(len(parts) == len(commands) + 1, "{} commands were used, not {}:\n{}".format(len(parts) - 1, len(commands), output))
    return parts + [""] * (len(commands) + 1 - len(parts))


def check(good, what):
    if not good:
        failed.append("FAILED: " + what)


def at(text, mark, method):
    check("*Frame 0 - {}:{} in function '{}'".format(script, line(mark), method) in text, "stops at {} in {}: {}".format(mark, method, text))


shown = debug(["FIRST"], ["bt", "mv", "n", "n", "mv", "c"])
at(shown[0], "FIRST", "walk")
check("Reason: 'Breakpoint'" in shown[0], "says why")
check("Frame 1" not in shown[1], "walk is the only method running: " + shown[1])
check("steps: 0" in shown[2] and re.search(r'title: "?none', shown[2]), "shows the fields before the line has run: " + shown[2])
at(shown[4], "LOOP", "walk")
check(re.search(r'title: "?walking', shown[5]), "and after: " + shown[5])
check("AT 3.0 done" in shown[6], "then goes on: " + shown[6])

shown = debug(["LOOP"], ["c", "c", "mv", "c"])
for part in shown[:3]:
    at(part, "LOOP", "walk")
check("steps: 2" in shown[3], "stops each time round: " + shown[3])

shown = debug(["MOVE"], ["bt", "fr 1", "mv", "o", "c"])
at(shown[0], "MOVE", "move")
check("Frame 1 - {}:{} in function 'walk'".format(script, line("CALL")) in shown[1], "shows who called: " + shown[1])
check("Frame 2" not in shown[1], "but not methods that have returned: " + shown[1])

check("steps: 3" in shown[3], "with its fields: " + shown[3])

shown = debug(["CALL"], ["s", "mv", "s", "c"])
at(shown[1], "IN PACE", "twice")
check("steps" not in shown[2], "a struct that isn't the script doesn't show the script's fields: " + shown[2])
at(shown[3], "MOVE", "move")

shown = debug(["CALL"], ["n", "c"])
at(shown[1], "AFTER", "walk")

shown = debug(["CAUGHT"], ["bt", "c"])
at(shown[0], "CAUGHT", "risky")
check("Frame 1" not in shown[1], "a method that raised isn't running any more: " + shown[1])

shown = debug(["COUNT"], ["lv", "c", "lv", "s", "lv", "c", "c"])
for name in ("by: 5", "label: up", "total: 0", "i: 0", "half: 0", "places: []"):
    check(name in shown[1], "the variables show {}: {}".format(name, shown[1]))
check("pace" not in shown[1], "but not what Godot and text can't show: " + shown[1])
for name in ("total: 5", "i: 1", "half: 0.5", "(0.0, 1.0)"):
    check(name in shown[3], "they change: {}: {}".format(name, shown[3]))
check("total: 10" in shown[5], "and when stepping: " + shown[5])
shown = debug(["COUNTED"], ["lv", "c"])
check("total: 15" in shown[1] and "half" not in shown[1] and "places" not in shown[1], "only those that are still there: " + shown[1])
check("COUNTED 20" in shown[2], "and looking changes nothing: " + shown[2])
shown = debug(["MOVE"], ["lv", "fr 1", "lv", "c"])
check("distance: 3" in shown[1], "an argument: " + shown[1])
check("distance" not in shown[3], "belongs to its own method: " + shown[3])

debug([], [])

for marks in ([], ["FIRST"]):  # with and without breakpoints
    first = ["c"] * len(marks)
    shown = debug(marks, first + ["bt", "mv", "c"], "stumble")[len(first):]
    at(shown[0], "MISTAKE", "stumble")
    check("index 7 is out of bounds" in shown[0], "a mistake stops the game, and says why: " + shown[0])
    check("Frame 1" not in shown[1] and "steps: 3" in shown[2], "with the script's fields: " + shown[2])
    check("AFTER 3" in shown[3], "then the game goes on: " + shown[3])

print("\n".join(failed) if failed else "ok: godot breakpoints")
sys.exit(1 if failed else 0)
