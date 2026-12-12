# Tạo khóa ký bản release cho app ChanHome. Chỉ chạy 1 LẦN.
# Mật khẩu do bạn tự gõ, không hiện trên màn hình và không gửi đi đâu.
# Kết quả: android\chanhome-release.keystore + android\key.properties
# >>> SAO LƯU 2 file này + mật khẩu vào nơi an toàn (USB, Drive riêng). Mất khóa = không cập nhật được app đã phát cho khách.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$android = Join-Path $root 'android'
$store = Join-Path $android 'chanhome-release.keystore'
$props = Join-Path $android 'key.properties'
if (Test-Path $store) {
    Write-Host "Đã có khóa ký: $store" -ForegroundColor Yellow
    Write-Host 'Không tạo lại để tránh mất khóa cũ. Muốn tạo khóa mới thì tự đổi tên/xóa file đó trước.'
    exit 1
}
$kt = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $kt) { $kt = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe' }
if (-not (Test-Path $kt)) { throw 'Không tìm thấy keytool (cần Android Studio hoặc JDK).' }

function Read-Plain([string]$prompt) {
    $s = Read-Host $prompt -AsSecureString
    $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
while ($true) {
    $p1 = Read-Plain 'Đặt mật khẩu khóa ký (tối thiểu 8 ký tự, chỉ chữ và số)'
    $p2 = Read-Plain 'Nhập lại mật khẩu'
    if ($p1 -ne $p2) { Write-Host 'Hai lần nhập không khớp, nhập lại.' -ForegroundColor Red; continue }
    if ($p1.Length -lt 8 -or $p1 -notmatch '^[A-Za-z0-9]+$') { Write-Host 'Mật khẩu phải từ 8 ký tự, chỉ gồm chữ không dấu và số.' -ForegroundColor Red; continue }
    break
}
# keytool ghi thông báo bình thường ra stderr -> tạm tắt 'Stop' để PowerShell 5.1 không coi là lỗi
$ErrorActionPreference = 'Continue'
& $kt -genkeypair -keystore $store -storetype PKCS12 -alias chanhome -keyalg RSA -keysize 2048 -validity 10000 `
    -storepass $p1 -keypass $p1 -dname 'CN=ChanHome, O=ChanHome, C=VN' 2>$null | Out-Null
$code = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($code -ne 0 -or -not (Test-Path $store)) { throw "Tạo khóa thất bại (keytool mã lỗi $code)." }
$storePath = $store.Replace('\', '/')
[IO.File]::WriteAllText($props, "storePassword=$p1`nkeyPassword=$p1`nkeyAlias=chanhome`nstoreFile=$storePath`n")
Write-Host ''
Write-Host 'Đã tạo khóa ký:' -ForegroundColor Green
Write-Host "  $store"
Write-Host "  $props"
Write-Host 'HÃY SAO LƯU 2 file trên và ghi nhớ mật khẩu. Không gửi cho người khác.' -ForegroundColor Yellow
