# ═══════════════════════════════════════════════════════════
# 🌐 هاوبەشی run_web.ps1 و build_web.ps1
# ═══════════════════════════════════════════════════════════
$ErrorActionPreference = "Stop"

# هەمان کلیلە گشتییەکانی build_release.ps1 (نهێنی نین: publishable/anon)
$SUPABASE_URL = "https://krqrhrqtmcpwpcsxkaql.supabase.co"
$SUPABASE_ANON_KEY = (Select-String -Path "$PSScriptRoot\..\build_release.ps1" -Pattern '^\$SUPABASE_ANON_KEY = "(.+)"').Matches[0].Groups[1].Value

$WEB_DEFINES = @(
    "--dart-define=SUPABASE_URL=$SUPABASE_URL",
    "--dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
)

# 🗺️ کلیلی نەخشە لە android/local.properties ـەوە → web/maps_key.js
#    GOOGLE_MAPS_WEB_KEY=...  (کلیلێکی جیا، سنووردار بۆ Websites + Maps JavaScript API)
$maps = ""
$lp = "$PSScriptRoot\..\android\local.properties"
if (Test-Path $lp) {
    # یەکەم: کلیلی تایبەتی وێب (Websites)، ئەگینا کلیلی ئەندرۆید
    foreach ($name in @('GOOGLE_MAPS_WEB_KEY', 'GOOGLE_MAPS_API_KEY')) {
        $m = Select-String -Path $lp -Pattern "^$name=(.+)$"
        if ($m) { $maps = $m.Matches[0].Groups[1].Value.Trim(); break }
    }
}
$jsPath = "$PSScriptRoot\..\web\maps_key.js"
if ($maps) {
    "document.write('<script src=`"https://maps.googleapis.com/maps/api/js?key=$maps`"></script>');" |
        Set-Content -Encoding UTF8 $jsPath
    Write-Host "🗺️ کلیلی نەخشە دانرا" -ForegroundColor Cyan
} else {
    "// GOOGLE_MAPS_API_KEY لە android/local.properties نییە — نەخشە لە وێبدا کار ناکات" |
        Set-Content -Encoding UTF8 $jsPath
    Write-Host "⚠️ کلیلی نەخشە نەدۆزرایەوە — نەخشە لە وێبدا کار ناکات" -ForegroundColor Yellow
}
