"""The upload command, end to end, against a stand-in phone.

    python3 -m unittest discover -s tools/tests
"""
import contextlib
import io
import json
import os
import tempfile
import unittest
from pathlib import Path

from test_store import bundle, session, shot

import sys  # noqa: E402

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from opengolf import cli, phone  # noqa: E402
from opengolf.store import Store  # noqa: E402

FAKE_ADB = HERE / "fake_phone.py"


class UploadTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.phone = root / "phone"
        self.data = root / "data"
        box = self.phone / "transfer"
        box.mkdir(parents=True)

        # The phone holds one ended session and one still in progress.
        ended = session("ended", shots=[shot(1), shot(2, 205), shot(3, 210)])
        open_shots = [dict(shot(41, 190), at="2026-12-09T12:00:40.000Z"),
                      dict(shot(42, 195), at="2026-12-09T12:01:30.000Z")]
        later = dict(session("open", shots=open_shots),
                     startedAt="2026-12-09T12:00:00.000Z",
                     endedAt="2026-12-09T12:30:00.000Z")
        for record in (ended, later):
            (self.phone / "db" / record["id"]).mkdir(parents=True)
        data = bundle(ended)
        data["hasOpenSession"] = True
        data["openSession"] = later       # the fake app's stand-in for its database
        (box / "pending.opengolf").write_text(json.dumps(data))

    def tearDown(self):
        self.tmp.cleanup()

    def upload(self, *arguments, connected=True, installed=True, answers=True):
        """Runs the real upload command against the fake phone."""
        environment = {
            "OPENGOLF_ADB": str(FAKE_ADB),
            "FAKE_PHONE": str(self.phone),
            "OPENGOLF_DATA_DIR": str(self.data),
            "FAKE_PHONE_CONNECTED": "1" if connected else "0",
            "FAKE_INSTALLED": "1" if installed else "0",
            "FAKE_ANSWERS": "1" if answers else "0",
        }
        old = {key: os.environ.get(key) for key in environment}
        os.environ.update(environment)
        out = io.StringIO()      # both streams: reasons go to stderr
        waits = (phone.ANSWER_SECONDS, phone.TIDY_SECONDS)
        phone.ANSWER_SECONDS = phone.TIDY_SECONDS = 1   # answer at once or never
        try:
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
                code = cli.main(["upload", *arguments])
        finally:
            phone.ANSWER_SECONDS, phone.TIDY_SECONDS = waits
            for key, value in old.items():
                if value is None:
                    os.environ.pop(key, None)
                else:
                    os.environ[key] = value
        return code, out.getvalue()

    def on_phone(self):
        path = self.phone / "transfer" / "pending.opengolf"
        return json.loads(path.read_text()) if path.exists() else None

    def on_computer(self):
        store = Store(self.data / "sessions.db")
        try:
            return [(s["id"], s["shots"]) for s in store.sessions()]
        finally:
            store.close()

    def test_uploads_everything_and_the_phone_lets_go(self):
        code, out = self.upload()

        self.assertEqual(code, 0, out)
        self.assertIn("Added 2 session(s) and 5 shot(s)", out)
        self.assertIn("Phone tidied: 2 session(s) removed", out)
        self.assertEqual(self.on_computer(), [("ended", 3), ("open", 2)])
        self.assertEqual(self.on_phone()["sessions"], [])
        self.assertFalse((self.phone / "db" / "ended").exists())
        # The file as it arrived is kept as a second copy.
        self.assertEqual(len(list((self.data / "received").glob("*.opengolf"))), 1)

    def test_uploading_again_has_nothing_to_do(self):
        self.upload()
        code, out = self.upload()

        self.assertEqual(code, 0, out)
        self.assertIn("Nothing new to add", out)

    def test_locked_phone_still_uploads_what_it_can(self):
        code, out = self.upload(answers=False)

        self.assertEqual(code, 0, out)
        self.assertIn("did not answer", out)
        self.assertEqual(self.on_computer(), [("ended", 3)])
        self.assertIn("the next time OpenGolf is open", out)

        # Once the phone answers again, the rest comes across.
        code, out = self.upload()
        self.assertEqual(code, 0, out)
        self.assertEqual(self.on_computer(), [("ended", 3), ("open", 2)])
        self.assertEqual(self.on_phone()["sessions"], [])

    def test_keep_open_leaves_the_session_in_progress_alone(self):
        code, out = self.upload("--keep-open")

        self.assertEqual(code, 0, out)
        self.assertEqual(self.on_computer(), [("ended", 3)])
        self.assertTrue(self.on_phone()["hasOpenSession"])

    def test_says_so_when_no_phone_is_connected(self):
        code, out = self.upload(connected=False)

        self.assertEqual(code, 1)
        self.assertIn("No phone found", out)
        self.assertEqual(self.on_computer(), [])

    def test_says_so_when_the_app_is_missing(self):
        code, out = self.upload(installed=False)

        self.assertEqual(code, 1)
        self.assertIn("not installed", out)


if __name__ == "__main__":
    unittest.main()
