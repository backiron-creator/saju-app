import json

import pytest
from sqlalchemy import select
from sqlalchemy.orm import sessionmaker

from app import cli
from app import db as app_db
from app.models import DeviceToken, User
from app.services import push

TOKEN = "fcm-token-" + "x" * 40
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30", "relation": "self"}


class FakeSender:
    def __init__(self, gone=()):
        self.sent, self.gone = [], set(gone)

    def send(self, token, title, body, data=None):
        if token in self.gone:
            return push.SendResult(ok=False, unregistered=True, error="404 UNREGISTERED")
        self.sent.append((token, title, body))
        return push.SendResult(ok=True)


@pytest.fixture
def cli_db(engine, monkeypatch):
    Session = sessionmaker(engine, expire_on_commit=False)

    def _db():
        with Session() as s:
            yield s
    monkeypatch.setattr(cli, "get_db", _db)
    return Session


def test_devices_and_settings(client, auth):
    r = client.get("/api/v1/me/notifications", headers=auth)
    assert r.json() == {"morning_push": False, "push_hour": 8, "afternoon_push": False, "afternoon_hour": 15}
    assert client.put("/api/v1/me/notifications", headers=auth,
                      json={"morning_push": True, "push_hour": 24}).status_code == 422
    r = client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 7})
    assert r.json() == {"morning_push": True, "push_hour": 7, "afternoon_push": False, "afternoon_hour": 15}
    r = client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 7,
                                                                   "afternoon_push": True, "afternoon_hour": 14})
    assert r.json()["afternoon_push"] is True and r.json()["afternoon_hour"] == 14
    # 예전 앱은 오후 값을 안 보낸다 → 오후 설정은 그대로
    r = client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 9})
    assert r.json() == {"morning_push": True, "push_hour": 9, "afternoon_push": True, "afternoon_hour": 14}
    assert client.put("/api/v1/me/notifications", headers=auth,
                      json={"morning_push": True, "push_hour": 8, "afternoon_hour": 9}).status_code == 422
    assert client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN}).status_code == 204
    assert client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN}).status_code == 204  # 두 번 괜찮음
    assert client.post("/api/v1/me/devices/remove", headers=auth, json={"token": TOKEN}).status_code == 204
    assert client.post("/api/v1/me/devices", json={"token": TOKEN}).status_code == 401


def test_same_phone_new_account_takes_token(client, auth, signup, engine):
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    other = signup(email="b@example.com").json()
    client.post("/api/v1/me/devices", headers={"Authorization": f"Bearer {other['access_token']}"},
                json={"token": TOKEN})
    with sessionmaker(engine)() as s:
        rows = list(s.scalars(select(DeviceToken)))
        assert len(rows) == 1 and s.get(User, rows[0].user_id).email == "b@example.com"


def test_withdraw_removes_devices(client, auth, engine):
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    assert client.delete("/api/v1/me", headers=auth).status_code == 204
    with sessionmaker(engine)() as s:
        assert s.scalar(select(DeviceToken)) is None


def test_send_morning(client, auth, cli_db, monkeypatch):
    client.post("/api/v1/profiles", headers=auth, json=BASE)
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    client.post("/api/v1/me/devices", headers=auth, json={"token": "gone-" + "y" * 40})
    client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 8})
    fake = FakeSender(gone={"gone-" + "y" * 40})
    monkeypatch.setattr(push, "sender", lambda: fake)

    cli.send_morning(hour=7)  # 아직 시각 전
    assert fake.sent == []
    cli.send_morning(hour=9)  # 8시를 놓쳤어도 그날 안이면 보낸다
    assert len(fake.sent) == 1
    token, title, body = fake.sent[0]
    assert token == TOKEN and "점" not in title  # 제목은 빗댄 한마디, 점수 없음
    lines = body.split("\n")
    assert lines[-1].startswith("오늘 총운 ") and lines[-1].endswith("점")  # 점수는 맨 아래
    assert "점" not in lines[0][:5]
    cli.send_morning(hour=10)  # 같은 날 두 번 보내지 않음
    assert len(fake.sent) == 1
    with cli_db() as s:  # 앱을 지운 휴대폰 토큰은 지운다
        assert [t.token for t in s.scalars(select(DeviceToken))] == [TOKEN]


def test_send_morning_skips_when_off_or_no_key(client, auth, cli_db, monkeypatch):
    client.post("/api/v1/profiles", headers=auth, json=BASE)
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    fake = FakeSender()
    monkeypatch.setattr(push, "sender", lambda: fake)
    cli.send_morning(hour=23)
    assert fake.sent == []  # 알림을 안 켬
    monkeypatch.setattr(push, "sender", lambda: None)
    assert cli.send_morning(hour=23) == 1


def test_load_key(tmp_path):
    p = tmp_path / "k.json"
    assert push.load_key(str(p)) is None  # 없음
    p.write_text("")
    assert push.load_key(str(p)) is None  # 빈 파일
    p.write_text(json.dumps({"type": "service_account", "project_id": "x", "private_key": "k",
                             "client_email": "a@b", "token_uri": "https://oauth2.googleapis.com/token"}))
    assert push.load_key(str(p))["project_id"] == "x"
    p.write_text(json.dumps({"project_info": {}}))  # google-services.json 을 잘못 넣은 경우
    assert push.load_key(str(p)) is None
    assert "google-services.json" in push.key_problem(str(p))
    p.write_text("{")
    assert "JSON" in push.key_problem(str(p))
    assert "폴더" in push.key_problem(str(tmp_path))


def test_fcm_sender_request(monkeypatch):
    import io
    import urllib.error

    import jwt as pyjwt
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import rsa

    k = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    pem = k.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                          serialization.NoEncryption()).decode()
    key = {"type": "service_account", "project_id": "saju-test", "private_key": pem,
           "client_email": "svc@saju-test.iam.gserviceaccount.com", "token_uri": "https://oauth2.googleapis.com/token"}
    calls = []

    class Resp(io.BytesIO):
        def __enter__(self):
            return self

        def __exit__(self, *a):
            return False

    def fake_urlopen(req, timeout=0):
        calls.append(req)
        if req.full_url.endswith("/token"):
            assertion = req.data.decode().split("assertion=")[1]
            claims = pyjwt.decode(assertion, k.public_key(), algorithms=["RS256"],
                                  audience="https://oauth2.googleapis.com/token")
            assert claims["scope"].endswith("firebase.messaging")
            return Resp(b'{"access_token": "at", "expires_in": 3600}')
        if json.loads(req.data)["message"]["token"] == "dead":
            raise urllib.error.HTTPError(req.full_url, 404, "x", {}, io.BytesIO(b'{"error":"UNREGISTERED"}'))
        return Resp(b"{}")

    monkeypatch.setattr(push.urllib.request, "urlopen", fake_urlopen)
    s = push.FcmSender(key)
    assert s.send("tok", "제목", "본문").ok
    r = s.send("dead", "제목", "본문")
    assert not r.ok and r.unregistered
    sends = [c for c in calls if "messages:send" in c.full_url]
    assert sends[0].full_url == "https://fcm.googleapis.com/v1/projects/saju-test/messages:send"
    assert sends[0].headers["Authorization"] == "Bearer at"
    assert len(calls) == 3  # 접근 토큰은 한 번만 받는다


def test_failed_send_retries_next_hour(client, auth, cli_db, monkeypatch, capsys):
    client.post("/api/v1/profiles", headers=auth, json=BASE)
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 8})

    class Down(FakeSender):
        def send(self, token, title, body, data=None):
            return push.SendResult(ok=False, error="503")
    monkeypatch.setattr(push, "sender", lambda: Down())
    cli.send_morning(hour=8)
    fake = FakeSender()
    monkeypatch.setattr(push, "sender", lambda: fake)
    cli.send_morning(hour=9)  # 8시에 실패했으니 9시에 다시
    assert len(fake.sent) == 1
    assert "오전 알림: 대상 1명, 보냄 1명" in capsys.readouterr().out
    cli.push_status()
    out = capsys.readouterr().out
    assert "운세 알림을 켠 계정: 1명" in out and "오전 8시" in out and "오후 끔" in out


def test_send_afternoon(client, auth, cli_db, monkeypatch, capsys):
    client.post("/api/v1/profiles", headers=auth, json=BASE)
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 8,
                                                               "afternoon_push": True, "afternoon_hour": 15})
    fake = FakeSender()
    monkeypatch.setattr(push, "sender", lambda: fake)
    cli.send_morning(hour=8)
    cli.send_morning(hour=14)
    assert len(fake.sent) == 1  # 오전만
    cli.send_morning(hour=15)
    cli.send_morning(hour=16)
    assert len(fake.sent) == 2  # 오후 한 번
    am, pm = fake.sent[0][1:], fake.sent[1][1:]
    assert am[0] != pm[0] or am[1] != pm[1]
    assert pm[1].split("\n")[-1].startswith("오늘 총운 ") and " · " in pm[1].split("\n")[-1]


def test_missed_morning_not_sent_with_afternoon(client, auth, cli_db, monkeypatch):
    """서버가 아침 내내 꺼져 있었으면 오후에 두 통을 한꺼번에 보내지 않는다."""
    client.post("/api/v1/profiles", headers=auth, json=BASE)
    client.post("/api/v1/me/devices", headers=auth, json={"token": TOKEN})
    client.put("/api/v1/me/notifications", headers=auth, json={"morning_push": True, "push_hour": 8,
                                                               "afternoon_push": True, "afternoon_hour": 15})
    fake = FakeSender()
    monkeypatch.setattr(push, "sender", lambda: fake)
    cli.send_morning(hour=15)
    assert len(fake.sent) == 1


def test_compose_order_and_variety():
    from datetime import date
    from types import SimpleNamespace as S

    from app.services.push_message import compose

    secs = [S(field="total", label="총운", score=84, grade="중", text="천천히 가도 괜찮은 날이에요."),
            S(field="wealth", label="재물", score=91, grade="상", text="작은 이익이 쌓여요."),
            S(field="love", label="애정", score=80, grade="중", text=None)]
    t, b = compose("morning", "민수", secs, date(2026, 12, 16), "u1")
    assert b == "천천히 가도 괜찮은 날이에요.\n\n오늘 총운 84점" and "{name}" not in t
    t, b = compose("afternoon", "민수", secs, date(2026, 12, 16), "u1")
    assert b.startswith("오후엔 재물운이 가장 밝아요. 작은 이익이 쌓여요.") and b.endswith("오늘 총운 84점 · 재물 91점")
    titles = {compose("morning", "민수", secs, date(2026, 12, d), "u1")[0] for d in range(1, 15)}
    assert len(titles) >= 3  # 날마다 바뀐다
    pm = {compose("afternoon", "민수", secs, date(2026, 12, d), f"u{d}")[0] for d in range(15, 31)}
    assert "연말이 다가오는데, 즐겁게 오후 시작하세요" in pm  # 연말 인사
