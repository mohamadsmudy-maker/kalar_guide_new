# 🚀 وەشانی وێب دروست دەکات و لەسەر Firebase Hosting دایدەنێت
#    ناونیشان: https://kalar-guide.web.app
# یەکەم جار پێویستە:  npm install -g firebase-tools   پاشان   firebase login
# بەکارهێنان:  .\deploy_web.ps1
$ErrorActionPreference = "Stop"

& "$PSScriptRoot\build_web.ps1"

firebase deploy --only hosting

Write-Host "✅ سەرکەوتوو — https://kalar-guide.web.app" -ForegroundColor Green
Write-Host "   لە Chrome/Edge: ⋮ ← Install / دامەزراندن ← وەک ئەپ لەسەر کۆمپیوتەر" -ForegroundColor Green
