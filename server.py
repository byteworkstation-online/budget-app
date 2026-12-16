#!/usr/bin/env python3
"""Monthly Budget — local server with a SQLite database.

No packages to install: uses only the Python standard library.

    python3 server.py            # http://127.0.0.1:8000
    python3 server.py --port 9000 --host 0.0.0.0   # reachable from other devices on your Wi-Fi
"""
import argparse
import json
import re
import secrets
import sqlite3
import threading
from datetime import datetime, timezone
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parent
PUBLIC = ROOT / "public"
DB_PATH = ROOT / "budget.db"
SEED = ROOT / "seed.json"
MONTH_RE = re.compile(r"^\d{4}-\d{2}$")
MAX_BODY = 2 * 1024 * 1024
# attachments (receipts): images and PDFs, stored next to the database in files/
FILES_DIR = DB_PATH.resolve().parent / "files"
MAX_FILE = 10 * 1024 * 1024
FILE_TYPES = {"image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "image/gif": "gif",
              "image/heic": "heic", "image/heif": "heif", "application/pdf": "pdf"}
EXT_TYPES = {v: k for k, v in FILE_TYPES.items()}
FILE_ID_RE = re.compile(r"^([0-9a-f]{24})\.(jpg|png|webp|gif|heic|heif|pdf)$")


def looks_like(ext, head):
    """check the first bytes match the claimed type, so only real images/PDFs are kept"""
    if ext == "jpg":
        return head[:3] == b"\xff\xd8\xff"
    if ext == "png":
        return head[:8] == b"\x89PNG\r\n\x1a\n"
    if ext == "gif":
        return head[:4] == b"GIF8"
    if ext == "webp":
        return head[:4] == b"RIFF" and head[8:12] == b"WEBP"
    if ext in ("heic", "heif"):
        return head[4:8] == b"ftyp"
    if ext == "pdf":
        return head[:5] == b"%PDF-"
    return False

_lock = threading.Lock()


def connect():
    con = sqlite3.connect(DB_PATH)
    con.row_factory = sqlite3.Row
    return con


def init_db():
    with connect() as con:
        con.execute(
            """CREATE TABLE IF NOT EXISTS months (
                   id         TEXT PRIMARY KEY,
                   data       TEXT NOT NULL,
                   updated_at TEXT NOT NULL
               )"""
        )
        # loans (and any other app-wide data) live here, one JSON value per key
        con.execute(
            """CREATE TABLE IF NOT EXISTS kv (
                   key        TEXT PRIMARY KEY,
                   data       TEXT NOT NULL,
                   updated_at TEXT NOT NULL
               )"""
        )
        empty = con.execute("SELECT COUNT(*) FROM months").fetchone()[0] == 0
        if empty and SEED.exists():
            seed = json.loads(SEED.read_text(encoding="utf-8"))
            now = datetime.now(timezone.utc).isoformat()
            for mid, data in seed.items():
                if MONTH_RE.match(mid):
                    con.execute(
                        "INSERT INTO months (id, data, updated_at) VALUES (?, ?, ?)",
                        (mid, json.dumps(data), now),
                    )
            print(f"Seeded database with {len(seed)} month(s) from seed.json")


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(PUBLIC), **kwargs)

    def end_headers(self):
        # page files: always check for a newer copy, so an update shows on the next refresh
        if not self.path.startswith("/api/"):
            self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def log_message(self, fmt, *args):  # quieter console
        if not self.path.startswith("/api/"):
            return
        super().log_message(fmt, *args)

    # ---- helpers ----
    def send_json(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def month_id(self):
        m = re.match(r"^/api/months/([^/?#]+)$", self.path)
        if not m or not MONTH_RE.match(m.group(1)):
            return None
        return m.group(1)

    # ---- routes ----
    def do_GET(self):
        if self.path.split("?")[0] == "/api/loans":
            with connect() as con:
                row = con.execute("SELECT data, updated_at FROM kv WHERE key = 'loans'").fetchone()
            self.send_json(200, {"data": json.loads(row["data"]) if row else [], "updatedAt": row["updated_at"] if row else None})
            return
        if self.path.split("?")[0] == "/api/months":
            with connect() as con:
                rows = con.execute("SELECT id, data, updated_at FROM months ORDER BY id").fetchall()
            self.send_json(200, [
                {"id": r["id"], "data": json.loads(r["data"]), "updatedAt": r["updated_at"]} for r in rows
            ])
            return
        m = re.match(r"^/api/files/([^/?#]+)$", self.path)
        if m:
            fm = FILE_ID_RE.match(m.group(1))
            path = FILES_DIR / m.group(1) if fm else None
            if not path or not path.is_file():
                self.send_json(404, {"error": "not_found"})
                return
            body = path.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", EXT_TYPES[fm.group(2)])
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Content-Disposition", "inline")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Cache-Control", "private, max-age=31536000, immutable")
            self.end_headers()
            self.wfile.write(body)
            return
        if self.path.startswith("/api/"):
            self.send_json(404, {"error": "not_found"})
            return
        super().do_GET()

    def do_POST(self):
        if self.path.split("?")[0] != "/api/files":
            self.send_json(404, {"error": "not_found"})
            return
        ctype = (self.headers.get("Content-Type") or "").split(";")[0].strip().lower()
        ext = FILE_TYPES.get(ctype)
        length = int(self.headers.get("Content-Length") or 0)
        if not ext:
            self.send_json(415, {"error": "Only photos and PDFs can be attached"})
            return
        if length <= 0 or length > MAX_FILE:
            self.send_json(413, {"error": "File is too big (max 10 MB)"})
            return
        body = self.rfile.read(length)
        if len(body) != length or not looks_like(ext, body[:16]):
            self.send_json(400, {"error": "That file doesn't look like a photo or PDF"})
            return
        q = parse_qs(urlparse(self.path).query)
        name = re.sub(r"[\x00-\x1f/\\]", "", (q.get("name") or ["file"])[0]).strip()[:100] or "file"
        fid = f"{secrets.token_hex(12)}.{ext}"
        FILES_DIR.mkdir(parents=True, exist_ok=True)
        (FILES_DIR / fid).write_bytes(body)
        self.send_json(200, {"id": fid, "name": name, "type": ctype, "size": length})

    def read_json(self):
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0 or length > MAX_BODY:
            return None
        try:
            return json.loads(self.rfile.read(length))
        except ValueError:
            return None

    # pages loaded before the "got back" change don't know its data shape: refuse their saves
    CLIENT = "3"
    def stale_client(self):
        if self.headers.get("X-Budget-Client") != self.CLIENT:
            self.send_json(409, {"error": "stale_client"})
            return True
        return False

    def do_PUT(self):
        if self.stale_client():
            return
        if self.path.split("?")[0] == "/api/loans":
            data = self.read_json()
            if not isinstance(data, list):
                self.send_json(400, {"error": "invalid_argument"})
                return
            now = datetime.now(timezone.utc).isoformat()
            with _lock, connect() as con:
                con.execute(
                    """INSERT INTO kv (key, data, updated_at) VALUES ('loans', ?, ?)
                       ON CONFLICT(key) DO UPDATE SET data = excluded.data, updated_at = excluded.updated_at""",
                    (json.dumps(data), now),
                )
            self.send_json(200, {"ok": True, "updatedAt": now})
            return
        mid = self.month_id()
        if not mid:
            self.send_json(400, {"error": "invalid_argument"})
            return
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0 or length > MAX_BODY:
            self.send_json(413 if length > MAX_BODY else 400, {"error": "invalid_argument"})
            return
        try:
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ValueError
        except ValueError:
            self.send_json(400, {"error": "invalid_argument"})
            return
        now = datetime.now(timezone.utc).isoformat()
        with _lock, connect() as con:
            con.execute(
                """INSERT INTO months (id, data, updated_at) VALUES (?, ?, ?)
                   ON CONFLICT(id) DO UPDATE SET data = excluded.data, updated_at = excluded.updated_at""",
                (mid, json.dumps(data), now),
            )
        self.send_json(200, {"ok": True, "updatedAt": now})

    def do_DELETE(self):
        if self.stale_client():
            return
        mid = self.month_id()
        if not mid:
            self.send_json(400, {"error": "invalid_argument"})
            return
        with _lock, connect() as con:
            con.execute("DELETE FROM months WHERE id = ?", (mid,))
        self.send_json(200, {"ok": True})


def main():
    ap = argparse.ArgumentParser(description="Monthly Budget local server")
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8000)
    args = ap.parse_args()
    init_db()
    srv = ThreadingHTTPServer((args.host, args.port), Handler)
    print(f"Monthly Budget running at http://{args.host}:{args.port}  (database: {DB_PATH.name})")
    print("Press Ctrl+C to stop.")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")


if __name__ == "__main__":
    main()
