"""설정. 모든 값은 환경변수(접두사 SAJU_)나 .env 로 바꿀 수 있다."""

from __future__ import annotations

from functools import lru_cache

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

DEV_SECRET = "dev-only-change-me-dev-only-change-me"  # 32바이트 이상
# 개발용 기본 키(32바이트, base64). 운영에서는 반드시 바꾼다.
DEV_BIRTH_KEY = "ZGV2LW9ubHktYmlydGgta2V5LWNoYW5nZS1tZSEhISE="


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="SAJU_", env_file=".env", extra="ignore")

    env: str = "dev"  # dev | staging | prod
    database_url: str = "postgresql+psycopg://saju:saju@localhost:5432/saju"

    jwt_secret: str = DEV_SECRET
    access_token_minutes: int = 30
    refresh_token_days: int = 30

    # 출생일시 암호화 키(AES-256-GCM, base64 32바이트)와 input_hash 용 HMAC 키
    birth_enc_key: str = DEV_BIRTH_KEY
    input_hash_key: str = DEV_SECRET

    terms_version: str = "2026-12"
    privacy_version: str = "2026-12"
    marketing_version: str = "2026-12"
    ai_transfer_version: str = "2026-12"

    min_signup_age: int = 14
    max_profiles: int = 10
    max_saved: int = 200  # 보관함 최대 개수

    # 아침 운세 알림(FCM). Firebase 서비스 계정 키 파일. 없으면 알림을 보내지 않는다.
    # 키는 저장소에 올리지 않고 서버의 infra/firebase-key.json 에 두면 컨테이너가 이 경로로 읽는다.
    fcm_key_path: str = "/run/secrets/firebase-key.json"

    # 구글 플레이 결제 확인용 서비스 계정 키(플레이 콘솔에서 권한을 준 계정). 없으면 운영자 시험 결제만 된다.
    # 키는 저장소에 올리지 않고 서버의 infra/google-play-key.json 에 둔다.
    google_play_key_path: str = "/run/secrets/google-play-key.json"
    android_package: str = "app.saju.saju_app"

    # AI 사주 상담(Claude API). 키는 저장소에 올리지 않고 서버의 infra/.env 에 SAJU_ANTHROPIC_API_KEY=... 로 넣는다.
    # 키가 없으면 상담은 "준비 중"으로 보이고 AI 를 부르지 않는다.
    anthropic_api_key: str = ""
    ai_model: str = "claude-opus-5-5"
    ai_timeout_seconds: float = 120.0

    # 간편 로그인. 비워 두면 그 로그인은 "준비 중"으로 막힌다. 따라 하는 법: docs/social-login.md
    # 카카오: 내 애플리케이션 > 앱 설정 > 앱 키 화면 위쪽의 "앱 ID"(숫자). 다른 앱에서 받은 토큰을 거르는 데 쓴다.
    kakao_app_id: str = ""
    # 구글: 앱이 serverClientId 로 쓰는 "웹 애플리케이션" OAuth 클라이언트 ID(쉼표로 여러 개 가능)
    google_client_ids: str = ""

    @field_validator("database_url")
    @classmethod
    def _use_psycopg_driver(cls, v: str) -> str:
        # 호스팅 업체(Render 등)는 postgres:// 나 postgresql:// 로 주소를 준다.
        # 설치된 드라이버는 psycopg(3) 이므로 SQLAlchemy 가 그걸 쓰도록 맞춘다.
        for prefix in ("postgres://", "postgresql://"):
            if v.startswith(prefix):
                return "postgresql+psycopg://" + v[len(prefix):]
        return v

    @model_validator(mode="after")
    def _no_dev_secrets_outside_dev(self):
        if self.env != "dev":
            for name in ("jwt_secret", "input_hash_key"):
                if getattr(self, name) == DEV_SECRET:
                    raise ValueError(f"SAJU_{name.upper()} 를 설정해야 합니다")
            if self.birth_enc_key == DEV_BIRTH_KEY:
                raise ValueError("SAJU_BIRTH_ENC_KEY 를 설정해야 합니다")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
