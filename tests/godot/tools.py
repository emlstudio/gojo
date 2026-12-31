"""Tool scripts in a real editor: normally, and after an editor that didn't close normally.

tools.py <project> <a copy of it>
"""
import os
import subprocess
import sys

from run import GODOT, problems

WARNING = "WARNING: Godot didn't close normally last time"
failed = False


def path(project):
    return os.path.join(project, ".godot/gojo/tools_running")


def start(project):
    return subprocess.Popen([GODOT, "--headless", "--path", project, "--editor"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def finish(run, project, warnings):
    global failed
    try:
        output = run.communicate(timeout=100)[0].decode(errors="replace")
    except subprocess.TimeoutExpired:
        run.kill()
        output = run.communicate()[0].decode(errors="replace")
    found = problems(output, run.returncode)
    if output.count(WARNING) != warnings:
        found.append("{} warnings instead of {}".format(output.count(WARNING), warnings))
    if os.path.exists(path(project)):
        found.append("tools_running is still there after closing normally")
    if found:
        failed = True
        print(output)
        print("\n".join(found))
    else:
        print("ok: tool scripts in {}".format(project))


normal, crashed = sys.argv[1:]
open(os.path.join(crashed, "after_crash"), "w").close()
with open(path(crashed), "w") as f:
    f.write("1")  # a process that is there, but isn't Godot
runs = [(start(normal), normal, 0), (start(crashed), crashed, 1)]
for run in runs:
    finish(*run)
sys.exit(1 if failed else 0)
