import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import '../audit/audit_labels.dart';
import '../audit/audit_screen.dart';
import '../auth/auth_controller.dart';
import '../companies/company_controller.dart';
import '../profile/password_change_screen.dart';
import '../profile/profile_edit_screen.dart';
import '../tasks/task_controller.dart';
import '../tasks/task_detail_screen.dart';
import '../tasks/task_errors.dart';
import '../tasks/task_form_screen.dart';
import '../tasks/task_focus.dart';
import '../tasks/tasks_screen.dart';
import 'dashboard_controller.dart';

/// Panel.
///
/// Her sayı gerçek bir uçtan gelir; tahmin, örnek ya da yer tutucu veri
/// gösterilmez. Bir kart 403 alırsa bu bir arıza değildir — o bölüme
/// yetkisi olmayan bir rolle bakılıyor demektir.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    // build sırasında provider değiştirmek Riverpod'da hatadır.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(dashboardControllerProvider.notifier).load());
      unawaited(
        ref.read(taskListControllerProvider.notifier).load(todayOnly: true),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AuthState auth = ref.watch(authControllerProvider);
    final CompanyState companies = ref.watch(companyControllerProvider);
    final DashboardState data = ref.watch(dashboardControllerProvider);
    final taskState = ref.watch(taskListControllerProvider);

    final Company? active = companies.activeCompany;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait<void>(<Future<void>>[
          ref.read(dashboardControllerProvider.notifier).load(),
          ref.read(taskListControllerProvider.notifier).load(todayOnly: true),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          Text(
            'Hoş geldin, ${auth.user?.name ?? ''}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: FtTokens.space1),
          if (active != null)
            Text(active.name, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: FtTokens.space4),
          _TodayTasks(
            panel: taskState,
            currentUserId: auth.user?.id ?? -1,
          ),
          const SizedBox(height: FtTokens.space4),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatPanel(label: 'Müşteri', panel: data.customerCount),
              ),
              const SizedBox(width: FtTokens.space3),
              Expanded(
                child: _StatPanel(label: 'Ekip üyesi', panel: data.memberCount),
              ),
            ],
          ),
          const SizedBox(height: FtTokens.space4),
          _RecentActivity(panel: data.recentActivity),
        ],
      ),
    );
  }
}

class _TodayTasks extends ConsumerWidget {
  const _TodayTasks({required this.panel, required this.currentUserId});

  final TaskListState panel;
  final int currentUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Task> tasks = panel.tasks;
    final Task? focusTask = nextPersonalTask(tasks, currentUserId);
    final List<Task> personalTasks = personalTodayTasks(tasks, currentUserId);
    final List<Task> otherPersonalTasks = personalTasks
        .where((Task task) => task.id != focusTask?.id)
        .take(3)
        .toList(growable: false);
    return FtCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Bugünkü planın',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => unawaited(_openAllTasks(context, ref)),
                child: const Text('Tüm görevler'),
              ),
            ],
          ),
          if (panel.status == TaskListStatus.loading) const FtLoading(),
          if (panel.status == TaskListStatus.error) ...<Widget>[
            Text(taskErrorMessage(panel.error)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => unawaited(
                  ref
                      .read(taskListControllerProvider.notifier)
                      .load(todayOnly: true),
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ),
          ],
          if (panel.status == TaskListStatus.ready &&
              tasks.isEmpty) ...<Widget>[
            const Text('Bugün için planlanmış görev yok.'),
            const SizedBox(height: FtTokens.space2),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => unawaited(_createTask(context, ref)),
                icon: const Icon(Icons.add),
                label: const Text('Görev oluştur'),
              ),
            ),
          ],
          if (panel.status == TaskListStatus.ready &&
              tasks.isNotEmpty &&
              focusTask == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: FtTokens.space2),
              child: Text('Sana atanmış veya atanmamış açık görev görünmüyor.'),
            ),
          if (panel.status == TaskListStatus.ready &&
              focusTask != null) ...<Widget>[
            Text(
              'Sıradaki işin',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: FtTokens.space1),
            Card(
              margin: EdgeInsets.zero,
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                key: const Key('today-focus-task'),
                leading: const Icon(Icons.flag_outlined),
                title: Text(
                  focusTask.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(_taskSubtitle(focusTask)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_openTask(context, ref, focusTask.id)),
              ),
            ),
          ],
          if (otherPersonalTasks.isNotEmpty) ...<Widget>[
            const SizedBox(height: FtTokens.space3),
            Text(
              'Diğer açık işlerin',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
          for (final Task task in otherPersonalTasks)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.radio_button_unchecked),
              title: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(_taskSubtitle(task)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(_openTask(context, ref, task.id)),
            ),
          if (panel.status == TaskListStatus.ready && tasks.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => unawaited(_createTask(context, ref)),
                icon: const Icon(Icons.add),
                label: const Text('Görev ekle'),
              ),
            ),
        ],
      ),
    );
  }

  String _taskSubtitle(Task task) {
    final List<String> details = <String>[
      if (task.scheduledTime != null) task.scheduledTime!,
      if (task.customer != null) task.customer!.name,
    ];
    return details.isEmpty ? 'Açık' : details.join(' · ');
  }

  Future<void> _createTask(BuildContext context, WidgetRef ref) async {
    final bool? created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const TaskFormScreen()),
    );
    if ((created ?? false) && context.mounted) {
      await ref.read(taskListControllerProvider.notifier).load(todayOnly: true);
    }
  }

  Future<void> _openAllTasks(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const TasksScreen()),
    );
    if (context.mounted) {
      await ref.read(taskListControllerProvider.notifier).load(todayOnly: true);
    }
  }

  Future<void> _openTask(BuildContext context, WidgetRef ref, int id) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => TaskDetailScreen(taskId: id)),
    );
    if ((changed ?? false) && context.mounted) {
      await ref.read(taskListControllerProvider.notifier).load(todayOnly: true);
    }
  }
}

class _StatPanel extends StatelessWidget {
  const _StatPanel({required this.label, required this.panel});

  final String label;
  final Panel<int> panel;

  @override
  Widget build(BuildContext context) {
    return FtStatCard(
      label: label,
      loading: panel.isLoading,
      value: switch (panel.status) {
        PanelStatus.loading => '',
        PanelStatus.forbidden => 'Yetkiniz yok',
        PanelStatus.failed => 'Alınamadı',
        PanelStatus.ready => '${panel.data ?? 0}',
      },
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity({required this.panel});

  final Panel<List<AuditLog>> panel;

  @override
  Widget build(BuildContext context) {
    final List<AuditLog> logs = panel.data ?? <AuditLog>[];

    return FtCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Son hareketler',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: FtTokens.space3),

          if (panel.isLoading) const FtLoading(),

          // 403 bir hata değil: kırmızı uyarı yerine sade bir durum metni.
          if (panel.isForbidden)
            Text('Yetkiniz yok', style: Theme.of(context).textTheme.bodyMedium),

          if (panel.isFailed)
            Text('Alınamadı', style: Theme.of(context).textTheme.bodyMedium),

          if (panel.status == PanelStatus.ready && logs.isEmpty)
            const Text('Henüz hareket yok.'),

          for (final AuditLog log in logs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(auditActionLabel(log.action)),
              subtitle: log.createdAt == null ? null : Text(log.createdAt!),
            ),
        ],
      ),
    );
  }
}

/// Profil sekmesi — oturum bilgisi ve çıkış.
class ProfileSection extends ConsumerWidget {
  const ProfileSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthState auth = ref.watch(authControllerProvider);
    final CompanyState companies = ref.watch(companyControllerProvider);

    return ListView(
      padding: const EdgeInsets.all(FtTokens.space4),
      children: <Widget>[
        FtCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                auth.user?.name ?? '',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: FtTokens.space1),
              Text(
                auth.user?.email ?? '',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: FtTokens.space4),

        // HESAP VE GÜVENLİK — ayrı ekranlara açılır.
        //
        // Hepsini bu sekmeye yığmak, parola alanlarını küçük ekranın
        // altına düşürürdü: kullanıcı formu görmek için kaydırmak zorunda
        // kalır ve "kaydet" düğmesi hiç görünmezdi. Ayırmanın ikinci
        // sebebi görev sınırı — parola değiştirmek, adını düzeltmekten
        // farklı bir iştir.
        //
        // GİRİŞLER ROL İLE GİZLENMEZ: bu uçların hiçbiri owner-only
        // değil, kullanıcı kendi hesabını yönetiyor.
        FtCard(
          child: Column(
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: const Text('Hesap bilgileri'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileEditScreen(),
                    ),
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: const Text('Parola değiştir'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const PasswordChangeScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: FtTokens.space4),

        // Denetim geçmişi BURADAN açılır, alt gezinme çubuğundan değil:
        // beş sekme dolu ve altıncısında etiketler sıkışırdı; üstelik
        // denetim günlük bir iş değil, ara sıra bakılan bir kayıt.
        //
        // GİRİŞ ROL İLE GİZLENMEZ. Uç owner'a özeldir ama bu karar
        // istemcide verilmez (playbook §3.1): giriş herkese görünür,
        // yetkisi olmayan kullanıcı backend'in 403'ünü ve açıklamasını
        // görür.
        FtCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Denetim Geçmişi'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const AuditScreen()),
              ),
            ),
          ),
        ),

        const SizedBox(height: FtTokens.space4),

        // Birden fazla şirket varsa değiştirme imkânı sunulur; seçim
        // yine yalnızca select ucu üzerinden yapılır.
        if (companies.companies.length > 1)
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Şirket', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: FtTokens.space2),
                for (final Company company in companies.companies)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(company.name),
                    trailing: company.id == companies.activeCompanyId
                        ? const FtBadge(label: 'Aktif')
                        : TextButton(
                            onPressed: companies.selectingId != null
                                ? null
                                : () => unawaited(
                                      ref
                                          .read(
                                            companyControllerProvider.notifier,
                                          )
                                          .select(company.id),
                                    ),
                            child: const Text('Geç'),
                          ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: FtTokens.space4),
        OutlinedButton(
          onPressed: () =>
              unawaited(ref.read(authControllerProvider.notifier).logout()),
          child: const Text('Çıkış yap'),
        ),
      ],
    );
  }
}
