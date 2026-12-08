import uuid

import pytest
from cryptography.exceptions import InvalidTag

from app.core.config import Settings
from app.core.security import decrypt_birth, encrypt_birth, input_hash


def test_birth_encryption_is_bound_to_profile():
    a, b = uuid.uuid4(), uuid.uuid4()
    blob = encrypt_birth({"date": "1990-05-15", "time": "14:30"}, a)
    assert decrypt_birth(blob, a) == {"date": "1990-05-15", "time": "14:30"}
    assert encrypt_birth({"date": "1990-05-15"}, a) != encrypt_birth({"date": "1990-05-15"}, a)  # 매번 다른 nonce
    with pytest.raises(InvalidTag):
        decrypt_birth(blob, b)


def test_input_hash_is_keyed():
    import hashlib
    import json
    payload = {"birth": {"date": "1990-05-15"}}
    plain = hashlib.sha256(json.dumps(payload, sort_keys=True).encode()).hexdigest()
    assert input_hash(payload) == input_hash(dict(payload)) != plain


def test_dev_secrets_rejected_outside_dev():
    with pytest.raises(ValueError):
        Settings(env="prod")


@pytest.mark.parametrize("given", [
    "postgres://u:p@h:5432/d",
    "postgresql://u:p@h:5432/d",
    "postgresql+psycopg://u:p@h:5432/d",
])
def test_hosting_database_url_uses_psycopg(given):
    # Render 같은 호스팅이 주는 주소 형식을 그대로 넣어도 psycopg 드라이버로 붙는다
    assert Settings(database_url=given).database_url == "postgresql+psycopg://u:p@h:5432/d"


def test_unexpected_error_is_json_with_request_id():
    """예상 못 한 서버 오류도 앱이 읽을 수 있는 JSON + 요청 번호로 답한다(서버 기록에서 그 번호로 찾음)."""
    from fastapi.testclient import TestClient

    from app.main import create_app

    app = create_app()

    @app.get("/boom")
    def boom():
        raise RuntimeError("x")

    with TestClient(app, raise_server_exceptions=False) as c:
        r = c.get("/boom", headers={"x-request-id": "req_test1"})
    assert r.status_code == 500
    err = r.json()["error"]
    assert err["code"] == "INTERNAL_ERROR" and err["request_id"] == "req_test1"
    assert "req_test1" in err["message"] and r.headers["x-request-id"] == "req_test1"
