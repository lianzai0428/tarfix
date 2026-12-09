import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/screens/reporter_home_screen.dart';
import '../auth/auth_provider.dart';
import '../auth/screens/login_screen.dart';

// Routes users based on authentication state and app_role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isInitializing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!auth.isAuthenticated) {
      return const LoginScreen();
    }

    final profile = auth.profile!;
    switch (profile.appRole) {
      case 'reporter':
        return ReporterHomeScreen(
          reporterId: profile.userId,
          onSignOut: () => context.read<AuthProvider>().logout(),
        );
      case 'admin':
        return _PlaceholderHome(role: 'Facility Admin', name: profile.fullName);
      case 'technician':
        return _PlaceholderHome(role: 'Technician', name: profile.fullName);
      default:
        return const LoginScreen();
    }
  }
}

// Temporary placeholder screen to verify role-based routing and logout.
class _PlaceholderHome extends StatelessWidget {
  final String role;
  final String name;

  const _PlaceholderHome({required this.role, required this.name});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('TARFix - $role'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: Center(
        child: Text('Welcome, $name ($role)'),
      ),
    );
  }
}