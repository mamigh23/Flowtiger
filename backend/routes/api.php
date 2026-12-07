<?php

use App\Http\Controllers\Api\V1\AuditLogController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CompanyController;
use App\Http\Controllers\Api\V1\CustomerController;
use App\Http\Controllers\Api\V1\DailyAssistantController;
use App\Http\Controllers\Api\V1\EmailVerificationController;
use App\Http\Controllers\Api\V1\FinanceEntryController;
use App\Http\Controllers\Api\V1\InvitationController;
use App\Http\Controllers\Api\V1\MemberController;
use App\Http\Controllers\Api\V1\PasswordResetController;
use App\Http\Controllers\Api\V1\PaymentController;
use App\Http\Controllers\Api\V1\ProfileController;
use App\Http\Controllers\Api\V1\SecurityEventController;
use App\Http\Controllers\Api\V1\SessionController;
use App\Http\Controllers\Api\V1\TaskController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes — v1
|--------------------------------------------------------------------------
|
| Prefix (api/v1) bootstrap/app.php içindeki withRouting(apiPrefix:) ile
| verilir; burada tekrar yazılmaz.
|
| ÜÇ AYRI KATMAN, ÜÇ AYRI SORU (Anayasa'nın ana güvenlik kuralı):
|
|   1. Kimsin?            → auth:sanctum
|   2. Hangi şirkettesin? → company.context
|   3. Ne yapabilirsin?   → Policy (Customer uçları açıldığında)
|
| company.context BİLİNÇLİ olarak GLOBAL DEĞİLDİR. Dosya iki bölüme
| ayrılır:
|
|   A) TENANT DIŞI uçlar  → yalnızca auth:sanctum
|      (kullanıcı henüz şirket seçmemiş olabilir)
|
|   B) TENANT uçları      → auth:sanctum + company.context
|      (aktif şirket ve üyelik doğrulanmadan geçilmez)
|
*/

/*
|--------------------------------------------------------------------------
| A) TENANT DIŞI
|--------------------------------------------------------------------------
*/

Route::prefix('auth')->name('api.v1.auth.')->group(function (): void {
    /*
    | SELF-SERVİS KAYIT (P0-01) — HERKESE AÇIK, auth:sanctum YOK.
    |
    | login ile aynı gerekçeyle throttle'lı: kimlik doğrulaması olmadan
    | çalışan tek uçtur ve e-posta + IP anahtarlaması aynı desendir
    | (register limiter, login/password-forgot/password-reset ile aynı
    | emailThrottleKey() üzerinden çalışır).
    |
    | Bu uç YENİ bir User + YENİ bir Company + Owner üyeliği + aktif şirket
    | yaratır — TEK istekte, TEK transaction'da (RegistrationService).
    | login rotasından ÖNCE tanımlanması yalnızca okunabilirlik içindir,
    | route çözümlemesini etkilemez (ikisi de sabit segment, çakışma yok).
    */
    Route::post('register', [AuthController::class, 'register'])
        ->middleware('throttle:register')
        ->name('register');

    // Kimlik doğrulamadan ÖNCEKİ tek uç. throttle, brute-force denemelerini
    // e-posta + IP bazında sınırlar (Laravel yerleşik; yeni bağımlılık yok).
    Route::post('login', [AuthController::class, 'login'])
        ->middleware('throttle:login')
        ->name('login');

    Route::post('logout', [AuthController::class, 'logout'])
        ->middleware('auth:sanctum')
        ->name('logout');

    /*
    | PAROLA SIFIRLAMA — ikisi de HERKESE AÇIK.
    |
    | Parolasını unutmuş kullanıcı tanım gereği giriş yapamaz;
    | auth:sanctum eklemek akışı imkânsız kılardı. Kimlik, sıfırlama
    | token'ıyla kanıtlanır ve token GÖVDEDE taşınır (URL'ler loglara,
    | proxy'lere ve tarayıcı geçmişine düşer).
    |
    | Her ikisi de rate limit'lidir: forgot bir mail gönderim yüzeyi,
    | reset ise token tahmin etme yüzeyidir.
    */
    Route::post('password/forgot', [PasswordResetController::class, 'sendResetLink'])
        ->middleware('throttle:password-forgot')
        ->name('password.forgot');

    Route::post('password/reset', [PasswordResetController::class, 'reset'])
        ->middleware('throttle:password-reset')
        ->name('password.reset');
});

/*
| E-POSTA DOĞRULAMA BAĞLANTISI — kimlik doğrulaması YOK, imza VAR.
|
| Bağlantı mail istemcisinden tıklanır; orada Bearer token yoktur.
| auth:sanctum eklenirse akış mail'den hiç çalışmaz. Kanıt imzadan gelir:
| Laravel'in temporarySignedRoute'u (süreli) + sha1(email) eşleşmesi.
|
| Route adı 'verification.verify' OLMAK ZORUNDA: Laravel'in yerleşik
| VerifyEmail bildirimi bağlantıyı tam olarak bu isimden üretir. Ad
| değişirse doğrulama mailleri sessizce kırılır — bu yüzden route
| bilinçli olarak api.v1.* ad ön ekli grubun DIŞINDADIR.
*/
Route::get('auth/email/verify/{id}/{hash}', [EmailVerificationController::class, 'verify'])
    ->middleware(['signed', 'throttle:email-verification'])
    ->name('verification.verify');

Route::middleware('auth:sanctum')->name('api.v1.')->group(function (): void {
    Route::get('me', [AuthController::class, 'me'])
        ->name('me');

    /*
    | KENDİ HESABI — tenant DIŞI.
    |
    | company.context YOK ve olmamalı: kullanıcının kendi profilini ve
    | parolasını yönetmesi hiçbir şirkete üye olmasını gerektirmez.
    | Davetle gelmiş, henüz hiçbir şirket seçmemiş bir kullanıcı da
    | hesabını yönetebilmeli.
    |
    | Hiçbir uçta {user} parametresi YOKTUR — kimlik daima oturumdan.
    */
    Route::post('auth/email/verification-notification', [EmailVerificationController::class, 'send'])
        ->middleware('throttle:verification-notification')
        ->name('auth.email.verification-notification');

    Route::get('profile', [ProfileController::class, 'show'])
        ->name('profile.show');

    Route::put('profile', [ProfileController::class, 'update'])
        ->name('profile.update');

    // PUT: parola tamamen değiştirilir, kısmen güncellenmez.
    Route::put('profile/password', [ProfileController::class, 'updatePassword'])
        ->middleware('throttle:password-change')
        ->name('profile.password.update');

    /*
    | OTURUM YÖNETİMİ (Faz 9).
    |
    | SIRALAMA KRİTİK: 'others' rotası {session} rotasından ÖNCE
    | tanımlanmalı, aksi halde Laravel 'others' kelimesini bir token
    | id'si sanardı. whereNumber() ikinci ve yapısal savunmadır — sıra
    | bir gün bozulsa bile 'others' asla {session} ile eşleşemez.
    |
    | 'Hepsini kapat' ucu bilinçli olarak YOK (§10): aynı sonuç
    | 'diğerlerini kapat' + logout ile zaten elde ediliyor.
    */
    Route::get('profile/sessions', [SessionController::class, 'index'])
        ->name('profile.sessions.index');

    Route::delete('profile/sessions/others', [SessionController::class, 'destroyOthers'])
        ->name('profile.sessions.destroy-others');

    Route::delete('profile/sessions/{session}', [SessionController::class, 'destroy'])
        ->whereNumber('session')
        ->name('profile.sessions.destroy');

    /*
    | Kullanıcının KENDİ güvenlik olayları.
    |
    | GET /audit-logs ile karıştırılmamalı: orası owner'ın ŞİRKET
    | kayıtlarıdır ve company.context ister. Burası kişinin kendi
    | hesabıdır; rolden ve şirketten bağımsızdır.
    */
    Route::get('profile/security-events', [SecurityEventController::class, 'index'])
        ->name('profile.security-events.index');

    /*
    | GELEN DAVETLER — kişinin KENDİSİNE gönderilenler (uygulama içi).
    |
    | TENANT DIŞI ve company.context YOK. Aktif şirketi olmayan — hatta
    | hiçbir şirkete üye olmayan — kullanıcı da kendi davetlerini görmeli
    | ve kabul edebilmelidir; bu ekranın varlık sebebi tam olarak budur
    | (bkz. InvitationController::incoming).
    |
    | SIRALAMA: 'incoming' rotası {invitation} rotasından ÖNCE gelmeli,
    | aksi hâlde /invitations/incoming isteği id'si "incoming" olan bir
    | davet araması olarak yorumlanırdı (routes/tasks/today ile aynı
    | desen). whereNumber() ikinci ve yapısal savunmadır: sıra bir gün
    | bozulsa bile 'incoming' asla bir id olarak çözülemez.
    |
    | Bu iki uç, AYNI dosyadaki owner uçlarıyla (aşağıda, tenant
    | grubunda) karıştırılmamalıdır: orası "şirketime kimi davet ettim",
    | burası "beni nereye davet ettiler". İki farklı yetki sorusu, iki
    | farklı uç.
    */
    Route::get('invitations/incoming', [InvitationController::class, 'incoming'])
        ->name('invitations.incoming');

    Route::post('invitations/{invitation}/accept', [InvitationController::class, 'acceptForUser'])
        ->whereNumber('invitation')
        ->name('invitations.accept-for-user');

    // company.context YOK: kullanıcı şirket seçmeden önce de listeyi
    // görebilmeli ve seçim yapabilmelidir.
    Route::get('companies', [CompanyController::class, 'index'])
        ->name('companies.index');

    Route::post('companies/{company}/select', [CompanyController::class, 'select'])
        ->name('companies.select');

    /*
    | ŞİRKETİN MALİ KİMLİĞİ (Faz 7 / Adım 2).
    |
    | company.context YOK ve olmamalı — bu grup zaten tenant dışıdır ve
    | kullanıcı henüz şirket seçmemişken de kendi şirketinin mali
    | kimliğini düzenleyebilmelidir. Yetki sorusu aktif şirkete değil,
    | route'tan çözülen ŞİRKETE sorulur (CompanyPolicy::updateBilling).
    |
    | PATCH: gövde kaydın tamamını değil, değiştirilecek alanları
    | tanımlar. PUT olsaydı, yalnızca vergi dairesini düzelten bir istek
    | göndermediği vergi numarasını silerdi.
    |
    | 'select' rotasıyla çakışma yok: farklı metod, farklı son ek.
    */
    Route::patch('companies/{company}/billing', [CompanyController::class, 'updateBilling'])
        ->name('companies.billing.update');
});

/*
| DAVET KABULÜ — tenant DIŞI ve kimlik doğrulaması ZORUNLU DEĞİL.
|
| Daveti kabul eden kişi çoğu zaman hiçbir şirketin üyesi değildir;
| sıklıkla hiç hesabı da yoktur. auth:sanctum ya da company.context
| eklenirse davet sistemi hiç çalışmaz. Bu ucun anahtarı token'dır ve
| doğrulaması InvitationService'te yapılır.
|
| Token GÖVDEDE taşınır, URL'de değil: URL'ler erişim loglarına,
| proxy'lere, Referer başlığına ve tarayıcı geçmişine düşer.
|
| throttle: bu uç kimlik doğrulaması olmadan çalıştığı için token deneme
| saldırılarına açık tek yüzeydir. Token 256 bit olduğundan kaba kuvvet
| pratikte imkânsız; sınır yine de ucuz bir sigorta.
*/
Route::post('invitations/accept', [InvitationController::class, 'accept'])
    ->middleware('throttle:invitation-accept')
    ->name('api.v1.invitations.accept');

/*
|--------------------------------------------------------------------------
| B) TENANT UÇLARI
|--------------------------------------------------------------------------
|
| Zincir: auth:sanctum → company.context → SubstituteBindings → controller
|
| Sıralama tesadüf değildir. {customer} binding sorgusu CompanyScope'un
| altından geçer; scope ise aktif company context'e ihtiyaç duyar. Bu
| yüzden company.context, SubstituteBindings'ten ÖNCE koşmak ZORUNDADIR
| ve bu bootstrap/app.php'deki middleware priority kaydıyla garanti
| edilmiştir. Sıra bozulursa her {customer} isteği 403 döner.
|
*/
Route::middleware(['auth:sanctum', 'company.context'])->name('api.v1.')->group(function (): void {
    Route::get('assistant/briefing', [DailyAssistantController::class, 'briefing'])
        ->name('assistant.briefing');
    Route::post('assistant/question', [DailyAssistantController::class, 'question'])
        ->middleware('throttle:10,1')
        ->name('assistant.question');
    Route::post('assistant/customers', [CustomerController::class, 'storeFromAssistant'])
        ->name('assistant.customers.store');
    Route::post('assistant/payments', [PaymentController::class, 'storeFromAssistant'])
        ->name('assistant.payments.store');
    Route::post('assistant/tasks', [TaskController::class, 'storeFromAssistant'])
        ->name('assistant.tasks.store');
    Route::post('assistant/speech', [DailyAssistantController::class, 'speech'])
        ->middleware('throttle:6,1,assistant-speech')
        ->name('assistant.speech');

    Route::get('customers', [CustomerController::class, 'index'])
        ->name('customers.index');

    Route::post('customers', [CustomerController::class, 'store'])
        ->name('customers.store');

    Route::get('customers/{customer}', [CustomerController::class, 'show'])
        ->name('customers.show');

    Route::put('customers/{customer}', [CustomerController::class, 'update'])
        ->name('customers.update');

    Route::delete('customers/{customer}', [CustomerController::class, 'destroy'])
        ->name('customers.destroy');

    /*
    | MÜŞTERİNİN FATURA KİMLİĞİ (Faz 7 / Adım 2).
    |
    | PUT customers/{customer} ucundan AYRI ve öyle kalmalı: o uç tam
    | değiştirme semantiğindedir ve mevcut web/Flutter istemcileri ona
    | yalnızca {name, phone} gönderiyor. Fatura alanları o gövdeye
    | eklenseydi her düzenleme vergi numarasını silerdi.
    |
    | Rol değişiminin PATCH members/{user}/role olarak ayrılmasıyla aynı
    | desen, aynı gerekçe.
    */
    Route::patch('customers/{customer}/billing', [CustomerController::class, 'updateBilling'])
        ->name('customers.billing.update');

    /*
    | FİNANS KAYITLARI — gelir ve gider (Faz 7 / Adım 3).
    |
    | DELETE UCU YOK VE OLMAYACAK. Finans kaydı fiziksel olarak silinmez;
    | POST {id}/void ile iptal edilir. Silinmiş bir gelir kaydı geçmiş bir
    | dönemin toplamını sessizce değiştirirdi ve "buradaki tutar neden
    | değişti?" sorusunun cevabı yalnızca audit'te kalırdı.
    |
    | SIRALAMA: 'void' alt rotası {financeEntry} rotasından SONRA gelse de
    | çakışma yok — farklı metod ve farklı son ek. Yine de members/role
    | ile aynı okunabilirlik için alt rota en sonda tutuluyor.
    |
    | Yetki owner-only'dir (FinanceEntryPolicy); member 403, başka
    | tenant'ın kaydı 404 alır.
    */
    Route::get('finance-entries', [FinanceEntryController::class, 'index'])
        ->name('finance-entries.index');

    Route::post('finance-entries', [FinanceEntryController::class, 'store'])
        ->name('finance-entries.store');

    Route::get('finance-entries/{financeEntry}', [FinanceEntryController::class, 'show'])
        ->name('finance-entries.show');

    Route::put('finance-entries/{financeEntry}', [FinanceEntryController::class, 'update'])
        ->name('finance-entries.update');

    Route::post('finance-entries/{financeEntry}/void', [FinanceEntryController::class, 'void'])
        ->name('finance-entries.void');

    /*
    | ÖDEMELER VE TAHSİLAT DAĞITIMI (Faz 7 / Adım 4).
    |
    | Dağıtımların AYRI BİR UCU YOKTUR: ödemenin gövdesiyle birlikte
    | yazılırlar. Ayrı olsaydı "toplam dağıtım ödemeyi aşamaz" kuralı iki
    | isteğe yayılır ve arada geçersiz bir ara durum oluşurdu.
    |
    | DELETE UCU YOK — ödeme iptal edilir, dağıtımları yerinde kalır.
    |
    | Yetki owner-only (PaymentPolicy); member 403, başka tenant 404.
    */
    Route::get('payments', [PaymentController::class, 'index'])
        ->name('payments.index');

    Route::post('payments', [PaymentController::class, 'store'])
        ->name('payments.store');

    Route::get('payments/{payment}', [PaymentController::class, 'show'])
        ->name('payments.show');

    Route::put('payments/{payment}', [PaymentController::class, 'update'])
        ->name('payments.update');

    Route::post('payments/{payment}/void', [PaymentController::class, 'void'])
        ->name('payments.void');

    /*
    | GÜNÜN İŞLERİ (Task/Planning v1).
    |
    | DELETE UCU VARDIR — finans ve ödemeden farklı olarak. Finans kaydı
    | iptal edilir çünkü silinmesi geçmiş bir dönemin toplamını sessizce
    | değiştirir; yapılacak bir işin böyle bir özelliği yok.
    |
    | YETKİ ŞİRKET GENELİDİR: owner da member da görür ve yönetir.
    | Finans owner'a özeldir çünkü mali görünümdür; iş listesi operasyonel
    | çalışmadır. Başka tenant yine 404.
    |
    | SIRA ÖNEMLİ: 'tasks/today' rotası 'tasks/{task}'tan ÖNCE gelmeli.
    | Sonra gelseydi /tasks/today isteği, id'si "today" olan bir görev
    | araması olarak yorumlanırdı.
    */
    Route::get('tasks', [TaskController::class, 'index'])
        ->name('tasks.index');

    Route::get('tasks/today', [TaskController::class, 'today'])
        ->name('tasks.today');

    Route::post('tasks', [TaskController::class, 'store'])
        ->name('tasks.store');

    Route::get('tasks/{task}', [TaskController::class, 'show'])
        ->name('tasks.show');

    Route::put('tasks/{task}', [TaskController::class, 'update'])
        ->name('tasks.update');

    Route::delete('tasks/{task}', [TaskController::class, 'destroy'])
        ->name('tasks.destroy');

    /*
    | Tamamlama ve yeniden açma AYRI UÇLARDIR, PUT içinde bayrak değil:
    | `completed_at` sunucunun yazdığı bir zaman damgasıdır ve istemci bir
    | işin NE ZAMAN bitirildiğini seçemez.
    |
    | İkisi de TERMİNAL DEĞİL ama İDEMPOTENT DE DEĞİL: zaten tamamlanmış
    | bir görevi yeniden tamamlamak ilk tamamlanma anını üzerine yazardı
    | (422 + task_already_completed).
    */
    Route::post('tasks/{task}/complete', [TaskController::class, 'complete'])
        ->name('tasks.complete');

    Route::post('tasks/{task}/reopen', [TaskController::class, 'reopen'])
        ->name('tasks.reopen');

    /*
    | ÜYELİK YÖNETİMİ
    |
    | {user} binding'i BİLİNÇLİ olarak tenant'tan bağımsızdır: User modeli
    | global tenant scope'a sokulmaz, çünkü kullanıcı birden fazla şirketin
    | üyesi olabilir ve login/me gibi uçlar şirketsiz de çalışmalıdır.
    | Tenant sınırı MembershipService::findMemberOrFail'de çizilir → 404.
    |
    | Rol değişimi ayrı uçtur: PATCH, çünkü kaydın tamamı değil tek bir
    | özniteliği değişir — ve çünkü en tehlikeli işlem kazara başka bir
    | güncellemenin içine karışmamalıdır.
    */
    Route::get('members', [MemberController::class, 'index'])
        ->name('members.index');

    Route::post('members', [MemberController::class, 'store'])
        ->name('members.store');

    Route::get('members/{user}', [MemberController::class, 'show'])
        ->name('members.show');

    Route::put('members/{user}', [MemberController::class, 'update'])
        ->name('members.update');

    Route::patch('members/{user}/role', [MemberController::class, 'updateRole'])
        ->name('members.role.update');

    Route::delete('members/{user}', [MemberController::class, 'destroy'])
        ->name('members.destroy');

    /*
    | AUDIT GEÇMİŞİ — salt okunur.
    |
    | Yalnızca listeleme var: audit kaydı API'den yazılamaz, güncellenemez,
    | silinemez. Yazılabilseydi iz uydurmak mümkün olurdu.
    |
    | company.context ZORUNLU: AuditLog'un global scope'u aktif şirkete
    | filtreler ve context yoksa fail-closed patlar. Bu uç asla o
    | zincirin dışına çıkarılmamalı (§25).
    */
    Route::get('audit-logs', [AuditLogController::class, 'index'])
        ->name('audit-logs.index');

    /*
    | DAVETLER — owner yönetimi.
    |
    | Kabul ucu bilinçli olarak bu grubun DIŞINDADIR (yukarıya bakınız).
    |
    | {invitation} binding'i daveti tenant'tan bağımsız çözer; Invitation
    | global scope taşımaz çünkü kabul akışı company context olmadan
    | çalışmak zorundadır. Tenant sınırı InvitationService'te çizilir
    | ve başka şirketin daveti 404 döner.
    */
    Route::get('invitations', [InvitationController::class, 'index'])
        ->name('invitations.index');

    Route::post('invitations', [InvitationController::class, 'store'])
        ->name('invitations.store');

    Route::delete('invitations/{invitation}', [InvitationController::class, 'destroy'])
        ->name('invitations.destroy');
});
