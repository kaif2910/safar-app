"""Database layer for SAFAR Python backend (MySQL 8 primary, SQLite fallback)."""

from __future__ import annotations

import copy
import json
import os
import sqlite3
import threading
import time
from datetime import datetime, timedelta
from typing import Any

import pymysql

DB_HOST = os.environ.get("SAFAR_DB_HOST", "127.0.0.1")
DB_PORT = int(os.environ.get("SAFAR_DB_PORT", "3306"))
DB_USER = os.environ.get("SAFAR_DB_USER", "root")
DB_PASS = os.environ.get("SAFAR_DB_PASS", "2805")
DB_NAME = os.environ.get("SAFAR_DB_NAME", "safar")
DB_SSL = os.environ.get("SAFAR_DB_SSL", "0") == "1" or DB_PORT == 4000
DB_SSL_CA = os.environ.get("SAFAR_DB_SSL_CA", "")
SQLITE_PATH = os.environ.get("SAFAR_SQLITE_PATH", os.path.join("build", "safar_fallback.db"))


def _iso(dt: datetime) -> str:
    return dt.isoformat()


def seed_dict() -> dict[str, Any]:
    """Initial MH/1234 demo seed matching the Flutter SafarService seed."""
    now = datetime.now()
    return {
        "users": [
            {"id": "u_rep", "name": "Maya Nair", "email": "maya@demo.invalid", "role": "reporter", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_rep2", "name": "Arjun Verma", "email": "arjun@demo.invalid", "role": "reporter", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_o1", "name": "Asha Deshmukh", "email": "asha@demo.invalid", "role": "owner", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_o2", "name": "Ravi Kulkarni", "email": "ravi@demo.invalid", "role": "owner", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_o3", "name": "Priya Menon", "email": "priya@demo.invalid", "role": "owner", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_d1", "name": "Kiran Patil", "email": "kiran@demo.invalid", "role": "driver", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_d2", "name": "Meera Joshi", "email": "meera@demo.invalid", "role": "driver", "active": True, "password": "demo123", "verification": "verified", "docs": []},
            {"id": "u_adm", "name": "Admin Desk", "email": "kaif282907@gmail.com", "role": "admin", "active": True, "password": "kaif2805", "verification": "verified", "docs": []},
        ],
        "vehicles": [
            {
                "id": "v1",
                "ownerId": "u_o1",
                "reg": "MH01AB1234",
                "make": "Tata Nexon EV",
                "colour": "White",
                "nick": "Family car",
                "passCode": "SAF-PASS-AB1234",
                "passActive": True,
                "verification": "verified",
                "docs": [
                    {"id": "doc1", "docType": "RC Book", "fileName": "rc_mh01ab1234.pdf", "docNumber": "RC-MH01-8821", "expiry": "2038-05-12", "uploadedAt": _iso(now - timedelta(days=45))},
                    {"id": "doc2", "docType": "Insurance Policy", "fileName": "policy_nexon_2026.pdf", "docNumber": "INS-991042", "expiry": "2027-03-31", "uploadedAt": _iso(now - timedelta(days=30))},
                ],
            },
            {
                "id": "v2",
                "ownerId": "u_o1",
                "reg": "MH02CD1234",
                "make": "Honda City",
                "colour": "Grey",
                "nick": "Office sedan",
                "passCode": "SAF-PASS-CD1234",
                "passActive": True,
                "verification": "verified",
                "docs": [
                    {"id": "doc3", "docType": "RC Book", "fileName": "rc_mh02cd1234.pdf", "docNumber": "RC-MH02-3410", "expiry": "2035-11-20", "uploadedAt": _iso(now - timedelta(days=90))},
                ],
            },
            {
                "id": "v3",
                "ownerId": "u_o2",
                "reg": "MH03EF1234",
                "make": "Mahindra XUV700",
                "colour": "Black",
                "nick": "Highway SUV",
                "passCode": "SAF-PASS-EF1234",
                "passActive": False,
                "verification": "pending",
                "docs": [
                    {"id": "doc4", "docType": "RC Book", "fileName": "rc_mh03ef1234.pdf", "docNumber": "RC-MH03-7741", "expiry": "2039-01-15", "uploadedAt": _iso(now - timedelta(days=60))},
                    {"id": "doc5", "docType": "PUC Certificate", "fileName": "puc_xuv_nov.jpg", "docNumber": "PUC-44291", "expiry": "2027-05-11", "uploadedAt": _iso(now - timedelta(days=12))},
                ],
            },
            {
                "id": "v4",
                "ownerId": "u_o3",
                "reg": "MH04GH1234",
                "make": "Hyundai Creta",
                "colour": "Silver",
                "nick": "City SUV",
                "passCode": "SAF-PASS-GH1234",
                "passActive": True,
                "verification": "verified",
                "docs": [
                    {"id": "doc6", "docType": "RC Book", "fileName": "rc_mh04gh1234.pdf", "docNumber": "RC-MH04-5092", "expiry": "2040-08-01", "uploadedAt": _iso(now - timedelta(days=20))},
                    {"id": "doc7", "docType": "Insurance Policy", "fileName": "creta_comprehensive.pdf", "docNumber": "INS-330218", "expiry": "2027-08-01", "uploadedAt": _iso(now - timedelta(days=18))},
                ],
            },
        ],
        "drivers": [
            {"id": "dr1", "vehicleId": "v1", "userId": "u_d1", "perms": ["view", "acknowledge"], "active": True},
            {"id": "dr2", "vehicleId": "v3", "userId": "u_d2", "perms": ["view", "acknowledge", "resolve"], "active": True},
        ],
        "reports": [
            {"id": "r1", "ref": "SAF-2026-0001", "vehicleId": "v1", "reporterId": "anon", "issue": "Door or boot open", "desc": "Rear door ajar near main gate.", "at": _iso(now - timedelta(hours=5)), "status": "resolved", "flagged": False, "flagReason": ""},
            {"id": "r2", "ref": "SAF-2026-0002", "vehicleId": "v1", "reporterId": "u_rep", "issue": "Headlights left on", "desc": "Parked near B2 basement pillar.", "at": _iso(now - timedelta(hours=1)), "status": "fresh", "flagged": False, "flagReason": ""},
            {"id": "r3", "ref": "SAF-2026-0003", "vehicleId": "v3", "reporterId": "anon", "issue": "Other", "desc": "Spammy sample text.", "at": _iso(now - timedelta(minutes=30)), "status": "fresh", "flagged": True, "flagReason": "Looks like spam"},
            {"id": "r4", "ref": "SAF-2026-0004", "vehicleId": "v4", "reporterId": "u_rep2", "issue": "Window left open", "desc": "Left rear window lowered ~2 inches.", "at": _iso(now - timedelta(minutes=18)), "status": "acknowledged", "flagged": False, "flagReason": ""},
        ],
        "notifs": [
            {"id": "n1", "userId": "u_o1", "reportId": "r2", "title": "Headlights left on - SAF-2026-0002", "at": _iso(now - timedelta(hours=1)), "read": False},
            {"id": "n2", "userId": "u_o3", "reportId": "r4", "title": "Window left open - SAF-2026-0004", "at": _iso(now - timedelta(minutes=18)), "read": False},
        ],
        "chats": [
            {
                "id": "ch1",
                "vehicleId": "v1",
                "reporterId": "u_rep",
                "reporterAlias": "Visitor #101",
                "ownerAlias": "Owner • MH01••34",
                "reportId": "r2",
                "updatedAt": _iso(now - timedelta(minutes=42)),
                "messages": [
                    {"id": "m1", "senderAlias": "SAFAR", "text": "Private vehicle chat opened. Phone numbers & identities remain hidden.", "at": _iso(now - timedelta(minutes=55)), "fromReporter": True, "isSystem": True},
                    {"id": "m2", "senderAlias": "Visitor #101", "text": "Hi, your white Nexon headlights are still on near B2.", "at": _iso(now - timedelta(minutes=54)), "fromReporter": True, "isSystem": False},
                    {"id": "m3", "senderAlias": "Owner • MH01••34", "text": "Thank you! Sending my driver Kiran right away.", "at": _iso(now - timedelta(minutes=42)), "fromReporter": False, "isSystem": False},
                ],
            },
            {
                "id": "ch2",
                "vehicleId": "v4",
                "reporterId": "u_rep2",
                "reporterAlias": "Visitor #102",
                "ownerAlias": "Owner • MH04••34",
                "reportId": "r4",
                "updatedAt": _iso(now - timedelta(minutes=12)),
                "messages": [
                    {"id": "m4", "senderAlias": "SAFAR", "text": "Private vehicle chat opened. Phone numbers & identities remain hidden.", "at": _iso(now - timedelta(minutes=17)), "fromReporter": True, "isSystem": True},
                    {"id": "m5", "senderAlias": "Visitor #102", "text": "Left rear window looks slightly open — rain is starting.", "at": _iso(now - timedelta(minutes=16)), "fromReporter": True, "isSystem": False},
                    {"id": "m6", "senderAlias": "Owner • MH04••34", "text": "Got it, heading down now. Appreciate the heads-up!", "at": _iso(now - timedelta(minutes=12)), "fromReporter": False, "isSystem": False},
                ],
            },
        ],
        "activeCalls": [],
        "calls": [
            {"id": "cl1", "vehicleId": "v1", "callerAlias": "Visitor #101", "calleeAlias": "Owner • MH01••34", "durationSec": 24, "at": _iso(now - timedelta(minutes=50))},
        ],
        "verifications": [
            {
                "id": "vr1",
                "kind": "vehicle",
                "userId": "u_o2",
                "vehicleId": "v3",
                "title": "Vehicle MH03EF1234 (Mahindra XUV700)",
                "submittedAt": _iso(now - timedelta(minutes=25)),
                "status": "pending",
                "adminNote": "",
                "docs": [
                    {"id": "doc4", "docType": "RC Book", "fileName": "rc_mh03ef1234.pdf", "docNumber": "RC-MH03-7741", "expiry": "2039-01-15", "uploadedAt": _iso(now - timedelta(days=60))},
                    {"id": "doc5", "docType": "PUC Certificate", "fileName": "puc_xuv_nov.jpg", "docNumber": "PUC-44291", "expiry": "2027-05-11", "uploadedAt": _iso(now - timedelta(days=12))},
                ],
            }
        ],
        "audits": [
            {"actor": "u_rep", "action": "vehicle_chat", "detail": "MH01••34", "at": _iso(now - timedelta(minutes=55))},
            {"actor": "u_o3", "action": "status", "detail": "SAF-2026-0004 -> acknowledged", "at": _iso(now - timedelta(minutes=14))},
        ],
        "seq": 16,
    }


class DatabaseStore:
    """Persists SAFAR state into MySQL 8 tables, with SQLite fallback for offline tests."""

    def __init__(self, force_sqlite: bool = False, sqlite_path: str | None = None) -> None:
        self.force_sqlite = force_sqlite or os.environ.get("SAFAR_USE_SQLITE") == "1"
        self.sqlite_path = sqlite_path or SQLITE_PATH
        self.engine = "sqlite" if self.force_sqlite else "mysql"
        self._mysql_conn: pymysql.connections.Connection | None = None
        self._cache: dict[str, Any] | None = None
        self._cache_lock = threading.Lock()
        self._pending_write: dict[str, Any] | None = None
        self._dirty_event = threading.Event()
        self._writer_started = False

    def _connect_mysql(self) -> pymysql.connections.Connection:
        kwargs: dict[str, Any] = {
            "host": DB_HOST,
            "port": DB_PORT,
            "user": DB_USER,
            "password": DB_PASS,
            "charset": "utf8mb4",
            "cursorclass": pymysql.cursors.DictCursor,
            "autocommit": False,
        }
        if DB_SSL:
            kwargs["ssl"] = {"ca": DB_SSL_CA} if DB_SSL_CA else {"check_hostname": False}
        return pymysql.connect(**kwargs)

    def _get_mysql_conn(self) -> pymysql.connections.Connection:
        if self._mysql_conn is not None:
            try:
                self._mysql_conn.ping(reconnect=True)
                return self._mysql_conn
            except Exception:
                try:
                    self._mysql_conn.close()
                except Exception:
                    pass
                self._mysql_conn = None
        self._mysql_conn = self._connect_mysql()
        return self._mysql_conn

    def _connect_sqlite(self) -> sqlite3.Connection:
        os.makedirs(os.path.dirname(self.sqlite_path) or ".", exist_ok=True)
        conn = sqlite3.connect(self.sqlite_path)
        conn.row_factory = sqlite3.Row
        return conn

    def ensure_ready(self) -> str:
        if not self.force_sqlite:
            try:
                self._ensure_mysql()
                self.engine = "mysql"
                return self.engine
            except Exception:
                self.engine = "sqlite"
        self._ensure_sqlite()
        return self.engine

    def _ensure_sqlite(self) -> None:
        conn = self._connect_sqlite()
        try:
            conn.execute("CREATE TABLE IF NOT EXISTS kv_store (k TEXT PRIMARY KEY, v TEXT NOT NULL)")
            row = conn.execute("SELECT v FROM kv_store WHERE k = 'db'").fetchone()
            if row is None:
                conn.execute("INSERT INTO kv_store (k, v) VALUES ('db', ?)", (json.dumps(seed_dict()),))
            conn.commit()
        finally:
            conn.close()

    def _ensure_mysql(self) -> None:
        conn = self._connect_mysql()
        try:
            with conn.cursor() as cur:
                cur.execute(f"CREATE DATABASE IF NOT EXISTS `{DB_NAME}` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci")
                cur.execute(f"USE `{DB_NAME}`")
                stmts = [
                    """CREATE TABLE IF NOT EXISTS users (
                      id VARCHAR(64) PRIMARY KEY, name VARCHAR(120) NOT NULL, email VARCHAR(150) NOT NULL UNIQUE,
                      role VARCHAR(24) NOT NULL, is_active TINYINT(1) NOT NULL DEFAULT 1,
                      password_hash VARCHAR(150) NOT NULL DEFAULT 'demo123',
                      verification_status VARCHAR(24) NOT NULL DEFAULT 'verified',
                      created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS vehicles (
                      id VARCHAR(64) PRIMARY KEY, owner_id VARCHAR(64) NOT NULL, reg_norm VARCHAR(20) NOT NULL UNIQUE,
                      make VARCHAR(80) DEFAULT '', colour VARCHAR(40) DEFAULT '', nickname VARCHAR(80) DEFAULT '',
                      pass_code VARCHAR(40) NOT NULL DEFAULT '', pass_active TINYINT(1) NOT NULL DEFAULT 1,
                      verification_status VARCHAR(24) NOT NULL DEFAULT 'verified',
                      created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS vehicle_documents (
                      id VARCHAR(64) PRIMARY KEY, owner_id VARCHAR(64) NOT NULL, vehicle_id VARCHAR(64) NULL,
                      doc_type VARCHAR(60) NOT NULL, file_name VARCHAR(180) NOT NULL,
                      doc_number VARCHAR(80) DEFAULT '', expiry VARCHAR(40) DEFAULT '', uploaded_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS verification_requests (
                      id VARCHAR(64) PRIMARY KEY, kind VARCHAR(24) NOT NULL, user_id VARCHAR(64) NOT NULL,
                      vehicle_id VARCHAR(64) NULL, title VARCHAR(180) NOT NULL, submitted_at VARCHAR(40) NOT NULL,
                      status VARCHAR(24) NOT NULL DEFAULT 'pending', admin_note VARCHAR(250) DEFAULT ''
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS authorized_drivers (
                      id VARCHAR(64) PRIMARY KEY, vehicle_id VARCHAR(64) NOT NULL, user_id VARCHAR(64) NOT NULL,
                      can_view TINYINT(1) NOT NULL DEFAULT 1, can_acknowledge TINYINT(1) NOT NULL DEFAULT 0,
                      can_resolve TINYINT(1) NOT NULL DEFAULT 0, status VARCHAR(24) NOT NULL DEFAULT 'active'
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS reports (
                      id VARCHAR(64) PRIMARY KEY, ref VARCHAR(32) NOT NULL UNIQUE, vehicle_id VARCHAR(64) NOT NULL,
                      reporter_id VARCHAR(64) NULL, issue VARCHAR(80) NOT NULL, description VARCHAR(250) DEFAULT '',
                      status VARCHAR(32) NOT NULL DEFAULT 'fresh', is_flagged TINYINT(1) NOT NULL DEFAULT 0,
                      flag_reason VARCHAR(200) DEFAULT '', created_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS chat_threads (
                      id VARCHAR(64) PRIMARY KEY, vehicle_id VARCHAR(64) NOT NULL, reporter_id VARCHAR(64) NOT NULL,
                      reporter_alias VARCHAR(80) NOT NULL, owner_alias VARCHAR(80) NOT NULL,
                      report_id VARCHAR(64) NULL, updated_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS chat_messages (
                      id VARCHAR(64) PRIMARY KEY, thread_id VARCHAR(64) NOT NULL, sender_alias VARCHAR(80) NOT NULL,
                      text VARCHAR(500) NOT NULL, from_reporter TINYINT(1) NOT NULL DEFAULT 1,
                      is_system TINYINT(1) NOT NULL DEFAULT 0, sent_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS active_calls (
                      id VARCHAR(64) PRIMARY KEY, vehicle_id VARCHAR(64) NOT NULL, caller_id VARCHAR(64) NOT NULL,
                      caller_label VARCHAR(80) NOT NULL, callee_id VARCHAR(64) NOT NULL, callee_label VARCHAR(80) NOT NULL,
                      status VARCHAR(24) NOT NULL, started_at VARCHAR(40) NOT NULL,
                      connected_at VARCHAR(40) NULL, ended_at VARCHAR(40) NULL,
                      offer_sdp MEDIUMTEXT, answer_sdp MEDIUMTEXT, caller_ice_json MEDIUMTEXT, callee_ice_json MEDIUMTEXT
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS call_logs (
                      id VARCHAR(64) PRIMARY KEY, vehicle_id VARCHAR(64) NOT NULL, caller_alias VARCHAR(80) NOT NULL,
                      callee_alias VARCHAR(80) NOT NULL, duration_sec INT NOT NULL DEFAULT 0, called_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS notifications (
                      id VARCHAR(64) PRIMARY KEY, user_id VARCHAR(64) NOT NULL, report_id VARCHAR(64) NOT NULL,
                      title VARCHAR(200) NOT NULL, is_read TINYINT(1) NOT NULL DEFAULT 0, created_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS audit_logs (
                      id BIGINT AUTO_INCREMENT PRIMARY KEY, actor_id VARCHAR(64), action VARCHAR(40) NOT NULL,
                      detail VARCHAR(250), created_at VARCHAR(40) NOT NULL
                    ) ENGINE=InnoDB""",
                    """CREATE TABLE IF NOT EXISTS app_meta (
                      meta_key VARCHAR(40) PRIMARY KEY, meta_val VARCHAR(100) NOT NULL
                    ) ENGINE=InnoDB""",
                ]
                for s in stmts:
                    cur.execute(s)

                # Safe upgrades if older schema existed from the earlier MySQL import
                self._ensure_column(cur, "users", "password_hash", "VARCHAR(150) NOT NULL DEFAULT 'demo123'")
                self._ensure_column(cur, "users", "verification_status", "VARCHAR(24) NOT NULL DEFAULT 'verified'")
                self._ensure_column(cur, "vehicles", "pass_code", "VARCHAR(40) NOT NULL DEFAULT ''")
                self._ensure_column(cur, "vehicles", "pass_active", "TINYINT(1) NOT NULL DEFAULT 1")
                self._ensure_column(cur, "vehicles", "verification_status", "VARCHAR(24) NOT NULL DEFAULT 'verified'")
                self._ensure_column(cur, "notifications", "is_read", "TINYINT(1) NOT NULL DEFAULT 0")
                cur.execute("ALTER TABLE reports MODIFY COLUMN status VARCHAR(32) NOT NULL DEFAULT 'fresh'")

                cur.execute("SELECT COUNT(*) AS cnt FROM users")
                cnt = cur.fetchone()["cnt"]
                cur.execute("SELECT COUNT(*) AS cnt FROM vehicles WHERE reg_norm = 'MH00AB1234'")
                legacy_cnt = cur.fetchone()["cnt"]
                cur.execute("SELECT meta_val FROM app_meta WHERE meta_key = 'seed_ver'")
                seed_row = cur.fetchone()
            conn.commit()
            if cnt == 0 or (legacy_cnt > 0 and seed_row is None):
                self._write_mysql(seed_dict())
        finally:
            conn.close()

    def _ensure_column(self, cur: Any, table: str, col: str, ddl: str) -> None:
        cur.execute(f"SHOW COLUMNS FROM `{table}` LIKE %s", (col,))
        if cur.fetchone() is None:
            cur.execute(f"ALTER TABLE `{table}` ADD COLUMN `{col}` {ddl}")

    def _start_bg_writer(self) -> None:
        if self._writer_started:
            return
        self._writer_started = True
        t = threading.Thread(target=self._bg_flush_loop, daemon=True)
        t.start()

    def _bg_flush_loop(self) -> None:
        while True:
            self._dirty_event.wait()
            self._dirty_event.clear()
            with self._cache_lock:
                payload = self._pending_write
                self._pending_write = None
            if payload is None:
                continue
            for attempt in range(3):
                try:
                    self._write_mysql(payload)
                    break
                except Exception as exc:
                    print(f"[DB] TiDB background write attempt {attempt + 1} failed: {exc}")
                    self._mysql_conn = None
                    if attempt < 2:
                        time.sleep(0.5)

    def read_db(self) -> dict[str, Any]:
        with self._cache_lock:
            if self._cache is not None:
                return copy.deepcopy(self._cache)
        if self.engine == "mysql":
            try:
                data = self._read_mysql()
                with self._cache_lock:
                    self._cache = copy.deepcopy(data)
                return data
            except Exception:
                self.engine = "sqlite"
                self._ensure_sqlite()
        conn = self._connect_sqlite()
        try:
            row = conn.execute("SELECT v FROM kv_store WHERE k = 'db'").fetchone()
            data = json.loads(row["v"]) if row else seed_dict()
            with self._cache_lock:
                self._cache = copy.deepcopy(data)
            return data
        finally:
            conn.close()

    def write_db(self, data: dict[str, Any]) -> None:
        snap = copy.deepcopy(data)
        with self._cache_lock:
            self._cache = snap
            if self.engine == "mysql":
                self._pending_write = copy.deepcopy(snap)
                self._start_bg_writer()
                self._dirty_event.set()
                return
        conn = self._connect_sqlite()
        try:
            conn.execute("INSERT OR REPLACE INTO kv_store (k, v) VALUES ('db', ?)", (json.dumps(snap),))
            conn.commit()
        finally:
            conn.close()

    def _read_mysql(self) -> dict[str, Any]:
        conn = self._get_mysql_conn()
        try:
            with conn.cursor() as cur:
                cur.execute(f"USE `{DB_NAME}`")
                cur.execute("SELECT * FROM vehicle_documents")
                docs_rows = cur.fetchall()
                docs_by_owner: dict[str, list[dict[str, Any]]] = {}
                docs_by_vehicle: dict[str, list[dict[str, Any]]] = {}
                for dr in docs_rows:
                    doc_obj = {
                        "id": dr["id"],
                        "docType": dr["doc_type"],
                        "fileName": dr["file_name"],
                        "docNumber": dr["doc_number"] or "",
                        "expiry": dr["expiry"] or "",
                        "uploadedAt": dr["uploaded_at"],
                    }
                    if dr["vehicle_id"]:
                        docs_by_vehicle.setdefault(dr["vehicle_id"], []).append(doc_obj)
                    else:
                        docs_by_owner.setdefault(dr["owner_id"], []).append(doc_obj)

                cur.execute("SELECT * FROM users")
                users = [
                    {
                        "id": u["id"],
                        "name": u["name"],
                        "email": u["email"],
                        "role": u["role"],
                        "active": bool(u["is_active"]),
                        "password": u["password_hash"] or "demo123",
                        "verification": u["verification_status"] or "verified",
                        "docs": docs_by_owner.get(u["id"], []),
                    }
                    for u in cur.fetchall()
                ]

                cur.execute("SELECT * FROM vehicles")
                vehicles = [
                    {
                        "id": v["id"],
                        "ownerId": v["owner_id"],
                        "reg": v["reg_norm"],
                        "make": v["make"] or "",
                        "colour": v["colour"] or "",
                        "nick": v["nickname"] or "",
                        "passCode": v["pass_code"] or f"SAF-PASS-{v['reg_norm'][-6:]}",
                        "passActive": bool(v["pass_active"]),
                        "verification": v["verification_status"] or "verified",
                        "docs": docs_by_vehicle.get(v["id"], []),
                    }
                    for v in cur.fetchall()
                ]

                cur.execute("SELECT * FROM authorized_drivers")
                drivers = []
                for dr in cur.fetchall():
                    perms = []
                    if dr["can_view"]:
                        perms.append("view")
                    if dr["can_acknowledge"]:
                        perms.append("acknowledge")
                    if dr["can_resolve"]:
                        perms.append("resolve")
                    drivers.append(
                        {
                            "id": dr["id"],
                            "vehicleId": dr["vehicle_id"],
                            "userId": dr["user_id"],
                            "perms": perms,
                            "active": dr["status"] == "active",
                        }
                    )

                status_map = {"new": "fresh", "action_taken": "actionTaken"}
                cur.execute("SELECT * FROM reports")
                reports = [
                    {
                        "id": r["id"],
                        "ref": r["ref"],
                        "vehicleId": r["vehicle_id"],
                        "reporterId": r["reporter_id"] or "anon",
                        "issue": r["issue"],
                        "desc": r["description"] or "",
                        "at": str(r["created_at"]).replace(" ", "T"),
                        "status": status_map.get(r["status"], r["status"]),
                        "flagged": bool(r["is_flagged"]),
                        "flagReason": r["flag_reason"] or "",
                    }
                    for r in cur.fetchall()
                ]

                cur.execute("SELECT * FROM notifications")
                notifs = [
                    {
                        "id": n["id"],
                        "userId": n["user_id"],
                        "reportId": n["report_id"],
                        "title": n["title"],
                        "at": str(n["created_at"]).replace(" ", "T"),
                        "read": bool(n["is_read"]),
                    }
                    for n in cur.fetchall()
                ]

                cur.execute("SELECT * FROM chat_messages ORDER BY sent_at ASC")
                msgs_by_thread: dict[str, list[dict[str, Any]]] = {}
                for m in cur.fetchall():
                    msgs_by_thread.setdefault(m["thread_id"], []).append(
                        {
                            "id": m["id"],
                            "senderAlias": m["sender_alias"],
                            "text": m["text"],
                            "at": m["sent_at"],
                            "fromReporter": bool(m["from_reporter"]),
                            "isSystem": bool(m["is_system"]),
                        }
                    )

                cur.execute("SELECT * FROM chat_threads")
                chats = [
                    {
                        "id": t["id"],
                        "vehicleId": t["vehicle_id"],
                        "reporterId": t["reporter_id"],
                        "reporterAlias": t["reporter_alias"],
                        "ownerAlias": t["owner_alias"],
                        "reportId": t["report_id"],
                        "updatedAt": t["updated_at"],
                        "messages": msgs_by_thread.get(t["id"], []),
                    }
                    for t in cur.fetchall()
                ]

                cur.execute("SELECT * FROM active_calls")
                active_calls = [
                    {
                        "id": ac["id"],
                        "vehicleId": ac["vehicle_id"],
                        "callerId": ac["caller_id"],
                        "callerLabel": ac["caller_label"],
                        "calleeId": ac["callee_id"],
                        "calleeLabel": ac["callee_label"],
                        "status": ac["status"],
                        "startedAt": ac["started_at"],
                        "connectedAt": ac["connected_at"],
                        "endedAt": ac["ended_at"],
                        "offerSdp": ac["offer_sdp"] or "",
                        "answerSdp": ac["answer_sdp"] or "",
                        "callerIce": json.loads(ac["caller_ice_json"] or "[]"),
                        "calleeIce": json.loads(ac["callee_ice_json"] or "[]"),
                    }
                    for ac in cur.fetchall()
                ]

                cur.execute("SELECT * FROM call_logs")
                calls = [
                    {
                        "id": cl["id"],
                        "vehicleId": cl["vehicle_id"],
                        "callerAlias": cl["caller_alias"],
                        "calleeAlias": cl["callee_alias"],
                        "durationSec": int(cl["duration_sec"]),
                        "at": cl["called_at"],
                    }
                    for cl in cur.fetchall()
                ]

                cur.execute("SELECT * FROM verification_requests")
                verifications = [
                    {
                        "id": vr["id"],
                        "kind": vr["kind"],
                        "userId": vr["user_id"],
                        "vehicleId": vr["vehicle_id"],
                        "title": vr["title"],
                        "submittedAt": vr["submitted_at"],
                        "status": vr["status"],
                        "adminNote": vr["admin_note"] or "",
                        "docs": docs_by_vehicle.get(vr["vehicle_id"], []) if vr["vehicle_id"] else docs_by_owner.get(vr["user_id"], []),
                    }
                    for vr in cur.fetchall()
                ]

                cur.execute("SELECT * FROM audit_logs ORDER BY id ASC")
                audits = [
                    {
                        "actor": a["actor_id"] or "anon",
                        "action": a["action"],
                        "detail": a["detail"] or "",
                        "at": str(a["created_at"]).replace(" ", "T"),
                    }
                    for a in cur.fetchall()
                ]

                cur.execute("SELECT meta_val FROM app_meta WHERE meta_key = 'seq'")
                seq_row = cur.fetchone()
                seq = int(seq_row["meta_val"]) if seq_row else 16

                return {
                    "users": users,
                    "vehicles": vehicles,
                    "drivers": drivers,
                    "reports": reports,
                    "notifs": notifs,
                    "audits": audits,
                    "chats": chats,
                    "activeCalls": active_calls,
                    "calls": calls,
                    "verifications": verifications,
                    "seq": seq,
                }
        except Exception:
            self._mysql_conn = None
            raise

    def _write_mysql(self, data: dict[str, Any]) -> None:
        conn = self._get_mysql_conn()
        try:
            with conn.cursor() as cur:
                cur.execute(f"USE `{DB_NAME}`")
                cur.execute("SET FOREIGN_KEY_CHECKS = 0")
                for tbl in [
                    "audit_logs",
                    "notifications",
                    "call_logs",
                    "active_calls",
                    "chat_messages",
                    "chat_threads",
                    "reports",
                    "authorized_drivers",
                    "verification_requests",
                    "vehicle_documents",
                    "vehicles",
                    "users",
                ]:
                    cur.execute(f"DELETE FROM `{tbl}`")

                users_rows = [
                    (u["id"], u["name"], u["email"], u["role"], int(bool(u.get("active", True))), u.get("password", "demo123"), u.get("verification", "verified"))
                    for u in data.get("users", [])
                ]
                if users_rows:
                    cur.executemany(
                        "INSERT INTO users (id, name, email, role, is_active, password_hash, verification_status) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                        users_rows,
                    )

                docs_rows: list[tuple[Any, ...]] = []
                for u in data.get("users", []):
                    for doc in u.get("docs", []):
                        docs_rows.append((doc["id"], u["id"], None, doc["docType"], doc["fileName"], doc.get("docNumber", ""), doc.get("expiry", ""), doc["uploadedAt"]))

                vehicles_rows = [
                    (v["id"], v["ownerId"], v["reg"], v.get("make", ""), v.get("colour", ""), v.get("nick", ""), v.get("passCode", ""), int(bool(v.get("passActive", True))), v.get("verification", "verified"))
                    for v in data.get("vehicles", [])
                ]
                if vehicles_rows:
                    cur.executemany(
                        "INSERT INTO vehicles (id, owner_id, reg_norm, make, colour, nickname, pass_code, pass_active, verification_status) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)",
                        vehicles_rows,
                    )
                for v in data.get("vehicles", []):
                    for doc in v.get("docs", []):
                        docs_rows.append((doc["id"], v["ownerId"], v["id"], doc["docType"], doc["fileName"], doc.get("docNumber", ""), doc.get("expiry", ""), doc["uploadedAt"]))

                if docs_rows:
                    cur.executemany(
                        "INSERT INTO vehicle_documents (id, owner_id, vehicle_id, doc_type, file_name, doc_number, expiry, uploaded_at) VALUES (%s, %s, %s, %s, %s, %s, %s, %s)",
                        docs_rows,
                    )

                verif_rows = [
                    (vr["id"], vr["kind"], vr["userId"], vr.get("vehicleId"), vr.get("title", ""), vr["submittedAt"], vr.get("status", "pending"), vr.get("adminNote", ""))
                    for vr in data.get("verifications", [])
                ]
                if verif_rows:
                    cur.executemany(
                        "INSERT INTO verification_requests (id, kind, user_id, vehicle_id, title, submitted_at, status, admin_note) VALUES (%s, %s, %s, %s, %s, %s, %s, %s)",
                        verif_rows,
                    )

                driver_rows = []
                for d in data.get("drivers", []):
                    perms = d.get("perms", [])
                    driver_rows.append((d["id"], d["vehicleId"], d["userId"], int("view" in perms), int("acknowledge" in perms), int("resolve" in perms), "active" if d.get("active", True) else "revoked"))
                if driver_rows:
                    cur.executemany(
                        "INSERT INTO authorized_drivers (id, vehicle_id, user_id, can_view, can_acknowledge, can_resolve, status) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                        driver_rows,
                    )

                report_rows = [
                    (r["id"], r["ref"], r["vehicleId"], r.get("reporterId", "anon"), r["issue"], r.get("desc", ""), r.get("status", "fresh"), int(bool(r.get("flagged", False))), r.get("flagReason", ""), r["at"])
                    for r in data.get("reports", [])
                ]
                if report_rows:
                    cur.executemany(
                        "INSERT INTO reports (id, ref, vehicle_id, reporter_id, issue, description, status, is_flagged, flag_reason, created_at) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                        report_rows,
                    )

                thread_rows = [
                    (t["id"], t["vehicleId"], t["reporterId"], t["reporterAlias"], t["ownerAlias"], t.get("reportId"), t["updatedAt"])
                    for t in data.get("chats", [])
                ]
                if thread_rows:
                    cur.executemany(
                        "INSERT INTO chat_threads (id, vehicle_id, reporter_id, reporter_alias, owner_alias, report_id, updated_at) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                        thread_rows,
                    )

                msg_rows = [
                    (m["id"], t["id"], m["senderAlias"], m["text"], int(bool(m.get("fromReporter", True))), int(bool(m.get("isSystem", False))), m["at"])
                    for t in data.get("chats", [])
                    for m in t.get("messages", [])
                ]
                if msg_rows:
                    cur.executemany(
                        "INSERT INTO chat_messages (id, thread_id, sender_alias, text, from_reporter, is_system, sent_at) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                        msg_rows,
                    )

                ac_rows = [
                    (
                        ac["id"], ac["vehicleId"], ac["callerId"], ac["callerLabel"], ac["calleeId"], ac["calleeLabel"],
                        ac["status"], ac["startedAt"], ac.get("connectedAt"), ac.get("endedAt"),
                        ac.get("offerSdp", ""), ac.get("answerSdp", ""),
                        json.dumps(ac.get("callerIce", [])), json.dumps(ac.get("calleeIce", [])),
                    )
                    for ac in data.get("activeCalls", [])
                ]
                if ac_rows:
                    cur.executemany(
                        "INSERT INTO active_calls (id, vehicle_id, caller_id, caller_label, callee_id, callee_label, status, started_at, connected_at, ended_at, offer_sdp, answer_sdp, caller_ice_json, callee_ice_json) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                        ac_rows,
                    )

                call_rows = [
                    (cl["id"], cl["vehicleId"], cl["callerAlias"], cl["calleeAlias"], int(cl.get("durationSec", 0)), cl["at"])
                    for cl in data.get("calls", [])
                ]
                if call_rows:
                    cur.executemany(
                        "INSERT INTO call_logs (id, vehicle_id, caller_alias, callee_alias, duration_sec, called_at) VALUES (%s, %s, %s, %s, %s, %s)",
                        call_rows,
                    )

                notif_rows = [
                    (n["id"], n["userId"], n["reportId"], n["title"], int(bool(n.get("read", False))), n["at"])
                    for n in data.get("notifs", [])
                ]
                if notif_rows:
                    cur.executemany(
                        "INSERT INTO notifications (id, user_id, report_id, title, is_read, created_at) VALUES (%s, %s, %s, %s, %s, %s)",
                        notif_rows,
                    )

                audit_rows = [
                    (a.get("actor", "anon"), a["action"], a.get("detail", ""), a["at"])
                    for a in data.get("audits", [])
                ]
                if audit_rows:
                    cur.executemany(
                        "INSERT INTO audit_logs (actor_id, action, detail, created_at) VALUES (%s, %s, %s, %s)",
                        audit_rows,
                    )

                cur.execute(
                    "INSERT INTO app_meta (meta_key, meta_val) VALUES ('seq', %s) ON DUPLICATE KEY UPDATE meta_val = VALUES(meta_val)",
                    (str(data.get("seq", 16)),),
                )
                cur.execute("INSERT INTO app_meta (meta_key, meta_val) VALUES ('seed_ver', '2') ON DUPLICATE KEY UPDATE meta_val = '2'")
                cur.execute("SET FOREIGN_KEY_CHECKS = 1")
            conn.commit()
        except Exception:
            self._mysql_conn = None
            raise
