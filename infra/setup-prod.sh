#!/usr/bin/env bash
# 회사 리눅스 서버에 사주앱 서버를 설치한다. 다시 실행해도 안전하다(비밀값은 새로 만들지 않음).
#   sudo bash infra/setup-prod.sh
#   sudo bash infra/setup-prod.sh --site saju.회사도메인.co.kr   # 주소 바꾸기
# 안내서: docs/deploy-company-server.md
#
# HTTPS 방식은 자동으로 고른다.
#   nginx 방식: 서버의 nginx 가 이미 80·443 을 쓰면, 그 nginx 에 새 주소용 설정 파일 하나만 추가하고
#              certbot 으로 그 주소의 인증서를 받는다. 기존 사이트 설정 파일은 건드리지 않는다.
#   caddy 방식: 80·443 이 비어 있으면 Caddy 컨테이너가 HTTPS 를 맡는다.
set -euo pipefail
cd "$(dirname "$0")/.."
ENV_FILE=infra/.env
COMPOSE=(docker compose -f infra/docker-compose.prod.yml --env-file "$ENV_FILE")
NGINX_NAME=saju-api.conf

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
fail() { printf '\n\033[31m[멈춤] %s\033[0m\n' "$*" >&2; exit 1; }
env_get() { grep -E "^$1=" "$ENV_FILE" 2>/dev/null | tail -1 | cut -d= -f2- || true; }
env_set() { if grep -qE "^$1=" "$ENV_FILE"; then sed -i "s#^$1=.*#$1=$2#" "$ENV_FILE"; else echo "$1=$2" >> "$ENV_FILE"; fi; }
port_busy() { ss -ltnH "( sport = :$1 )" 2>/dev/null | grep -q .; }
confirm() { local a; read -r -p "  $1 [y/N]: " a; [[ "$a" =~ ^[yY] ]]; }

new_site=""
if [ "${1:-}" = --site ] && [ -n "${2:-}" ]; then new_site=$2; fi

[ "$(id -u)" = 0 ] || fail "sudo 를 붙여 실행하세요:  sudo bash infra/setup-prod.sh"

say "1/6 Docker 확인"
command -v docker >/dev/null || fail "Docker 가 없습니다. 먼저 설치하세요:  curl -fsSL https://get.docker.com | sudo sh"
docker info >/dev/null 2>&1 || fail "Docker 가 꺼져 있습니다. 켜세요:  sudo systemctl enable --now docker"
docker compose version >/dev/null 2>&1 || fail "docker compose 가 없습니다. 설치:  curl -fsSL https://get.docker.com | sudo sh"
echo "  OK: $(docker --version)"

say "2/6 비밀값 파일(infra/.env)"
rand_b64() { head -c 32 /dev/urandom | base64 | tr -d '\n'; }
rand_hex() { head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
if [ -f "$ENV_FILE" ]; then
  echo "  이미 있어서 그대로 씁니다(비밀값을 바꾸면 저장된 생년월일을 못 읽으므로 새로 만들지 않음)."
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
  umask 022
  echo "  새로 만들었습니다: $ENV_FILE"
fi

say "3/6 HTTPS 방식 고르기"
mode=$(env_get HTTPS_MODE)
if [ -z "$mode" ]; then
  web=$(ss -ltnpH '( sport = :80 or sport = :443 )' 2>/dev/null || true)
  if [ -z "$web" ] || [ -n "$(docker ps -q --filter name=saju-prod-caddy)" ]; then
    mode=caddy
  elif echo "$web" | grep -q '"nginx"'; then
    mode=nginx
  else
    echo "$web"
    fail "80·443 번 포트를 nginx 가 아닌 프로그램이 쓰고 있습니다. 위 내용을 Claude 에게 보내 주세요."
  fi
  env_set HTTPS_MODE "$mode"
fi
if [ "$mode" = caddy ]; then
  env_set COMPOSE_PROFILES caddy
  echo "  80·443 이 비어 있어 Caddy 가 HTTPS 를 맡습니다."
else
  command -v nginx >/dev/null || fail "nginx 명령을 찾지 못했습니다. nginx 가 Docker 안에서 돌고 있다면 Claude 에게 알려 주세요."
  echo "  이미 있는 nginx 에 새 주소 하나를 붙입니다(기존 사이트 설정은 건드리지 않음)."
fi

say "4/6 주소와 내부 포트 정하기"
if [ -n "$new_site" ]; then  # sudo bash infra/setup-prod.sh --site saju.회사도메인.co.kr
  new_site=${new_site#https://}; new_site=${new_site#http://}; new_site=${new_site%%/*}
  env_set SITE_ADDRESS "$new_site"
fi
site=$(env_get SITE_ADDRESS)
if [ -z "$site" ]; then
  ip=$(curl -fsS --max-time 10 https://api.ipify.org || true)
  suggest=""
  [ -n "$ip" ] && suggest="$(echo "$ip" | tr . -).sslip.io"
  echo "  회사 도메인에 새 주소(예: saju.회사도메인.co.kr)를 만들어 두었으면 그 주소를, 없으면 그냥 Enter 를 누르세요."
  [ -n "$ip" ] && echo "  이 서버의 외부 IP: $ip → 기본 주소: $suggest"
  read -r -p "  주소 [${suggest}]: " answer
  site=${answer:-$suggest}
  site=${site#https://}; site=${site#http://}; site=${site%%/*}
  [ -n "$site" ] || fail "주소를 정하지 못했습니다. 외부 IP 를 확인해 다시 실행하세요."
  env_set SITE_ADDRESS "$site"
fi
port=$(env_get API_PORT)
if [ -z "$port" ]; then
  port=8000
  while port_busy "$port"; do port=$((port + 1)); done
  env_set API_PORT "$port"
fi
echo "  주소: https://$site  (API 는 서버 안 127.0.0.1:$port)"

say "5/6 서버 켜기 (처음에는 5~10분 걸릴 수 있어요)"
[ -e infra/firebase-key.json ] || touch infra/firebase-key.json  # 아침 알림 키(없으면 빈 파일, update-prod.sh 참고)
chown 10001 infra/firebase-key.json 2>/dev/null || true; chmod 600 infra/firebase-key.json
[ -e infra/google-play-key.json ] || touch infra/google-play-key.json  # 구글 결제 확인 키(docs/billing.md)
chown 10001 infra/google-play-key.json 2>/dev/null || true; chmod 600 infra/google-play-key.json
"${COMPOSE[@]}" up -d --build
for i in $(seq 1 30); do
  curl -fsS --noproxy '*' --max-time 3 "http://127.0.0.1:$port/healthz" >/dev/null 2>&1 && break
  [ "$i" = 30 ] && { "${COMPOSE[@]}" logs --tail 30 api; fail "API 가 켜지지 않았습니다(위 로그를 Claude 에게 보내 주세요)."; }
  sleep 3
done
echo "  OK: API 켜짐"

if [ "$mode" = nginx ]; then
  say "6/6 nginx 에 주소 붙이고 인증서 받기"
  # nginx.conf 가 실제로 읽어 들이는 폴더에 넣는다(sites-enabled 가 있어도 안 읽는 서버가 있음)
  dump=$(nginx -T 2>/dev/null || true)
  if echo "$dump" | grep -qE '^[[:space:]]*include[[:space:]]+/etc/nginx/sites-enabled/'; then
    conf=/etc/nginx/sites-available/$NGINX_NAME; link=/etc/nginx/sites-enabled/$NGINX_NAME
  elif echo "$dump" | grep -qE '^[[:space:]]*include[[:space:]]+/etc/nginx/conf\.d/'; then
    conf=/etc/nginx/conf.d/$NGINX_NAME; link=""
  else
    echo "$dump" | grep -nE '^[[:space:]]*include' || true
    fail "nginx 가 설정 파일을 어느 폴더에서 읽는지 찾지 못했습니다. 위 내용을 Claude 에게 보내 주세요."
  fi
  loaded() { nginx -T 2>/dev/null | grep -qE "server_name[[:space:]]+$1;"; }

  if loaded "$site" && grep -qs "server_name $site;" "$conf"; then
    echo "  이미 nginx 에 붙어 있습니다: $conf"
  else
    # 예전 실행에서 남은 사주앱 파일(안 읽히는 폴더나 예전 주소)은 지우고 새로 만든다
    old=$(ls /etc/nginx/sites-available/$NGINX_NAME /etc/nginx/sites-enabled/$NGINX_NAME /etc/nginx/conf.d/$NGINX_NAME 2>/dev/null || true)
    [ -n "$old" ] && echo "  예전 사주앱 nginx 파일을 정리합니다: $(echo $old)"
    rm -f /etc/nginx/sites-available/$NGINX_NAME /etc/nginx/sites-enabled/$NGINX_NAME /etc/nginx/conf.d/$NGINX_NAME
    if loaded "$site"; then
      fail "nginx 설정에 이미 $site 주소가 있습니다(다른 사이트). 다른 주소를 쓰거나 IT 담당자에게 확인하세요."
    fi
    echo "  추가할 파일: $conf  (이 주소로 오는 요청만 받음)"
    confirm "nginx 에 이 파일을 추가하고 다시 읽게 할까요?" || {
      [ -n "$old" ] && { nginx -t >/dev/null 2>&1 && (systemctl reload nginx 2>/dev/null || nginx -s reload); }
      fail "취소했습니다."; }
    sed -e "s#__SITE__#$site#g" -e "s#__PORT__#$port#g" infra/nginx-saju.conf.template > "$conf"
    [ -n "$link" ] && ln -sf "$conf" "$link"
    if ! nginx -t; then
      rm -f "$conf"; [ -n "$link" ] && rm -f "$link"
      fail "nginx 설정 검사에 실패해 방금 추가한 파일을 지웠습니다(기존 사이트는 그대로). 위 내용을 Claude 에게 보내 주세요."
    fi
    loaded "$site" || { rm -f "$conf"; [ -n "$link" ] && rm -f "$link"
      fail "파일을 넣었지만 nginx 가 읽지 않습니다. 'sudo nginx -T | grep -n include' 결과를 Claude 에게 보내 주세요."; }
    systemctl reload nginx 2>/dev/null || nginx -s reload
    echo "  OK: nginx 설정 검사 통과, 다시 읽음(기존 사이트는 끊기지 않음)"
  fi

  # 서버 안에서 nginx 가 이 주소를 API 로 넘기는지 확인(밖에서 열리는지는 certbot 이 확인)
  ok=""
  for i in 1 2 3 4 5; do  # reload 이 끝날 때까지 잠깐 기다린다
    sleep 2
    curl -fsS --noproxy '*' --max-time 10 --resolve "$site:80:127.0.0.1" "http://$site/healthz" 2>/dev/null | grep -q '"ok"' && { ok=1; break; }
  done
  if [ -z "$ok" ]; then
    fail "nginx 가 $site 요청을 API 로 넘기지 못합니다. 'sudo nginx -T | grep -n $site' 결과를 Claude 에게 보내 주세요."
  fi

  if ! command -v certbot >/dev/null; then
    echo "  certbot(무료 인증서 도구)을 설치합니다."
    if command -v apt-get >/dev/null; then apt-get install -y certbot python3-certbot-nginx
    elif command -v dnf >/dev/null; then dnf install -y certbot python3-certbot-nginx
    elif command -v yum >/dev/null; then yum install -y certbot python3-certbot-nginx
    else fail "certbot 을 자동으로 설치하지 못했습니다. IT 담당자에게 certbot 설치를 부탁하세요."; fi
  fi
  if ! grep -q "listen 443" "$conf"; then
    # certbot 은 이 주소의 server 블록만 고치고, 실패하면 스스로 되돌린다. 갱신도 자동.
    certbot --nginx -d "$site" --non-interactive --agree-tos --register-unsafely-without-email --redirect \
      || fail "인증서를 받지 못했습니다. 주소가 이 서버 IP 를 가리키는지, 회사 방화벽에서 80 번이 인터넷 쪽으로 열려 있는지 확인하세요(위 내용을 Claude 에게 보내 주세요). 기존 사이트는 그대로입니다."
  fi
else
  say "6/6 Caddy 가 인증서를 받는 중"
fi

for i in $(seq 1 36); do
  if curl -fsS --noproxy '*' --max-time 5 --resolve "$site:443:127.0.0.1" "https://$site/healthz" 2>/dev/null | grep -q '"ok"'; then
    say "완료! 앱의 '서버 주소'에 이렇게 넣으세요:  https://$site"
    echo "  - infra/.env 파일을 안전한 곳(비밀번호 관리자 등)에 꼭 복사해 두세요."
    echo "  - 매일 백업 설정은 안내서 '매일 자동 백업'을 보세요."
    exit 0
  fi
  sleep 5
done
[ "$mode" = caddy ] && "${COMPOSE[@]}" logs --tail 30 caddy
fail "https://$site/healthz 에 접속하지 못했습니다. 회사 방화벽에서 443 번이 열려 있는지 확인하세요."
