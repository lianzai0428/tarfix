import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/database/supabase_config.dart';
import 'core/auth/auth_provider.dart';
import 'core/navigation/auth_gate.dart';

import 'core/providers/announcement_provider.dart';
import 'core/providers/notification_provider.dart';

import 'features/reporting/providers/reporting_provider.dart';

import 'features/operations/providers/work_order_provider.dart';
import 'features/operations/providers/technician_provider.dart';
import 'features/operations/providers/report_lifecycle_provider.dart';

import 'features/reporting/widgets/reporting_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ReportingAccessibility.instance.load();
  await SupabaseConfig.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthProvider()..restoreSession(),

      child: Consumer<AuthProvider>(
        builder: (context, auth, child) {
          final profile = auth.profile;

          final app = ListenableBuilder(
            listenable: ReportingAccessibility.instance,

            builder: (context, _) {
              final prefs = ReportingAccessibility.instance;

              return MaterialApp(
                title: 'TARFix',
                debugShowCheckedModeBanner: false,

                theme: prefs.buildThemeData(),

                builder: (context, child) {
                  final media = MediaQuery.of(context);

                  return MediaQuery(
                    data: media.copyWith(
                      textScaler: TextScaler.linear(
                        prefs.textScale,
                      ),
                      highContrast: prefs.highContrast,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  );
                },

                home: const AuthGate(),
              );
            },
          );

          if (profile == null) {
            return app;
          }

          // Keep the remaining role-specific
          // MultiProvider blocks unchanged.

          if (profile.isReporter) {
            return MultiProvider(
              key: ValueKey(profile.userId),

              providers: [
                ChangeNotifierProvider(
                  create: (_) => ReportingProvider(),
                ),
              ],

              child: app,
            );
          }

          if (profile.isAdmin || profile.isTechnician) {
            return MultiProvider(
              key: ValueKey(
                '${profile.userId}:${profile.appRole}',
              ),

              providers: [
                ChangeNotifierProvider(
                  create: (_) => WorkOrderProvider(
                    isTechnician: profile.isTechnician,
                  )..loadWorkOrders(),
                ),

                if (profile.isAdmin)
                  ChangeNotifierProvider(
                    create: (_) => TechnicianProvider()
                      ..loadTechnicians(),
                  ),

                if (profile.isAdmin)
                  ChangeNotifierProvider(
                    create: (_) => ReportLifecycleProvider()
                      ..loadReports(),
                  ),

                ChangeNotifierProvider(
                  create: (_) => AnnouncementProvider(
                    isAdmin: profile.isAdmin,
                  )..loadAnnouncements(),
                ),

                ChangeNotifierProvider(
                  create: (_) => NotificationProvider()
                    ..loadNotifications(),
                ),
              ],

              child: app,
            );
          }

          return app;
        },
      ),
    );
  }
}