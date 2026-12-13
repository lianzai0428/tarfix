import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_provider.dart';
import '../auth/screens/login_screen.dart';
import '../database/supabase_config.dart';
import '../providers/announcement_provider.dart';
import '../providers/notification_provider.dart';

import '../../features/reporting/screens/reporter_home_screen.dart';

import '../../features/operations/providers/work_order_provider.dart';
import '../../features/operations/providers/report_lifecycle_provider.dart';
import '../../features/operations/providers/technician_provider.dart';

import '../../features/operations/screens/admin_home_screen.dart';
import '../../features/operations/screens/technician_home_screen.dart';

class AuthGate extends StatelessWidget { //M1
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
          onSignOut: () =>
              context.read<AuthProvider>().logout(),
        );

      case 'admin':
        return const RealtimeHome(isAdmin: true); //M3, M2

      case 'technician':
        return const RealtimeHome(isAdmin: false); //M3

      default:
        return const LoginScreen();  //M1
    }
  }
}

class RealtimeHome extends StatefulWidget {
  final bool isAdmin;

  const RealtimeHome({
    super.key,
    required this.isAdmin,
  });

  @override
  State<RealtimeHome> createState() => _RealtimeHomeState();
}

class _RealtimeHomeState extends State<RealtimeHome> {
  final supabase = SupabaseConfig.client;

  late final RealtimeChannel _channel;

  @override
  void initState() {
    super.initState();

    final orders = context.read<WorkOrderProvider>();
    final announcements = context.read<AnnouncementProvider>();
    final notifications = context.read<NotificationProvider>();

    _channel = supabase.channel('tarfix-updates');

    _channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'work_orders',
      callback: (_) {
        if (mounted) orders.loadWorkOrders();
      },
    );

    _channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'announcements',
      callback: (_) {
        if (mounted) announcements.loadAnnouncements();
      },
    );

    _channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'notifications',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'user_id',
        value: supabase.auth.currentUser!.id,
      ),
      callback: (_) {
        if (mounted) notifications.loadNotifications();
      },
    );

    if (widget.isAdmin) {
      final reports = context.read<ReportLifecycleProvider>();
      final technicians = context.read<TechnicianProvider>();

      _channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'maintenance_reports',
        callback: (_) {
          if (mounted) reports.loadReports();
        },
      );

      _channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'technicians',
        callback: (_) {
          if (mounted) technicians.loadTechnicians();
        },
      );
    }

    _channel.subscribe();
  }

  @override
  void dispose() {
    supabase.removeChannel(_channel);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.isAdmin
        ? const AdminHomeScreen()
        : const TechnicianHomeScreen();
  }
}