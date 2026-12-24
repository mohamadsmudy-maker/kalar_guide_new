# 🍎 وەشانی iPhone (iOS)

پرۆژەکە بۆ iOS ئامادەیە. ئەم گۆڕانکارییانە **هیچ کاریگەرییەکیان لەسەر Android، وێب و Windows نییە**:
هەموویان لە فۆڵدەری `ios/`، `codemagic.yaml`، یان لە کۆدی Dart ـدا تەنها بۆ iOS (`TargetPlatform.iOS`) ن.

## چی ئامادەیە

| بەش | دۆخ |
|---|---|
| ناسنامەی ئەپ (Bundle ID) | `com.muhammad.kalar.kalarGuide` |
| کەمترین وەشانی iOS | 15.0 |
| ئایکۆن و شاشەی سپلاش | ✅ |
| دەقەکانی مۆڵەت (شوێن، کامێرا، مایکرۆفۆن، وێنە) | ✅ بە کوردی |
| ئاگادارکردنەوە (Push) | ✅ کاتێک Firebase ی iOS دابنرێت |
| نەخشە | OpenStreetMap؛ Google Maps کاتێک کلیلی iOS دابنرێت |
| چوونەژوورەوە بە Google | کاتێک «iOS client ID» دابنرێت؛ تا ئەوکات تەنها مۆبایل و پاسۆرد |
| Codemagic (بنیاتنان بەبێ Mac) | ✅ `codemagic.yaml` |

## هەنگاوەکان

### ١) هەژماری Apple — $99 لە ساڵێکدا
https://developer.apple.com/programs/ → **Enroll**. وەک تاک (Individual) خێراترە.

### ٢) ئەپ لە App Store Connect
https://appstoreconnect.apple.com → **Apps → +** → ناو: «ڕێبەری کەلار»، Bundle ID:
`com.muhammad.kalar.kalarGuide` (سەرەتا لە developer.apple.com → Identifiers دروستی بکە و
**Push Notifications** چالاک بکە). ژمارەی ئەپەکە (Apple ID) بنووسە.

### ٣) کلیلی App Store Connect API
App Store Connect → **Users and Access → Integrations → App Store Connect API** → کلیلێک بە
دەسەڵاتی **App Manager**. فایلی `.p8`، Issuer ID و Key ID لە Codemagic دابنێ
(Team settings → Integrations → App Store Connect، ناو: `kalar_asc`).

### ٤) Codemagic
1. https://codemagic.io → بە GitHub بچۆ ژوورەوە → ئەم پرۆژەیە زیاد بکە.
2. **Environment variables** → گرووپی `kalar_ios`، کلیلەکانی ناو `codemagic.yaml` (هەموویان
   **Secure** بن). `SUPABASE_URL`، `SUPABASE_ANON_KEY` و `GOOGLE_WEB_CLIENT_ID` هەمان هی
   `build_release.ps1` ن.
3. **Start new build** → `ios-release`. دوای تەواوبوون لە TestFlight دەردەکەوێت.

### ٥) دڵخواز — بۆ ئەوەی هەموو بەشەکان کار بکەن
- **ئاگادارکردنەوە:** Firebase Console → Project settings → **Add app → iOS** (هەمان Bundle ID).
  لە `GoogleService-Info.plist` ئەمانە وەربگرە: `API_KEY` → `FIREBASE_IOS_API_KEY`،
  `GOOGLE_APP_ID` → `FIREBASE_IOS_APP_ID`، `GCM_SENDER_ID` → `FIREBASE_SENDER_ID`،
  `PROJECT_ID`، `STORAGE_BUCKET`. پاشان Firebase → Cloud Messaging → **APNs Authentication Key**
  (لە developer.apple.com → Keys دروستی بکە).
- **Google Maps:** Google Cloud → کلیلێکی نوێ تەنها بۆ **Maps SDK for iOS**، سنووردار بە Bundle ID
  → `GOOGLE_MAPS_IOS_KEY`.
- **چوونەژوورەوە بە Google:** Google Cloud → Credentials → **OAuth client ID → iOS** →
  `GOOGLE_IOS_CLIENT_ID`، و هەمان ژمارە بە پێچەوانەوە (`com.googleusercontent.apps.…`) →
  `GOOGLE_REVERSED_CLIENT_ID`. ئەم Client ID ـە لە Supabase → Auth → Google → «Authorized Client IDs»
  زیاد بکە.

## پێش ناردن بۆ پشکنینی Apple
- ⚠️ **Sign in with Apple:** ئەگەر چوونەژوورەوەی Google لەسەر iOS چالاک بکەیت، Apple زۆربەی جار
  «Sign in with Apple» ـیش دەخوازێت. هێشتا دروست نەکراوە. تا ئەوکات `GOOGLE_IOS_CLIENT_ID`
  بەتاڵ بهێڵەوە، تەنها مۆبایل و پاسۆرد دەمێنێت.
- سڕینەوەی هەژمار لە ناو ئەپ و سیاسەتی تایبەتی هەن (`docs/privacy-policy.html`).
- وێنەی شاشەی iPhone (6.7 و 6.5 ئینچ) پێویستن.

## ئەوەی لەسەر iOS کار ناکات
- ویجێتی سەر شاشە و شێرکردن بۆ ئەپەکە (تەنها Android).
- کردنەوەی لینکی `kalarguide://` (تەنها Android).
- دەنگی تایبەتی بانگ لە ئاگادارکردنەوەدا: iOS دەنگی بنەڕەتی بەکاردێنێت.

## بە Mac ـی خۆت (بەبێ Codemagic)
```bash
flutter pub get
cd ios && pod install && cd ..
# کلیلە تایبەتەکان — git ـدا نییە
printf 'GOOGLE_MAPS_IOS_KEY = …\nAPS_ENVIRONMENT = development\n' > ios/Flutter/Secrets.xcconfig
open ios/Runner.xcworkspace   # Signing & Capabilities → Team هەڵبژێرە
flutter run --release --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…
```
