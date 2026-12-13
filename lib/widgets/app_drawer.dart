import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/widgets/ui.dart';

class AppDrawerItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const AppDrawerItem({required this.icon, required this.label, required this.onTap});
}

class AppDrawer extends StatelessWidget {
  final CustomUser? user;
  final List<AppDrawerItem> items;
  final String logoutLabel;
  final VoidCallback onLogout;

  const AppDrawer({
    super.key,
    required this.user,
    required this.items,
    required this.logoutLabel,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? firebaseUser?.email;
    final name = (user?.name?.trim().isNotEmpty ?? false) ? user!.name!.trim() : email?.split('@').first ?? 'User';
    final contact = user?.phone ?? email ?? '';

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (contact.isNotEmpty)
                          Text(
                            contact,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (user != null) ...[
                          const SizedBox(height: 6),
                          Pill(
                            label: user!.role.displayName,
                            color: AppColors.primaryDark,
                            background: AppColors.primarySoft,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            const SizedBox(height: 8),
            for (final item in items)
              _DrawerTile(
                icon: item.icon,
                label: item.label,
                onTap: () {
                  Navigator.pop(context);
                  item.onTap();
                },
              ),
            const Spacer(),
            const Divider(),
            _DrawerTile(
              icon: Icons.logout_rounded,
              label: logoutLabel,
              color: AppColors.danger,
              onTap: () {
                Navigator.pop(context);
                onLogout();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _DrawerTile({required this.icon, required this.label, required this.onTap, this.color = AppColors.ink});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        leading: Icon(icon, color: color == AppColors.ink ? AppColors.inkMuted : color),
        title: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        onTap: onTap,
      ),
    );
  }
}
