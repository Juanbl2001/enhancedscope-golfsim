"""The import rules, run against a real SQLite file in a temporary folder.

    python3 -m unittest discover -s tools/tests
"""
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from opengolf import store as store_module  # noqa: E402
from opengolf.store import BundleError, Store  # noqa: E402

DAY = "2026-12-09T10:{minute:02d}:00.000Z"


def shot(n: int, carry: float = 200, **overrides) -> dict:
    return {
        "id": f"shot_{n}",
        "at": DAY.format(minute=n),
        "clubId": "driver",
        "club": "Driver",
        "ballMph": 140.0,
        "clubMph": 98.0,
        "carryYd": carry,
        "totalYd": carry + 22,
        "launch": 13.2,
        "apexFt": 82.0,
        "spin": 2600,
        "offlineYd": 2.5,
        "sideYd": None,
        **overrides,
    }


def session(session_id: str = "s1", shots=None, **overrides) -> dict:
    return {
        "id": session_id,
        "source": "mock",
        "startedAt": "2026-12-09T10:00:00.000Z",
        "endedAt": "2026-12-09T11:00:00.000Z",
        "shots": shots if shots is not None else [shot(1), shot(2, 205)],
        **overrides,
    }


def bundle(*sessions: dict) -> dict:
    return {
        "format": "opengolf-sessions",
        "version": 1,
        "app": "0.1.0",
        "exportedAt": "2026-12-09T12:00:00.000Z",
        "hasOpenSession": False,
        "sessions": list(sessions),
    }


class StoreTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.store = Store(Path(self.tmp.name) / "sessions.db")

    def tearDown(self):
        self.store.close()
        self.tmp.cleanup()

    def test_stores_a_bundle_and_reads_it_back(self):
        result = self.store.import_bundle(bundle(session()))

        self.assertEqual(
            (result.added_sessions, result.added_shots, result.stored),
            (1, 2, 1),
        )
        listed = self.store.sessions()
        self.assertEqual(len(listed), 1)
        self.assertEqual(listed[0]["shots"], 2)
        self.assertEqual(listed[0]["clubs"], [{"id": "driver", "label": "Driver", "shots": 2}])

        shots = self.store.shots(session="s1")
        self.assertEqual([s["carryYd"] for s in shots], [200.0, 205.0])
        self.assertEqual(shots[0]["smash"], round(140 / 98, 3))
        self.assertEqual(self.store.shots(club="5i"), [])

    def test_importing_the_same_bundle_again_adds_nothing(self):
        self.store.import_bundle(bundle(session()))
        again = self.store.import_bundle(bundle(session()))
        self.assertEqual((again.added_sessions, again.added_shots), (0, 0))
        self.assertEqual(len(self.store.shots()), 2)

    def test_completes_a_session_that_arrived_with_fewer_shots(self):
        self.store.import_bundle(bundle(session(shots=[shot(1)])))
        result = self.store.import_bundle(bundle(session()))

        self.assertEqual((result.added_sessions, result.added_shots), (0, 1))
        self.assertEqual(result.completed_sessions, 1)
        self.assertEqual(len(self.store.shots()), 2)

    def test_refuses_a_damaged_bundle_and_stores_nothing(self):
        broken = [
            {"format": "something-else"},
            {**bundle(), "version": 99},
            {**bundle(), "sessions": "nope"},
            bundle(session(endedAt=None)),
            bundle(session(shots=[{"id": "x", "clubId": "driver"}])),
            bundle(session(source="guess")),
            bundle(session(shots=[shot(1, ballMph="fast")])),
            bundle(session(shots=[shot(1), shot(1)])),
            bundle(session(), session()),
        ]
        for bad in broken:
            with self.subTest(bad=json.dumps(bad)[:60]):
                with self.assertRaises(BundleError):
                    self.store.import_bundle(bad)
                self.assertEqual(self.store.sessions(), [])

    def test_one_bad_session_does_not_block_the_others(self):
        # The second session claims a shot id the first one already has.
        good = session("s1")
        bad = session("bad", shots=[shot(9), shot(1)])

        result = self.store.import_bundle(bundle(good, bad))

        self.assertEqual(result.session_ids, ["s1"])
        self.assertEqual([f[0] for f in result.failed], ["bad"])
        self.assertEqual(len(self.store.shots()), 2)

    def test_progress_is_one_line_per_session_for_a_club(self):
        wedge = shot(4, 90, clubId="sw", club="Sand Wedge")
        self.store.import_bundle(bundle(session("s1", shots=[shot(1), shot(2, 210)])))
        self.store.import_bundle(bundle(session("s2", shots=[shot(3, 220), wedge])))

        rows = self.store.progress("driver")

        self.assertEqual([r["sessionId"] for r in rows], ["s1", "s2"])
        self.assertEqual([r["shots"] for r in rows], [2, 1])
        self.assertEqual([r["avgCarry"] for r in rows], [205.0, 220.0])
        self.assertEqual(self.store.progress("sw")[0]["shots"], 1)

    def test_an_export_can_be_imported_into_a_fresh_store(self):
        self.store.import_bundle(bundle(session(), session("s2", shots=[shot(7, 150)])))
        exported = self.store.export_bundle()

        other = Store(Path(self.tmp.name) / "copy.db")
        try:
            result = other.import_bundle(exported)
            self.assertEqual(result.stored, 2)
            self.assertEqual(other.sessions(), self.store.sessions())
            self.assertEqual(other.shots(), self.store.shots())
        finally:
            other.close()

    def test_stats_match_the_app_definitions(self):
        self.store.import_bundle(bundle(session()))
        summary = store_module.stats(self.store.shots())
        self.assertEqual(summary["shots"], 2)
        self.assertEqual(summary["avgCarry"], 202.5)
        self.assertEqual(summary["bestCarry"], 205.0)
        self.assertEqual(summary["carrySd"], 3.54)
        self.assertEqual(summary["avgSmash"], 1.429)  # 140 / 98


if __name__ == "__main__":
    unittest.main()
