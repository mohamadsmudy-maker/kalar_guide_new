# 🖥️ ئەپەکە لە Chrome ی کۆمپیوتەر دەکاتەوە (بەکارهێنەر + ئەدمین)
# بەکارهێنان:  .\run_web.ps1
. "$PSScriptRoot\scripts\web_common.ps1"

flutter pub get
flutter run -d chrome --release --web-port 8080 --no-web-resources-cdn @WEB_DEFINES
