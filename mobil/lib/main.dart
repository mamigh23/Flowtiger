import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/links/invitation_link_channel.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/companies/company_controller.dart';
import 'features/companies/company_select_screen.dart';
import 'features/companies/company_scope.dart';
import 'features/invitations/invitation_link_screen.dart';
import 'features/shell/app_shell.dart';
import 'widgets/ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: FlowTigerApp()));
}

class FlowTigerApp extends StatefulWidget {
  const FlowTigerApp({super.key});

  @override
  State<FlowTigerApp> createState() => _FlowTigerAppState();
}

class _FlowTigerAppState extends State<FlowTigerApp> {
  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();
  final InvitationLinkChannel _links = InvitationLinkChannel();
  StreamSubscription<Uri>? _linkSubscription;
  String? _activeToken;

  @override
  void initState() {
    super.initState();
    _linkSubscription = _links.uriStream.listen(
      _openInvitation,
      onError: (Object _) {},
    );
    _links.initialUri().then((Uri? uri) {
      if (uri != null) _openInvitation(uri);
    });
  }

  void _openInvitation(Uri uri) {
    final String? token = uri.queryParameters['token'];
    if (!mounted || token == null || token == _activeToken) return;
    final NavigatorState? navigator = _navigatorKey.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openInvitation(uri));
      return;
    }
    _activeToken = token;
    navigator
        .push<void>(
      MaterialPageRoute<void>(
        builder: (_) => InvitationLinkScreen(token: token),
      ),
    )
        .whenComplete(() {
      if (_activeToken == token) _activeToken = null;
    });
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'FlowTiger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const _AuthGate(),
    );
  }
}

/// Oturum durumuna göre başlangıç navigasyonu.
///
/// Named route yerine durum tabanlı geçiş: oturum düştüğünde (ör. 401)
/// kullanıcı hangi ekranda olursa olsun giriş ekranına döner ve arkada
/// açık kalmış korumalı bir sayfa kalmaz.
///
/// DURUM DEĞİŞİMİ TEK BAŞINA YETMEZ. `home` yeniden çizildiğinde yalnızca
/// yığının EN ALTINDAKİ rota değişir; `Navigator.push` ile açılmış bir
/// ekran (müşteri detayı, davet formu, denetim geçmişi, hesap bilgileri)
/// üstte durmaya devam eder ve kullanıcı oturumu düşmüş hâlde korumalı
/// bir sayfaya bakmayı sürdürürdü. Bu yüzden oturum düştüğünde yığın da
/// köke indirilir.
///
/// Bu, denetim ekranı `push` ile açılan ilk korumalı sayfa olduğunda
/// ortaya çıktı: daha önceki bütün 401 senaryoları sekme ekranlarındaydı
/// ve boşluk görünmüyordu.
///
/// BU BİR GÜVENLİK SINIRI DEĞİLDİR — kullanışlılık katmanıdır. Gerçek
/// yetki kararı her istekte backend'de verilir.
class _AuthGate extends ConsumerStatefulWidget {
  const _AuthGate();

  @override
  ConsumerState<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<_AuthGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(authControllerProvider.notifier).restoreSession());
    });
  }

  @override
  Widget build(BuildContext context) {
    // Close account/company routes at the same boundary that clears data.
    ref.listen<CompanyScope>(companyScopeProvider,
        (CompanyScope? previous, CompanyScope next) {
      // Kare içinde pop edilmez: bu geri çağrı bir build sırasında
      // tetiklenebilir ve Navigator o anda değiştirilemez.
      final NavigatorState navigator = Navigator.of(context);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted) {
          navigator.popUntil((Route<dynamic> route) => route.isFirst);
        }
      });
    });

    final AuthState auth = ref.watch(authControllerProvider);

    switch (auth.status) {
      case AuthStatus.loading:
        return const Scaffold(body: FtLoading());
      case AuthStatus.authenticated:
        return _CompanyGate(key: ObjectKey(auth));
      case AuthStatus.unauthenticated:
        return const LoginScreen();
    }
  }
}

/// Aktif şirket yoksa ürüne girilmez.
///
/// Bu da bir güvenlik sınırı değildir: aktif şirketi olmayan bir
/// kullanıcının istekleri zaten backend'de no_active_company ile
/// reddedilir. Buradaki amaç, kullanıcıyı boş ve bozuk görünen bir
/// panele düşürmemek.
class _CompanyGate extends ConsumerStatefulWidget {
  const _CompanyGate({super.key});

  @override
  ConsumerState<_CompanyGate> createState() => _CompanyGateState();
}

class _CompanyGateState extends ConsumerState<_CompanyGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Zaten yüklenmişse (ör. şirket değiştirme sonrası) tekrar istenmez.
      if (ref.read(companyControllerProvider).status == CompanyStatus.idle) {
        unawaited(ref.read(companyControllerProvider.notifier).load());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final CompanyState companies = ref.watch(companyControllerProvider);
    if (companies.selectingId != null) {
      return const Scaffold(body: FtLoading());
    }

    switch (companies.status) {
      case CompanyStatus.idle:
      case CompanyStatus.loading:
        return const Scaffold(body: FtLoading());

      case CompanyStatus.error:
      case CompanyStatus.ready:
        // Tek şirket varsa controller otomatik seçer ve bu ekran
        // hiç görünmez; seçim sürerken de burada kalınır.
        return companies.activeCompanyId == null
            ? const CompanySelectScreen()
            : AppShell(key: ValueKey<int>(companies.activeCompanyId!));
    }
  }
}
