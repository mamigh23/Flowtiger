# FlowTiger — Android ve iOS yol haritası

Tarih: 18.10.2026. Kullanıcı Android ve iOS çalışmasını, önce yol haritası
hazırlanarak başlatmayı istedi. Bu belge uygulama geliştirme sırasıdır;
mağazaya gönderim veya tamamlanmış mobil sürüm beyanı değildir.

07.12.2026 paylaşım kontrolü: 322 mobil test, Flutter analizi ve Android
debug derlemesi yeniden geçti. Paket hash'i ve açık cihaz/yayın kapıları
[ortam kaydında](MOBILE_ENVIRONMENT.md) güncellendi. Mağaza yayını yapılmadı.

08.11.2026 kapsam güncellemesi: Kullanıcı iOS'u MacBook alana kadar erteledi;
bu teslim turunda yalnız Android ve web yayın hazırlığı sürer. Android için
debug derleme ve testler vardır; gerçek production API, release imzası, cihaz
kabulü ve Play beta/yayın adımları tamamlanmadığından mağazaya hazır değildir.

10.11.2026 yerel regresyon checkpoint'i: Android mobil test paketi 322/322
geçti, `flutter analyze` temiz ve güncel debug APK üretildi. Gelen davetler
ekranı eklendi: şirketi olmayan kullanıcı buradan davetleri açabilir, oturum
sahibi daveti kabul edebilir ve şirket değiştirme kararını ayrıca verir.
Doğrulanmamış kullanıcı doğrulama bağlantısı isteyebilir. Kabul işlemi
belirsiz ağ hatasında otomatik tekrarlanmaz.

M3 kısmi ilerleme: uygulama içi gelen davet listesi/kabul tamamlandı. Android
davet bağlantısı yönlendirmesi ve misafir kabul ekranı kodlandı; release
sertifikalı `assetlinks.json`, gerçek e-posta bağlantısı ve cihaz kabulü henüz
doğrulanmadı. Web paketi 855/855, backend paketi 832/832 geçti. Bu sonuçlar yerel
kod/test kapılarını doğrular; production API, release imzası, gerçek kullanıcı
zinciri ve mağaza kabulü yerine geçmez. M3 ve sonraki fazlar açık.

M0 uygulama kanıtı: [Mobil geliştirme ortamı](MOBILE_ENVIRONMENT.md).
Flutter analizi temiz, mevcut 288 test ve Android debug APK derlemesi
başarılı; Android emülatörde giriş açılışı ve yerel API alan hataları
doğrulandı. İlk açılış performansı, gerçek cihaz ve iOS kabulü açıktır.

18.10.2026 güncellemesi: mobil giriş görünümü web marka diliyle yenilendi;
kayıt ve parola sıfırlama ekranları gerçek API sözleşmelerine bağlandı.
Secure storage platform hataları güvenli Türkçe mesaja dönüştürülüyor.
Eklenen kimlik akışı testleriyle toplam 291 mobil test geçti, analyzer temiz
ve Android debug APK derlendi. Bu oturumda emülatör ADB bağlantısı
kurulamadığından son APK cihazda görsel olarak doğrulanmadı. Bu nedenle M1
henüz kapatılmadı.

19.10.2026 güncellemesi: M2'nin ilk uygulanabilir parçası eklendi. Alt
gezinti **Bugün · Görevler · Müşteriler · Ekip · Diğer** olarak
yerleştirildi; davet, profil ve denetim günlük olmayan alanlar olarak
Diğer/Hesap altında kaldı. Bugün kartı şirket saat dilimine göre sunucudan
gelen görevleri gösteriyor; görev listesi, detay, oluşturma/düzenleme,
tamamlama/yeniden açma/silme, arama ve 100 üzeri müşteri/üye seçenekleri
sayfalı seçiciler eklendi. Yeni görev formu tarihi bugüne doldurur, saati
isteğe bağlı bırakır. Görev API gövdesi ve dashboard akışı için yeni testler
eklendi. Statik analiz temiz; yeni navigasyonun 122 testi ve davet akışının
30 davet testi geçti. Tam mobil regresyon 296/296 geçti, Flutter analyzer
temiz ve güncel Android debug APK başarıyla üretildi (yaklaşık 172 MiB).
Bu derlemede SDK XML sürüm uyumsuzluğu uyarısı görüldü ama Gradle build
başarıyla tamamlandı. Android emülatör/iOS cihaz kabulü yapılmadığından M2
henüz kapalı sayılmaz.

22.10.2026 güncellemesi: Bugün ekranı önce oturumdaki kişiye atanmış açık
görevi, yoksa atanmamış işi öneriyor; ekip arkadaşının veya tamamlanmış
görev kişisel sıradaki iş gibi gösterilmiyor. Finans M4'ün ilk mobil dilimi
eklendi: beşli alt gezinmede Ekip, Diğer içine alındı ve Finans sekmesi
açıldı; gelir/gider kayıtları ile ödemeler ayrı sayfalı bölümlerde listeleniyor.
Gelir/gider oluşturma, KDV oranı ve net/brüt esası, ödeme oluşturma ve tek
finans kaydına dağıtım, sunucu türevi tutarların gösterimi ve silme yerine
iptal akışı var. TRY metin/kuruş dönüşümü kayan nokta kullanmıyor; finans
isteklerinde istemci net/KDV/brüt sonucu yollamıyor. Finans API gövdesi ve
oluşturma widget akışı için 4 test eklendi. Tam mobil regresyon 303/303 geçti,
Flutter analyzer temiz. Güncel debug APK derlemesi ve git diff --check geçti.
Android cihaz/emülatör kabulü yapılamadı: ADB servisi `could not read ok from ADB Server`
hatasıyla başlamadı. M2 ve M4 gerçek API/cihaz kabulü olmadan açık kalır; M4'te
finans hata, eşzamanlı düzenleme/iptal ve dağıtım regresyonları doğrulanmalıdır.
Windows ortamında iOS derleme, TestFlight, store signing ve gerçek cihaz
kabulü yapılamadı; M5–M7 tamamlanmış sayılmaz.

22.10.2026 devamı: M4'te gelir/gider ve ödeme kayıtları düzenlenebilir hale
getirildi. Ödeme düzenleme formu mevcut tüm dağıtımları korur; dağıtım satırları
eklenip çıkarılabilir, yinelenen finans kaydı seçilemez ve ödeme tutarı aşılmaz.
Finans kayıt seçicisi sunucudan sayfalı biçimde daha fazla gelir kaydı yükler.
Uzun ayrıntı içeriğinde düzenle/iptal eylemleri erişilebilir bir kaydırılabilir
pencerede gösterilir. Finans sözleşmesi ve düzenleme akışı testleri dahil tam
mobil regresyon 305/305 geçti; Flutter analyzer temiz ve Android debug APK
başarıyla üretildi. `git diff --check` temiz (yalnızca Windows satır sonu
uyarısı var). M4; gerçek API kabulü ile finans hata, eşzamanlı düzenleme/iptal
ve dağıtım regresyonları doğrulanana kadar açıktır. Android emülatör/cihaz
bağlantısı ve iOS için Mac/Xcode hâlâ yok.

M1 ilk parça: oturum/bootstrap/login/logout ve güvenli depolama yarışları
ile şirket listesinin geç yanıtları için 25 kontrollü regresyon testi eklendi.
Eski token'ın 401'i yeni oturumu kapatmaz; şirket seçimi aynı anda tek
istektir. M1 ikinci parçada müşteri/ekip/davet/denetim/profil/panel
verileri hesap veya şirket değişiminde temizlenir; geç yanıtlar uygulanmaz,
açık rotalar kapanır. Başarısız seçim mevcut şirketi korur ve ortak kabukta
hata gösterir. Bu parça için 34 regresyon eklendi. Depolama hataları için
güvenli Türkçe mesaj eklendi. Yeni kayıt/kurtarma akışları test edildi;
şirket değişimi, giriş/çıkış ve depolama hatalarının emülatör kabulü ile
son ürün kabuğu doğrulaması açık.
Bu parça M1'in tamamlandığı anlamına gelmez.

## 1. Hedef ve kapsam

Tek Flutter kod tabanıyla Android ve iOS'ta aynı hesap, şirket ve mevcut
Laravel API'sini kullanan uygulama. İlk ekran kullanıcının bugünkü işini
ve sonraki adımını gösterir. Web ekranları küçültülerek kopyalanmaz;
telefonun gezinme, klavye, geri hareketi ve erişilebilirlik davranışları
gözetilir.

İlk sürüm: hesap → şirket → Bugün → müşteri → görev → gelir/gider →
ödeme/dağıtım → ekip/davet → denetim → profil. Yeni muhasebe özellikleri,
AI, abonelik, çevrimdışı yazma/senkronizasyon ve push bildirimleri ayrı
iş paketidir; ilk sürümün tamamlanmasını geciktirecek biçimde eklenmez.

Web Aşama 9'un canlı kabulü açık kalır. Kullanıcının yeni talimatıyla mobil
hazırlık ve geliştirme ilerleyebilir; mobil üretim yayını gerçek HTTPS API,
veri yedeği ve uçtan uca sunucu kabulüne bağlıdır.

## 2. Depoda doğrulanan mevcut durum

| Alan | Durum | Yapılacak doğrulama/eksik |
|---|---|---|
| Flutter / Riverpod / HTTP | Kod ve pubspec.lock mevcut | SDK uyumu, pub get, analyzer, testler yeniden çalıştırılacak |
| Android / iOS projeleri | İki platform klasörü Git'te mevcut | Baştan flutter create çalıştırılmaz; mevcut dosyalar korunur |
| Android release | applicationId `com.flowtiger.flowtiger`; release debug imzasını kullanıyor | Kalıcı kimlik kararı ve gerçek upload/release signing gerekli |
| iOS | Bundle ID `com.flowtiger.flowtiger`; projede deployment target 15.0 | Team/signing, SDK/eklenti uyumu ve gerçek Mac derlemesi doğrulanacak |
| Kimlik / şirket | Giriş, güvenli token deposu, şirket kontrolü/seçimi var | Gecikmiş 401, refresh/logout ve şirket değişimi yarışları denetlenecek |
| Müşteri / ekip | Liste, ayrıntı ve düzenleme ekranları var | Cihaz kabulü, hata/sayfalama/owner-member davranışı |
| Davet / profil / audit | Giden/gelen davetler, Android davet linki/guest kabul, profil ve audit var | Domain association, gerçek e-posta açılışı, web fallback ve cihaz kabulü |
| Ana ekran | Gerçek görevlerle “Bugünkü planın”, müşteri/üye sayımları ve son hareketler | Kişisel görev önerisi/iş akışı kabulü ve cihaz kontrolü |
| Görev | Liste/sayfalama, ayrıntı, oluşturma/düzenleme, atama, tamamlama ve silme eklendi | Test cihazında görev zinciri; şirket saati ve uzun listeler kabulü |
| Finans / ödeme | Liste, gelir/gider oluşturma/düzenleme, ödeme/çoklu dağıtım oluşturma/düzenleme, ayrıntı ve iptal | Finans hata/yarış regresyonları ve gerçek API kabulü |
| Testler | Davet akışları eklendi; 322 test, analyzer ve Android debug build geçti | Cihaz/iki şirket kabulü ve production API yerine geçmez |
| Yerel araçlar | Flutter/Dart, JDK, Android SDK/NDK/CMake ve emulator kuruldu | Tam yollarla kullanılıyor; Mac/Xcode ve gerçek cihaz erişimi yok |

Mevcut mobil README'nin platform klasörleri yoktur bilgisi eskiydi; bu
planla birlikte düzeltildi. Web için son doğrulama 855 test, backend için
832 test / 3.129 assertion'dır; bu sonuçlar mobil test sonucu sayılmaz.

## 3. Ürün ve mimari kararları

- Mevcut Flutter/Riverpod/http/secure storage yapısı korunur. Gereksinim
  kanıtlanmadan yeni state/router/UI paketi eklenmez.
- Token yalnızca mevcut güvenli depolama arayüzündedir. İşletim sistemi
  depolama hatası ve oturum iptali ele alınır; düz metin depolama eklenmez.
- Backend kimlik, tenant ve yetki kaynağıdır. Aktif şirket yalnızca sunucu
  seçimiyle değiştirilir; geçişte eski şirket verisi ve geç yanıtları temizlenir.
- Tutarlar tam sayı minor-unit, KDV ve kalan/dağıtılan değerler mevcut
  sözleşmeye göre taşınır. İstemci yeni bir finans hesaplama motoru kurmaz.
- Önerilen alt gezinme: **Bugün · Görevler · Müşteriler · Finans · Diğer**.
  Ekip, davet, denetim ve profil Diğer altında yer alır. Uygulama aşamasında
  dar ekran ve ekran okuyucuyla doğrulanır; alt menü sınırsız büyütülmez.
- Bugün ekranı kişiye atanmış açık işe, yoksa atanmamış işe yönlendirir.
  Başkasının işi kişisel görev gibi önerilmez. Eksik sayfadan gün tamamlandı
  veya finans toplamı sonucu üretilmez.
- İlk sürüm çevrimiçidir. Ağ kesilmesinde form girdisi korunur; kullanıcıya
  sonucu belirsiz bir finans isteğini tekrar göndertmeden sunucu durumu
  doğrulanır. Otomatik yazma retry veya sahte başarı gösterilmez.

## 4. Sıralı iş paketleri ve çıkış kapıları

| Paket | İş | Tamamlanma ölçütü |
|---|---|---|
| M0 — Çalışan temel | Flutter/Dart, Android SDK/JDK, emulator/adb envanteri; Mac/Xcode erişim planı; mevcut testler; platform/eklenti uyumu | pub get, analyze ve mevcut testler geçer; Android açılır; iOS ortamı hazır veya açıkça engelli kaydedilir |
| M1 — Oturum ve mobil kabuk | Secure storage, bootstrap/login/logout, stale 401/refresh testleri; şirket değişimi; ortak tema/navigasyon ve hata yüzeyleri | İki hesap/şirket arasında eski veri veya token taşınmaz; Android ve iOS kabuk smoke testi geçer |
| M2 — Görev ve Bugün | Task modelleri/endpointleri, günlük liste/sayfalama, detay, oluşturma, atama, düzenleme, tamamla/yeniden aç; günlük rehber | Kayıtlı gerçek görevden öneri; işi bitirip Bugün'e dönüş; saat dilimi, boş/kısmi durum ve 101+ seçenek testleri |
| M3 — Mevcut iş akışlarının eşitliği | Müşteri, ekip, davet ve profil ekranlarını aynı mobil dile taşıma; kayıt, kurtarma/doğrulama ve davet kabul eksiklerini tamamlama | Gerçek HTTPS e-posta bağlantısı uygulama açık/kapalı ve girişli/girişsizken doğru akışa ulaşır; web fallback çalışır |
| M4 — Finans ve ödeme | Gelir/gider ve KDV alanları; detay/düzenleme/iptal; ödeme/dağıtım; kontrollü seçici sayfalaması ve mevcut hedef koruma | Tam sayı tutarlar, dağıtım sınırları, iptal/audit ve hata kodları korunur; belirsiz istek çift kayıt doğurmaz |
| M5 — İki platformda tam kabul | Gerçek API, owner/member, iki şirket, Android ve iPhone, erişilebilirlik ve ağ/uygulama yaşam döngüsü | Ana kullanıcı zinciri iki platformda geçer; kritik hata açık kalmaz; sonuçlar cihaz/build/commit ile kaydedilir |
| M6 — Mağaza ve beta | İmzalar, gizlilik/veri güvenliği beyanları, hesap silme, mağaza varlıkları; Play internal ve TestFlight | İmzalı AAB ve iOS archive/IPA beta kanallarına yüklenir; gerçek tester kabulü ve mağaza kontrolleri geçer |
| M7 — Üretim | Aynı adayın son kabulü, backend uyumluluğu, mağaza incelemeleri ve kademeli yayın | Google Play ve App Store'da onaylanmış sürüm; izleme/destek ve sonraki güncelleme planı hazır |

M0 → M1 → M2 sıralıdır. M3 mevcut ekranları tamamlar; M4 yeni mobil
finans yüzeyini getirir. M5–M7 her iki platform için ayrı kanıt ister.
iOS derlemesi son aşamaya bırakılmaz: ilk doğrulama M0/M1'de, yeni
eklentilerde ve her ana modül sonunda yapılır. Android'in çalışması iOS'un
çalıştığı anlamına gelmez.

## 5. Android ve iOS teslimleri

| Konu | Android | iOS |
|---|---|---|
| Geliştirme | Windows'ta SDK/JDK + emulator ve gerçek cihaz | macOS + Xcode, simulator ve gerçek iPhone |
| Kimlik | Kalıcı applicationId ve sürüm kodu | Kalıcı Bundle ID, Team ve build numarası |
| İmza | Debug imzası kaldırılır; upload key/Play App Signing yapılandırılır | Apple signing/provisioning ve dağıtım yetkileri |
| Bağlantılar | Android App Links ve doğrulanmış alan adı | Universal Links ve Associated Domains |
| Beta | Google Play internal testing; hesaba uygulanıyorsa sonraki test şartları | TestFlight |
| Üretim paketi | İmzalı AAB; gerektiğinde cihaz testi için APK | macOS'ta imzalı archive/IPA ve App Store Connect |
| Özel QA | Sistem geri tuşu, düşük bellek, farklı ekran boyutları | Geri kaydırma, safe area, klavye, Keychain/yeniden kurulum davranışı |

Keystore, sertifika, provisioning ve parolalar Git'e yazılmaz; geliştirici
hesapları ve imza varlıkları kullanıcıya ait kalır. Paket kimlikleri mağaza
kayıtları oluşturulmadan kesinleştirilir. SDK/target API ve Apple yükleme
şartları gönderim tarihinde resmi kaynaklardan yeniden kontrol edilir.

## 6. Mağaza öncesi önemli eksikler

**Hesap silme:** Backend route envanterinde hesap silme ucu yok. Hesap
oluşturma sunan mobil sürüm için uygulama içi silme/başlatma akışı ve
Google Play için dışarıdan erişilen silme talep sayfası planlanmalıdır.
Bu, müşteri kaydı silmek veya şirketten ayrılmakla aynı işlem değildir.
Son owner, ortak şirket verileri, finans/audit saklama ve kişisel verinin
silinmesi/anonimleştirilmesi ayrı tasarlanır. Yeni backend sözleşmesi ve
gerekirse migration bu ihtiyaç için ayrıca değerlendirilir; mevcut veriler
doğrudan silinmez.

**Gizlilik ve veri beyanları:** Kullanılan eklentiler/izinler ve gerçekten
toplanan veriler çıkarılır; App Privacy/Data safety, gizlilik ve destek
sayfaları buna göre hazırlanır. Kullanılmayan kamera/konum/bildirim izinleri
eklenmez. Apple privacy manifest ve eklenti uyumu iOS build sırasında incelenir.

**E-posta bağlantıları:** Mevcut frontend HTTPS bağlantıları korunur.
App/Universal Links için alan adı doğrulama dosyaları sunucuda yayınlanır.
Doğrulama/kurtarma/davet tokenları loglanmaz; uygulama yoksa web akışı devam eder.

**Canlı API:** Gerçek adres doğrulanmadan production paket üretilmez.
Mobil release yapılandırması HTTP/localhost/test adresini reddetmeli;
webdeki kontrole benzer davranış testleri M0/M1'de eklenir. ATS/cleartext
korumaları üretim için gevşetilmez.

## 7. Her paket için doğrulama

```sh
cd mobil
flutter pub get
flutter analyze
flutter test
```

Değişen davranışa göre API/controller/widget regresyonu eklenir. M5'te
integration/device testleri ve gerçek API kabulü ayrıca yapılır. Android
debug build ve iOS simulator build çalışması, imzalı release kabulünün
yerine geçmez. iOS kontrolleri Mac üzerinde yürütülür.

Ortak kabul matrisi: 401/403/422/429/5xx, çevrimdışı ve timeout, çift dokunma,
form korunması, yenileme ve sayfalama, uygulamanın arka plana gidip dönmesi,
token iptali, şirket değişirken gecikmiş yanıt, owner/member izolasyonu,
Türkçe karakter/tutar/tarih, büyük yazı, TalkBack/VoiceOver ve klavye odağı.

Her checkpoint: commit, test sonucu, Android/iOS cihaz/OS, build ortamı,
bilinen engel ve kalan kabul. Test çalıştırılamazsa geçti sayılmaz.

## 8. İlk uygulanacak iş

**M0:** mevcut SDK yollarını ve cihaz olanaklarını belirle; Flutter sürümü
ve bağımlılık uyumunu kaydet; mevcut kodu değiştirmeden analyzer/test
başlangıç sonucunu çıkar; Android debug açılışını doğrula. Mac/iPhone,
Apple Developer ve Play Console erişimlerinin durumu kaydedilir; eksik
erişim ortak Dart/Android işlerini durdurmaz fakat iOS hazır sayılmaz.

Sonra **M1 oturum güvenliği ve kabuk**, ardından **M2 günlük rehber/görev**.
Takvim M0'daki gerçek build/test bulgularıyla oluşturulur; mevcut
envanterden iki platform için garanti yayın tarihi çıkarılmaz.

## 9. Resmi kaynaklar

18.10.2026 plan kontrolünde başvurulan kaynaklar; mağaza gönderiminde tekrar okunur:

- [Flutter Android release ve signing](https://docs.flutter.dev/deployment/android)
- [Flutter iOS geliştirme ortamı](https://docs.flutter.dev/platform-integration/ios/setup)
- [Flutter iOS release](https://docs.flutter.dev/deployment/ios)
- [Apple uygulama içi hesap silme](https://developer.apple.com/support/offering-account-deletion-in-your-app/)
- [Google Play hesap silme gereksinimleri](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en)
