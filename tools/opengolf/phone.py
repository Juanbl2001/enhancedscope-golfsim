"""Talking to the phone over USB, through the transfer box.

The OpenGolf app keeps one folder that adb can read and write without
rooting the phone:

    pending.opengolf  written by the app: every ended session still on it
    from-pc.json      written here: a command for the app

The app removes a command only after acting on it, so "the file is gone"
means the work is done. See the app's `lib/storage/transfer_box.dart`.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

PACKAGE = "com.shotscope.lm1_sim"
ACTIVITY = f"{PACKAGE}/.MainActivity"
BOX = f"/sdcard/Android/data/{PACKAGE}/files/transfer"
PENDING = f"{BOX}/pending.opengolf"
COMMAND = f"{BOX}/from-pc.json"

# How long to wait for the app to handle a command. It checks for one
# every couple of seconds while it is showing.
ANSWER_SECONDS = 30
TIDY_SECONDS = 20


class PhoneError(Exception):
    """The phone cannot be reached, or asked something it will not do."""


def _find_adb() -> str:
    override = os.environ.get("OPENGOLF_ADB")
    if override:
        return override
    candidates = [
        Path(os.environ.get("ANDROID_HOME", "")) / "platform-tools" / "adb",
        Path.home() / "Android" / "Sdk" / "platform-tools" / "adb",
    ]
    for candidate in candidates:
        if str(candidate) and candidate.is_file():
            return str(candidate)
    found = shutil.which("adb")
    if found:
        return found
    raise PhoneError(
        "adb was not found. Set ANDROID_HOME to your Android SDK folder "
        "(for example ~/Android/Sdk)."
    )


class Phone:
    """The connected phone running OpenGolf."""

    def __init__(self, adb: str, serial: str | None):
        self.adb = adb
        self.serial = serial

    # ---- connecting ----

    @classmethod
    def connect(cls, serial: str | None = None) -> "Phone":
        """Finds exactly one phone, or explains what is wrong."""
        adb = _find_adb()
        listed = subprocess.run(
            [adb, "devices"], capture_output=True, text=True, check=True
        ).stdout.splitlines()[1:]
        ready = {}
        for line in listed:
            parts = line.split()
            if len(parts) == 2:
                ready[parts[0]] = parts[1]
        if serial:
            state = ready.get(serial)
            if state != "device":
                raise PhoneError(f"Phone {serial} is not ready ({state}).")
            return cls(adb, serial)
        usable = [s for s, state in ready.items() if state == "device"]
        if not usable:
            if any(state == "unauthorized" for state in ready.values()):
                raise PhoneError(
                    "The phone has not allowed this computer. Unlock it and "
                    "tap Allow on the USB debugging prompt."
                )
            raise PhoneError(
                "No phone found. Connect it by USB, turn on USB debugging "
                "in the phone's developer options, and try again."
            )
        if len(usable) > 1:
            raise PhoneError(
                "Several phones are connected. Choose one with --serial: "
                + ", ".join(usable)
            )
        return cls(adb, usable[0])

    def _run(self, *args: str, check: bool = True,
             timeout: float = 30) -> subprocess.CompletedProcess:
        command = [self.adb]
        if self.serial:
            command += ["-s", self.serial]
        result = subprocess.run(
            command + list(args), capture_output=True, timeout=timeout
        )
        if check and result.returncode != 0:
            detail = result.stderr.decode(errors="replace").strip()
            raise PhoneError(f"adb {' '.join(args)} failed: {detail}")
        return result

    # ---- checks ----

    def require_app(self) -> None:
        installed = self._run("shell", "pm", "path", PACKAGE, check=False)
        if not installed.stdout.strip():
            raise PhoneError(
                "OpenGolf is not installed on this phone, or its files are "
                "not reachable. Install the release build first."
            )

    def file_exists(self, remote: str) -> bool:
        result = self._run("shell", f"test -e '{remote}' && echo yes",
                           check=False)
        return b"yes" in result.stdout

    # ---- transfer box ----

    def read_pending(self) -> bytes | None:
        """The pending sessions file, or None when the app has not written
        one yet."""
        result = self._run("exec-out", f"cat '{PENDING}' 2>/dev/null",
                           check=False)
        data = result.stdout.strip()
        return data if data.startswith(b"{") else None

    def send_command(self, command: dict) -> None:
        """Leaves a command for the app. Written under a temporary name
        and renamed, so the app never reads a half-written file."""
        with tempfile.NamedTemporaryFile("w", suffix=".json",
                                         delete=False) as handle:
            json.dump(command, handle)
            local = handle.name
        try:
            # The folder exists once the app has written its first bundle;
            # create it so a command can also be the first thing to arrive.
            self._run("shell", f"mkdir -p '{BOX}'")
            self._run("push", local, f"{COMMAND}.tmp")
        finally:
            os.unlink(local)
        self._run("shell", f"mv '{COMMAND}.tmp' '{COMMAND}'")

    def open_app(self) -> None:
        """Brings OpenGolf to the front: it answers the PC while it is
        showing."""
        self._run("shell", "am", "start", "-n", ACTIVITY)

    def wait_for_command_done(self, seconds: float | None = None) -> bool:
        """Waits until the app has handled the command. False on timeout."""
        deadline = time.monotonic() + (ANSWER_SECONDS if seconds is None else seconds)
        while time.monotonic() < deadline:
            if not self.file_exists(COMMAND):
                return True
            time.sleep(0.5)
        return not self.file_exists(COMMAND)
