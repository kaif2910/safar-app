"""SAFAR Python (Flask + MySQL) REST & real-time sync backend."""

from __future__ import annotations

import os
import re
import socket
import threading
import time
from datetime import datetime, timedelta
from typing import Any

from flask import Flask, jsonify, request
from flask_cors import CORS

try:
    from .db import DatabaseStore, seed_dict
except ImportError:  # Allow running directly: python backend/app.py
    from db import DatabaseStore, seed_dict

REG_PATTERN = re.compile(r"^[A-Z]{2}\d{1,2}[A-Z]{0,3}\d{4}$")


def normalize_reg(s: str) -> str:
    return re.sub(r"[\s\-]", "", s.upper())


def valid_reg(s: str) -> bool:
    return bool(REG_PATTERN.match(normalize_reg(s)))


def mask_reg(n: str) -> str:
    return n if len(n) < 6 else f"{n[:4]}••{n[-2:]}"


def create_app(store: DatabaseStore | None = None) -> Flask:
    app = Flask(__name__)
    CORS(app)

    db_store = store or DatabaseStore()
    db_store.ensure_ready()
    lock = threading.Lock()

    def _new_id(data: dict[str, Any], prefix: str) -> str:
        seq = int(data.get("seq", 0))
        data["seq"] = seq + 1
        return f"{prefix}{int(time.time() * 1_000_000)}{seq}"

    def _find_vehicle(data: dict[str, Any], reg: str) -> dict[str, Any] | None:
        norm = normalize_reg(reg)
        for v in data["vehicles"]:
            if v["reg"] == norm:
                return v
        return None

    @app.get("/health")
    @app.get("/api/v1/health")
    def health() -> Any:
        return jsonify({"status": "ok", "backend": "python-flask", "engine": db_store.engine})

    @app.get("/db")
    @app.get("/api/v1/sync")
    def get_db() -> Any:
        with lock:
            return jsonify(db_store.read_db())

    @app.post("/db")
    @app.post("/api/v1/sync")
    def post_db() -> Any:
        payload = request.get_json(silent=True)
        if not isinstance(payload, dict) or "users" not in payload:
            return jsonify({"error": "Invalid state payload"}), 400
        with lock:
            db_store.write_db(payload)
        return jsonify({"status": "saved", "engine": db_store.engine})

    @app.post("/api/v1/reset")
    def reset_db() -> Any:
        with lock:
            fresh = seed_dict()
            db_store.write_db(fresh)
        return jsonify({"status": "reset", "data": fresh})

    @app.post("/api/v1/auth/login")
    def login() -> Any:
        body = request.get_json(silent=True) or {}
        raw = str(body.get("email") or body.get("username") or "").strip()
        email = raw.lower()
        password = str(body.get("password", ""))
        with lock:
            data = db_store.read_db()
            user = next((u for u in data["users"] if u["email"].lower() == email), None)
            if not user:
                norm_plate = normalize_reg(raw)
                veh = next((v for v in data["vehicles"] if v["reg"] == norm_plate), None)
                if veh:
                    user = next((u for u in data["users"] if u["id"] == veh["ownerId"]), None)
            if not user:
                return jsonify({"error": "Account not found"}), 404
            if not user.get("active", True):
                return jsonify({"error": "Account suspended"}), 403
            if user.get("password", "demo123") != password:
                return jsonify({"error": "Incorrect password"}), 401
            return jsonify({"user": {k: v for k, v in user.items() if k != "password"}})

    @app.post("/api/v1/auth/register")
    def register() -> Any:
        body = request.get_json(silent=True) or {}
        name = str(body.get("name", "")).strip()
        email = str(body.get("email", "")).strip().lower()
        password = str(body.get("password", ""))
        role = str(body.get("role", "owner"))
        docs = body.get("docs") or []
        if role not in ("reporter", "owner", "driver"):
            return jsonify({"error": "Invalid role"}), 400
        if len(name) < 2 or "@" not in email or len(password) < 4:
            return jsonify({"error": "Valid name, email, and password (min 4 chars) required"}), 400
        with lock:
            data = db_store.read_db()
            if any(u["email"].lower() == email for u in data["users"]):
                return jsonify({"error": "Email already registered"}), 400
            now = datetime.now().isoformat()
            uid = _new_id(data, "u")
            user = {
                "id": uid,
                "name": name,
                "email": email,
                "role": role,
                "active": True,
                "password": password,
                "verification": "pending",
                "docs": docs,
            }
            data["users"].append(user)
            vreq = {
                "id": _new_id(data, "vr"),
                "kind": "account",
                "userId": uid,
                "vehicleId": None,
                "title": f"Account: {name} ({role})",
                "submittedAt": now,
                "status": "pending",
                "adminNote": "",
                "docs": docs,
            }
            data["verifications"].insert(0, vreq)
            data["audits"].insert(0, {"actor": uid, "action": "register", "detail": f"{role}:{email}", "at": now})
            db_store.write_db(data)
            return jsonify({"user": {k: v for k, v in user.items() if k != "password"}, "verificationRequest": vreq}), 201

    @app.get("/api/v1/vehicles/lookup")
    def vehicle_lookup() -> Any:
        reg = request.args.get("registration", "")
        if not valid_reg(reg):
            return jsonify({"error": "Invalid registration number"}), 400
        with lock:
            data = db_store.read_db()
            v = _find_vehicle(data, reg)
            if not v:
                return jsonify({"error": "Vehicle not registered on SAFAR"}), 404
            return jsonify(
                {
                    "id": v["id"],
                    "maskedReg": mask_reg(v["reg"]),
                    "make": v.get("make", ""),
                    "colour": v.get("colour", ""),
                    "passCode": v.get("passCode", ""),
                    "verification": v.get("verification", "verified"),
                }
            )

    @app.get("/api/v1/vehicles/search")
    def vehicle_search() -> Any:
        q = normalize_reg(request.args.get("q", ""))
        low = request.args.get("q", "").strip().lower()
        with lock:
            data = db_store.read_db()
            matches = [
                {
                    "id": v["id"],
                    "reg": v["reg"],
                    "maskedReg": mask_reg(v["reg"]),
                    "make": v.get("make", ""),
                    "colour": v.get("colour", ""),
                }
                for v in data["vehicles"]
                if not q or q in v["reg"] or low in v.get("make", "").lower() or low in v.get("colour", "").lower()
            ]
            return jsonify({"vehicles": matches})

    @app.post("/api/v1/vehicles")
    def create_vehicle() -> Any:
        body = request.get_json(silent=True) or {}
        owner_id = str(body.get("ownerId", ""))
        reg = str(body.get("reg", ""))
        make = str(body.get("make", "")).strip()
        colour = str(body.get("colour", "")).strip()
        nick = str(body.get("nick", "")).strip()
        docs = body.get("docs") or []
        if not valid_reg(reg):
            return jsonify({"error": "Invalid registration number"}), 400
        with lock:
            data = db_store.read_db()
            if _find_vehicle(data, reg):
                return jsonify({"error": "Vehicle already registered"}), 400
            norm = normalize_reg(reg)
            vid = _new_id(data, "v")
            now = datetime.now().isoformat()
            vehicle = {
                "id": vid,
                "ownerId": owner_id,
                "reg": norm,
                "make": make,
                "colour": colour,
                "nick": nick,
                "passCode": f"SAF-PASS-{norm[-6:]}",
                "passActive": False,
                "verification": "pending",
                "docs": docs,
            }
            data["vehicles"].append(vehicle)
            data["verifications"].insert(
                0,
                {
                    "id": _new_id(data, "vr"),
                    "kind": "vehicle",
                    "userId": owner_id,
                    "vehicleId": vid,
                    "title": f"Vehicle {norm}" + (f" ({make})" if make else ""),
                    "submittedAt": now,
                    "status": "pending",
                    "adminNote": "",
                    "docs": docs,
                },
            )
            db_store.write_db(data)
            return jsonify({"vehicle": vehicle}), 201

    @app.get("/api/v1/reports")
    def list_reports() -> Any:
        with lock:
            return jsonify({"reports": db_store.read_db()["reports"]})

    @app.post("/api/v1/reports")
    def create_report() -> Any:
        body = request.get_json(silent=True) or {}
        reg = str(body.get("reg", ""))
        issue = str(body.get("issue", ""))
        desc = str(body.get("desc", "")).strip()
        reporter_id = str(body.get("reporterId", "anon"))
        if not valid_reg(reg):
            return jsonify({"error": "Invalid vehicle registration number"}), 400
        if len(desc) > 250:
            return jsonify({"error": "Description limited to 250 chars"}), 400
        with lock:
            data = db_store.read_db()
            v = _find_vehicle(data, reg)
            if not v:
                return jsonify({"error": "Vehicle not registered on SAFAR"}), 404
            cutoff = datetime.now() - timedelta(minutes=10)
            for r in data["reports"]:
                if r["vehicleId"] == v["id"] and r["reporterId"] == reporter_id and r["issue"] == issue:
                    if datetime.fromisoformat(r["at"]) > cutoff:
                        return jsonify({"error": "Cooldown active; wait 10 minutes"}), 429
            now = datetime.now()
            ref = f"SAF-{now.year}-{len(data['reports']) + 1:04d}"
            rep = {
                "id": _new_id(data, "r"),
                "ref": ref,
                "vehicleId": v["id"],
                "reporterId": reporter_id,
                "issue": issue,
                "desc": desc,
                "at": now.isoformat(),
                "status": "fresh",
                "flagged": False,
                "flagReason": "",
            }
            data["reports"].append(rep)
            data["notifs"].insert(0, {"id": _new_id(data, "n"), "userId": v["ownerId"], "reportId": rep["id"], "title": f"{issue} - {ref}", "at": now.isoformat(), "read": False})
            db_store.write_db(data)
            return jsonify({"report": rep}), 201

    @app.post("/api/v1/quick-alert")
    def quick_alert() -> Any:
        body = request.get_json(silent=True) or {}
        reg = str(body.get("reg", ""))
        issue = str(body.get("issue", "Quick Alert")).strip()
        desc = str(body.get("desc", "")).strip()
        reporter_id = str(body.get("reporterId") or f"guest_{int(time.time())}")
        if not valid_reg(reg):
            return jsonify({"error": "Invalid vehicle registration number"}), 400
        with lock:
            data = db_store.read_db()
            v = _find_vehicle(data, reg)
            if not v:
                return jsonify({"error": "Vehicle not registered on SAFAR"}), 404
            now = datetime.now()
            now_iso = now.isoformat()
            ref = f"SAF-{now.year}-{len(data['reports']) + 1:04d}"
            rep = {
                "id": _new_id(data, "r"),
                "ref": ref,
                "vehicleId": v["id"],
                "reporterId": reporter_id,
                "issue": issue,
                "desc": desc or f"Quick alert sent: {issue}",
                "at": now_iso,
                "status": "fresh",
                "flagged": False,
                "flagReason": "",
            }
            data["reports"].append(rep)
            thread = next((t for t in data["chats"] if t["vehicleId"] == v["id"] and t["reporterId"] == reporter_id), None)
            if not thread:
                alias = f"Guest #{100 + (int(data.get('seq', 0)) % 900)}"
                thread = {
                    "id": _new_id(data, "ch"),
                    "vehicleId": v["id"],
                    "reporterId": reporter_id,
                    "reporterAlias": alias,
                    "ownerAlias": f"Owner • {mask_reg(v['reg'])}",
                    "reportId": rep["id"],
                    "updatedAt": now_iso,
                    "messages": [
                        {"id": _new_id(data, "m"), "senderAlias": "SAFAR", "text": "Anonymous Quick Alert received.", "at": now_iso, "fromReporter": True, "isSystem": True}
                    ],
                }
                data["chats"].append(thread)
            msg_text = f"🚨 {issue}" + (f": {desc}" if desc else "")
            msg = {
                "id": _new_id(data, "m"),
                "senderAlias": thread["reporterAlias"],
                "text": msg_text,
                "at": now_iso,
                "fromReporter": True,
                "isSystem": False,
            }
            thread["messages"].append(msg)
            thread["updatedAt"] = now_iso
            data["notifs"].insert(0, {
                "id": _new_id(data, "n"),
                "userId": v["ownerId"],
                "reportId": rep["id"],
                "title": f"🚨 {issue} ({mask_reg(v['reg'])}) - {ref}",
                "at": now_iso,
                "read": False,
            })
            db_store.write_db(data)
            return jsonify({
                "status": "sent",
                "report": rep,
                "threadId": thread["id"],
                "message": msg
            }), 201

    @app.get("/api/v1/chats")
    def list_chats() -> Any:
        with lock:
            return jsonify({"chats": db_store.read_db()["chats"]})

    @app.post("/api/v1/chats")
    def open_chat() -> Any:
        body = request.get_json(silent=True) or {}
        reg = str(body.get("reg", ""))
        reporter_id = str(body.get("reporterId", "anon"))
        if not valid_reg(reg):
            return jsonify({"error": "Valid vehicle number required"}), 400
        with lock:
            data = db_store.read_db()
            v = _find_vehicle(data, reg)
            if not v:
                return jsonify({"error": "Vehicle not registered on SAFAR"}), 404
            for t in data["chats"]:
                if t["vehicleId"] == v["id"] and t["reporterId"] == reporter_id:
                    return jsonify({"thread": t})
            now = datetime.now().isoformat()
            alias = f"Visitor #{100 + (int(data.get('seq', 0)) % 900)}"
            thread = {
                "id": _new_id(data, "ch"),
                "vehicleId": v["id"],
                "reporterId": reporter_id,
                "reporterAlias": alias,
                "ownerAlias": f"Owner • {mask_reg(v['reg'])}",
                "reportId": None,
                "updatedAt": now,
                "messages": [
                    {"id": _new_id(data, "m"), "senderAlias": "SAFAR", "text": "Private vehicle chat opened. Phone numbers & identities remain hidden.", "at": now, "fromReporter": True, "isSystem": True}
                ],
            }
            data["chats"].append(thread)
            data["notifs"].insert(0, {"id": _new_id(data, "n"), "userId": v["ownerId"], "reportId": thread["id"], "title": f"New chat for {v['reg']} from {alias}", "at": now, "read": False})
            db_store.write_db(data)
            return jsonify({"thread": thread}), 201

    @app.post("/api/v1/chats/<thread_id>/messages")
    def post_chat_message(thread_id: str) -> Any:
        body = request.get_json(silent=True) or {}
        text = str(body.get("text", "")).strip()
        sender_id = str(body.get("senderId", "anon"))
        if not text:
            return jsonify({"error": "Message text required"}), 400
        with lock:
            data = db_store.read_db()
            t = next((c for c in data["chats"] if c["id"] == thread_id), None)
            if not t:
                return jsonify({"error": "Thread not found"}), 404
            v = next((veh for veh in data["vehicles"] if veh["id"] == t["vehicleId"]), None)
            as_owner = v is not None and v["ownerId"] == sender_id
            now = datetime.now().isoformat()
            msg = {
                "id": _new_id(data, "m"),
                "senderAlias": t["ownerAlias"] if as_owner else t["reporterAlias"],
                "text": text,
                "at": now,
                "fromReporter": not as_owner,
                "isSystem": False,
            }
            t["messages"].append(msg)
            t["updatedAt"] = now
            target_uid = t["reporterId"] if as_owner else (v["ownerId"] if v else "")
            if target_uid and target_uid != "anon":
                data["notifs"].insert(0, {"id": _new_id(data, "n"), "userId": target_uid, "reportId": t["id"], "title": f"Message: {text}", "at": now, "read": False})
            db_store.write_db(data)
            return jsonify({"message": msg}), 201

    @app.post("/api/v1/calls")
    def start_call() -> Any:
        body = request.get_json(silent=True) or {}
        reg = str(body.get("reg", ""))
        caller_id = str(body.get("callerId", "anon"))
        if not valid_reg(reg):
            return jsonify({"error": "Valid vehicle number required"}), 400
        with lock:
            data = db_store.read_db()
            v = _find_vehicle(data, reg)
            if not v:
                return jsonify({"error": "Vehicle not registered"}), 404
            now = datetime.now().isoformat()
            call = {
                "id": _new_id(data, "call"),
                "vehicleId": v["id"],
                "callerId": caller_id,
                "callerLabel": "Anonymous Caller",
                "calleeId": v["ownerId"],
                "calleeLabel": f"Owner • {mask_reg(v['reg'])}",
                "status": "ringing",
                "startedAt": now,
                "connectedAt": None,
                "endedAt": None,
                "offerSdp": str(body.get("offerSdp", "")),
                "answerSdp": "",
                "callerIce": [],
                "calleeIce": [],
            }
            data["activeCalls"].insert(0, call)
            data["notifs"].insert(0, {"id": _new_id(data, "n"), "userId": v["ownerId"], "reportId": call["id"], "title": f"Incoming anonymous call for {v['reg']}", "at": now, "read": False})
            db_store.write_db(data)
            return jsonify({"call": call}), 201

    @app.post("/api/v1/calls/<call_id>/<action>")
    def update_call(call_id: str, action: str) -> Any:
        if action not in ("answer", "decline", "end"):
            return jsonify({"error": "Invalid call action"}), 400
        body = request.get_json(silent=True) or {}
        with lock:
            data = db_store.read_db()
            call = next((c for c in data["activeCalls"] if c["id"] == call_id), None)
            if not call:
                return jsonify({"error": "Call not found"}), 404
            now = datetime.now()
            if action == "answer":
                call["status"] = "connected"
                call["connectedAt"] = now.isoformat()
                if body.get("answerSdp"):
                    call["answerSdp"] = body["answerSdp"]
            elif action == "decline":
                call["status"] = "declined"
                call["endedAt"] = now.isoformat()
                data["calls"].insert(0, {"id": _new_id(data, "cl"), "vehicleId": call["vehicleId"], "callerAlias": call["callerLabel"], "calleeAlias": call["calleeLabel"], "durationSec": 0, "at": now.isoformat()})
            else:
                dur = 0
                if call.get("connectedAt"):
                    dur = max(0, int((now - datetime.fromisoformat(call["connectedAt"])).total_seconds()))
                call["status"] = "ended"
                call["endedAt"] = now.isoformat()
                data["calls"].insert(0, {"id": _new_id(data, "cl"), "vehicleId": call["vehicleId"], "callerAlias": call["callerLabel"], "calleeAlias": call["calleeLabel"], "durationSec": dur, "at": now.isoformat()})
            db_store.write_db(data)
            return jsonify({"call": call})

    @app.get("/api/v1/admin/verifications")
    def list_verifications() -> Any:
        with lock:
            return jsonify({"verifications": db_store.read_db()["verifications"]})

    @app.post("/api/v1/admin/verifications/<req_id>/review")
    def review_verification(req_id: str) -> Any:
        body = request.get_json(silent=True) or {}
        approve = bool(body.get("approve", False))
        note = str(body.get("note", "")).strip()
        with lock:
            data = db_store.read_db()
            req = next((vr for vr in data["verifications"] if vr["id"] == req_id), None)
            if not req:
                return jsonify({"error": "Verification request not found"}), 404
            status = "verified" if approve else "rejected"
            req["status"] = status
            req["adminNote"] = note
            if req["kind"] == "account":
                u = next((usr for usr in data["users"] if usr["id"] == req["userId"]), None)
                if u:
                    u["verification"] = status
            elif req.get("vehicleId"):
                v = next((veh for veh in data["vehicles"] if veh["id"] == req["vehicleId"]), None)
                if v:
                    v["verification"] = status
                    v["passActive"] = approve
            data["notifs"].insert(0, {"id": _new_id(data, "n"), "userId": req["userId"], "reportId": req.get("vehicleId") or req["id"], "title": f"{req['title']}: {'Verified by Admin' if approve else 'Rejected'}", "at": datetime.now().isoformat(), "read": False})
            db_store.write_db(data)
            return jsonify({"verificationRequest": req})

    return app


def _local_ipv4s() -> list[str]:
    ips: list[str] = []
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ip = info[4][0]
            if ip and not ip.startswith("127.") and ip not in ips:
                ips.append(ip)
    except OSError:
        pass
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.connect(("8.8.8.8", 80))
        ip = sock.getsockname()[0]
        sock.close()
        if ip and not ip.startswith("127.") and ip not in ips:
            ips.insert(0, ip)
    except OSError:
        pass
    return ips


if __name__ == "__main__":
    host = os.environ.get("SAFAR_HOST", "0.0.0.0")
    port = int(os.environ.get("SAFAR_PORT") or os.environ.get("PORT") or "8787")
    app = create_app()
    print(f"SAFAR Python Flask backend running on http://{host}:{port}")
    print(f"  Local PC / USB adb reverse: http://127.0.0.1:{port}")
    for ip in _local_ipv4s():
        print(f"  Wi-Fi / LAN URL:          http://{ip}:{port}")
    app.run(host=host, port=port, debug=False, threaded=True)
