# saju-app

사주·운세 모바일 앱 모노레포입니다. 1차 목표는 정확한 만세력 엔진 위에 계정·출생 프로필·사주 결과·운세를 갖춘 내부 알파입니다.

```
saju-app/
├─ apps/                 # mobile(Flutter), admin(Next.js) — 예정
├─ server/               # FastAPI API 서버
├─ packages/
│  └─ saju_engine/       # 만세력 엔진 (순수 Python)
├─ infra/                # docker-compose (개발용 DB, 휴대폰 시험용 서버)
└─ docs/                 # 명리 규칙 결정서 등
```

## 만세력 엔진 빠르게 써 보기

```bash
cd packages/saju_engine
pip install -e ".[dev]"
python -m saju_engine 1990-05-15 14:30 M
pytest -q
```

자세한 내용은 [packages/saju_engine/README.md](packages/saju_engine/README.md), 아직 정하지 않은 규칙은 [docs/engine-decisions.md](docs/engine-decisions.md)에 있습니다.

서버 실행 방법은 [server/README.md](server/README.md)에 있습니다.

모바일 앱(Flutter)은 [apps/mobile/README.md](apps/mobile/README.md)를 보세요.

**휴대폰에 설치해서 써 보기**(안드로이드, 개발 도구 없이): [docs/phone-test.md](docs/phone-test.md)

**컴퓨터를 꺼 두어도 쓰게 회사 리눅스 서버에 올리기**: [docs/deploy-company-server.md](docs/deploy-company-server.md)

**AI 사주 상담 켜기(Claude API 키 넣기)**: [docs/ai-chat.md](docs/ai-chat.md)
