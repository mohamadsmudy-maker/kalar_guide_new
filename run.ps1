# 📱 ئەپەکە لەسەر مۆبایلی پەیوەستکراو (USB) کار پێدەکات، بە ڕێکخستنی سێرڤەرەوە
# بەکارهێنان:  .\run.ps1            ← debug (hot reload)
#              .\run.ps1 -Release   ← وەک وەشانی ڕاستەقینە (خێراتر)
# ⚠️ تەنها «flutter run» بەکارمەهێنە: بێ --dart-define ئەپەکە سێرڤەر نادۆزێتەوە
#    و «ئەپەکە نەتوانرا دەستپێبکات» پیشان دەدات.
param([switch]$Release)
$ErrorActionPreference = "Stop"

# هەمان کلیلە گشتییەکانی build_release.ps1 (نهێنی نین: publishable/anon)
$br = "$PSScriptRoot\build_release.ps1"
function Get-Def($name) {
    (Select-String -Path $br -Pattern ('^\$' + $name + ' = "(.*)"')).Matches[0].Groups[1].Value
}
$defines = @(
    "--dart-define=SUPABASE_URL=$(Get-Def 'SUPABASE_URL')",
    "--dart-define=SUPABASE_ANON_KEY=$(Get-Def 'SUPABASE_ANON_KEY')",
    "--dart-define=GOOGLE_WEB_CLIENT_ID=$(Get-Def 'GOOGLE_WEB_CLIENT_ID')"
)

flutter pub get
if ($Release) { flutter run --release @defines } else { flutter run @defines }
