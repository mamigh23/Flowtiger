import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import '../companies/company_controller.dart';
import '../companies/company_select_screen.dart' show roleLabel;
import '../customers/customers_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../finance/finance_screen.dart';
import '../tasks/tasks_screen.dart';
import '../profile/profile_more_screen.dart';

/// Aktif şirketi olan kullanıcının kabuğu.
///
/// Üst çubuk aktif şirketi ve rolü KALICI olarak gösterir; bu bilgi
/// başka hiçbir ekranda tekrarlanmaz. Sebebi bir tasarım tercihi değil:
/// çok kiracılı bir üründe "hangi şirkette çalışıyorum" sorusunun cevabı
/// her an görünür olmalı, yoksa yanlış şirkete kayıt girilir.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final CompanyState companies = ref.watch(companyControllerProvider);
    final Company? active = companies.activeCompany;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FtTokens.space4,
        title: Text(
          active?.name ?? 'FlowTiger',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: <Widget>[
          if (active?.role != null)
            Padding(
              padding: const EdgeInsets.only(right: FtTokens.space4),
              child: Center(child: FtBadge(label: roleLabel(active!.role!))),
            ),
        ],
      ),

      // IndexedStack YERİNE switch: yalnızca açık bölüm ağaçta durur.
      // Böylece görünmeyen bir bölüm arka planda istek atmaz ve ekranda
      // olmayan bir metin testlerde/erişilebilirlik ağacında görünmez.
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (companies.selectError != null)
              Padding(
                padding: const EdgeInsets.all(FtTokens.space4),
                child: FtErrorState(message: companies.selectError!),
              ),
            Expanded(child: _section(_index)),
          ],
        ),
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int value) => setState(() => _index = value),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt),
            label: 'Görevler',
          ),
          NavigationDestination(
            icon: Icon(Icons.business_outlined),
            selectedIcon: Icon(Icons.business),
            label: 'Müşteriler',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Finans',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'Diğer',
          ),
        ],
      ),
    );
  }

  /// BEŞ SEKME — altıncısı eklenmez.
  ///
  /// Denetim geçmişi ve hesap ekranları bilinçli olarak burada değil,
  /// Profil sekmesinin içinde: NavigationBar altıncı destinasyonda
  /// etiketleri sıkıştırır, üstelik ikisi de günlük iş değil ara sıra
  /// bakılan bölümler.
  ///
  /// _ComingSoon KALDIRILDI: bütün sekmeler gerçek ekranlara bağlandı ve
  /// kullanılmayan bir yer tutucu, bir sonraki fazda "burada ne vardı?"
  /// sorusunu doğuran ölü koda dönüşürdü.
  Widget _section(int index) => switch (index) {
        1 => const TasksScreen(),
        2 => const CustomersScreen(),
        3 => const FinanceScreen(),
        4 => const ProfileMoreScreen(),
        _ => const DashboardScreen(),
      };
}
