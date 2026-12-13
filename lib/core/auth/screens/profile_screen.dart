import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth_provider.dart';

import '../../../features/reporting/screens/accessibility_settings_screen.dart';

import '../../../features/resources/repositories/location_repository.dart';
import '../../../features/operations/repositories/technician_repository.dart';
import '../../../features/operations/models/technician.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _locationRepository = LocationRepository();
  final _technicianRepository = TechnicianRepository();

  Future<String?>? _campusFuture;
  Future<Technician?>? _technicianFuture;

  String? _profileKey;

  Future<String?> _getCampusName(String campusId) async {
    final campuses = await _locationRepository.getCampuses();

    for (final campus in campuses) {
      if (campus.id == campusId) {
        return campus.name;
      }
    }

    return null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final profile = context.watch<AuthProvider>().profile;

    final key = profile == null
        ? null
        : '${profile.userId}:${profile.campusId}:${profile.appRole}';

    if (_profileKey == key) return;

    _profileKey = key;

    _campusFuture = profile?.campusId == null
        ? null
        : _getCampusName(profile!.campusId!);

    _technicianFuture = profile?.isTechnician == true
        ? _technicianRepository.fetchTechnicianByUserId(
      profile!.userId,
    )
        : null;
  }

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
        if (!profile.isAdmin)
          FutureBuilder<String?>(
            future: _campusFuture,
            builder: (context, snapshot) {
              return ListTile(
                leading: const Icon(Icons.school_outlined),
                title: const Text('Campus'),
                subtitle: Text(
                  profile.campusId == null
                      ? 'Not affiliated'
                      : snapshot.connectionState == ConnectionState.waiting
                      ? 'Loading...'
                      : snapshot.data ?? 'Unavailable',
                ),
              );
            },
          ),
        if (profile.isTechnician)
          FutureBuilder<Technician?>(
            future: _technicianFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }
              final technician = snapshot.data;
              if (snapshot.hasError || technician == null) {
                return const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Technician information unavailable'),
                );
              }

              return Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.build_outlined),
                    title: const Text('Specialization'),
                    subtitle: Text(technician.specialization),
                  ),
                  ListTile(
                    leading: const Icon(Icons.work_outline),
                    title: const Text('Employment Type'),
                    subtitle: Text(
                      technician.employmentType.name == 'internal'
                          ? 'Internal'
                          : 'External',
                    ),
                  ),
                  if (technician.companyName != null)
                    ListTile(
                      leading: const Icon(Icons.business_outlined),
                      title: const Text('Company'),
                      subtitle: Text(technician.companyName!),
                    ),
                  ListTile(
                    leading: const Icon(Icons.phone_outlined),
                    title: const Text('Contact Information'),
                    subtitle: Text(
                      technician.contactInfo ?? 'Not provided',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: const Text('Technician Status'),
                    subtitle: Text(
                      technician.isActive ? 'Active' : 'Inactive',
                    ),
                  ),
                ],
              );
            },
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