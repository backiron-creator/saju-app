# 회사 리눅스 서버에 사주앱 서버 올리기

내 컴퓨터를 꺼 두어도 휴대폰 앱이 쓸 수 있도록, 24시간 켜져 있는 회사 리눅스 서버에 서버를 올립니다.
비용은 들지 않습니다. 처음 한 번 30분쯤 걸립니다.

서버에는 세 가지가 함께 뜹니다.

| 이름 | 하는 일 |
|---|---|
| db | 가입자·프로필을 저장하는 PostgreSQL. 밖에서는 접속할 수 없음 |
| api | 사주 계산 서버 |
| https | `https://` 주소와 보안 인증서(무료, 자동 갱신). 서버에 **이미 nginx 가 있으면 그 nginx 에 새 주소 하나만 붙이고**, 없으면 Caddy 를 함께 띄움 |

> 이미 nginx 로 다른 사이트를 운영 중이어도 괜찮습니다. 설치 스크립트는 nginx 에 **새 설정 파일 하나**(`saju-api.conf`)만 추가하고, 기존 사이트 설정 파일은 건드리지 않습니다. 추가하기 전에 물어보고, `nginx -t` 검사에 실패하면 그 파일을 바로 지워서 기존 사이트는 그대로 둡니다.

---

## 0. 준비물 (IT 담당자에게 확인)

- [ ] 서버에 접속할 **계정과 비밀번호**(또는 키), 서버 **외부 IP**
- [ ] 그 계정이 `sudo` 를 쓸 수 있음
- [ ] 회사 방화벽에서 이 서버의 **80번, 443번 포트**가 인터넷 쪽으로 열려 있음
  (이미 nginx 로 웹사이트를 운영 중이면 열려 있을 가능성이 큽니다. 8000번 같은 다른 포트는 열 필요 없습니다)
- [ ] (있으면) 회사 도메인에 `saju.회사도메인.co.kr` 같은 **새 주소**를 만들어 서버 IP 로 연결(DNS A 레코드).
  기존 사이트 주소를 그대로 쓰면 안 됩니다. 새 주소가 없으면 `IP.sslip.io` 형태의 무료 주소를 자동으로 씁니다.

## 1. 서버에 접속하기

윈도우 PC 에서 **PowerShell** 을 열고 입력합니다(`계정`, `서버IP` 는 받은 값으로).

```powershell
ssh 계정@서버IP
```

처음엔 "Are you sure you want to continue connecting" 이 나오면 `yes`, 그다음 비밀번호를 입력합니다(입력해도 화면에 안 보이는 게 정상).
`계정@서버이름:~$` 처럼 바뀌면 접속된 것입니다. 아래 명령은 모두 이 창에 입력합니다.

## 2. Docker 확인·설치

```bash
docker --version
```

- `Docker version 2x.x.x` 처럼 나오면 다음 단계로.
- `command not found` 가 나오면 설치합니다(5분쯤).

  ```bash
  curl -fsSL https://get.docker.com | sudo sh
  ```

## 3. 저장소 받기

```bash
sudo apt-get install -y git 2>/dev/null || sudo dnf install -y git
cd ~
git clone https://github.com/backiron-creator/saju-app.git
cd saju-app
```

## 4. 설치 스크립트 실행

```bash
sudo bash infra/setup-prod.sh
```

스크립트가 차례로 해 줍니다.

1. Docker 확인
2. 비밀값 파일 `infra/.env` 자동 생성(비밀번호·암호화 키)
3. HTTPS 방식 고르기 — nginx 가 80·443 을 쓰고 있으면 **nginx 방식**, 비어 있으면 Caddy
4. 주소 묻기 — 회사 도메인에 새 주소를 만들었으면 입력, **없으면 그냥 Enter**(예: `203-0-113-7.sslip.io`)
5. DB 와 API 켜기 (처음엔 5~10분). API 는 서버 안(`127.0.0.1:8000`, 쓰이고 있으면 8001…)에서만 열립니다
6. (nginx 방식) 아래처럼 물어보면 `y` 를 누릅니다.

   ```
   추가할 파일: /etc/nginx/sites-available/saju-api.conf  (이 주소로 오는 요청만 받음)
   nginx 에 이 파일을 추가하고 다시 읽게 할까요? [y/N]:
   ```

   그러면 `nginx -t` 로 설정을 검사하고(실패하면 파일을 지우고 멈춤), 기존 사이트를 끊지 않고 nginx 를 다시 읽게 한 뒤,
   무료 인증서 도구 `certbot` 을 (없으면 설치하고) 이 새 주소에만 HTTPS 인증서를 받습니다. 인증서는 자동으로 갱신됩니다.

마지막에 이렇게 나오면 끝입니다.

```
완료! 앱의 '서버 주소'에 이렇게 넣으세요:  https://203-0-113-7.sslip.io
```

휴대폰 브라우저에서 `https://그주소/healthz` 를 열어 `{"ok":true}` 가 보이면 인터넷에서도 잘 열린 것입니다(와이파이를 끄고 LTE 로 확인해 보세요).

## 5. 비밀값 파일 따로 보관하기 (꼭!)

`infra/.env` 안의 `SAJU_BIRTH_ENC_KEY` 는 가입자 생년월일을 잠그는 열쇠입니다. **잃어버리면 저장된 생년월일을 다시 읽을 수 없습니다.**
아래 명령으로 내용을 보고, 비밀번호 관리자나 회사 보안 저장소에 그대로 복사해 두세요(카톡·메일로 보내지 마세요).

```bash
sudo cat infra/.env
```

## 6. 앱에서 서버 주소 바꾸기

1. 앱 로그인 화면 아래 **서버 주소 바꾸기 (시험용)** (로그인 뒤에는 **마이 → 설정 → 서버 주소**)
2. **`https://` 까지 포함해서** 4단계에서 받은 주소를 넣습니다. 예: `https://203-0-113-7.sslip.io`
   (`https://` 를 빼면 http 로 접속하려다 실패합니다)
3. **연결 확인** → "연결됐어요." → **저장**
4. 새 서버라 계정이 비어 있습니다. **회원가입부터** 다시 하세요.

## 7. 운영자 계정과 운세 문장 넣기

앱에서 가입한 이메일을 운영자로 만들고, 운세 문장 초안 495개와 신년운세 초안 190개, 토정비결 풀이 초안 144개, 띠·별자리 초안 72개, 타로 초안 156개, 꿈해몽 초안 275개, 사주 자세한 풀이 초안 234개, 신년운세 깊게 보기 초안 49개, MBTI × 사주 × 타로 초안 84개를 넣습니다(여러 번 해도 이미 있는 것은 건너뜁니다).

```bash
cd ~/saju-app
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli make-admin 내이메일@example.com
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/fortune_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/newyear_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/tojeong_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/zodiac_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/tarot_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/tarot_topic_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/dream_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/saju_reading_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/newyear_deep_drafts.csv
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/mbti_drafts.csv
# 2026-12-18 오늘의 운세 보고서(한줄·밀/쉴/피할 것·시간대·학업) 339개
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/day_report_drafts.csv
# 2026-12-18 신년운세 한눈에(가장 좋은 것·주의할 것·올해의 조언) 90개
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/newyear_summary_drafts.csv
# 2026-12-18 타고난 운명(계절·탄생석·전생·복·살풀이) 61개
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/destiny_drafts.csv
# 2026-12-18 가볍게 보는 궁합(띠·별자리·혈액형) 30개
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/simple_compat_drafts.csv
```

문장을 고친 CSV 가 올라오면(예: 2026-12-10 운세 문장을 길고 부드럽게 고침) 끝에 `--update` 를 붙여 다시 넣습니다. 이미 있는 키라도 글이 바뀌었으면 다음 버전 초안으로 들어가고, 게시하기 전까지는 예전 글이 그대로 나갑니다.

```bash
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/fortune_drafts.csv --update
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/newyear_drafts.csv --update
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/newyear_deep_drafts.csv --update
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/tojeong_drafts.csv --update
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/lifetime_drafts.csv --update
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/tojeong_more_drafts.csv --update
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/dream_drafts.csv --update
```

문장은 초안(draft)으로 들어가서, 운영자 웹에서 검수·게시해야 앱에 나옵니다.

**운영자 웹**은 따로 설치할 것 없이 같은 주소의 `/admin/` 에서 열립니다(예: `https://saju.datawings.co.kr/admin/`).
위에서 운영자로 만든 계정으로 로그인하세요. 운영자가 아닌 계정은 "운영자 권한이 없는 계정이에요"라고 나옵니다.

## 8. 매일 자동 백업

새벽 4시마다 DB 를 `infra/backups/` 에 백업하고 14일 지난 것은 지웁니다.

```bash
(sudo crontab -l 2>/dev/null; echo "0 4 * * * cd $HOME/saju-app && bash infra/backup-prod.sh >> infra/backups/backup.log 2>&1") | sudo crontab -
sudo bash infra/backup-prod.sh   # 지금 한 번 해 보기 → "백업: infra/backups/saju-…sql.gz" 가 나오면 성공
```

서버 디스크가 고장 나면 백업도 함께 사라지니, 가끔 백업 파일을 다른 곳에 복사해 두면 더 안전합니다.

---

## 9. 아침 운세 알림 켜기 (Firebase)

알림은 구글 Firebase 를 거쳐 휴대폰으로 갑니다. 두 가지 비밀 파일이 필요하고, **둘 다 저장소에 올리지 않습니다**(이 저장소는 공개).

1. **앱 쪽 — google-services.json**: GitHub 저장소 Settings → Secrets and variables → Actions → New repository secret,
   이름 `GOOGLE_SERVICES_JSON`, 값에 파일 내용을 통째로 붙여 넣습니다. 그 뒤에 만든 APK 부터 알림을 켤 수 있어요.
2. **서버 쪽 — 서비스 계정 키**: Firebase 콘솔 → 프로젝트 설정 → 서비스 계정 → "새 비공개 키 생성"으로 받은 JSON 을
   서버의 `~/saju-app/infra/firebase-key.json` 에 넣습니다(대화방·메일로 옮기지 말 것).

   ```bash
   nano ~/saju-app/infra/firebase-key.json   # 내용 붙여 넣고 Ctrl+O, Enter, Ctrl+X
   sudo bash infra/update-prod.sh            # 권한을 맞추고 서버를 다시 켭니다
   ```

`update-prod.sh` 가 매시 5분에 알림을 보내는 예약(/etc/cron.d/saju-morning)도 만들어 둡니다.
각자 앱에서 고른 오전·오후 시각(한국 시각)이 된 사람에게 하루 한 번씩 갑니다(오전을 놓치고 오후가 되면 오후 것만). 기록은 `/var/log/saju-morning.log`.
알림 제목은 빗댄 한마디, 본문은 운세 문장, 점수는 맨 아래예요. 첫마디는 `server/app/rules/push_messages.json` 에서 고칠 수 있어요.
문구 미리 보기: `... exec api python -m app.cli send-morning --dry-run`, 내 휴대폰으로 시험: `... exec api python -m app.cli test-push 내메일 afternoon`.

시험으로 한 통 보내기(앱 설정에서 아침 운세 알림을 켠 계정):

```bash
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli test-push 이메일주소
```

## 자주 쓰는 명령

모두 `cd ~/saju-app` 한 뒤 실행합니다.

| 하고 싶은 것 | 명령 |
|---|---|
| 새 버전으로 업데이트 (자동 백업 후) | `sudo bash infra/update-prod.sh` |
| 켜져 있는지 보기 | `sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env ps` |
| 최근 기록 보기 | `sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env logs --tail 50 api` |
| 끄기 (데이터는 남음) | `sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env down` |
| 다시 켜기 | `sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env up -d` |
| 백업에서 되살리기 | `zcat infra/backups/파일이름.sql.gz \| sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec -T db psql -q -U saju saju` |

서버가 재부팅돼도 Docker 가 켜지면 자동으로 다시 뜹니다(`sudo systemctl enable docker` 가 되어 있으면).

> ⚠️ `down -v` 처럼 **`-v` 를 붙이면 DB 가 지워집니다.** 쓰지 마세요.

## 잘 안 될 때

| 증상 | 확인할 것 |
|---|---|
| "80·443 번 포트를 nginx 가 아닌 프로그램이 쓰고 있습니다" | 화면에 나온 내용을 Claude 에게 보내 주세요(Apache 등은 설정을 따로 맞춰야 함) |
| "nginx 설정 검사에 실패해 방금 추가한 파일을 지웠습니다" | 기존 사이트는 그대로입니다. 화면의 `[emerg]` 줄을 Claude 에게 보내 주세요 |
| "인증서를 받지 못했습니다" | 주소가 이 서버 IP 를 가리키는지(`nslookup 주소`), 회사 방화벽에서 80 번이 인터넷 쪽으로 열려 있는지. DNS 를 바꾼 직후라면 30분쯤 뒤 `sudo bash infra/setup-prod.sh` 다시 실행 |
| "https://…/healthz 에 접속하지 못했습니다" | 회사 방화벽(또는 클라우드 보안그룹)에서 443 이 열려 있는지. 서버 안 방화벽: `sudo ufw allow 80,443/tcp` 또는 `sudo firewall-cmd --add-service={http,https} --permanent && sudo firewall-cmd --reload` |
| `http://주소/healthz` 가 nginx 404 | 사주앱 nginx 파일이 nginx 가 읽지 않는 폴더에 들어간 경우입니다(옛 버전). `git pull` 뒤 `sudo bash infra/setup-prod.sh` 를 다시 실행하면 읽는 폴더로 옮겨 붙입니다 |
| "nginx 명령을 찾지 못했습니다" | nginx 가 Docker 안에서 돌고 있는 경우입니다. Claude 에게 알려 주세요 |
| 앱에서 "연결하지 못했어요" | 주소 앞에 `https://` 를 넣었는지, 휴대폰 브라우저로 `/healthz` 가 열리는지 |
| `permission denied ... docker.sock` | 명령 앞에 `sudo` 를 붙이기 |

## 주소를 회사 도메인으로 바꾸기 (추천)

`IP.sslip.io` 주소는 바로 쓸 수 있지만, 외부 무료 서비스에 기대고 서버 IP 가 바뀌면 주소도 바뀝니다.
회사 도메인이 있으면 `saju.회사도메인.co.kr` 같은 주소가 더 오래 안정적입니다.

1. 도메인 관리하는 곳(가비아, Cloudflare 등)에서 **A 레코드** 추가: 이름 `saju`, 값 = 서버 외부 IP
2. 몇 분 뒤 `nslookup saju.회사도메인.co.kr` 에 서버 IP 가 나오면
3. 서버에서:

   ```bash
   cd ~/saju-app && git pull
   sudo bash infra/setup-prod.sh --site saju.회사도메인.co.kr
   ```

   예전 주소의 사주앱 nginx 파일을 정리하고 새 주소로 다시 붙인 뒤 인증서를 받습니다. 데이터와 비밀값은 그대로입니다.
4. 앱의 서버 주소를 `https://saju.회사도메인.co.kr` 로 바꿉니다(가입한 계정은 그대로).

## nginx 에 붙인 것을 되돌리려면

기존 사이트에는 영향이 없지만, 사주앱 주소를 nginx 에서 빼고 싶을 때:

```bash
sudo rm -f /etc/nginx/sites-enabled/saju-api.conf /etc/nginx/sites-available/saju-api.conf /etc/nginx/conf.d/saju-api.conf
sudo nginx -t && sudo systemctl reload nginx
```

다시 붙이려면 `sudo bash infra/setup-prod.sh` 를 실행하면 됩니다.
