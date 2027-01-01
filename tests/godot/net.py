"""Two games that call each other's methods, on this computer only: net.py <project>"""
import socket
import subprocess
import sys
import threading

from run import GODOT, problems

with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as free:
    free.bind(("127.0.0.1", 0))
    port = str(free.getsockname()[1])
command = [GODOT, "--headless", "--path", sys.argv[1], "--script", "res://tests/net.gd", "--"]
games = [(role, subprocess.Popen(command + [role, port], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)) for role in ("server", "client")]
timers = [threading.Timer(40, game.kill) for _, game in games]
for timer in timers:
    timer.start()
failed = False
for role, game in games:
    output = game.communicate()[0].decode(errors="replace")
    found = problems(output, game.returncode)
    if found:
        failed = True
        print("== " + role + "\n" + output + "\n" + "\n".join(found))
for timer in timers:
    timer.cancel()
if failed:
    sys.exit(1)
print("ok: godot multiplayer")
