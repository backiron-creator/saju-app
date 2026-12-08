# 회사 리눅스 서버에 사주앱 서버 올리기

내 컴퓨터를 꺼 두어도 휴대폰 앱이 쓸 수 있도록, 24시간 켜져 있는 회사 리눅스 서버에 서버를 올립니다.
비용은 들지 않습니다. 처음 한 번 30분쯤 걸립니다.

서버에는 세 가지가 함께 뜹니다.

| 이름 | 하는 일 |
|---|---|
| db | 가입자·프로필을 저장하는 PostgreSQL. 밖에서는 접속할 수 없음 |
| api | 사주 계산 서버 |
| caddy | `https://` 주소와 보안 인증서(무료, 자동 갱신)를 맡음 |

---

## 0. 준비물 (IT 담당자에게 확인)

- [ ] 서버에 접속할 **계정과 비밀번호**(또는 키), 서버 **외부 IP**
- [ ] 그 계정이 `sudo` 를 쓸 수 있음
- [ ] 회사 방화벽에서 이 서버의 **80번, 443번 포트**가 인터넷 쪽으로 열려 있음
  (80번은 인증서 발급 확인용, 443번은 앱 접속용입니다. 8000번은 열 필요 없습니다)
- [ ] (있으면) 회사 도메인에 `saju.회사도메인.co.kr` 같은 주소를 만들어 서버 IP 로 연결.
  없으면 `IP.sslip.io` 형태의 무료 주소를 자동으로 씁니다.

> 서버에서 이미 웹사이트가 80·443 번을 쓰고 있다면 맨 아래 **포트가 이미 쓰이고 있을 때**를 먼저 보세요.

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
2. 80·443 번 포트가 비어 있는지 확인
3. 비밀값 파일 `infra/.env` 자동 생성(비밀번호·암호화 키)
4. 주소 묻기 — 회사 도메인 주소가 있으면 입력, **없으면 그냥 Enter**(예: `203-0-113-7.sslip.io`)
5. 서버 켜고 HTTPS 접속 확인 (처음엔 5~10분)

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

앱에서 가입한 이메일을 운영자로 만들고, 운세 문장 초안 495개를 넣습니다(서버에서 한 번만).

```bash
cd ~/saju-app
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli make-admin 내이메일@example.com
sudo docker compose -f infra/docker-compose.prod.yml --env-file infra/.env exec api python -m app.cli import-contents content/fortune_drafts.csv
```

문장은 초안(draft)으로 들어가서, 운영자 웹에서 검수·게시해야 앱에 나옵니다.

## 8. 매일 자동 백업

새벽 4시마다 DB 를 `infra/backups/` 에 백업하고 14일 지난 것은 지웁니다.

```bash
(sudo crontab -l 2>/dev/null; echo "0 4 * * * cd $HOME/saju-app && bash infra/backup-prod.sh >> infra/backups/backup.log 2>&1") | sudo crontab -
sudo bash infra/backup-prod.sh   # 지금 한 번 해 보기 → "백업: infra/backups/saju-…sql.gz" 가 나오면 성공
```

서버 디스크가 고장 나면 백업도 함께 사라지니, 가끔 백업 파일을 다른 곳에 복사해 두면 더 안전합니다.

---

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
| "80 또는 443 번 포트를 다른 프로그램이 쓰고 있습니다" | 아래 **포트가 이미 쓰이고 있을 때** |
| "https://…/healthz 에 접속하지 못했습니다" | 회사 방화벽(또는 클라우드 보안그룹)에서 80·443 이 인터넷 쪽으로 열려 있는지. 서버 안 방화벽도 확인: `sudo ufw allow 80,443/tcp` 또는 `sudo firewall-cmd --add-service={http,https} --permanent && sudo firewall-cmd --reload` 뒤 `sudo bash infra/setup-prod.sh` 다시 실행 |
| 회사 도메인 주소로 인증서가 안 받아짐 | 그 주소가 서버 IP 를 가리키는지(`nslookup 주소`), DNS 바꾼 직후라면 30분쯤 뒤 다시 실행 |
| 앱에서 "연결하지 못했어요" | 주소 앞에 `https://` 를 넣었는지, 휴대폰 브라우저로 `/healthz` 가 열리는지 |
| `permission denied ... docker.sock` | 명령 앞에 `sudo` 를 붙이기 |

## 포트가 이미 쓰이고 있을 때

회사 서버에서 다른 웹사이트(nginx, Apache 등)가 이미 80·443 을 쓰고 있으면 Caddy 를 함께 띄울 수 없습니다. 이때는 IT 담당자에게 이렇게 부탁하세요.

> "`saju.회사도메인.co.kr` 로 들어오는 요청을 이 서버의 `127.0.0.1:8000` 으로 넘겨(reverse proxy) 주세요. HTTPS 인증서도 붙여 주세요."

그리고 `infra/docker-compose.prod.yml` 에서 `caddy` 부분을 빼고 api 에 `ports: ["127.0.0.1:8000:8000"]` 를 넣어야 하니, 이 경우는 Claude 에게 말해 주시면 설정을 바꿔 드립니다.
