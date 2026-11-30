"""Unit & integration tests for the SAFAR Python Flask backend."""

from __future__ import annotations

import os
import tempfile
import unittest

from backend.app import create_app
from backend.db import DatabaseStore


class SafarBackendTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        sqlite_file = os.path.join(self.tmp.name, "test_safar.db")
        self.store = DatabaseStore(force_sqlite=True, sqlite_path=sqlite_file)
        self.app = create_app(self.store)
        self.client = self.app.test_client()

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def test_health_and_mh_1234_vehicles(self) -> None:
        h = self.client.get("/api/v1/health")
        self.assertEqual(h.status_code, 200)
        self.assertEqual(h.get_json()["backend"], "python-flask")

        search = self.client.get("/api/v1/vehicles/search?q=1234")
        self.assertEqual(search.status_code, 200)
        plates = [v["reg"] for v in search.get_json()["vehicles"]]
        self.assertEqual(plates, ["MH01AB1234", "MH02CD1234", "MH03EF1234", "MH04GH1234"])

        lookup = self.client.get("/api/v1/vehicles/lookup?registration=MH03EF1234")
        self.assertEqual(lookup.status_code, 200)
        body = lookup.get_json()
        self.assertEqual(body["maskedReg"], "MH03••34")
        self.assertNotIn("email", body)
        self.assertNotIn("ownerId", body)

    def test_register_and_admin_verification_with_docs(self) -> None:
        res = self.client.post(
            "/api/v1/auth/register",
            json={
                "name": "Sneha Patil",
                "email": "sneha@example.com",
                "password": "secret",
                "role": "owner",
                "docs": [{"id": "d1", "docType": "Driving License / ID", "fileName": "dl.pdf", "docNumber": "DL-12", "expiry": "2030-01-01", "uploadedAt": "2026-11-28T10:00:00"}],
            },
        )
        self.assertEqual(res.status_code, 201)
        req_id = res.get_json()["verificationRequest"]["id"]

        verifs = self.client.get("/api/v1/admin/verifications").get_json()["verifications"]
        self.assertTrue(any(v["id"] == req_id and v["status"] == "pending" for v in verifs))

        approve = self.client.post(f"/api/v1/admin/verifications/{req_id}/review", json={"approve": True})
        self.assertEqual(approve.status_code, 200)
        self.assertEqual(approve.get_json()["verificationRequest"]["status"], "verified")

    def test_chat_call_and_sync_roundtrip(self) -> None:
        chat_res = self.client.post("/api/v1/chats", json={"reg": "MH03EF1234", "reporterId": "u_o1"})
        self.assertEqual(chat_res.status_code, 201)
        tid = chat_res.get_json()["thread"]["id"]

        msg_res = self.client.post(f"/api/v1/chats/{tid}/messages", json={"senderId": "u_o1", "text": "Your headlights are on!"})
        self.assertEqual(msg_res.status_code, 201)

        call_res = self.client.post("/api/v1/calls", json={"reg": "MH03EF1234", "callerId": "u_o1", "offerSdp": "offer-sdp"})
        self.assertEqual(call_res.status_code, 201)
        cid = call_res.get_json()["call"]["id"]

        ans_res = self.client.post(f"/api/v1/calls/{cid}/answer", json={"answerSdp": "answer-sdp"})
        self.assertEqual(ans_res.status_code, 200)
        self.assertEqual(ans_res.get_json()["call"]["status"], "connected")

        end_res = self.client.post(f"/api/v1/calls/{cid}/end")
        self.assertEqual(end_res.status_code, 200)
        self.assertEqual(end_res.get_json()["call"]["status"], "ended")

        db_state = self.client.get("/db").get_json()
        self.assertTrue(any(c["id"] == tid and c["messages"][-1]["text"] == "Your headlights are on!" for c in db_state["chats"]))
        self.assertTrue(any(cl["calleeAlias"] == "Owner • MH03••34" for cl in db_state["calls"]))


if __name__ == "__main__":
    unittest.main()
