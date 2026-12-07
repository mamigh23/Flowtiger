# FlowTiger — Mobil (Flutter)

Android + iOS, tek Dart kod tabanı. Backend: `../backend` (Laravel + Sanctum).

## Güncel durum ve yol haritası

07.12.2026: kullanıcı iOS'u MacBook erişimine kadar erteledi; bu tur web ve
Android yayın hazırlığına odaklıdır. [Mobil yol haritası](../docs/MOBILE_ROADMAP.md)
Android kabul kapılarını ve daha sonraki iOS sırasını içerir. Yerel doğrulama
322 test, temiz analyzer ve güncel debug APK üretimini kapsar; gerçek API, release
imzası, ADB cihaz/emülatör ve Play beta kabulü açık olduğundan mağazaya hazır
sayılmaz. Ayrıntılı tarihçe: [M0 ortam ve test kaydı](../docs/MOBILE_ENVIRONMENT.md)
ve ana [yayın checkpoint'i](../FLOWTIGER_PROJECT_PLAYBOOK.md#11-güncel-checkpoint).

Depoda `android/` ve `ios/` klasörleri **mevcuttur**. Yeniden platform
üretmek yerine mevcut projeler korunur. İlk adım SDK/cihaz envanteri ve
mevcut testlerin başlangıç sonucudur:

```bash
cd mobil
flutter pub get
flutter analyze
flutter test
```

Android release artık debug imzasına düşmez: imza veya production API
yapılandırması eksikse derleme durur. Gerçek API kökü henüz belirlenmediği
için release APK/AAB üretimi yayın adayı olarak kabul edilmez. Bu turda iOS
ertelendi; Mac/Xcode erişimi sağlandığında ayrı kabul edilir.

## Çalıştırma

API adresi derleme zamanında verilir; kaynak kodda sabit adres yoktur.

```powershell
# Android emülatör (10.0.2.2 = host makinenin localhost'u)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1

# iOS simülatör
flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1

# Production derlemesi; API adresi örnektir, gerçek HTTPS API ile değiştirin.
flutter build appbundle --release `
  --dart-define=API_BASE_URL=https://YOUR_API_HOST/api/v1 `
  --dart-define=APP_ENV=production
```

> `--dart-define` ile verilen değerler derlenmiş pakete **gömülür** ve
> APK/IPA açılarak okunabilir. Buraya yalnızca sır olmayan değerler
> girer. API adresi sır değildir; API anahtarı, parola, token asla.

Release imzası için şu değerleri güvenli ortam değişkenleri olarak verin:
`FLOWTIGER_ANDROID_KEYSTORE_PATH`, `FLOWTIGER_ANDROID_KEYSTORE_PASSWORD`,
`FLOWTIGER_ANDROID_KEY_ALIAS` ve `FLOWTIGER_ANDROID_KEY_PASSWORD`.
Keystore yedeğini güvenli ve erişilebilir yerde saklayın; keystore/parola
Git'e eklenmez. Uygulamanın ilk mağaza kaydından önce `applicationId`
benzersizliği ve kalıcılığı da doğrulanmalıdır.

## Doğrulama

```bash
flutter pub get
flutter analyze
flutter test
```

## Yapı

```
lib/
├── core/
│   ├── config/      # AppConfig — ortam değişkenleri
│   ├── network/     # ApiClient + ApiException
│   ├── storage/     # TokenStorage (Keystore / Keychain)
│   ├── theme/       # Tasarım token'ları
│   └── providers.dart   # Bağımlılık kökü (Riverpod)
├── features/
│   ├── auth/        # AuthController + giriş ekranı
│   ├── companies/   # CompanyController
│   └── shell/       # Kimlik doğrulanmış kabuk
├── models/          # Backend sözleşmesinin Dart karşılığı
├── widgets/         # Ortak bileşenler
└── main.dart        # AuthGate: duruma göre navigasyon
```

## Kararlar

**Riverpod** — Bloc'un event/state boilerplate'i foundation için ağır,
Provider'ın test edilebilirliği zayıf kalıyordu. `ProviderContainer` ile
widget ağacı kurmadan controller testi yazılabiliyor.

**http (dio değil)** — ihtiyacımız olan tek interceptor davranışı (token
ekleme, 401 yakalama) `ApiClient` içinde zaten var; dio'nun ek yüzeyi bu
aşamada gereksiz.

**flutter_secure_storage** — token Android Keystore / iOS Keychain'de
tutulur. SharedPreferences düz metin saklar ve root'lu cihazda okunabilir.

## Güvenlik kuralları

- Token yalnızca `TokenStorage` üzerinden okunur/yazılır; ekranlar
  depolamaya doğrudan dokunmaz.
- `print()` analiz kurallarında **hata** — loglara sır sızmasının en
  yaygın yolu budur.
- Navigasyon bir güvenlik sınırı **değildir**; yetki kararı her istekte
  backend'de verilir.
- Aktif şirket istemcide seçilmez: yalnızca `POST /companies/{id}/select`
  çağrılır, hiçbir istekte `active_company_id` gönderilmez.
