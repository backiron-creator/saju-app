#!/usr/bin/env bash
# 새 버전으로 업데이트한다(데이터와 비밀값은 그대로).  sudo bash infra/update-prod.sh
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f infra/.env ] || { echo "infra/.env 가 없습니다. 먼저 infra/setup-prod.sh 로 설치하세요." >&2; exit 1; }
bash infra/backup-prod.sh
# sudo 로 실행해도 저장소 주인 계정으로 받아야 git 이 거부하지 않는다
owner=$(stat -c %U .)
if [ "$(id -u)" = 0 ] && [ "$owner" != root ]; then sudo -u "$owner" git pull --ff-only; else git pull --ff-only; fi
# 아침 운세 알림용 Firebase 키: 없으면 빈 파일을 둔다(빈 파일이면 알림만 꺼진 채로 돈다).
# API 컨테이너는 uid 10001 로 돌아서 그 계정만 읽을 수 있게 맞춘다.
[ -e infra/firebase-key.json ] || touch infra/firebase-key.json
chown 10001 infra/firebase-key.json 2>/dev/null || true
chmod 600 infra/firebase-key.json
[ -e infra/google-play-key.json ] || touch infra/google-play-key.json  # 구글 결제 확인 키(docs/billing.md)
chown 10001 infra/google-play-key.json 2>/dev/null || true
chmod 600 infra/google-play-key.json
docker compose -f infra/docker-compose.prod.yml --env-file infra/.env up -d --build
# 매시 5분에 아침 알림을 보낸다(각자 정한 시각이 된 사람에게만, 하루 한 번).
if [ "$(id -u)" = 0 ] && [ -d /etc/cron.d ]; then
  cat > /etc/cron.d/saju-morning <<CRON
5 * * * * root cd $(pwd) && docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec -T api python -m app.cli send-morning >> /var/log/saju-morning.log 2>&1
CRON
  chmod 644 /etc/cron.d/saju-morning
  # 탈퇴하고 30일 지난 계정 지우기(개인정보 처리방침 약속). 매일 새벽 4시 10분
  cat > /etc/cron.d/saju-purge <<CRON
10 4 * * * root cd $(pwd) && docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec -T api python -m app.cli purge-withdrawn >> /var/log/saju-purge.log 2>&1
CRON
  chmod 644 /etc/cron.d/saju-purge
fi
docker image prune -f >/dev/null
echo "업데이트 완료"
