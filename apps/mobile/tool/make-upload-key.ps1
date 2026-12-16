# 갓생사주 출시용 서명 키(업로드 키)를 만든다. 윈도우 PowerShell 에서 실행. Docker Desktop 이 켜져 있어야 한다.
# 따라 하는 법: docs/android-release.md
# 만든 것: 문서\GatsaengSaju-SigningKey 폴더에
#   gatsaeng-upload.jks        키 파일 (백업 필수, 절대 남에게 주지 않기)
#   password.txt                키 비밀번호 (백업 필수)
#   ANDROID_KEYSTORE_BASE64.txt GitHub 비밀값에 붙여 넣을 글자
$ErrorActionPreference = 'Stop'
$dir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'GatsaengSaju-SigningKey'
if (Test-Path (Join-Path $dir 'gatsaeng-upload.jks')) {
  Write-Host "이미 키가 있어요: $dir  (새로 만들면 안 돼요. 이 파일을 그대로 쓰세요)" -ForegroundColor Yellow
  return
}
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'
$pw = -join (1..24 | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
docker run --rm -v "${dir}:/out" eclipse-temurin:21-jdk keytool -genkeypair `
  -keystore /out/gatsaeng-upload.jks -storetype PKCS12 -alias upload `
  -keyalg RSA -keysize 2048 -validity 10000 `
  -storepass $pw -keypass $pw -dname "CN=Gatsaeng Saju, C=KR"
if ($LASTEXITCODE -ne 0) { throw "키를 만들지 못했어요. Docker Desktop 이 켜져 있는지 확인하세요." }
Set-Content -Path (Join-Path $dir 'password.txt') -Value $pw -Encoding ASCII
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $dir 'gatsaeng-upload.jks')))
Set-Content -Path (Join-Path $dir 'ANDROID_KEYSTORE_BASE64.txt') -Value $b64 -Encoding ASCII
Write-Host ""
Write-Host "다 만들었어요: $dir" -ForegroundColor Green
Write-Host "1) 이 폴더를 USB나 개인 클라우드에 꼭 백업하세요."
Write-Host "2) GitHub 비밀값 ANDROID_KEYSTORE_BASE64 에는 ANDROID_KEYSTORE_BASE64.txt 내용을,"
Write-Host "   ANDROID_KEYSTORE_PASSWORD 에는 password.txt 내용을 붙여 넣으세요."
explorer.exe $dir
