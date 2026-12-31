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


def debug(marks, commands):
    """What is shown after each command, first what is shown when the game stops."""
    places = ",".join("{}:{}".format(script, line(mark)) for mark in marks)
    command = [GODOT, "--headless", "--path", project, "-d"] + (["-b", places] if places else []) + ["--script", "res://tests/debug.gd"]
    run = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    timer = threading.Timer(30, run.kill)
    timer.start()
    output = run.communicate("".join(c + "\n" for c in commands).encode())[0].decode(errors="replace")
    timer.cancel()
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

debug([], [])

print("\n".join(failed) if failed else "ok: godot breakpoints")
sys.exit(1 if failed else 0)
