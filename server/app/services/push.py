"""휴대폰 알림 보내기 (Firebase Cloud Messaging HTTP v1).

서비스 계정 키(JSON)로 JWT 를 서명해 구글 OAuth 토큰을 받고, 그 토큰으로 메시지를 보낸다.
추가 라이브러리 없이 이미 쓰는 pyjwt·cryptography 와 표준 urllib 만 쓴다.
키 파일이 없거나 비어 있으면 configured() 가 False 이고 아무것도 보내지 않는다.
"""

from __future__ import annotations

import json
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path

import jwt

from ..core.config import get_settings

SCOPE = "https://www.googleapis.com/auth/firebase.messaging"


@dataclass
class SendResult:
    ok: bool
    unregistered: bool = False  # 앱을 지웠거나 토큰이 바뀜 → DB 에서 지운다
    error: str | None = None


def key_problem(path: str | None = None) -> str | None:
    """키 파일이 왜 안 되는지 사람이 읽을 말로. 문제가 없으면 None."""
    p = Path(path or get_settings().fcm_key_path)
    try:
        if not p.exists():
            return "키 파일이 컨테이너에 없어요(infra/firebase-key.json 을 만들고 update-prod.sh 를 다시 실행)."
        if p.is_dir():
            return "infra/firebase-key.json 이 파일이 아니라 폴더예요. 지우고 파일로 다시 만들어 주세요."
        if p.stat().st_size == 0:
            return "키 파일이 비어 있어요(내용을 붙여 넣고 저장했는지 확인)."
        key = json.loads(p.read_text(encoding="utf-8"))
    except PermissionError:
        return "키 파일을 읽을 권한이 없어요(sudo bash infra/update-prod.sh 로 권한을 맞춰 주세요)."
    except (OSError, ValueError):
        return "키 파일 내용이 올바른 JSON 이 아니에요(붙여 넣다 잘렸는지 확인)."
    if "project_info" in key:
        return "google-services.json 이 들어 있어요. Firebase 서비스 계정 키(새 비공개 키 생성)로 바꿔 주세요."
    if key.get("type") != "service_account" or not key.get("private_key") or not key.get("project_id"):
        return "서비스 계정 키가 아니에요(\"type\": \"service_account\" 가 있는 파일이어야 해요)."
    return None


def load_key(path: str | None = None) -> dict | None:
    if key_problem(path) is not None:
        return None
    return json.loads(Path(path or get_settings().fcm_key_path).read_text(encoding="utf-8"))


def configured() -> bool:
    return load_key() is not None


class FcmSender:
    def __init__(self, key: dict):
        self.key = key
        self._token: str | None = None
        self._exp = 0.0

    def _access_token(self) -> str:
        if self._token and time.time() < self._exp - 60:
            return self._token
        now = int(time.time())
        assertion = jwt.encode(
            {"iss": self.key["client_email"], "scope": SCOPE, "aud": self.key["token_uri"],
             "iat": now, "exp": now + 3600},
            self.key["private_key"], algorithm="RS256")
        body = f"grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion={assertion}".encode()
        req = urllib.request.Request(self.key["token_uri"], data=body,
                                     headers={"Content-Type": "application/x-www-form-urlencoded"})
        with urllib.request.urlopen(req, timeout=15) as r:
            data = json.load(r)
        self._token, self._exp = data["access_token"], now + int(data.get("expires_in", 3600))
        return self._token

    def send(self, token: str, title: str, body: str, data: dict[str, str] | None = None) -> SendResult:
        url = f"https://fcm.googleapis.com/v1/projects/{self.key['project_id']}/messages:send"
        msg = {"message": {
            "token": token,
            "notification": {"title": title, "body": body},
            "data": data or {},
            # 화면에 보이는 알림이라 high 로 보낸다(절전 중에도 제때 뜨게)
            "android": {"priority": "high"},
        }}
        req = urllib.request.Request(url, data=json.dumps(msg).encode(), method="POST", headers={
            "Authorization": f"Bearer {self._access_token()}", "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=15):
                return SendResult(ok=True)
        except urllib.error.HTTPError as e:
            detail = e.read().decode(errors="replace")[:500]
            gone = e.code == 404 or "UNREGISTERED" in detail or (e.code == 400 and "registration token" in detail)
            return SendResult(ok=False, unregistered=gone, error=f"{e.code} {detail}")
        except OSError as e:
            return SendResult(ok=False, error=str(e))


def sender() -> FcmSender | None:
    key = load_key()
    return FcmSender(key) if key else None
