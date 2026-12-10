from datetime import datetime, timedelta, timezone

from sqlalchemy import update
from sqlalchemy.orm import Session

from app.models import User


def _user(signup, email):
    t = signup(email=email).json()
    return {"Authorization": f"Bearer {t['access_token']}"}


def _bonus(client, h):
    return client.get("/api/v1/me/wallet", headers=h).json()


def test_invite_code_and_redeem(client, signup):
    a = _user(signup, "a@example.com")
    b = _user(signup, "b@example.com")
    me = client.get("/api/v1/me/invite", headers=a).json()
    assert len(me["code"]) == 6 and me["inviter_points"] == 20 and me["invitee_points"] == 10
    assert me["can_redeem"] is True and me["invited_count"] == 0
    assert client.get("/api/v1/me/invite", headers=a).json()["code"] == me["code"]  # 늘 같은 코드

    before_a, before_b = _bonus(client, a)["balance"], _bonus(client, b)["balance"]
    r = client.post("/api/v1/me/invite/redeem", headers=b, json={"code": me["code"].lower()})
    assert r.status_code == 200 and r.json()["added_points"] == 10
    assert _bonus(client, b)["balance"] == before_b + 10
    assert _bonus(client, a)["balance"] == before_a + 20
    a_now = client.get("/api/v1/me/invite", headers=a).json()
    assert a_now["invited_count"] == 1 and a_now["earned_points"] == 20
    b_now = client.get("/api/v1/me/invite", headers=b).json()
    assert b_now["redeemed"] is True and b_now["can_redeem"] is False

    r = client.post("/api/v1/me/invite/redeem", headers=b, json={"code": me["code"]})
    assert r.json()["error"]["code"] == "INVITE_ALREADY_USED"
    # 거꾸로(내가 초대한 친구 코드) 넣기 막기
    b_code = b_now["code"]
    r = client.post("/api/v1/me/invite/redeem", headers=a, json={"code": b_code})
    assert r.json()["error"]["code"] == "INVITE_SELF"


def test_redeem_rules(client, signup, engine):
    a = _user(signup, "a@example.com")
    code = client.get("/api/v1/me/invite", headers=a).json()["code"]
    assert client.post("/api/v1/me/invite/redeem", headers=a, json={"code": code}).json()["error"]["code"] == "INVITE_SELF"
    c = _user(signup, "c@example.com")
    assert client.post("/api/v1/me/invite/redeem", headers=c, json={"code": "ZZZZZZ"}).json()["error"]["code"] \
        == "INVITE_NOT_FOUND"
    with Session(engine) as s:  # 가입 8일 지난 사람
        s.execute(update(User).where(User.email == "c@example.com")
                  .values(created_at=datetime.now(timezone.utc) - timedelta(days=8)))
        s.commit()
    r = client.post("/api/v1/me/invite/redeem", headers=c, json={"code": code})
    assert r.status_code == 403 and r.json()["error"]["code"] == "INVITE_EXPIRED"
    assert client.get("/api/v1/me/invite", headers=c).json()["can_redeem"] is False


def test_monthly_cap_only_limits_inviter(client, signup):
    a = _user(signup, "a@example.com")
    code = client.get("/api/v1/me/invite", headers=a).json()["code"]
    from app.services import billing
    cap = billing.defaults()["bonus"]["invite_monthly_cap"]
    for i in range(cap + 1):
        h = _user(signup, f"f{i}@example.com")
        assert client.post("/api/v1/me/invite/redeem", headers=h, json={"code": code}).json()["added_points"] == 10
    a_now = client.get("/api/v1/me/invite", headers=a).json()
    assert a_now["invited_count"] == cap + 1 and a_now["earned_points"] == 20 * cap
