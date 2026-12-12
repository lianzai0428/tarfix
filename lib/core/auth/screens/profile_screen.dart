import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth_provider.dart';

import '../../../features/reporting/screens/accessibility_settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;
    if (profile == null) {
      return const Center(
        child: Text('No profile available'),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CircleAvatar(
          radius: 40,
          child: Icon(
            profile.isAdmin
                ? Icons.admin_panel_settings
                : Icons.person,
            size: 40,
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            profile.fullName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Center(
          child: Text(
            profile.isAdmin
                ? 'Administrator'
                : profile.isTechnician
                ? 'Technician'
                : 'Reporter',
          ),
        ),
        const Divider(height: 32),
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: const Text('Email'),
          subtitle: Text(profile.email),
        ),
        if (profile.affiliation != null)
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Affiliation'),
            subtitle: Text(profile.affiliation!),
          ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.accessibility_new),
          title: const Text('Display & Accessibility'),
          subtitle: const Text(
            'Theme, contrast and text size',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                const AccessibilitySettingsScreen(),
              ),
            );
          },
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          enabled: !auth.isLoading,
          onTap: () async {
            try {
              await auth.logout();
            } catch (e) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Sign out failed: $e')),
              );
            }
          },
        ),
      ],
    );
  }
}