# FlowTiger

![FlowTiger — İşinin kontrol merkezi](docs/media/flowtiger-overview.png)

**Müşterilerini tanı. İşlerini planla. Para hareketlerini takip et. Ekibinle birlikte çalış.**

FlowTiger, küçük işletmelerin günlük operasyonlarını tek çalışma alanında
toplamak için geliştirilen bir işletme yönetimi uygulamasıdır. Amaç, kullanıcının
ekranlar arasında ne yapacağını araması yerine güne açık bir planla başlamasıdır.

[Web ve backend kontrolleri](https://github.com/mamigh23/Flowtiger/actions/workflows/ci.yml)
· [Android kontrolleri](https://github.com/mamigh23/Flowtiger/actions/workflows/mobile-ci.yml)
· [Yol haritası](docs/ROADMAP.md)
· [Yayın hazırlığı](docs/WEB_RELEASE.md)

## Bir işletme gününü nasıl kolaylaştırır?

Güne çalışma alanını açarak başlarsın. Bugünkü işleri, geçmiş tarihten açık
kalan görevleri ve işletmenin mevcut kayıtlarını görürsün. Asistandan planını
isteyebilir, bir müşteriyi bulabilir veya yeni bir iş için taslak hazırlatabilirsin.
Müşteri, görev ve finans kayıtları ayrı ekranlarda ayrıntılandırılır; aynı şirket
bağlamında birlikte takip edilir.

| Alan | Yapabileceklerin |
|---|---|
| **Bugün** | Günlük plan, sıradaki iş, kayıt istatistikleri, son hareketler ve hava durumu |
| **Müşteriler** | Müşteri oluşturma, iletişim bilgilerini düzenleme, liste ve ayrıntı takibi |
| **Görevler** | Tarih/saat planlama, müşteriyle ilişkilendirme, ekip üyesine atama, tamamlama ve yeniden açma |
| **Finans** | Gelir/gider kayıtları, net/brüt tutar ve KDV bilgileri |
| **Ödemeler** | Ödeme kaydı, ilgili finans kayıtlarına dağıtım, kalan tutar ve iptal takibi |
| **Ekip** | Şirket üyeleri, sahip/üye rolleri, davet ve üyelik yönetimi |
| **Denetim** | Yetkili kullanıcılar için şirket işlemlerinin ve değişikliklerin izini sürme |
| **Profil** | Hesap bilgileri, e-posta doğrulama ve parola yönetimi |

Modüllerin kullanılabilirliği kullanıcının aktif şirketteki yetkisine bağlıdır.
Finans ve yönetim işlemleri mevcut sunucu politikalarıyla sınırlandırılır.

## Günün planını birlikte çıkaran asistan

![FlowTiger asistanı — Güne bir adım önde başla](docs/media/flowtiger-assistant.png)

Ana sayfanın merkezindeki asistan, hesabındaki adınla sana hitap eder.
Çekirdeğe dokunduğunda güncel bir brifing alırsın. Plan; geçmiş tarihlerde
açık kalan işleri ve bugünün görevlerini kullanır. Aynı gün içindeki atamalar
ve planlanan saatler sıralamaya katılır. Görev tarihleri kendiliğinden değiştirilmez.

Deneyebileceğin komutlar:

| Söylediğin veya yazdığın | Hazırlanan yanıt |
|---|---|
| `Günümü planla` | Geciken ve bugünkü açık işlerden öncelikli bir liste |
| `Yarın ne var?` | Şirketin saat dilimine göre yarının planı |
| `Dün neler yaptık?` | Dün tamamlanan görevler |
| `Müşteri ekle` | Eksik adı soran, ardından müşteri önizlemesi açan akış |
| `Ayşe müşterisini bul` | Aktif şirketteki müşteri eşleşmeleri |
| `Yarın siparişi hazırla görevi oluştur` | Düzenlenebilir görev taslağı |
| `Ayşe müşterisine 150 TL ödeme ekle` | Müşteri eşleşmesiyle ödeme önizlemesi |
| `Ne yapabilirsin?` | Asistanın yetenekleri ve örnekleri |

**Taslaklar kaydetme onayı bekler.** Asistan kayıt oluşturulduğunu, işlem
gerçekleşmeden söylemez. Belirsiz ağ sonuçlarında tekrar kayıt oluşturmadan
önce mevcut listeyi kontrol etmeni ister. Şirket değiştiğinde önceki konuşma,
taslaklar ve bekleyen istekler temizlenir.

Temel komutlar dış AI hizmeti olmadan çalışır. Daha serbest ifadeleri yorumlamak
için sunucu tarafında OpenAI API anahtarı gerekir. ElevenLabs seslendirmesi
isteğe bağlıdır; tarayıcı sesi yedeği bulunur. Mikrofon desteği tarayıcıya,
izne ve güvenli bağlantı koşullarına bağlıdır. Ayrıntılar: [Asistan notları](docs/ASSISTANT.md).

## Müşteriden ödemeye, tek akış

![FlowTiger — Müşteriden ödemeye, tek akış](docs/media/flowtiger-workflow.png)

1. **Müşteriyi ekle:** iletişim bilgilerini bir kez kaydet.
2. **İşi planla:** görevi müşteriye bağla, tarihini ve sorumlusunu belirle.
3. **Finans kaydını oluştur:** gelir veya giderin tutarını ve vergi bilgilerini gir.
4. **Ödemeyi takip et:** gerçekleşen para hareketini kaydet, uygun finans kayıtlarıyla eşleştir.
5. **İzini gör:** yetkin dahilinde işlem geçmişini ve değişiklikleri incele.

Finans modülü mevcut gelir/gider ve ödeme takibi kapsamındadır. Resmi
e-fatura, tam muhasebe, banka transferi veya abonelik tahsilatı sunulduğu
iddia edilmez; ileri finans özellikleri yol haritasında ayrı aşamalardır.

## Platformlar ve mevcut durum

| Platform | Durum |
|---|---|
| **Web** | Mevcut iş akışları ve koyu lacivert/mavi çalışma alanı geliştirildi; yerel testler mevcut. Canlı sunucu, HTTPS ve gerçek kullanıcı kabulü bekliyor. |
| **Android** | Flutter istemcisi, görev/finans ekranları ve davet akışları geliştiriliyor. Debug derlemesi ve test kayıtları var; release imzası, production API ve mağaza kabulü bekliyor. |
| **iOS** | Ortak Flutter projesinde platform dosyaları mevcut. Mac/Xcode erişimi sağlanana kadar cihaz, imzalama ve yayın çalışmaları ertelendi. |
| **AI ve ses** | Web asistanı yerel geliştirme kapsamında. Serbest dil yorumlama ve gelişmiş ses için sağlayıcı ayarları gerekir. |

**Bu depo geliştirme sürümüdür.** Yerel kalite kontrolleri, canlı yayın veya
App Store/Google Play kabulü yerine geçmez. Güncel sonuçlar ve açık işler
[proje checkpoint'inde](FLOWTIGER_PROJECT_PLAYBOOK.md#11-güncel-checkpoint) tutulur.

Görseller ürünün özelliklerini anlatmak için hazırlanmış tanıtım
illüstrasyonlarıdır; uygulamanın birebir ekran görüntüleri değildir.
[Görseller ve üretim notları](docs/media/README.md).

## Teknik yapı

| Katman | Teknoloji |
|---|---|
| Web | React 18, TypeScript, Vite, React Router, Vitest |
| Backend | Laravel 13, PHP 8.3+, Laravel Sanctum, REST API |
| Veritabanı | PostgreSQL 17 |
| Mobil | Flutter, Dart, Riverpod, güvenli token depolama |
| İsteğe bağlı sağlayıcılar | OpenAI Responses API, ElevenLabs |
| Otomatik kontroller | GitHub Actions: backend/web ve Android |

Bir kullanıcı birden fazla şirkete üye olabilir. Aktif şirket seçimi,
üyelik ve yetki sunucuda doğrulanır. Şirket kapsamı ve policy kontrolleri
veri erişimini sınırlar; arayüzde gizleme güvenlik sınırı olarak kullanılmaz.
Finans hesapları ve audit bütünlüğü backend'de korunur.

```text
FlowTiger/
├── backend/       Laravel API, şirket kapsamı, policies ve testler
├── web/           React çalışma alanı ve web asistanı
├── mobil/         Flutter Android/iOS istemcisi
├── docs/          Yol haritaları, yayın ve asistan notları
│   └── media/     Tanıtım görselleri ve üretim notları
└── .github/       Otomatik kontrol iş akışları
```

## Yerelde çalıştırma

Gereksinimler: PHP 8.3+, Composer, PostgreSQL 17, Node.js ve npm.
Android geliştirmesi için Flutter, JDK ve Android SDK ayrıca gerekir.

### Backend

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
```

`.env` içinde **yeni, yerel geliştirme veritabanının** bağlantısını ayarla.
Web ve e-posta bağlantıları için bu adresleri de kullan:

```dotenv
APP_URL=http://127.0.0.1:8010
FRONTEND_URL=http://127.0.0.1:5177
CORS_ALLOWED_ORIGINS=http://127.0.0.1:5177
```

Veritabanını oluşturduktan sonra bu veritabanında migration çalıştır:

```bash
php artisan migrate
php artisan serve --host=127.0.0.1 --port=8010
```

### Web

```bash
cd web
npm ci
cp .env.example .env.local
```

`.env.local` için `VITE_API_BASE_URL=http://127.0.0.1:8010/api/v1` kullan.
Backend `CORS_ALLOWED_ORIGINS` listesine web adresini tam olarak ekle:
`http://127.0.0.1:5177`. Ardından:

```bash
npm run dev -- --host 127.0.0.1 --port 5177 --strictPort
```

Yerel ağ önizlemesinde Vite'ın `/api` ve `/up` yönlendirmeleri kullanılabilir.
API kökü web'in ağ adresiyle `http://BILGISAYAR_IP:5177/api/v1` olarak
ayarlanır; PHP hizmeti `127.0.0.1:8010` üzerinde kalabilir.
E-posta bağlantıları için backend `FRONTEND_URL` değeri de aynı ağ adresini
göstermelidir.

Android emülatöründe bu yerel API ile çalıştırmak için:

```bash
cd mobil
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8010/api/v1
```

Ayrıntılı Android kurulumu: [Mobil README](mobil/README.md).
Ortam ve araç kayıtları: [Mobil ortamı](docs/MOBILE_ENVIRONMENT.md).

## Kalite kontrolleri ve yayın

07.12.2026 yerel paylaşım kontrolü:

| Kontrol | Sonuç |
|---|---|
| Backend tam paket | **850 test / 3.332 assertion başarılı**, ayrı PostgreSQL test veritabanı |
| Web | **872 test başarılı**, 15 yayın yapılandırma testi ve TypeScript/Vite derlemesi başarılı |
| Mobil | **322 test başarılı**, Flutter analizi temiz |
| Android | **Debug APK derlemesi başarılı**; cihaz/mağaza kabulü ayrıca bekliyor |

```bash
# Web
cd web
npm test -- --minWorkers=1 --maxWorkers=2
npm run test:release
npm run build

# Backend: yalnızca ayrı PostgreSQL flowtiger_test veritabanı
cd ../backend
php artisan test

# Mobil
cd ../mobil
flutter analyze
flutter test
```

Backend testleri yalnızca `flowtiger_test` adlı ayrı PostgreSQL veritabanında
çalışır. Geliştirme veya canlı veritabanı test için kullanılmaz.
Gerçek HTTPS API ile yayın paketi, yedek, geri dönüş ve canlı kabul adımları
[web yayın belgesinde](docs/WEB_RELEASE.md) açıklanır.

API anahtarları yalnızca backend ortamında tutulur. `.env`, keystore,
yerel veritabanı yedekleri ve kişisel çıktı dosyaları Git'e eklenmez.

## Yol haritası

- **Öncelik:** web ve Android'in gerçek API/cihaz kabulünü ve yayın hazırlığını kapatmak.
- **Web asistanı:** kullanıcı geri bildirimleriyle komut ve günlük plan deneyimini geliştirmek.
- **Sonraki işler:** finans raporları ve ileri muhasebe işlevleri, mobil ürünleşme ve iOS kabulü.

Ayrıntılı sıra ve tamamlanma ölçütleri:
[Web/ürün yol haritası](docs/ROADMAP.md) · [Mobil yol haritası](docs/MOBILE_ROADMAP.md)
· [Ana playbook](FLOWTIGER_PROJECT_PLAYBOOK.md).
