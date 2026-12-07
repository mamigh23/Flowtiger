import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/ui.dart';
import '../dashboard/dashboard_screen.dart';
import '../invitations/incoming_invitations_screen.dart';
import '../invitations/invitations_screen.dart';
import '../team/members_screen.dart';

/// Günlük olmayan hesap ve yönetim alanları.
class ProfileMoreScreen extends StatelessWidget {
  const ProfileMoreScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          Text('Diğer', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: FtTokens.space1),
          Text(
            'Hesap ve şirket yönetimi',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: FtTokens.space4),
          FtCard(
            child: Column(
              children: <Widget>[
                _MoreLink(
                  icon: Icons.mail_outline,
                  title: 'Davetler',
                  onTap: () => _open(context, const InvitationsScreen()),
                ),
                _MoreLink(
                  icon: Icons.mark_email_read_outlined,
                  title: 'Gelen davetler',
                  onTap: () =>
                      _open(context, const IncomingInvitationsScreen()),
                ),
                _MoreLink(
                  icon: Icons.groups_outlined,
                  title: 'Ekip yönetimi',
                  onTap: () => _open(context, const MembersScreen()),
                ),
                _MoreLink(
                  icon: Icons.person_outline,
                  title: 'Hesap ve ayarlar',
                  onTap: () => _open(
                    context,
                    Scaffold(
                      appBar: AppBar(title: const Text('Hesap ve ayarlar')),
                      body: const SafeArea(child: ProfileSection()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  void _open(BuildContext context, Widget page) => unawaited(
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => page),
        ),
      );
}

class _MoreLink extends StatelessWidget {
  const _MoreLink({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
}
