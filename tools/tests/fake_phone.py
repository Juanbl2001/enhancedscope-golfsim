#!/usr/bin/env python3
"""Stands in for adb and the phone, for testing the upload command.

It is run in place of adb (through OPENGOLF_ADB) and answers the same
commands. A folder plays the phone's storage, so the transfer box is a
real folder and the handshake is the real one.

    FAKE_PHONE      the folder that plays the phone
    FAKE_INSTALLED  "0" to pretend OpenGolf is not installed
    FAKE_ANSWERS    "0" to pretend the app never handles a command
                    (as when the phone is locked)
"""
import json
import os
import shutil
import sys

PHONE = os.environ["FAKE_PHONE"]
BOX = os.path.join(PHONE, "transfer")
PENDING = os.path.join(BOX, "pending.opengolf")
COMMAND = os.path.join(BOX, "from-pc.json")


def local(path):
    """A path on the real phone -> the same place in the fake folder."""
    prefix = "/sdcard/Android/data/com.shotscope.lm1_sim/files"
    return path.replace(prefix, PHONE, 1)


def app_runs():
    """What the real app does when it comes to the foreground: handle the
    PC's command, rewrite the pending file, then remove the command."""
    if os.environ.get("FAKE_ANSWERS") == "0" or not os.path.exists(COMMAND):
        return
    with open(COMMAND) as handle:
        command = json.load(handle)
    if not os.path.exists(PENDING):
        os.remove(COMMAND)
        return
    with open(PENDING) as handle:
        bundle = json.load(handle)

    if command.get("endSession") and bundle.get("openSession"):
        # The session in progress is now ended, so it can be uploaded.
        bundle["sessions"].append(bundle.pop("openSession"))
        bundle["hasOpenSession"] = False
    kept = [s for s in bundle["sessions"] if s["id"] not in command.get("ack", [])]
    for old in bundle["sessions"]:
        if old not in kept:   # acknowledged: the phone lets it go
            shutil.rmtree(os.path.join(PHONE, "db", old["id"]), ignore_errors=True)
    bundle["sessions"] = kept
    with open(PENDING, "w") as handle:
        json.dump(bundle, handle)
    os.remove(COMMAND)


def main():
    args = sys.argv[1:]
    if args and args[0] == "-s":
        args = args[2:]
    verb, rest = args[0], args[1:]

    if verb == "devices":
        if os.environ.get("FAKE_PHONE_CONNECTED", "1") == "0":
            return
        print("List of devices attached\n\nFAKE123\tdevice")
    elif verb == "shell":
        command = " ".join(rest)
        if command.startswith("pm path"):
            if os.environ.get("FAKE_INSTALLED") != "0":
                print(f"package:/data/app/opengolf/base.apk")
        elif command.startswith("test -e"):
            path = local(command.split("'")[1])
            if os.path.exists(path):
                print("yes")
        elif command.startswith("mkdir"):
            os.makedirs(local(command.split("'")[1]), exist_ok=True)
        elif command.startswith("mv"):
            _, source, target = command.split()
            os.replace(local(source.strip("'")), local(target.strip("'")))
        elif command.startswith("am start"):
            app_runs()
    elif verb == "push":
        shutil.copyfile(rest[0], local(rest[1]))
    elif verb == "exec-out":
        path = local(rest[0].split("'")[1])
        if os.path.exists(path):
            with open(path, "rb") as handle:
                sys.stdout.buffer.write(handle.read())


if __name__ == "__main__":
    main()
