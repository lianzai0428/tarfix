
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/database/supabase_config.dart';

import 'core/providers/announcement_provider.dart';
import 'core/providers/notification_provider.dart';

import 'features/operations/providers/work_order_provider.dart';
import 'features/operations/providers/technician_provider.dart';
import 'features/operations/providers/report_lifecycle_provider.dart';

import 'features/operations/screens/admin_home_screen.dart';
import 'features/operations/screens/technician_home_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize();

  final supabase = SupabaseConfig.client;

  try {
    // Uncomment when testing with another account.

    await supabase.auth.signInWithPassword(
      email: 'admin@tarfix.example',
      password: 'Abcd1234',
    );


    //'admin@tarfix.example', //'technician2@example.com',

    final userId = supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final profile = await supabase
        .from('user_profiles')
        .select('app_role')
        .eq('user_id', userId)
        .single();

    final role = profile['app_role'] as String;

    runApp(MyApp(role: role));

  } catch (e) {
    debugPrint('Startup failed: $e');

    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Startup failed: $e'),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final isAdmin = role == 'admin';

    if (role != 'admin' && role != 'technician') {
      return const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Unsupported role'),
          ),
        ),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => WorkOrderProvider(
            isTechnician: !isAdmin,
          )..loadWorkOrders(),
        ),

        if (isAdmin)
          ChangeNotifierProvider(
            create: (_) => TechnicianProvider()
              ..loadTechnicians(),
          ),

        if (isAdmin)
          ChangeNotifierProvider(
            create: (_) => ReportLifecycleProvider()
              ..loadReports(),
          ),

        ChangeNotifierProvider(
          create: (_) => AnnouncementProvider(
            isAdmin: isAdmin,
          )..loadAnnouncements(),
        ),

        ChangeNotifierProvider(
          create: (_) => NotificationProvider()
            ..loadNotifications(),
        ),
      ],

      child: MaterialApp(
        title: 'TARFix',
        debugShowCheckedModeBanner: false,

        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF01546A),
          ),
        ),

        home: RealtimeHome(isAdmin: isAdmin),
      ),
    );
  }
}
