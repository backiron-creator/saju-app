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
