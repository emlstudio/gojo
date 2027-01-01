"""Runs one headless Godot test: run.py <seconds> <project> <godot args...>

The test must print TEST DONE. It announces each error it causes on purpose with
EXPECT_ERROR <text>; any other error, or a missing one, fails the run.
"""
import os
import re
import subprocess
import sys
import threading

GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot" if sys.platform == "darwin" else "godot")


def problems(output, code):
    found = [line for line in output.splitlines() if line.startswith("FAILED")]
    errors = [e for e in re.findall(r"^(?:SCRIPT |USER )?ERROR: (.*)$", output, re.M)]
    for text in re.findall(r"^EXPECT_ERROR (.*)$", output, re.M):
        match = next((e for e in errors if text in e), None)
        if match is None:
            found.append("missing error: " + text)
        else:
            errors.remove(match)
    found += ["unexpected error: " + e for e in errors]
    if "TEST DONE" not in output:
        found.append("the test did not finish")
    if code != 0:
        found.append("exit code {}".format(code))
    return found


def main():
    seconds, project, args = float(sys.argv[1]), sys.argv[2], sys.argv[3:]
    command = [GODOT, "--headless", "--path", project] + args
    run = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    timer = threading.Timer(seconds, run.kill)
    timer.start()
    lines = []
    for raw in run.stdout:
        lines.append(raw.decode(errors="replace"))
        if lines[-1].startswith("SCRIPT ERROR"):  # the test can't finish, so don't wait for the timeout
            threading.Timer(0.5, run.kill).start()
    code = run.wait()
    timer.cancel()
    output = "".join(lines)
    found = problems(output, code)
    if found:
        print(output)
        print("\n".join(found))
        sys.exit(1)
    print("ok: godot {}".format(" ".join(args)))


if __name__ == "__main__":
    main()
