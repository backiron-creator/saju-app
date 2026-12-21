import urllib.error
from datetime import date

import pytest
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.v1 import attendance
from app.models import User
from app.services import billing

API = "/api/v1"
ME = {"nickname": "나", "relation": "self", "gender": "male", "calendar_type": "solar",
      "birth_date": "1990-05-15", "birth_time": "14:30"}
YOU = {"nickname": "지은", "relation": "partner", "gender": "female", "calendar_type": "solar",
       "birth_date": "1992-01-10", "birth_time": "09:00"}


@pytest.fixture
def admin(client, signup, engine):
    tokens = signup(email="admin@example.com").json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def profile(client, headers, body=ME):
    r = client.post(f"{API}/profiles", headers=headers, json=body)
    assert r.status_code == 201, r.text
    return r.json()["id"]


def paywall(client, admin, mode):
    r = client.put(f"{API}/admin/billing/settings", headers=admin, json={"paywall": mode})
    assert r.status_code == 200 and r.json()["paywall"] == mode


def test_paywall_off_by_default_everything_open(client, auth):
    pid = profile(client, auth)
    assert client.get(f"{API}/profiles/{pid}/tojeong?year=2027", headers=auth).status_code == 200
    assert client.get(f"{API}/profiles/{pid}/lifetime", headers=auth).status_code == 200
    c = client.get(f"{API}/billing/catalog", headers=auth).json()
    assert c["paywall"] is False and c["store"] == "none" and c["can_test"] is False
    assert [p["id"] for p in c["products"]] == ["points_30", "points_100", "points_220", "points_600"]
    assert {i["item"]: i["price"] for i in c["items"]} == {"newyear": 30, "tojeong": 30, "reading": 50,
                                                           "lifetime": 50, "compat": 30, "taeil": 20,
                                                           "tarot_deep": 20}


def test_welcome_points_once(client, auth):
    w = client.get(f"{API}/me/wallet", headers=auth).json()
    assert w["balance"] == 30 and w["bonus"] == 30 and w["history"][0]["kind"] == "welcome"
    assert client.get(f"{API}/me/wallet", headers=auth).json()["balance"] == 30


def test_admin_mode_locks_only_admins(client, auth, admin):
    paywall(client, admin, "admin")
    pid = profile(client, auth)
    assert client.get(f"{API}/profiles/{pid}/lifetime", headers=auth).status_code == 200
    apid = profile(client, admin)
    r = client.get(f"{API}/profiles/{apid}/lifetime", headers=admin)
    assert r.status_code == 402
    e = r.json()["error"]
    assert e["code"] == "LOCKED" and e["lock"]["item"] == "lifetime" and e["lock"]["price"] == 50
    assert e["lock"]["balance"] == 30 and e["lock"]["label"] == "나 · 평생운세"
    assert e["lock"]["target"] == {"item": "lifetime", "profile_id": apid}


def test_unlock_spends_bonus_first_and_is_idempotent(client, auth, admin):
    paywall(client, admin, "on")
    pid = profile(client, auth)
    url = f"{API}/profiles/{pid}/tojeong?year=2027"
    locked = client.get(url, headers=auth).json()["error"]["lock"]
    assert locked["target"] == {"item": "tojeong", "profile_id": pid, "year": 2027}
    # 가입 30P 로 30P 토정비결 열기
    r = client.post(f"{API}/me/unlocks", headers=auth, json={"item": "tojeong", "profile_id": pid, "year": 2027})
    assert r.status_code == 200 and r.json()["balance"] == 0 and r.json()["label"] == "나 · 2027년 토정비결"
    assert client.get(url, headers=auth).status_code == 200
    # 같은 걸 다시 열어도 빼지 않음
    assert client.post(f"{API}/me/unlocks", headers=auth,
                       json={"item": "tojeong", "profile_id": pid, "year": 2027}).json()["balance"] == 0
    # 다른 해는 따로
    assert client.get(f"{API}/profiles/{pid}/tojeong?year=2028", headers=auth).status_code == 402
    r = client.post(f"{API}/me/unlocks", headers=auth, json={"item": "tojeong", "profile_id": pid, "year": 2028})
    assert r.status_code == 402 and r.json()["error"]["code"] == "NOT_ENOUGH_POINTS"
    w = client.get(f"{API}/me/wallet", headers=auth).json()
    assert w["unlocks"][0]["label"] == "나 · 2027년 토정비결" and w["history"][0]["points"] == -30


def test_unlock_follows_birth_not_profile(client, auth, admin):
    paywall(client, admin, "on")
    pid = profile(client, auth)
    client.post(f"{API}/me/unlocks", headers=auth, json={"item": "tojeong", "profile_id": pid, "year": 2027})
    assert client.delete(f"{API}/profiles/{pid}", headers=auth).status_code == 204
    again = profile(client, auth)  # 같은 사람을 다시 등록해도 열려 있음
    assert client.get(f"{API}/profiles/{again}/tojeong?year=2027", headers=auth).status_code == 200
    other = profile(client, auth, YOU)
    assert client.get(f"{API}/profiles/{other}/tojeong?year=2027", headers=auth).status_code == 402


def test_compat_details_locked_but_score_free(client, auth, admin):
    paywall(client, admin, "on")
    a, b = profile(client, auth), profile(client, auth, YOU)
    r = client.post(f"{API}/compatibility", headers=auth,
                    json={"profile_id": a, "partner_profile_id": b, "relation_type": "lover"}).json()
    assert r["score"] > 0 and r["summary"] and r["items"] == [] and r["lock"]["item"] == "compat"
    assert r["lock"]["target"] == {"item": "compat", "profile_id": a, "partner_profile_id": b}
    u = client.post(f"{API}/me/unlocks", headers=auth, json={"item": "compat", "profile_id": b,
                                                             "partner_profile_id": a})
    assert u.status_code == 200
    r2 = client.get(f"{API}/compatibility/{r['id']}", headers=auth).json()  # 순서 바꿔 열어도 같은 두 사람
    assert r2["items"] and r2["lock"] is None


def test_test_purchase_admin_only_and_not_revenue(client, auth, admin):
    assert client.post(f"{API}/billing/test-purchase", headers=auth, json={"product_id": "points_30"}).status_code == 403
    r = client.post(f"{API}/billing/test-purchase", headers=admin, json={"product_id": "points_100"})
    assert r.status_code == 200 and r.json()["points"] == 100 and r.json()["store"] == "test"
    assert client.get(f"{API}/me/wallet", headers=admin).json()["balance"] == 130
    s = client.get(f"{API}/admin/billing/summary", headers=admin).json()
    assert s["all_time"]["gross"] == 0 and s["store_ready"] is False
    assert client.post(f"{API}/billing/test-purchase", headers=admin, json={"product_id": "nope"}).status_code == 422


class FakePlay:
    def __init__(self, state=0, tag=None, ptype=None, fail=None):
        self.state, self.tag, self.ptype, self.fail = state, tag, ptype, fail
        self.acked = []
        self.voided_list = []

    def get_product(self, product_id, token):
        if self.fail:
            raise urllib.error.HTTPError("u", self.fail, "x", {}, None)
        g = {"purchaseState": self.state, "orderId": "GPA.1234", "acknowledgementState": 0}
        if self.tag:
            g["obfuscatedExternalAccountId"] = self.tag
        if self.ptype is not None:
            g["purchaseType"] = self.ptype
        return g

    def acknowledge(self, product_id, token):
        self.acked.append(token)

    def voided(self, start_ms):
        return self.voided_list


def test_google_purchase_verify_refund(client, auth, admin, engine, monkeypatch):
    play = FakePlay()
    monkeypatch.setattr(billing, "google", lambda: play)
    body = {"product_id": "points_220", "purchase_token": "token-abcdefghij"}
    client.get(f"{API}/me/wallet", headers=auth)  # 가입 30P
    r = client.post(f"{API}/billing/google", headers=auth, json=body)
    assert r.status_code == 200 and r.json()["points"] == 220 and r.json()["balance"] == 250
    assert play.acked == ["token-abcdefghij"]
    # 같은 토큰을 다시 보내도 한 번만
    assert client.post(f"{API}/billing/google", headers=auth, json=body).json()["balance"] == 250
    # 다른 계정이 같은 토큰을 쓰면 거절
    assert client.post(f"{API}/billing/google", headers=admin, json=body).status_code == 409

    s = client.get(f"{API}/admin/billing/summary", headers=admin).json()
    assert s["today"]["amount"] == 19800 and s["month"]["net"] == 19800

    page = client.get(f"{API}/admin/billing/purchases?q=user@", headers=admin).json()
    assert page["total"] == 1 and page["items"][0]["order_id"] == "GPA.1234"
    # 구글에서 환불된 결제를 가져오면 포인트를 뺀다
    play.voided_list = [{"purchaseToken": "token-abcdefghij"}]
    assert client.post(f"{API}/admin/billing/sync-voided", headers=admin).json() == {"refunded": 1}
    assert client.get(f"{API}/me/wallet", headers=auth).json()["balance"] == 30
    assert client.post(f"{API}/admin/billing/sync-voided", headers=admin).json() == {"refunded": 0}
    s = client.get(f"{API}/admin/billing/summary", headers=admin).json()
    assert s["today"]["net"] == 0 and s["all_time"]["refunded"] == 19800


def test_google_purchase_rejections(client, auth, monkeypatch):
    body = {"product_id": "points_30", "purchase_token": "token-zzzzzzzzzz"}
    assert client.post(f"{API}/billing/google", headers=auth, json=body).json()["error"]["code"] == "STORE_NOT_READY"
    monkeypatch.setattr(billing, "google", lambda: FakePlay(state=1))
    assert client.post(f"{API}/billing/google", headers=auth, json=body).json()["error"]["code"] == "PURCHASE_NOT_DONE"
    monkeypatch.setattr(billing, "google", lambda: FakePlay(tag="someone-else"))
    assert client.post(f"{API}/billing/google", headers=auth, json=body).json()["error"]["code"] == "PURCHASE_USED"
    monkeypatch.setattr(billing, "google", lambda: FakePlay(fail=400))
    assert client.post(f"{API}/billing/google", headers=auth, json=body).json()["error"]["code"] == "PURCHASE_INVALID"
    monkeypatch.setattr(billing, "google", lambda: FakePlay(ptype=0))  # 라이선스 테스터 결제
    r = client.post(f"{API}/billing/google", headers=auth, json=body).json()
    assert r["store"] == "test"


def test_admin_refund_grant_and_settings(client, auth, admin, engine):
    uid = client.get(f"{API}/admin/users?q=user@", headers=admin).json()["items"][0]["id"]
    w = client.post(f"{API}/admin/users/{uid}/points", headers=admin, json={"amount": 15, "memo": "사과 포인트"}).json()
    assert w["balance"] == 15 and w["history"][0]["memo"] == "사과 포인트"

    with Session(engine) as s:
        u = s.scalar(select(User).where(User.email == "user@example.com"))
        p = billing.credit(s, u, "google", "points_30", "tok-123456789", "GPA.9")
        pid = str(p.id)
    r = client.post(f"{API}/admin/billing/purchases/{pid}/refund", headers=admin, json={"reason": "실수 결제"})
    assert r.json()["status"] == "refunded"
    assert client.get(f"{API}/admin/users/{uid}/points", headers=admin).json()["balance"] == 15

    c = client.put(f"{API}/admin/billing/settings", headers=admin,
                   json={"items": {"tojeong": 40}, "bonus": {"welcome": 0}, "products": {"points_30": {"points": 33}}}).json()
    assert c["items"]["tojeong"]["price"] == 40 and c["bonus"]["welcome"] == 0 and c["products"][0]["points"] == 33
    c = client.put(f"{API}/admin/billing/settings", headers=admin, json={"items": {"reading": 60}}).json()
    assert c["items"]["tojeong"]["price"] == 40 and c["items"]["reading"]["price"] == 60  # 앞서 바꾼 값 유지
    assert client.put(f"{API}/admin/billing/settings", headers=admin, json={"items": {"x": 1}}).status_code == 422
    assert client.put(f"{API}/admin/billing/settings", headers=admin, json={"bonus": {"welcome": -1}}).status_code == 422
    assert client.put(f"{API}/admin/billing/settings", headers=admin, json={"paywall": "maybe"}).status_code == 422
    assert client.put(f"{API}/admin/billing/settings", headers=auth, json={"paywall": "on"}).status_code == 403


def test_attendance_points(client, auth, admin, monkeypatch):
    """오운완 이벤트를 끄면 예전 규칙(하루 1P, 7일마다 5P)"""
    assert client.put(f"{API}/admin/ounwan", headers=admin, json={"enabled": False}).json()["active"] is False
    day = {"d": date(2027, 1, 1)}
    monkeypatch.setattr(attendance, "today_kst", lambda: day["d"])
    r = client.post(f"{API}/me/attendance", headers=auth).json()
    assert r["points"] == 1 and "1P" in r["message"]
    assert client.post(f"{API}/me/attendance", headers=auth).json()["points"] == 0
    for d in range(2, 8):
        day["d"] = date(2027, 1, d)
        r = client.post(f"{API}/me/attendance", headers=auth).json()
    assert r["streak"] == 7 and r["points"] == 6  # 하루 1P + 7일 연속 5P
    w = client.get(f"{API}/me/wallet", headers=auth).json()
    assert w["balance"] == 30 + 7 + 5


def test_partial_refund_quote(client, auth, admin, engine):
    """환불 정책 3-2: 무료 포인트부터 쓰고, 유료는 먼저 충전한 것부터 쓴 것으로 보고 남은 만큼만 환불"""
    with Session(engine) as s:
        u = s.scalar(select(User).where(User.email == "user@example.com"))
        _, bonus0 = billing.balance(s, u.id)
        first = billing.credit(s, u, "google", "points_100", "tok-first-0000001", "GPA.1")
        second = billing.credit(s, u, "google", "points_30", "tok-second-000001", "GPA.2")
        billing.spend(s, u, bonus0 + 20, "ai", "질문")  # 무료 포인트를 다 쓰고 유료 20P
        first_id, second_id, uid = str(first.id), str(second.id), u.id

    q = client.get(f"{API}/admin/billing/purchases/{first_id}/refund-quote", headers=admin).json()
    assert q == {"price_krw": 9900, "points": 100, "left_points": 80, "refund_krw": 7920}
    q2 = client.get(f"{API}/admin/billing/purchases/{second_id}/refund-quote", headers=admin).json()
    assert q2["left_points"] == 30 and q2["refund_krw"] == 3300  # 나중 결제는 아직 안 씀
    assert client.get(f"{API}/admin/billing/purchases/{first_id}/refund-quote", headers=auth).status_code == 403

    r = client.post(f"{API}/admin/billing/purchases/{first_id}/refund", headers=admin,
                    json={"reason": "고객 요청", "refund_krw": q["refund_krw"], "refund_points": q["left_points"]}).json()
    assert r["status"] == "refunded" and r["refund_krw"] == 7920 and r["refund_points"] == 80
    with Session(engine) as s:
        assert billing.balance(s, uid) == (30, 0)  # 마이너스 없이 나중 결제 30P만 남음
    s = client.get(f"{API}/admin/billing/summary", headers=admin).json()
    assert s["all_time"]["refunded"] == 7920 and s["today"]["refund_amount"] == 7920
