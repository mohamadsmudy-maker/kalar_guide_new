# 🖥️ وەشانی Windows دروست دەکات (Release)
# بەکارهێنان:  .\build_windows.ps1
# ئەنجام: build\windows\x64\runner\Release  ← هەموو ئەم پۆشەیە پێکەوە کۆپی بکە (تەنها .exe بەس نییە)
$ErrorActionPreference = "Stop"

function Get-Def($name) {
    $m = Select-String -Path "$PSScriptRoot\build_release.ps1" -Pattern ('^\$' + $name + ' = "(.*)"')
    if ($m) { return $m.Matches[0].Groups[1].Value }
    return ""
}

$defines = @(
    "--dart-define=SUPABASE_URL=$(Get-Def 'SUPABASE_URL')",
    "--dart-define=SUPABASE_ANON_KEY=$(Get-Def 'SUPABASE_ANON_KEY')",
    "--dart-define=GOOGLE_WEB_CLIENT_ID=$(Get-Def 'GOOGLE_WEB_CLIENT_ID')"
)

flutter pub get
flutter build windows --release @defines
if ($LASTEXITCODE -ne 0) { Write-Host "❌ build سەرکەوتوو نەبوو" -ForegroundColor Red; exit 1 }

$out = Join-Path $PSScriptRoot "build\windows\x64\runner\Release"
$zip = Join-Path $PSScriptRoot "build\kalar_guide_windows.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path "$out\*" -DestinationPath $zip
Write-Host "✅ تەواو بوو: $out" -ForegroundColor Green
Write-Host "📦 زیپ بۆ ناردن: $zip" -ForegroundColor Green
