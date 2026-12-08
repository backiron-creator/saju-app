#!/usr/bin/env bash
# 회사 리눅스 서버에 사주앱 서버를 처음 설치한다(한 번만). 안내서: docs/deploy-company-server.md
#   sudo bash infra/setup-prod.sh
# 하는 일: Docker 확인 → 비밀값(infra/.env) 자동 생성 → HTTPS 주소 정하기 → 서버 켜기 → 접속 확인
set -euo pipefail
cd "$(dirname "$0")/.."
ENV_FILE=infra/.env
COMPOSE=(docker compose -f infra/docker-compose.prod.yml --env-file "$ENV_FILE")

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
fail() { printf '\n\033[31m[멈춤] %s\033[0m\n' "$*" >&2; exit 1; }

say "1/5 Docker 확인"
command -v docker >/dev/null || fail "Docker 가 없습니다. 먼저 설치하세요:  curl -fsSL https://get.docker.com | sudo sh"
docker info >/dev/null 2>&1 || fail "Docker 에 접속할 수 없습니다. 'sudo bash infra/setup-prod.sh' 처럼 sudo 를 붙이거나, Docker 를 켜세요:  sudo systemctl start docker"
docker compose version >/dev/null 2>&1 || fail "docker compose 가 없습니다. 설치:  curl -fsSL https://get.docker.com | sudo sh"
echo "  OK: $(docker --version)"

say "2/5 80·443 번 포트가 비어 있는지 확인"
if command -v ss >/dev/null; then
  busy=$(ss -ltnH '( sport = :80 or sport = :443 )' 2>/dev/null || true)
  # 다시 실행할 때 우리 Caddy 가 쓰고 있는 건 괜찮다
  if [ -n "$busy" ] && [ -z "$(docker ps -q --filter name=saju-prod-caddy)" ]; then
    echo "$busy"
    fail "80 또는 443 번 포트를 다른 프로그램이 쓰고 있습니다. 안내서의 '포트가 이미 쓰이고 있을 때'를 보세요."
  fi
fi
echo "  OK"

say "3/5 비밀값 파일(infra/.env)"
rand_b64() { head -c 32 /dev/urandom | base64 | tr -d '\n'; }
rand_hex() { head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
if [ -f "$ENV_FILE" ]; then
  echo "  이미 있어서 그대로 씁니다(비밀값을 바꾸면 저장된 생년월일을 못 읽으므로 절대 새로 만들지 않음)."
else
  umask 077
  cat > "$ENV_FILE" <<ENV
# 사주앱 운영 비밀값. $(date '+%Y-%m-%d') 자동 생성. 저장소에 올리지 말고, 이 파일을 따로 안전한 곳에 복사해 두세요.
# SAJU_BIRTH_ENC_KEY 를 잃어버리거나 바꾸면 저장된 생년월일을 다시 읽을 수 없습니다.
POSTGRES_PASSWORD=$(rand_hex)
SAJU_JWT_SECRET=$(rand_b64)
SAJU_INPUT_HASH_KEY=$(rand_b64)
SAJU_BIRTH_ENC_KEY=$(rand_b64)
ENV
  echo "  새로 만들었습니다: $ENV_FILE"
fi

say "4/5 HTTPS 주소 정하기"
current=$(grep -E '^SITE_ADDRESS=' "$ENV_FILE" | cut -d= -f2- || true)
if [ -z "$current" ]; then
  ip=$(curl -fsS --max-time 10 https://api.ipify.org || true)
  suggest=""
  [ -n "$ip" ] && suggest="$(echo "$ip" | tr . -).sslip.io"
  echo "  회사 도메인이 있으면 그 주소(예: saju.회사도메인.co.kr)를, 없으면 그냥 Enter 를 누르세요."
  [ -n "$ip" ] && echo "  이 서버의 외부 IP: $ip → 기본 주소: $suggest"
  read -r -p "  주소 [${suggest}]: " answer
  current=${answer:-$suggest}
  [ -n "$current" ] || fail "주소를 정하지 못했습니다. 외부 IP 를 확인해 다시 실행하세요."
  current=${current#https://}; current=${current#http://}; current=${current%%/*}
  echo "SITE_ADDRESS=$current" >> "$ENV_FILE"
fi
echo "  주소: https://$current"

say "5/5 서버 켜기 (처음에는 5~10분 걸릴 수 있어요)"
"${COMPOSE[@]}" up -d --build

echo "  HTTPS 인증서를 받고 있습니다..."
for i in $(seq 1 36); do
  if curl -fsS --max-time 5 "https://$current/healthz" >/dev/null 2>&1; then
    say "완료! 앱의 '서버 주소'에 이렇게 넣으세요:  https://$current"
    echo "  - infra/.env 파일을 회사 안전한 곳(USB, 비밀번호 관리자 등)에 꼭 복사해 두세요."
    echo "  - 매일 백업 설정은 안내서 '매일 자동 백업'을 보세요."
    exit 0
  fi
  sleep 5
done
"${COMPOSE[@]}" logs --tail 30 caddy api
fail "https://$current/healthz 에 접속하지 못했습니다. 회사 방화벽에서 80·443 번 포트가 밖으로 열려 있는지 확인하세요(위 로그 참고)."
