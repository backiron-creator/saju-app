import pytest
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models import AiMessage, User
from app.services import ai

API = "/api/v1"
ME = {"nickname": "홍길동", "relation": "self", "gender": "male", "calendar_type": "solar",
      "birth_date": "1990-05-15", "birth_time": "10:30"}


@pytest.fixture
def admin(client, signup, engine):
    tokens = signup(email="admin@example.com", ai_transfer=True).json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    return {"Authorization": f"Bearer {tokens['access_token']}"}


@pytest.fixture
def key(monkeypatch):
    monkeypatch.setattr(get_settings(), "anthropic_api_key", "test-key")


@pytest.fixture
def fake_ai(monkeypatch):
    calls = []

    def _ask(context, history, question):
        calls.append({"context": context, "history": history, "question": question})
        return ai.Answer(text=f"답: {question}", status="ok", model="claude-opus-5-5", input_tokens=1000,
                         output_tokens=500, cache_read_tokens=3000)
    monkeypatch.setattr(ai, "ask", _ask)
    return calls


def profile(client, headers):
    r = client.post(f"{API}/profiles", headers=headers, json=ME)
    assert r.status_code == 201, r.text
    return r.json()["id"]


def test_admin_only_by_default(client, auth, admin):
    s = client.get(f"{API}/ai/status", headers=auth).json()
    assert s["available"] is False and s["mode"] == "admin" and s["price"] == 10
    assert client.post(f"{API}/ai/ask", headers=auth,
                       json={"profile_id": profile(client, auth), "question": "올해 운?"}).status_code == 403
    a = client.get(f"{API}/ai/status", headers=admin).json()
    assert a["available"] is True and a["ready"] is False and a["consent"] is True


def test_not_ready_without_key(client, admin):
    r = client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": profile(client, admin), "question": "올해 운?"})
    assert r.status_code == 503 and r.json()["error"]["code"] == "AI_NOT_READY"


def test_ask_charges_points_and_keeps_history(client, admin, key, fake_ai):
    pid = profile(client, admin)
    r = client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": pid, "question": "올해 재물운은요?"})
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["answer"]["content"] == "답: 올해 재물운은요?" and j["answer"]["points"] == 0  # 첫 질문 무료
    assert j["balance"] == 30 and j["used_today"] == 1 and j["free_left"] == 0
    ctx = fake_ai[0]["context"]
    assert "경오" in ctx and "경진" in ctx and "지금 대운" in ctx and "용신" in ctx
    assert "홍길동" not in ctx and "1990-05-15" not in ctx  # 이름·생년월일은 보내지 않는다

    r2 = client.post(f"{API}/ai/ask", headers=admin,
                     json={"profile_id": pid, "chat_id": j["chat_id"], "question": "그럼 내년은요?"})
    assert r2.status_code == 200 and r2.json()["chat_id"] == j["chat_id"]
    assert r2.json()["answer"]["points"] == 10 and r2.json()["balance"] == 20  # 가입 30P - 10P
    assert fake_ai[1]["history"] == [{"role": "user", "content": "올해 재물운은요?"},
                                     {"role": "assistant", "content": "답: 올해 재물운은요?"}]
    chat = client.get(f"{API}/ai/chats/{j['chat_id']}", headers=admin).json()
    assert [m["role"] for m in chat["messages"]] == ["user", "assistant", "user", "assistant"]
    assert chat["title"] == "올해 재물운은요?"
    assert len(client.get(f"{API}/ai/chats", headers=admin).json()) == 1
    hist = client.get(f"{API}/me/wallet", headers=admin).json()["history"]
    assert hist[0]["kind"] == "ai" and sum(h["kind"] == "ai" for h in hist) == 1


def test_not_enough_points(client, admin, key, fake_ai):
    client.put(f"{API}/admin/ai/settings", headers=admin, json={"price": 100, "free_questions": 0})
    r = client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": profile(client, admin), "question": "운?"})
    assert r.status_code == 402 and r.json()["error"]["code"] == "NOT_ENOUGH_POINTS"
    assert r.json()["error"]["need"] == 100 and not fake_ai


def test_failure_gives_points_back(client, admin, key, monkeypatch):
    def boom(*a):
        raise ai.AiUnavailable("connection")
    monkeypatch.setattr(ai, "ask", boom)
    r = client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": profile(client, admin), "question": "운?"})
    assert r.status_code == 503 and r.json()["error"]["code"] == "AI_UNAVAILABLE"
    w = client.get(f"{API}/me/wallet", headers=admin).json()
    assert w["balance"] == 30 and w["bonus"] == 30
    assert client.get(f"{API}/ai/chats", headers=admin).json() == []


def test_refusal_gives_points_back(client, admin, key, monkeypatch, engine):
    monkeypatch.setattr(ai, "ask", lambda *a: ai.Answer(text="", status="refused", model="m"))
    r = client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": profile(client, admin), "question": "운?"})
    assert r.status_code == 200 and r.json()["answer"]["status"] == "refused"
    assert r.json()["answer"]["points"] == 0 and r.json()["balance"] == 30


def test_consent_required_then_agree(client, auth, admin, key, fake_ai):
    client.put(f"{API}/admin/ai/settings", headers=admin, json={"mode": "on"})
    pid = profile(client, auth)
    r = client.post(f"{API}/ai/ask", headers=auth, json={"profile_id": pid, "question": "운?"})
    assert r.status_code == 403 and r.json()["error"]["code"] == "AI_CONSENT_REQUIRED"
    assert client.post(f"{API}/ai/consent", headers=auth).status_code == 204
    assert client.get(f"{API}/ai/status", headers=auth).json()["consent"] is True
    assert client.post(f"{API}/ai/ask", headers=auth, json={"profile_id": pid, "question": "운?"}).status_code == 200


def test_daily_limit(client, admin, key, fake_ai):
    client.put(f"{API}/admin/ai/settings", headers=admin, json={"daily_limit": 1, "price": 0})
    pid = profile(client, admin)
    assert client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": pid, "question": "1"}).status_code == 200
    r = client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": pid, "question": "2"})
    assert r.status_code == 429 and r.json()["error"]["code"] == "AI_DAILY_LIMIT"


def test_other_users_chat_hidden(client, auth, admin, key, fake_ai):
    client.put(f"{API}/admin/ai/settings", headers=admin, json={"mode": "on"})
    j = client.post(f"{API}/ai/ask", headers=admin,
                    json={"profile_id": profile(client, admin), "question": "운?"}).json()
    assert client.get(f"{API}/ai/chats/{j['chat_id']}", headers=auth).status_code == 404
    client.post(f"{API}/ai/consent", headers=auth)
    r = client.post(f"{API}/ai/ask", headers=auth,
                    json={"profile_id": profile(client, auth), "chat_id": j["chat_id"], "question": "운?"})
    assert r.status_code == 404


def test_admin_settings_and_usage(client, auth, admin, key, fake_ai, engine):
    assert client.get(f"{API}/admin/ai/settings", headers=auth).status_code == 403
    s = client.put(f"{API}/admin/ai/settings", headers=admin, json={"mode": "on", "price": 5,
                                                                       "free_questions": 0}).json()
    assert s["mode"] == "on" and s["price"] == 5 and s["ready"] is True and s["model"] == "claude-opus-5-5"
    assert client.put(f"{API}/admin/ai/settings", headers=admin, json={"mode": "x"}).status_code == 422
    client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": profile(client, admin), "question": "운?"})
    u = client.get(f"{API}/admin/ai/usage?days=7", headers=admin).json()
    assert u["total"]["questions"] == 1 and u["total"]["points"] == 5
    assert u["days"][-1]["users"] == 1 and u["days"][-1]["cost_usd"] == pytest.approx(0.0146)
    with Session(engine) as s:
        assert s.scalar(select(AiMessage.model).where(AiMessage.role == "assistant")) == "claude-opus-5-5"


def test_delete_profile_removes_chats(client, admin, key, fake_ai):
    pid = profile(client, admin)
    client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": pid, "question": "운?"})
    assert client.delete(f"{API}/profiles/{pid}", headers=admin).status_code == 204
    assert client.get(f"{API}/ai/chats", headers=admin).json() == []


def test_hour_unknown_context(client, admin, key, fake_ai):
    r = client.post(f"{API}/profiles", headers=admin, json={**ME, "birth_time": None})
    client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": r.json()["id"], "question": "운?"})
    assert "태어난 시각을 모름" in fake_ai[0]["context"]


def test_beta_testers_only(client, auth, signup, admin, key, fake_ai):
    other = {"Authorization": f"Bearer {signup(email='other@example.com', ai_transfer=True).json()['access_token']}"}
    me_email = "user@example.com"
    s = client.put(f"{API}/admin/ai/settings", headers=admin,
                   json={"mode": "beta", "testers": [me_email.upper(), " ", me_email]}).json()
    assert s["mode"] == "beta" and s["testers"] == [me_email]
    st = client.get(f"{API}/ai/status", headers=auth).json()
    assert st["available"] is True and st["testing"] is True and st["free_left"] == 1
    assert client.get(f"{API}/ai/status", headers=other).json()["available"] is False
    assert client.get(f"{API}/ai/status", headers=admin).json()["available"] is True
    assert client.post(f"{API}/ai/ask", headers=other,
                       json={"profile_id": profile(client, other), "question": "운?"}).status_code == 403
    assert client.put(f"{API}/admin/ai/settings", headers=admin, json={"testers": ["not-an-email"]}).status_code == 422


def test_open_to_everyone(client, auth, admin, key, fake_ai):
    client.put(f"{API}/admin/ai/settings", headers=admin, json={"mode": "on"})
    st = client.get(f"{API}/ai/status", headers=auth).json()
    assert st["available"] is True and st["testing"] is False and st["mode"] == "on"
    client.post(f"{API}/ai/consent", headers=auth)
    pid = profile(client, auth)
    j = client.post(f"{API}/ai/ask", headers=auth, json={"profile_id": pid, "question": "운?"}).json()
    assert j["answer"]["points"] == 0 and j["balance"] == 30 and j["free_left"] == 0
    j = client.post(f"{API}/ai/ask", headers=auth, json={"profile_id": pid, "question": "또?"}).json()
    assert j["answer"]["points"] == 10 and j["balance"] == 20


def test_refused_answer_keeps_free_question(client, admin, key, monkeypatch):
    monkeypatch.setattr(ai, "ask", lambda *a: ai.Answer(text="", status="refused", model="m"))
    client.post(f"{API}/ai/ask", headers=admin, json={"profile_id": profile(client, admin), "question": "운?"})
    assert client.get(f"{API}/ai/status", headers=admin).json()["free_left"] == 1


def test_total_daily_limit(client, auth, admin, key, fake_ai):
    client.put(f"{API}/admin/ai/settings", headers=admin, json={"mode": "on", "total_daily_limit": 1, "price": 0})
    assert client.post(f"{API}/ai/ask", headers=admin,
                       json={"profile_id": profile(client, admin), "question": "1"}).status_code == 200
    client.post(f"{API}/ai/consent", headers=auth)
    r = client.post(f"{API}/ai/ask", headers=auth, json={"profile_id": profile(client, auth), "question": "2"})
    assert r.status_code == 429 and r.json()["error"]["code"] == "AI_BUSY"
    assert client.post(f"{API}/ai/ask", headers=admin,  # 운영자 시험은 막지 않는다
                       json={"profile_id": profile(client, admin), "question": "3"}).status_code == 200
    assert client.get(f"{API}/admin/ai/settings", headers=admin).json()["total_today"] == 2
