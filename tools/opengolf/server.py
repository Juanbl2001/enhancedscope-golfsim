"""The local dashboard server.

Serves the web dashboard and a small read-only API on top of the session
store. It listens on this computer only (127.0.0.1): the data never
leaves the machine.
"""
from __future__ import annotations

import json
import mimetypes
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

from .store import Store, stats

ROOT = Path(__file__).resolve().parents[2]
WEBAPP = ROOT / "webapp"

# The dashboard reuses the app's own logo and wordmark font.
APP_ASSETS = ROOT / "lm1_sim" / "assets"
SHARED = {
    "/assets/ball.png": APP_ASSETS / "ball.png",
    "/fonts/Poppins-ExtraBold.ttf": APP_ASSETS / "fonts" / "Poppins-ExtraBold.ttf",
}

HOST = "127.0.0.1"
DEFAULT_PORT = 8765


def make_handler(store: Store):
    class Handler(BaseHTTPRequestHandler):
        server_version = "OpenGolf"

        def do_GET(self) -> None:  # noqa: N802 (http.server's name)
            url = urlsplit(self.path)
            query = {k: v[0] for k, v in parse_qs(url.query).items()}
            try:
                self._route(url.path, query)
            except BrokenPipeError:
                pass  # the browser went away mid-response
            except Exception as error:  # a bug, not bad input
                self._json({"error": str(error)}, status=500)

        def _route(self, path: str, query: dict) -> None:
            # One database connection: requests take turns with it.
            with store.lock:
                if path == "/api/sessions":
                    self._json(store.sessions())
                elif path == "/api/clubs":
                    self._json(store.clubs())
                elif path == "/api/shots":
                    self._shots(query)
                elif path == "/api/progress":
                    self._json(store.progress(_club(query)))
                elif path in SHARED:
                    self._file(SHARED[path])
                else:
                    self._static(path)

        # ---- API ----

        def _shots(self, query: dict) -> None:
            session = query.get("session") or None
            if session and not store.session_exists(session):
                self._json({"error": "Unknown session"}, status=404)
                return
            shots = store.shots(session=session, club=_club(query))
            by_club: dict[str, list[dict]] = {}
            for shot in shots:
                by_club.setdefault(shot["clubId"], []).append(shot)
            self._json({
                "shots": shots,
                "stats": stats(shots),
                "clubs": [
                    {"id": club, "label": rows[0]["club"],
                     "shots": len(rows), "stats": stats(rows)}
                    for club, rows in by_club.items()
                ],
            })

        # ---- responses ----

        def _json(self, payload, status: int = 200) -> None:
            body = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def _file(self, path: Path) -> None:
            if not path.is_file():
                self._json({"error": "Not found"}, status=404)
                return
            body = path.read_bytes()
            kind = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
            self.send_response(200)
            self.send_header("Content-Type", kind)
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def _static(self, path: str) -> None:
            # Only named files from the dashboard folder are served, so a
            # URL can never reach outside it.
            name = "index.html" if path == "/" else path.lstrip("/")
            target = (WEBAPP / name).resolve()
            if WEBAPP.resolve() not in target.parents or not target.is_file():
                self._json({"error": "Not found"}, status=404)
                return
            self._file(target)

        def log_message(self, *args) -> None:
            pass  # keep the terminal quiet

    return Handler


def _club(query: dict) -> str | None:
    club = query.get("club")
    return None if club in (None, "", "all") else club



def serve(store: Store, port: int = DEFAULT_PORT, *,
          open_browser: bool = True) -> None:
    server = ThreadingHTTPServer((HOST, port), make_handler(store))
    url = f"http://{HOST}:{server.server_port}"
    print(f"OpenGolf dashboard: {url}   (Ctrl+C to stop)")
    if open_browser:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
    finally:
        server.server_close()
