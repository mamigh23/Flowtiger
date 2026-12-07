import { afterEach, describe, expect, it, vi } from 'vitest';
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { fixtures, jsonResponse, mockApi, renderApp } from '@/test/harness';
import { tokenStorage } from '@/lib/auth/tokenStorage';
import { FLOWTIGER_LOGO_SRC } from '@/features/brand/FlowTigerMark';

/**
 * Ürün kabuğu ve marka geçişi.
 *
 * KENAR ÇUBUĞU DARALDI ama ETİKETLER DOM'DA KALDI. İkon-only bir menü
 * görsel olarak sakin görünür, erişilebilirlik açısından ise bir
 * gerilemedir: ekran okuyucu kullanıcısı simgeyi okuyamaz. Bu yüzden her
 * bağlantı gerçek metnini taşır ve testler bunu kilitler — etiketler
 * yalnızca GÖRSEL olarak kırpılır (CSS), a11y ağacından çıkmaz.
 *
 * PERDE İÇERİĞİ KALDIRMAZ, ÜSTÜNE ÖRTÜLÜR. Bu bir yükleme ekranı değil:
 * beklenen bir şey yok, uygulama arkada zaten hazır. Aşağıdaki test
 * bunu doğrudan kilitliyor — perde açıkken bile ana içerik DOM'da.
 */
describe('AppShell', () => {
  afterEach(() => {
    vi.useRealTimers();
  });

  /*
   * Kabuk testleri ana ekranı da render ediyor; dolayısıyla ana ekranın
   * ihtiyaç duyduğu uçlar burada da tanımlı olmalı. Mock'suz bir uç 404
   * alır ve ilgili bölüm hata durumuna düşer — kabuk testi o zaman
   * ölçmek istediği şeyi değil, kurulumundaki eksiği ölçer.
   */
  const routes = {
    '/me': () => jsonResponse(200, { data: fixtures.user() }),
    '/companies': () =>
      jsonResponse(200, { data: [fixtures.company()], meta: { active_company_id: 7 } }),
    '/tasks/today': () => jsonResponse(200, fixtures.paginated([], 0)),
    '/audit-logs': () => jsonResponse(200, fixtures.paginated([], 0)),
  };

  // ------------------------------------------------------- marka geçişi

  it('uygulama açılırken marka geçişini gösterir', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    expect(await screen.findByTestId('flowtiger-splash')).toBeInTheDocument();
  });

  /**
   * REGRESYON — PERDE İÇERİĞİ ENGELLEMEZ.
   *
   * Perde arkasında uygulama gerçekten hazırlanır; kullanıcı boş bir
   * iskelete bakmaz. İçerik perde kalkınca "yüklenmez", zaten oradadır.
   */
  it('perde açıkken ana içerik zaten hazırdır', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    await screen.findByTestId('flowtiger-splash');

    expect(screen.getByRole('navigation', { name: 'Ana gezinme' })).toBeInTheDocument();

    /*
     * `findByTestId` — SENKRON DEĞİL, VE BU BİR GEVŞETME DEĞİL.
     *
     * Plan bölümü artık gerçek bir uca (`GET /tasks/today`) bağlı;
     * "hazır" olması bir ağ turunun tamamlanmasını içeriyor. Senkron
     * sorgu, isteğin daha çözülmediği anı yakalayıp `plan-loading`
     * görüyordu — yani testi kıran şey içeriğin yokluğu değil, ölçüm
     * anıydı.
     *
     * İddianın kendisi korunuyor ve GÜÇLENİYOR: içeriğin hazır olduğunu
     * göstermekle kalmıyoruz, o sırada perdenin HÂLÂ AÇIK olduğunu da
     * kanıtlıyoruz. "Perde arkasında uygulama gerçekten hazırlanır"
     * cümlesinin tam karşılığı bu.
     */
    expect(await screen.findByTestId('plan-empty')).toBeInTheDocument();
    expect(screen.getByTestId('flowtiger-splash')).toBeInTheDocument();
  });

  it('geçiş bitince perde kalkar', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    await screen.findByTestId('flowtiger-splash');

    await act(async () => {
      vi.advanceTimersByTime(3000);
    });

    await waitFor(() =>
      expect(screen.queryByTestId('flowtiger-splash')).not.toBeInTheDocument(),
    );
  });

  /**
   * Perde DEKORATİFTİR: ekran okuyucuya gösterilmez ve klavye odağını
   * çalmaz. Aksi hâlde 2 saniye boyunca kullanıcının önüne anlamsız bir
   * duvar konmuş olurdu.
   */
  it('perde ekran okuyucudan gizlidir', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    const splash = await screen.findByTestId('flowtiger-splash');

    expect(splash).toHaveAttribute('aria-hidden', 'true');
    expect(within(splash).queryByRole('button')).not.toBeInTheDocument();
    expect(within(splash).queryByRole('link')).not.toBeInTheDocument();
  });

  /** Sahte meşguliyet göstergesi YOK: beklenen bir şey yok. */
  it('perdede yükleme göstergesi bulunmaz', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    const splash = await screen.findByTestId('flowtiger-splash');

    expect(within(splash).queryByRole('status')).not.toBeInTheDocument();
    expect(within(splash).queryByRole('progressbar')).not.toBeInTheDocument();
  });

  /**
   * REGRESYON — PERDE OTURUM BAŞINA BİR KEZ.
   *
   * Kabuk oturum boyunca bir kez mount olur; alt rotalar arasında
   * gezinirken yerinde kalır. Perde her gezinmede tekrar oynasaydı marka
   * anı olmaktan çıkıp bir engele dönüşürdü — Finans'a her geçişte iki
   * saniye beklemek gibi.
   */
  it('sayfa değiştirince perde tekrar oynamaz', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    vi.stubGlobal(
      'fetch',
      mockApi({
        ...routes,
        '/finance-entries': () => jsonResponse(200, fixtures.paginated([], 0)),
      }),
    );

    renderApp('/app', { token: 'gecerli-token' });

    await screen.findByTestId('flowtiger-splash');

    await act(async () => {
      vi.advanceTimersByTime(3000);
    });

    await waitFor(() =>
      expect(screen.queryByTestId('flowtiger-splash')).not.toBeInTheDocument(),
    );

    // userEvent yerine fireEvent: sahte saat ile userEvent'in kendi
    // gecikmeleri birbirine dolanıyor ve testi zamanlamaya bağımlı
    // kılıyor. Bağlantı tıklaması için fireEvent yeterli.
    const nav = screen.getByRole('navigation', { name: 'Ana gezinme' });
    fireEvent.click(within(nav).getByRole('link', { name: 'Finans' }));

    expect(await screen.findByRole('heading', { name: 'Finans' })).toBeInTheDocument();
    expect(screen.queryByTestId('flowtiger-splash')).not.toBeInTheDocument();
  });

  /**
   * REGRESYON — YENİ OTURUMDA PERDE TEKRAR ÇALIŞIR.
   *
   * Çıkış yapınca kabuk sökülür; yeniden giriş yapınca yeniden kurulur ve
   * perde de yeniden oynar. "Bir kez" kuralı OTURUM başınadır, uygulama
   * ömrü başına değil.
   */
  it('çıkış ve yeniden girişten sonra perde tekrar çalışır', async () => {
    vi.stubGlobal(
      'fetch',
      mockApi({
        ...routes,
        '/auth/logout': () => new Response(null, { status: 204 }),
        '/auth/login': () =>
          jsonResponse(200, { data: { token: 'yeni-token', user: fixtures.user() } }),
      }),
    );

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    await screen.findByTestId('flowtiger-splash');

    await user.click(await screen.findByRole('button', { name: 'Hesap menüsü' }));
    await user.click(await screen.findByRole('menuitem', { name: 'Çıkış yap' }));

    // Giriş ekranında perde yok: kabuk söküldü.
    await screen.findByRole('button', { name: 'Giriş yap' });
    expect(screen.queryByTestId('flowtiger-splash')).not.toBeInTheDocument();

    await user.type(screen.getByLabelText('E-posta'), 'ada@flowtiger.test');
    await user.type(screen.getByLabelText('Parola'), 'gizli-parola');
    await user.click(screen.getByRole('button', { name: 'Giriş yap' }));

    expect(await screen.findByTestId('flowtiger-splash')).toBeInTheDocument();
  });

  // ------------------------------------------------------------ gezinme

  /**
   * Marka kenar çubuğunda da bulunur — perdeye özel değildir. Üç ekranda
   * (perde, kenar çubuğu, giriş) AYNI bileşen kullanılır; üç ayrı logo
   * bir gün birbirinden ayrılırdı.
   */
  it('kenar çubuğunda marka işaretini gösterir', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    await screen.findByTestId('flowtiger-splash');

    await act(async () => {
      vi.advanceTimersByTime(3000);
    });

    // Perde kalktıktan sonra ekranda TEK marka işareti kalır: kenar
    // çubuğundaki.
    await waitFor(() => expect(screen.getByTestId('flowtiger-mark')).toBeInTheDocument());
    expect(screen.getByText('FlowTiger')).toBeInTheDocument();

    // Gerçek asset, yer tutucu değil.
    expect(screen.getByTestId('flowtiger-mark')).toHaveAttribute('src', FLOWTIGER_LOGO_SRC);
    expect(screen.queryByText('FT')).not.toBeInTheDocument();
  });

  /**
   * REGRESYON — İKON TEK BAŞINA ANLAM TAŞIMAZ.
   *
   * Etiketler DOM'da kalır; dar çubukta yalnızca görsel olarak kırpılır.
   */
  it('kenar çubuğunda tüm ürün bölümlerini metinle gösterir', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });

    for (const label of [
      'Bugün',
      'Müşteriler',
      'Finans',

      'Ekip',
      'Denetim',
      'Profil',
    ]) {
      expect(within(nav).getByRole('link', { name: label })).toBeInTheDocument();
    }

    // Davetler artık Ekip ekranının bir bölümü: kenar çubuğunda ayrı
    // madde YOK (bkz. TeamHubPage).
    expect(within(nav).queryByRole('link', { name: 'Davetler' })).not.toBeInTheDocument();
  });

  it('bağlantılar doğru rotalara gider', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });

    const expected: Record<string, string> = {
      Bugün: '/app',
      Müşteriler: '/app/customers',
      Finans: '/app/finance',

      Ekip: '/app/team',
      Denetim: '/app/audit',
      Profil: '/app/profile',
    };

    for (const [label, href] of Object.entries(expected)) {
      expect(within(nav).getByRole('link', { name: label })).toHaveAttribute('href', href);
    }
  });

  it('finans bağlantısı finans ekranını açar', async () => {
    vi.stubGlobal(
      'fetch',
      mockApi({
        ...routes,
        '/finance-entries': () => jsonResponse(200, fixtures.paginated([], 0)),
      }),
    );

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });
    await user.click(within(nav).getByRole('link', { name: 'Finans' }));

    expect(await screen.findByRole('heading', { name: 'Finans' })).toBeInTheDocument();
  });

  it('ödemeler kenar çubuğunda tekrarlanmaz, eski bağlantı çalışır', async () => {
    vi.stubGlobal('fetch', mockApi({ ...routes,
      '/payments': () => jsonResponse(200, fixtures.paginated([], 0)),
    }));
    renderApp('/app/payments', { token: 'gecerli-token' });
    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });
    expect(within(nav).queryByRole('link', { name: 'Ödemeler' })).not.toBeInTheDocument();
    expect(await screen.findByRole('heading', { name: 'Ödemeler' })).toBeInTheDocument();
  });
  /**
   * REGRESYON — GEZİNME SONRASI ODAK KENAR ÇUBUĞUNDA KALMAZ.
   *
   * Tıklanan bağlantı, tıklamadan sonra tarayıcı varsayımıyla odaklı
   * KALIR. `.ft-shell__sidebar:focus-within` kuralı bu yüzden gezinmeden
   * SONRA da tetikli kalıp çubuğu genişletiyordu; genişleme içeriği
   * itmiyor, ÜSTÜNE biniyor (bkz. AppShell.tsx) — yani yeni sayfanın
   * başlığı, kullanıcı fareyi/odağı başka yere taşıyana kadar genişlemiş
   * çubuğun ALTINDA görünmez kalıyordu (gerçek tarayıcıda doğrulandı,
   * jsdom bunu ölçemez çünkü layout/örtüşme hesaplamaz — bu yüzden test
   * odağın KENDİSİNİ, görsel örtüşmeyi değil, kilitliyor).
   *
   * Odağın gezinme sonrası ana içeriğe taşınması hem `:focus-within`i
   * hemen sonlandırır (çubuk dar hâline döner) hem de SPA'lar için
   * standart pratiği karşılar: ekran okuyucu kullanıcısına yeni sayfaya
   * geçildiği bildirilir.
   */
  it('gezinme sonrası odak ana içeriğe taşınır, kenar çubuğunda kalmaz', async () => {
    vi.stubGlobal(
      'fetch',
      mockApi({
        ...routes,
        '/finance-entries': () => jsonResponse(200, fixtures.paginated([], 0)),
      }),
    );

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });
    await user.click(within(nav).getByRole('link', { name: 'Finans' }));

    await screen.findByRole('heading', { name: 'Finans' });

    expect(document.activeElement).toBe(screen.getByRole('main'));
  });

  /**
   * Rol bazlı gizleme YOKTUR: bazı uçlar owner-only ama bu karar
   * backend'e aittir (playbook §3.1). Bağlantıyı gizlemek, yetki kararını
   * istemcide yeniden uygulamak olurdu.
   */
  it('member rolünde de tüm bağlantıları gösterir', async () => {
    vi.stubGlobal(
      'fetch',
      mockApi({
        '/me': () => jsonResponse(200, { data: fixtures.user() }),
        '/companies': () =>
          jsonResponse(200, {
            data: [fixtures.company({ role: 'member' })],
            meta: { active_company_id: 7 },
          }),
        '/audit-logs': () => jsonResponse(403, { message: 'Bu işlem için yetkiniz yok.' }),
      }),
    );

    renderApp('/app', { token: 'gecerli-token' });

    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });

    expect(within(nav).getByRole('link', { name: 'Finans' })).toBeInTheDocument();
    expect(within(nav).getByRole('link', { name: 'Denetim' })).toBeInTheDocument();
  });

  // ------------------------------------------------------------ üst bar

  it('aktif şirketi ve rolü üst barda gösterir', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    expect(await screen.findByText('Kaplan Yazılım')).toBeInTheDocument();
    expect(screen.getByText('Sahip')).toBeInTheDocument();
  });

  it('hesap menüsü profil bağlantısını sunar', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    await user.click(await screen.findByRole('button', { name: 'Hesap menüsü' }));

    const menu = await screen.findByRole('menu');

    expect(within(menu).getByRole('menuitem', { name: 'Profil' })).toHaveAttribute(
      'href',
      '/app/profile',
    );
    expect(within(menu).getByText('ada@flowtiger.test')).toBeInTheDocument();
  });

  /**
   * GELEN DAVETLER — hesap menüsünden erişilir.
   *
   * Davet bir HESAP olayıdır, şirket işlemi değil; hedefi de tenant
   * ekranlarından farklı bir dünyadadır (aktif şirket istemez).
   */
  it('hesap menüsü gelen davetler bağlantısını sunar', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    await user.click(await screen.findByRole('button', { name: 'Hesap menüsü' }));

    const menu = await screen.findByRole('menu');

    expect(within(menu).getByRole('menuitem', { name: 'Gelen davetler' })).toHaveAttribute(
      'href',
      '/app/invitations/incoming',
    );
  });

  it('hesap menüsünden çıkış yapılabilir', async () => {
    vi.stubGlobal(
      'fetch',
      mockApi({
        ...routes,
        '/auth/logout': () => new Response(null, { status: 204 }),
      }),
    );

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    await user.click(await screen.findByRole('button', { name: 'Hesap menüsü' }));
    await user.click(await screen.findByRole('menuitem', { name: 'Çıkış yap' }));

    expect(await screen.findByRole('button', { name: 'Giriş yap' })).toBeInTheDocument();
    await waitFor(() => expect(tokenStorage.get()).toBeNull());
  });

  // ------------------------------------------------------------- mobil

  /**
   * Çekmecenin açık/kapalı durumu `aria-expanded` ile bildirilir; CSS
   * sınıfı yalnızca görünüm. Klavye ve ekran okuyucu kullanıcısı da
   * durumu bilmeli.
   */
  it('mobil çekmece açılıp kapanır', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    const toggle = await screen.findByRole('button', { name: 'Gezinmeyi aç/kapat' });

    expect(toggle).toHaveAttribute('aria-expanded', 'false');

    await user.click(toggle);
    expect(toggle).toHaveAttribute('aria-expanded', 'true');

    await user.click(toggle);
    expect(toggle).toHaveAttribute('aria-expanded', 'false');
  });

  it('Esc tuşu mobil çekmeceyi kapatır', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    const toggle = await screen.findByRole('button', { name: 'Gezinmeyi aç/kapat' });
    await user.click(toggle);
    expect(toggle).toHaveAttribute('aria-expanded', 'true');

    await user.keyboard('{Escape}');

    await waitFor(() => expect(toggle).toHaveAttribute('aria-expanded', 'false'));
  });

  it('aynı sayfadaki gezinme bağlantısı çekmeceyi kapatır', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    const toggle = await screen.findByRole('button', { name: 'Gezinmeyi aç/kapat' });
    await user.click(toggle);
    expect(toggle).toHaveAttribute('aria-expanded', 'true');

    const nav = screen.getByRole('navigation', { name: 'Ana gezinme' });
    await user.click(within(nav).getByRole('link', { name: 'Bugün' }));

    await waitFor(() => expect(toggle).toHaveAttribute('aria-expanded', 'false'));
  });

  /** Gezinme sonrası çekmece kapanır: içerik açıldığında menü kapanmalı. */
  it('gezinince çekmece kapanır', async () => {
    vi.stubGlobal(
      'fetch',
      mockApi({
        ...routes,
        '/customers': () => jsonResponse(200, fixtures.paginated([], 0)),
      }),
    );

    const user = userEvent.setup();
    renderApp('/app', { token: 'gecerli-token' });

    const toggle = await screen.findByRole('button', { name: 'Gezinmeyi aç/kapat' });
    await user.click(toggle);
    expect(toggle).toHaveAttribute('aria-expanded', 'true');

    const nav = screen.getByRole('navigation', { name: 'Ana gezinme' });
    await user.click(within(nav).getByRole('link', { name: 'Müşteriler' }));

    await waitFor(() => expect(toggle).toHaveAttribute('aria-expanded', 'false'));
  });

  // ---------------------------------------------------- şirket değiştirme

  const twoCompanyRoutes = {
    ...routes,
    '/companies': () =>
      jsonResponse(200, {
        data: [
          fixtures.company({ id: 7, name: 'Kaplan Yazılım', role: 'owner' }),
          fixtures.company({ id: 9, name: 'Bengal Danışmanlık', role: 'member' }),
        ],
        meta: { active_company_id: 7 },
      }),
  };

  /**
   * ÇOK ŞİRKETLİ KULLANICI İÇİN GEÇİŞ KONTROLÜ.
   *
   * Kontrol klavyeyle erişilebilir bir BAĞLANTIDIR ve seçim ekranını
   * geçiş kipinde açar. Aktif şirketi burada sessizce değiştirmez.
   */
  it('birden fazla şirket varken "Şirket değiştir" bağlantısı sunar', async () => {
    vi.stubGlobal('fetch', mockApi(twoCompanyRoutes));

    renderApp('/app', { token: 'gecerli-token' });

    const link = await screen.findByRole('link', { name: 'Şirket değiştir' });
    expect(link).toHaveAttribute('href', '/app/company-select?switch=1');
  });

  /**
   * TEK ŞİRKETLİ KULLANICIYA GEÇİŞ KONTROLÜ GÖSTERİLMEZ.
   *
   * Gidilecek başka şirket yokken kullanıcıyı bir seçim ekranına
   * göndermek, işe yaramayan bir adım olurdu.
   */
  it('tek şirket varken geçiş kontrolü göstermez', async () => {
    vi.stubGlobal('fetch', mockApi(routes));

    renderApp('/app', { token: 'gecerli-token' });

    await screen.findByText('Kaplan Yazılım');
    expect(screen.queryByRole('link', { name: 'Şirket değiştir' })).not.toBeInTheDocument();
  });

  /**
   * GEÇİŞ SONRASI ÖNCEKİ ŞİRKETİN VERİSİ EKRANDA KALMAZ.
   *
   * Bir müşteri listesi ekranındayken şirket değiştirilirse, yeni aktif
   * şirketin verisi yüklenene kadar ESKİ şirketin satırları görünmemeli.
   * `Outlet` aktif şirketle anahtarlandığı için alt ağaç sökülür ve yeni
   * şirketin isteği sıfırdan yapılır.
   */
  it('şirket değişince önceki şirketin verisi ekranda kalmaz', async () => {
    const kaplanCustomer = fixtures.customer({ id: 501, name: 'Kaplan Müşterisi' });
    const bengalCustomer = fixtures.customer({ id: 601, name: 'Bengal Müşterisi' });

    let activeCompanyId = 7;

    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL) => {
        const url = String(input);

        if (url.endsWith('/me')) {
          return jsonResponse(200, { data: fixtures.user({ active_company_id: 7 }) });
        }

        if (url.endsWith('/companies/9/select')) {
          activeCompanyId = 9;
          return jsonResponse(200, {
            data: fixtures.company({ id: 9, name: 'Bengal Danışmanlık', role: 'member' }),
          });
        }

        if (url.includes('/companies')) {
          return jsonResponse(200, {
            data: [
              fixtures.company({ id: 7, name: 'Kaplan Yazılım', role: 'owner' }),
              fixtures.company({ id: 9, name: 'Bengal Danışmanlık', role: 'member' }),
            ],
            meta: { active_company_id: activeCompanyId },
          });
        }

        // Müşteri listesi AKTİF şirkete göre farklı veri döndürür: eski
        // verinin yeni bağlamda görünüp görünmediğini ayırt edebilmek için.
        if (url.includes('/customers')) {
          return jsonResponse(
            200,
            fixtures.paginated(
              [activeCompanyId === 7 ? kaplanCustomer : bengalCustomer],
              1,
            ),
          );
        }

        return jsonResponse(404, { message: 'Taklit edilmemiş uç' });
      }),
    );

    const user = userEvent.setup();
    renderApp('/app/customers', { token: 'gecerli-token' });

    expect(await screen.findByText('Kaplan Müşterisi')).toBeInTheDocument();

    // Şirket değiştir → Bengal'i seç.
    await user.click(screen.getByRole('link', { name: 'Şirket değiştir' }));
    await screen.findByRole('heading', { name: 'Şirket değiştir' });

    const bengalCard = screen.getByText('Bengal Danışmanlık').closest('li')!;
    await user.click(within(bengalCard).getByRole('button', { name: 'Seç' }));

    // Panel açılır (şirket seçimi panele yönlendirir).
    expect(await screen.findByRole('heading', { name: 'Bugünün Odağı' })).toBeInTheDocument();

    // Müşteriler ekranına dönüldüğünde YENİ şirketin verisi gelir.
    const nav = screen.getByRole('navigation', { name: 'Ana gezinme' });
    await user.click(within(nav).getByRole('link', { name: 'Müşteriler' }));

    expect(await screen.findByText('Bengal Müşterisi')).toBeInTheDocument();
    expect(screen.queryByText('Kaplan Müşterisi')).not.toBeInTheDocument();
  });

  /**
   * ÇOK ŞİRKETLİ KENAR ÇUBUĞU GEZİNMESİ BOZULMAZ.
   *
   * Regresyon: geçiş kontrolü eklenirken bağlantıların etiketleri ve
   * hedefleri aynen korunur.
   */
  it('geçiş kontrolü varken de tüm gezinme bağlantıları durur', async () => {
    vi.stubGlobal('fetch', mockApi(twoCompanyRoutes));

    renderApp('/app', { token: 'gecerli-token' });

    const nav = await screen.findByRole('navigation', { name: 'Ana gezinme' });

    for (const label of ['Bugün', 'Müşteriler', 'Finans', 'Ekip', 'Denetim', 'Profil']) {
      expect(within(nav).getByRole('link', { name: label })).toBeInTheDocument();
    }
  });
});
