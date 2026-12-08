#!/usr/bin/env bash
# 새 버전으로 업데이트한다(데이터와 비밀값은 그대로).  sudo bash infra/update-prod.sh
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f infra/.env ] || { echo "infra/.env 가 없습니다. 먼저 infra/setup-prod.sh 로 설치하세요." >&2; exit 1; }
bash infra/backup-prod.sh
# sudo 로 실행해도 저장소 주인 계정으로 받아야 git 이 거부하지 않는다
owner=$(stat -c %U .)
if [ "$(id -u)" = 0 ] && [ "$owner" != root ]; then sudo -u "$owner" git pull --ff-only; else git pull --ff-only; fi
docker compose -f infra/docker-compose.prod.yml --env-file infra/.env up -d --build
docker image prune -f >/dev/null
echo "업데이트 완료"
