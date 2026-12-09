"""Command line: `python3 tools/opengolf.py <command>`.

  upload    Copy the sessions saved on the phone to this computer
  import    Add sessions from a file (a backup, or one saved by hand)
  list      Show the sessions on this computer
  serve     Open the dashboard
  export    Save everything to one file, as a backup
"""
from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

from . import phone, store
from .server import DEFAULT_PORT, serve
from .store import BundleError, Store

def cmd_upload(args: argparse.Namespace) -> int:
    """Phone -> computer, in three steps: end the open session, import,
    then tell the phone which sessions it may delete."""
    store_ = Store.open()
    try:
        device = phone.Phone.connect(args.serial)
        device.require_app()

        open_session = False
        if not args.keep_open:
            # Ending first means everything hit so far is included. The
            # app answers only while it is showing.
            device.send_command({"endSession": True, "ack": []})
            device.open_app()
            if not device.wait_for_command_done():
                open_session = True
                print(
                    "OpenGolf did not answer, so the session in progress is "
                    "not included. The phone may be locked, or the app may "
                    "not be in front. Everything else is still uploaded."
                )

        raw = device.read_pending()
        if raw is None:
            print(
                "OpenGolf has not saved any sessions on this phone yet. "
                "Hit a few shots and end the session first."
            )
            return 0
        result = _store_and_report(store_, raw)
        _report(result)

        if result.stored:
            _keep_copy(raw)
            device.send_command({"endSession": False,
                                 "ack": result.session_ids})
            device.open_app()
            if device.wait_for_command_done(phone.TIDY_SECONDS):
                print(
                    f"Phone tidied: {result.stored} session(s) removed from it."
                )
            else:
                print(
                    f"{result.stored} session(s) will be removed from the "
                    "phone the next time OpenGolf is open there."
                )
        if open_session:
            print(
                "Open OpenGolf on the phone to end the session in progress, "
                "then run upload again to include it."
            )
        return 1 if result.failed else 0
    finally:
        store_.close()


def cmd_import(args: argparse.Namespace) -> int:
    store_ = Store.open()
    try:
        failed = False
        for name in args.files:
            raw = Path(name).read_bytes()
            print(Path(name).name)
            failed |= not _report(store_.import_bundle(json.loads(raw)))
        return 1 if failed else 0
    except (json.JSONDecodeError, OSError) as error:
        return _fail(str(error))
    finally:
        store_.close()


def cmd_list(args: argparse.Namespace) -> int:
    store_ = Store.open()
    try:
        sessions = store_.sessions()
        if not sessions:
            print(f"No sessions yet. {store_.path}")
            return 0
        print(f"{'Date':<17} {'Shots':>5}  {'Source':<6} Clubs")
        for session in sessions:
            when = datetime.fromisoformat(session["startedAt"]).astimezone()
            clubs = ", ".join(c["label"] for c in session["clubs"])
            print(f"{when:%Y-%m-%d %H:%M}  {session['shots']:>5}  "
                  f"{session['source']:<6} {clubs}")
        print(f"\n{len(sessions)} session(s), "
              f"{sum(s['shots'] for s in sessions)} shots in {store_.path}")
        return 0
    finally:
        store_.close()


def cmd_serve(args: argparse.Namespace) -> int:
    store_ = Store.open()
    try:
        serve(store_, args.port, open_browser=not args.no_browser)
    finally:
        store_.close()
    return 0


def cmd_export(args: argparse.Namespace) -> int:
    store_ = Store.open()
    try:
        target = Path(args.file)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(store_.export_bundle(), indent=1) + "\n")
        sessions = store_.sessions()
        print(f"Saved {len(sessions)} session(s), "
              f"{sum(s['shots'] for s in sessions)} shots to {target}")
        return 0
    except OSError as error:
        return _fail(str(error))
    finally:
        store_.close()


# ---- helpers ----


def _store_and_report(store_: Store, raw: bytes) -> store.ImportResult:
    """Imports a bundle's bytes, or stops with a plain reason."""
    try:
        return store_.import_bundle(json.loads(raw))
    except json.JSONDecodeError as error:
        raise SystemExit(_fail(
            f"The sessions file from the phone is damaged: {error}"))
    except BundleError as error:
        raise SystemExit(_fail(
            f"The sessions file from the phone was refused: {error}"))


def _report(result: store.ImportResult) -> bool:
    """Prints what an import did. False when something was refused."""
    fresh = result.added_sessions + result.added_shots + result.completed_sessions
    if fresh == 0 and not result.failed:
        print("Nothing new to add: these sessions are already on this computer.")
    else:
        print(f"Added {result.added_sessions} session(s) and "
              f"{result.added_shots} shot(s) to this computer.")
        if result.completed_sessions:
            print(f"Completed {result.completed_sessions} session(s) that "
                  "had been uploaded with fewer shots.")
    for session_id, reason in result.failed:
        print(f"REFUSED session {session_id}: {reason}. It stays on the phone.",
              file=sys.stderr)
    return not result.failed


def _keep_copy(raw: bytes) -> None:
    """Keeps the file exactly as it arrived, as a second copy of the data."""
    folder = store.data_dir() / "received"
    folder.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S")
    (folder / f"{stamp}-phone.opengolf").write_bytes(raw)


def _fail(reason: str) -> int:
    print(reason, file=sys.stderr)
    return 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="opengolf.py", description="OpenGolf on this computer."
    )
    commands = parser.add_subparsers(dest="command", required=True)

    upload = commands.add_parser(
        "upload", help="copy saved sessions from the phone to this computer"
    )
    upload.add_argument("--serial", help="which phone, when several are plugged in")
    upload.add_argument(
        "--keep-open", action="store_true",
        help="leave the session in progress alone (it is not uploaded)",
    )
    upload.set_defaults(run=cmd_upload)

    import_ = commands.add_parser("import", help="add sessions from a file")
    import_.add_argument("files", nargs="+", help="sessions file(s) to add")
    import_.set_defaults(run=cmd_import)

    commands.add_parser("list", help="show the sessions on this computer").set_defaults(
        run=cmd_list
    )

    serve_ = commands.add_parser("serve", help="open the dashboard")
    serve_.add_argument("--port", type=int, default=DEFAULT_PORT)
    serve_.add_argument("--no-browser", action="store_true",
                        help="do not open a browser window")
    serve_.set_defaults(run=cmd_serve)

    export = commands.add_parser("export", help="save everything to one file")
    export.add_argument("file", help="where to write the backup")
    export.set_defaults(run=cmd_export)

    args = parser.parse_args(argv)
    try:
        return args.run(args)
    except (phone.PhoneError, store.BundleError) as error:
        return _fail(str(error))
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
