# Build bản release app ChanHome (APK cài cho chủ nhà và khách), có gắn sẵn kết nối Google Sheets.
# Chạy:  .\scripts\build_release.ps1          (1 file APK dùng cho mọi điện thoại)
#        .\scripts\build_release.ps1 -Split   (thêm 3 file nhỏ ~20 MB theo từng loại máy)
param([switch]$Split, [string]$Url = 'https://script.google.com/macros/s/AKfycbxIrwVJ2t6sNKiaIZNgToinB_ezh0Du7TIsqP1b5hbDxXbXlBs3oT7IgLMeKE5cMMpv/exec')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
if (-not (Test-Path (Join-Path $root 'android\key.properties'))) {
    Write-Host 'Chưa có khóa ký release. Chạy trước:  .\scripts\tao_khoa_ky.ps1' -ForegroundColor Red
    exit 1
}
$s = Read-Host 'Nhập TOKEN Google Sheets (Script Property TOKEN)' -AsSecureString
$bs = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
try { $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bs) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bs) }
if (-not $token) { throw 'Chưa nhập TOKEN.' }

Write-Host 'Kiểm tra kết nối Google Sheets...'
try {
    $body = [Text.Encoding]::UTF8.GetBytes((@{ action = 'ping'; token = $token } | ConvertTo-Json -Compress))
    $r = Invoke-RestMethod -Uri $Url -Method Post -Body $body -ContentType 'text/plain;charset=utf-8' -TimeoutSec 60
} catch { $r = $null; Write-Host "Không gọi được Web App: $($_.Exception.Message)" -ForegroundColor Red }
if ($r -and $r.ok) {
    Write-Host "OK - đã kết nối tới ""$($r.sheet)""" -ForegroundColor Green
} else {
    if ($r) { Write-Host "Web App báo lỗi: $($r.error)" -ForegroundColor Red }
    $go = Read-Host 'Vẫn build? (c/k)'
    if ($go -ne 'c') { exit 1 }
}

$ver = ((Get-Content pubspec.yaml | Select-String '^version:').ToString() -replace 'version:\s*', '').Split('+')[0].Trim()
# Trên Windows, bước cấu hình native (CMake) đôi khi báo "file is being used by another process".
# Mỗi lần thử Gradle làm tiếp phần còn lại, nên chỉ cần chạy lại (không xóa thư mục build).
function Invoke-FlutterBuild([string[]]$extra) {
    $fa = @('build', 'apk', '--release', "--dart-define=SHEETS_URL=$Url", "--dart-define=SHEETS_TOKEN=$token") + $extra
    for ($i = 1; $i -le 5; $i++) {
        if ($i -gt 1) { Write-Host "Thử build lại lần $i/5..." -ForegroundColor Yellow; Start-Sleep -Seconds 3 }
        $ErrorActionPreference = 'Continue'
        & flutter @fa
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -eq 0) { return }
    }
    throw 'Build thất bại sau 5 lần thử.'
}
Invoke-FlutterBuild @()
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$out = Join-Path $dist "ChanHome-$ver.apk"
Copy-Item 'build\app\outputs\flutter-apk\app-release.apk' $out -Force
if ($Split) {
    Invoke-FlutterBuild @('--split-per-abi')
    foreach ($abi in 'arm64-v8a', 'armeabi-v7a', 'x86_64') {
        Copy-Item "build\app\outputs\flutter-apk\app-$abi-release.apk" (Join-Path $dist "ChanHome-$ver-$abi.apk") -Force
    }
}
Write-Host ''
Write-Host "Xong: $out" -ForegroundColor Green
Write-Host 'Gửi file APK này cho chủ nhà/khách cài. File có chứa TOKEN - chỉ gửi cho người thuê nhà của bạn.'
