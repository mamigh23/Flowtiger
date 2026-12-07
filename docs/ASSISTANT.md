# FlowTiger web asistanı

28–29.11.2026 yerel geliştirme. Ürün adı henüz seçilmedi.

## Çalışan akışlar

- `Günümü planla`: tarihi geçmiş ve bugüne planlanan açık görevleri birleştirir.
  Tarihi en eski işler önce gelir. Aynı gün içinde kullanıcıya atanan işler,
  atanmamış işler, ardından diğer üyelerin işleri sıralanır; planlanan saat ve
  kayıt kimliği sıralamayı tamamlar. En fazla üç öneri gösterilir. Görevlerin
  tarihi veya atanan kişi kendiliğinden değiştirilmez.
- `Geciken işler neler?`: yalnızca dünü değil, bütün geçmiş tarihli açık işleri sayar.
- `Yarın ne var?`, `Bugün ne yapacağız?`, `Dün neler yaptık?`, `Dünden ne kaldı?`:
  şirketin saat dilimine göre gerçek görevlerden yanıt üretir.
- `Müşteri ekle`: önce adı sorar; sonraki yanıt önizlemeye dönüşür. Müşteri
  ancak **Müşteriyi kaydet** düğmesiyle oluşturulur.
- `Müşteri bul`, `Görev ekle`: eksik adı/işi sorar. Görev taslağı bugün için
  hazırlanır; formda tarih, saat, müşteri ve atanan kişi düzenlenebilir.
- `Ayşe müşterisini bul`, `Yarın siparişi hazırla görevi oluştur`,
  `Ayşe müşterisine 150 TL ödeme ekle`: mevcut arama ve taslak akışlarıdır.
- `Ne yapabilirsin?`: uygulama içindeki yetenek ve örnekleri gösterir.
- `Vazgeç` veya takip sorusundaki iptal düğmesi bekleyen isteği temizler.

Çekirdeğe her dokunuşta brifing yeniden alınır. Plan sorularının yanıtında
güncel brifing bulunur; ilk yüklemeden kalan veri yeni yanıtın üstüne yazamaz.
Şirket değişince konuşma, taslaklar, ses ve bekleyen istekler temizlenir.
Kalıcı sohbet geçmişi veya şirketler arasında taşınan bir hafıza tutulmaz.

## İsteğe bağlı dil modeli

Temel komutlar ve takip soruları dış hizmet olmadan çalışır. Daha serbest
ifadeler için **backend/.env** dosyasında `OPENAI_API_KEY` ve
`FLOWTIGER_ASSISTANT_MODEL` gerekir. Anahtar örnek dosyaya, web ayarlarına
veya Git'e yazılmaz. Codex masaüstü oturumu API anahtarı yerine kullanılmaz.

Model yalnızca kullanıcı sorusunu alır; şirket kayıtları, müşteri listeleri,
görev başlıkları ve oturum bilgileri gönderilmez. Model niyet/ad/başlık/gün
çıkarır; SQL, araç çalıştırma veya doğrudan kayıt yetkisi verilmez.
[Responses yapılandırılmış yanıt biçimi](https://developers.openai.com/api/docs/guides/structured-outputs)
kullanılır; sonuç ayrıca sunucuda izin verilen değerlerle doğrulanır.
Geçersiz, yarım, reddedilmiş veya başarısız yanıt işlem taslağına dönüşmez.
Modelden para tutarı çıkarımı bu sürümde desteklenmez; mevcut ödeme komutu
yerel ve belirli sayı biçimleriyle çalışır.

## API ve veri sınırları

- Mevcut `/assistant/briefing`, `/assistant/question`, `/assistant/speech`
  uçları kullanılır. Yeni migration veya veri tablosu eklenmedi.
- Brifinge `overdue`, `tomorrow`, `plan` bölümleri eklendi. Eski üç bölüm korunur.
  Görev tarihleri `YYYY-MM-DD` takvim günü olarak döner.
- Soru isteğinde isteğe bağlı `follow_up` (`create_customer`, `find_customer`,
  `create_task`) ve `expected_company_id` kabul edilir. Şirket kimliği yalnızca
  eski ekrandan gelen isteği reddetmek içindir; aktif şirketi belirlemez.
- Sorgular CompanyScope/CompanyContext ve mevcut policy kontrollerinden geçer.
  Kaydetme mevcut müşteri/görev/ödeme controller'ları ve audit zincirini kullanır.
- ElevenLabs yalnızca sunucunun ürettiği görev adetlerini ve sabit cümleleri
  alır. Anahtar tarayıcıya verilmez. Mevcut tarayıcı sesi yedeği korunur.

## Yerel kabul

Dil modeli bağlantısı sağlayıcı yanıtları taklit edilerek test edilir;
API anahtarı yokken gerçek model çalışmış sayılmaz. Ses yapılandırması,
gerçek ses oynatma kabulünün yerine geçmez. Güncel test ve tarayıcı turu
sonucu ana playbook checkpoint'ine yazılır.
