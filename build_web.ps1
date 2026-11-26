# 🌐 وەشانی وێب دروست دەکات لە build\web — دەتوانرێت لەسەر هەر سایتێک دابنرێت
# بەکارهێنان:  .\build_web.ps1
#              .\build_web.ps1 -Serve   ← دوای build لە http://localhost:8080 دەیکاتەوە
param([switch]$Serve)
. "$PSScriptRoot\scripts\web_common.ps1"

flutter pub get
flutter build web --release --no-wasm-dry-run --no-web-resources-cdn @WEB_DEFINES

Write-Host "✅ تەواو — فۆڵدەری build\web ئامادەیە" -ForegroundColor Green

if ($Serve) {
    Start-Process "http://localhost:8080"
    Push-Location build\web
    try { python -m http.server 8080 } finally { Pop-Location }
}
