#!/usr/bin/env python3
"""OpenGolf on this computer.

    python3 tools/opengolf.py upload     copy sessions from the phone (USB)
    python3 tools/opengolf.py serve      open the dashboard

Run with no command for the full list. Nothing to install: it uses only
what Python already includes, plus adb for the phone.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from opengolf.cli import main  # noqa: E402 (path set first)

if __name__ == "__main__":
    sys.exit(main())
