"""The PC's session store: one SQLite file, fed by bundles from the phone.

The file is plain SQLite and can be opened with any database browser.
Distances are yards, speeds mph, launch degrees, apex feet, spin rpm:
the same units the phone stores, whatever the dashboard displays.
"""
from __future__ import annotations

import math
import os
import sqlite3
import threading
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from statistics import mean, stdev

FORMAT = "opengolf-sessions"

# A bundle with a higher version may mean something this reader does not
# understand, so it is refused rather than misread.
READER_VERSION = 1

SOURCES = ("mock", "lm1")

# Every shot must carry what the launch monitor measured.
MEASURED = ("ballMph", "clubMph", "carryYd", "totalYd")

# Values the app estimates; a bundle may leave them out.
MODELED = ("launch", "apexFt", "spin", "offlineYd", "sideYd")

SCHEMA = """
CREATE TABLE IF NOT EXISTS sessions (
    id          TEXT PRIMARY KEY,
    source      TEXT NOT NULL CHECK (source IN ('mock', 'lm1')),
    started_at  TEXT NOT NULL,
    ended_at    TEXT NOT NULL,
    imported_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS shots (
    id          TEXT PRIMARY KEY,
    session_id  TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
    ts          TEXT NOT NULL,
    club_id     TEXT NOT NULL,
    club_label  TEXT NOT NULL,
    ball_mph    REAL NOT NULL,
    club_mph    REAL NOT NULL,
    carry_yd    REAL NOT NULL,
    total_yd    REAL NOT NULL,
    launch      REAL,
    apex_ft     REAL,
    spin        REAL,
    offline_yd  REAL,
    side_yd     REAL
);

CREATE INDEX IF NOT EXISTS shots_by_session ON shots(session_id, ts);
CREATE INDEX IF NOT EXISTS shots_by_club ON shots(club_id, ts);
"""

# Bundle field -> database column.
COLUMNS = {
    "ballMph": "ball_mph",
    "clubMph": "club_mph",
    "carryYd": "carry_yd",
    "totalYd": "total_yd",
    "launch": "launch",
    "apexFt": "apex_ft",
    "spin": "spin",
    "offlineYd": "offline_yd",
    "sideYd": "side_yd",
}


class BundleError(ValueError):
    """A bundle (or one session in it) that the store refuses."""


def data_dir() -> Path:
    """Where OpenGolf keeps its files on this computer."""
    override = os.environ.get("OPENGOLF_DATA_DIR")
    if override:
        return Path(override).expanduser()
    xdg = os.environ.get("XDG_DATA_HOME")
    base = Path(xdg).expanduser() if xdg else Path.home() / ".local" / "share"
    return base / "opengolf"


def _date(value: object, what: str) -> datetime:
    if isinstance(value, str):
        try:
            parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
        except ValueError:
            parsed = None
        if parsed is not None:
            if parsed.tzinfo is None:
                raise BundleError(f"{what} has no time zone")
            return parsed.astimezone(timezone.utc)
    raise BundleError(f"{what} is not a date: {value!r}")


def _number(value: object, what: str, *, required: bool) -> float | None:
    if value is None:
        if required:
            raise BundleError(f"{what} is missing")
        return None
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise BundleError(f"{what} is not a number: {value!r}")
    if not math.isfinite(value):
        raise BundleError(f"{what} is not a finite number")
    return float(value)


def _object(value: object, what: str) -> dict:
    if not isinstance(value, dict):
        raise BundleError(f"{what} is not an object")
    return value


def _text(value: object, what: str) -> str:
    if isinstance(value, str) and value.strip():
        return value
    raise BundleError(f"{what} is missing")


# ---------------------------------------------------------------- reading


def read_bundle(data: object) -> list[dict]:
    """Validates a decoded bundle and returns its sessions, oldest first.

    Raises [BundleError] describing the first problem found. Nothing is
    read partially: a bundle is either understood whole or refused.
    """
    bundle = _object(data, "The file")
    if bundle.get("format") != FORMAT:
        raise BundleError("Not an OpenGolf sessions file")
    version = bundle.get("version")
    if (
        isinstance(version, bool)
        or not isinstance(version, int)
        or version > READER_VERSION
    ):
        raise BundleError(
            f"Unsupported sessions file version: {version!r} "
            f"(this computer understands up to {READER_VERSION})"
        )
    raw_sessions = bundle.get("sessions")
    if not isinstance(raw_sessions, list):
        raise BundleError("The file has no sessions list")

    sessions: list[dict] = []
    seen: set[str] = set()
    for index, item in enumerate(raw_sessions):
        what = f"Session {index + 1}"
        source = _object(item, what)
        session_id = _text(source.get("id"), f"{what}: id")
        what = f"Session {session_id}"
        if session_id in seen:
            raise BundleError(f"{what} appears twice in the file")
        seen.add(session_id)

        kind = source.get("source")
        if kind not in SOURCES:
            raise BundleError(f"{what} has an unknown source: {kind!r}")
        started = _date(source.get("startedAt"), f"{what}: start time")
        ended = _date(source.get("endedAt"), f"{what}: end time")
        if ended < started:
            raise BundleError(f"{what} ends before it starts")
        raw_shots = source.get("shots")
        if not isinstance(raw_shots, list):
            raise BundleError(f"{what} has no shots list")

        shots: list[dict] = []
        shot_ids: set[str] = set()
        for raw in raw_shots:
            shot = _object(raw, f"{what}: shot")
            shot_id = _text(shot.get("id"), f"{what}: a shot has no id")
            label = f"{what}, shot {shot_id}"
            if shot_id in shot_ids:
                raise BundleError(f"{label} appears twice")
            shot_ids.add(shot_id)
            when = _date(shot.get("at"), f"{label}: time")
            if not started <= when <= ended:
                raise BundleError(f"{label} falls outside its session")
            values = {name: _number(shot.get(name), f"{label}: {name}",
                                    required=name in MEASURED)
                      for name in MEASURED + MODELED}
            shots.append({
                "id": shot_id,
                "ts": when.isoformat(timespec="milliseconds"),
                "club_id": _text(shot.get("clubId"), f"{label}: club"),
                "club_label": _text(shot.get("club"), f"{label}: club name"),
                **{COLUMNS[name]: values[name] for name in COLUMNS},
            })

        sessions.append({
            "id": session_id,
            "source": kind,
            "started_at": started.isoformat(timespec="milliseconds"),
            "ended_at": ended.isoformat(timespec="milliseconds"),
            "shots": shots,
        })
    return sessions


# ------------------------------------------------------------------ store


@dataclass
class _Outcome:
    added: bool
    shots: int
    completed: bool


@dataclass
class ImportResult:
    """What one import did. [failed] sessions were left untouched and are
    not in [session_ids], so the phone keeps them."""

    added_sessions: int = 0
    added_shots: int = 0
    completed_sessions: int = 0
    session_ids: list[str] = field(default_factory=list)
    failed: list[tuple[str, str]] = field(default_factory=list)

    @property
    def stored(self) -> int:
        """Sessions the phone may now delete."""
        return len(self.session_ids)


def stats(shots: list[dict]) -> dict:
    """Summary numbers for shot dictionaries as [Store.shots] returns them,
    in the stored units."""
    def avg(key: str) -> float | None:
        values = [s[key] for s in shots if s[key] is not None]
        return round(mean(values), 2) if values else None

    def spread(key: str) -> float | None:
        values = [s[key] for s in shots if s[key] is not None]
        return round(stdev(values), 2) if len(values) > 1 else None

    carries = [s["carryYd"] for s in shots]
    return {
        "shots": len(shots),
        "avgCarry": avg("carryYd"),
        "bestCarry": round(max(carries), 2) if carries else None,
        "avgTotal": avg("totalYd"),
        "avgBall": avg("ballMph"),
        "avgClub": avg("clubMph"),
        "avgSmash": round(mean(s["ballMph"] / s["clubMph"] for s in shots), 3)
        if shots and all(s["clubMph"] for s in shots) else None,
        "carrySd": spread("carryYd"),
        "avgOffline": avg("offlineYd"),
        "offlineSd": spread("offlineYd"),
    }


class Store:
    """The sessions database on this computer."""

    def __init__(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.path = path
        # One connection, guarded by [lock]: the dashboard server answers
        # on several threads and SQLite connections cannot be shared
        # between them. The timeout waits for another process (the upload
        # command) to finish writing instead of failing at once.
        self.lock = threading.RLock()
        self.db = sqlite3.connect(path, timeout=10, check_same_thread=False)
        self.db.row_factory = sqlite3.Row
        self.db.execute("PRAGMA foreign_keys = ON")
        self.db.executescript(SCHEMA)

    @classmethod
    def open(cls) -> "Store":
        return cls(data_dir() / "sessions.db")

    def close(self) -> None:
        self.db.close()

    # ---- writing ----

    def import_bundle(self, data: object) -> ImportResult:
        """Stores every session of a bundle that passes validation.

        Each session is one transaction. A session that is already here is
        left alone, or completed if the phone has since added shots to it.
        """
        result = ImportResult()
        now = datetime.now(timezone.utc).isoformat(timespec="seconds")
        for session in read_bundle(data):
            try:
                outcome = self._import_session(session, now)
            except (sqlite3.Error, BundleError) as error:
                result.failed.append((session["id"], str(error)))
                continue
            if outcome.added:
                result.added_sessions += 1
            elif outcome.completed:
                result.completed_sessions += 1
            result.added_shots += outcome.shots
            result.session_ids.append(session["id"])
        return result

    def _import_session(self, session: dict, now: str):
        session_id = session["id"]
        shots = session["shots"]
        with self.db:  # one transaction per session
            known = self.db.execute(
                "SELECT 1 FROM sessions WHERE id = ?", (session_id,)
            ).fetchone()
            before = self.db.execute(
                "SELECT COUNT(*) FROM shots WHERE session_id = ?", (session_id,)
            ).fetchone()[0]
            added = known is None
            if added:
                self.db.execute(
                    "INSERT INTO sessions (id, source, started_at, ended_at,"
                    " imported_at) VALUES (?, ?, ?, ?, ?)",
                    (session_id, session["source"], session["started_at"],
                     session["ended_at"], now),
                )
            cursor = self.db.executemany(
                "INSERT OR IGNORE INTO shots (id, session_id, ts, club_id,"
                " club_label, ball_mph, club_mph, carry_yd, total_yd, launch,"
                " apex_ft, spin, offline_yd, side_yd)"
                " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                [
                    (
                        s["id"], session_id, s["ts"], s["club_id"],
                        s["club_label"], s["ball_mph"], s["club_mph"],
                        s["carry_yd"], s["total_yd"], s["launch"],
                        s["apex_ft"], s["spin"], s["offline_yd"], s["side_yd"],
                    )
                    for s in shots
                ],
            )
            stored = self.db.execute(
                "SELECT COUNT(*) FROM shots WHERE session_id = ?", (session_id,)
            ).fetchone()[0]
            if stored != len(shots):
                raise BundleError(
                    f"stored {stored} of {len(shots)} shots"
                    " (a shot id is probably shared with another session)"
                )

        inserted = max(cursor.rowcount, 0)
        return _Outcome(
            added=added,
            shots=inserted,
            completed=not added and 0 < before < len(shots) and inserted > 0,
        )

    # ---- reading ----

    def sessions(self) -> list[dict]:
        """Every session, oldest first, with its shot and club counts."""
        clubs: dict[str, list[dict]] = {}
        for row in self.db.execute(
            "SELECT session_id, club_id, club_label, COUNT(*) AS shots"
            " FROM shots GROUP BY session_id, club_id, club_label"
            " ORDER BY MIN(ts)"
        ):
            clubs.setdefault(row["session_id"], []).append(
                {"id": row["club_id"], "label": row["club_label"],
                 "shots": row["shots"]}
            )
        return [
            {
                "id": row["id"],
                "source": row["source"],
                "startedAt": row["started_at"],
                "endedAt": row["ended_at"],
                "importedAt": row["imported_at"],
                "shots": row["shot_count"],
                "clubs": clubs.get(row["id"], []),
            }
            for row in self.db.execute(
                "SELECT s.*, (SELECT COUNT(*) FROM shots w"
                " WHERE w.session_id = s.id) AS shot_count"
                " FROM sessions s ORDER BY s.started_at"
            )
        ]

    def session_exists(self, session_id: str) -> bool:
        return self.db.execute(
            "SELECT 1 FROM sessions WHERE id = ?", (session_id,)
        ).fetchone() is not None

    def clubs(self) -> list[dict]:
        """Every club seen in any session, by first use."""
        return [
            {"id": row["club_id"], "label": row["club_label"],
             "shots": row["shots"]}
            for row in self.db.execute(
                "SELECT club_id, club_label, COUNT(*) AS shots FROM shots"
                " GROUP BY club_id, club_label ORDER BY MIN(ts)"
            )
        ]

    def shots(self, *, session: str | None = None,
              club: str | None = None) -> list[dict]:
        """Shots in time order, optionally narrowed to one session or club.

        [session] is a session id; [club] a club id.
        """
        sql, params = (
            "SELECT id, session_id, ts, club_id, club_label, ball_mph,"
            " club_mph, carry_yd, total_yd, launch, apex_ft, spin,"
            " offline_yd, side_yd FROM shots"
        ), []
        clauses = []
        if session:
            clauses.append("session_id = ?")
            params.append(session)
        if club:
            clauses.append("club_id = ?")
            params.append(club)
        if clauses:
            sql += " WHERE " + " AND ".join(clauses)
        rows = self.db.execute(sql + " ORDER BY ts", params)
        return [
            {
                "id": r["id"],
                "sessionId": r["session_id"],
                "at": r["ts"],
                "clubId": r["club_id"],
                "club": r["club_label"],
                "ballMph": r["ball_mph"],
                "clubMph": r["club_mph"],
                "smash": round(r["ball_mph"] / r["club_mph"], 3)
                if r["club_mph"] else None,
                "carryYd": r["carry_yd"],
                "totalYd": r["total_yd"],
                "launch": r["launch"],
                "apexFt": r["apex_ft"],
                "spin": r["spin"],
                "offlineYd": r["offline_yd"],
                "sideYd": r["side_yd"],
            }
            for r in rows
        ]

    def progress(self, club: str) -> list[dict]:
        """One line per session that has shots with [club], oldest first."""
        return [
            {
                "sessionId": row["session_id"],
                "date": row["started_at"],
                "shots": row["n"],
                "avgCarry": round(row["avg_carry"], 2),
                "carrySd": round(row["sd_carry"], 2) if row["sd_carry"] is not None else None,
                "avgBall": round(row["avg_ball"], 2),
            }
            for row in self.db.execute(
                # Average carry per session first, then the spread around
                # it: SQL cannot nest one aggregate inside another.
                "WITH club_shots AS ("
                " SELECT w.session_id, s.started_at, w.carry_yd, w.ball_mph"
                " FROM shots w JOIN sessions s ON s.id = w.session_id"
                " WHERE w.club_id = ?),"
                " means AS (SELECT session_id, AVG(carry_yd) AS m"
                " FROM club_shots GROUP BY session_id)"
                " SELECT c.session_id, MIN(c.started_at) AS started_at,"
                " COUNT(*) AS n, AVG(c.carry_yd) AS avg_carry,"
                " CASE WHEN COUNT(*) > 1 THEN SQRT(SUM((c.carry_yd - m.m)"
                "  * (c.carry_yd - m.m)) / (COUNT(*) - 1)) END AS sd_carry,"
                " AVG(c.ball_mph) AS avg_ball"
                " FROM club_shots c JOIN means m ON m.session_id = c.session_id"
                " GROUP BY c.session_id ORDER BY started_at",
                (club,),
            )
        ]

    def export_bundle(self) -> dict:
        """Everything in the store, as a bundle that can be imported back."""
        sessions = []
        for row in self.db.execute(
            "SELECT id, source, started_at, ended_at FROM sessions"
            " ORDER BY started_at"
        ):
            shots = []
            for s in self.shots(session=row["id"]):
                shots.append({
                    "id": s["id"],
                    "at": s["at"],
                    "clubId": s["clubId"],
                    "club": s["club"],
                    "ballMph": s["ballMph"],
                    "clubMph": s["clubMph"],
                    "carryYd": s["carryYd"],
                    "totalYd": s["totalYd"],
                    "launch": s["launch"],
                    "apexFt": s["apexFt"],
                    "spin": s["spin"],
                    "offlineYd": s["offlineYd"],
                    "sideYd": s["sideYd"],
                })
            sessions.append({
                "id": row["id"],
                "source": row["source"],
                "startedAt": row["started_at"],
                "endedAt": row["ended_at"],
                "shots": shots,
            })
        return {
            "format": FORMAT,
            "version": READER_VERSION,
            "app": "desktop",
            "exportedAt": datetime.now(timezone.utc).isoformat(
                timespec="seconds"),
            "hasOpenSession": False,
            "sessions": sessions,
        }
