# بەکارهێنان:  .\build_release.ps1          ← خێرا (clean ناکات)
#              .\build_release.ps1 -Clean   ← پاککردنەوەی تەواو پێش build
#              .\build_release.ps1 -NoObfuscate ← بێ شاردنەوەی ناوەکان (بۆ دۆزینەوەی کێشە)
#              .\build_release.ps1 -Store  ← فایلی AAB بۆ Play Store (ژمارەی وەشان خۆکار +1)
param([switch]$Clean, [switch]$NoObfuscate, [switch]$Store)

$ErrorActionPreference = "Stop"

$SUPABASE_URL = "https://krqrhrqtmcpwpcsxkaql.supabase.co"
$SUPABASE_ANON_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImtycXJocnF0bWNwd3Bjc3hrYXFsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODg5NDg4MzIsImV4cCI6MjEwNDUyNDgzMn0.2jFpZfH3x9POPboN841XM8pu6uqErX6Viq5Luvgbldo"

# 🔵 Google Sign-In: «Web client ID» (docs/GOOGLE_LOGIN.md). بەتاڵ = دوگمەی Google پیشان نادرێت
$GOOGLE_WEB_CLIENT_ID = "346684844584-jdcmgk7j750utgfp7ellp2sorq6r710e.apps.googleusercontent.com"

# flutter clean تەنها کاتێک پێویستە ئەگەر build ی ناڕێک ببینی. لە Windows دا
# زۆرجار پۆشەی build قفڵە (Android Studio / ئێکسپلۆرەر / ئانتی‌ڤایرۆس) و
# هەڵەی «Failed to remove ...\build» دەدات، بۆیە بە بنەڕەت ناکرێت.
if ($Clean) {
    if (Test-Path "android\gradlew.bat") {
        Push-Location android
        .\gradlew.bat --stop | Out-Null   # daemon ی Gradle قفڵی build دەکات
        Pop-Location
    }
    flutter clean
}
# 🏪 Play Store: دەبێت بە کلیلی خۆت واژۆ بکرێت (نەک debug)، و versionCode هەموو جارێک گەورەتر بێت
if ($Store) {
    if (-not (Test-Path (Join-Path $PSScriptRoot "android\key.properties"))) {
        Write-Host "❌ android\key.properties نییە — بێ ئەو، AAB بە کلیلی debug واژۆ دەکرێت و Play ڕەتی دەکاتەوە." -ForegroundColor Red
        exit 1
    }
    $pubspec = Join-Path $PSScriptRoot "pubspec.yaml"
    $text = [IO.File]::ReadAllText($pubspec)
    $m = [regex]::Match($text, '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)')
    if (-not $m.Success) { Write-Host "❌ version لە pubspec.yaml نەدۆزرایەوە" -ForegroundColor Red; exit 1 }
    $build = [int]$m.Groups[2].Value + 1
    $newVersion = "$($m.Groups[1].Value)+$build"
    $text = $text.Remove($m.Index, $m.Length).Insert($m.Index, "version: $newVersion")
    [IO.File]::WriteAllText($pubspec, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "🔢 وەشان: $newVersion" -ForegroundColor Cyan
}

flutter pub get

# 🔒 --obfuscate: ناوی کلاس و فەنکشنەکان دەگۆڕێت بۆ ناوی بێ مانا، بۆ ئەوەی ئەگەر
#    کەسێک APK ـەکە بکاتەوە، خوێندنەوەی کۆدەکە قورس بێت.
#    --split-debug-info: فایلی symbols لە پۆشەی symbols/<وەشان> هەڵدەگیرێت
#    (دەرەوەی build/ چونکە flutter clean دەیسڕێتەوە). بۆ خوێندنەوەی Crash
#    ـەکان پێویستە — هەر وەشانێک بەخۆی symbols ـی خۆی هەڵبگرە.
$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$SYMBOLS_DIR = "symbols/$stamp"

$obf = @()
if (-not $NoObfuscate) { $obf = @("--obfuscate", "--split-debug-info=$SYMBOLS_DIR") }

$target = @("apk", "--split-per-abi")
if ($Store) { $target = @("appbundle") }

flutter build @target --release `
    @obf `
    --dart-define=SUPABASE_URL="$SUPABASE_URL" `
    --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" `
    --dart-define=GOOGLE_WEB_CLIENT_ID="$GOOGLE_WEB_CLIENT_ID"

if ($LASTEXITCODE -ne 0) { Write-Host "❌ build سەرکەوتوو نەبوو" -ForegroundColor Red; exit 1 }

Write-Host "✅ تەواو بوو — symbols: $SYMBOLS_DIR (هەڵیبگرە)" -ForegroundColor Green
if ($Store) {
    Write-Host "📦 بۆ Play Console: build\app\outputs\bundle\release\app-release.aab" -ForegroundColor Green
} else {
    Write-Host "📱 APK: build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" -ForegroundColor Green
}
