"""Minimal QMP client for the test VM: key presses and mouse clicks (screenshots go
through VNC, see vnc-screenshot.py).

Usage:
    qmp.py SOCKET send-key KEY...        (QEMU key names, e.g. meta_l ret)
    qmp.py SOCKET type TEXT              (lowercase letters, digits, space and - . / only)
    qmp.py SOCKET click X Y WIDTH HEIGHT (pixel position on a WIDTHxHEIGHT screen)
"""

import json
import socket
import sys
import time


def command(sock_file, execute, arguments=None):
    msg = {"execute": execute}
    if arguments:
        msg["arguments"] = arguments
    sock_file.write(json.dumps(msg) + "\n")
    sock_file.flush()
    while True:
        reply = json.loads(sock_file.readline())
        if "return" in reply:
            return reply["return"]
        if "error" in reply:
            sys.exit(f"{execute}: {reply['error']['desc']}")
        # Anything else is an asynchronous event; skip it.


def main():
    path, action, *args = sys.argv[1:]
    with socket.socket(socket.AF_UNIX) as sock:
        sock.connect(path)
        sock_file = sock.makefile("rw")
        sock_file.readline()  # greeting
        command(sock_file, "qmp_capabilities")
        if action == "send-key":
            keys = [{"type": "qcode", "data": key} for key in args]
            command(sock_file, "send-key", {"keys": keys})
        elif action == "type":
            names = {" ": "spc", "-": "minus", ".": "dot", "/": "slash"}
            for char in args[0]:
                key = {"type": "qcode", "data": names.get(char, char)}
                command(sock_file, "send-key", {"keys": [key]})
                time.sleep(0.08)  # GUI toolkits drop keys that arrive faster
        elif action == "click":
            x, y, width, height = (int(a) for a in args)
            # virtio-tablet takes absolute coordinates scaled to 0..32767.
            move = [
                {"type": "abs", "data": {"axis": "x", "value": x * 32767 // (width - 1)}},
                {"type": "abs", "data": {"axis": "y", "value": y * 32767 // (height - 1)}},
            ]
            command(sock_file, "input-send-event", {"events": move})
            for down in (True, False):
                button = {"type": "btn", "data": {"button": "left", "down": down}}
                command(sock_file, "input-send-event", {"events": [button]})
        else:
            sys.exit(f"unknown action {action}")


main()
