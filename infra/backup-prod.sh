#!/usr/bin/env bash
# DB 를 infra/backups/ 에 백업하고 14일 지난 백업은 지운다.  sudo bash infra/backup-prod.sh
# 매일 새벽 4시 자동 실행 설정은 docs/deploy-company-server.md '매일 자동 백업' 참고.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p infra/backups
chmod 700 infra/backups
out="infra/backups/saju-$(date +%Y%m%d-%H%M).sql.gz"
docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec -T db \
  pg_dump -U saju --clean --if-exists saju | gzip > "$out"
find infra/backups -name 'saju-*.sql.gz' -mtime +14 -delete
echo "백업: $out ($(du -h "$out" | cut -f1))"
