import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_provider.dart';

import '../../resources/screens/locations_screen.dart';
import '../../resources/screens/assets_list_screen.dart';
import '../../resources/screens/events_list_screen.dart';

import 'report_queue_screen.dart';
import 'work_order_list_screen.dart';
import 'technician_list_screen.dart';
import 'announcement_screen.dart';
import 'notification_screen.dart';
import 'admin_dashboard_screen.dart';

import '../../../core/providers/notification_provider.dart';
import '../../../core/auth/screens/profile_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() =>
      _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _selectedIndex = 0;

  final _titles = [
    'Dashboard',
    'Reports',
    'Work Orders',
    'Technicians',
    'Locations',
    'Assets',
    'Events',
    'Announcements',
    'Notifications',
    'Profile',
  ];

  final _icons = [
    Icons.dashboard,
    Icons.description,
    Icons.assignment,
    Icons.engineering,
    Icons.location_on,
    Icons.inventory_2,
    Icons.event,
    Icons.campaign,
    Icons.notifications,
    Icons.person,
  ];

  @override
  Widget build(BuildContext context) {
    final unreadCount = context.watch<NotificationProvider>().unreadCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () =>
                context.read<AuthProvider>().logout(),
          ),
        ],
      ),

      drawer: Drawer(
        child: ListView(
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              accountName: Text(
                context.watch<AuthProvider>().profile?.fullName
                    ?? 'Administrator',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              accountEmail: Text(
                'TARFix Administration',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Image.asset(
                    'assets/images/tarfix_logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            for (int i = 0; i < _titles.length; i++)
              ListTile(
                leading: _titles[i] == 'Notifications'
                    ? Badge.count(
                  count: unreadCount,
                  isLabelVisible: unreadCount > 0,
                  child: Icon(_icons[i]),
                )
                    : Icon(_icons[i]),
                title: Text(_titles[i]),
                selected: _selectedIndex == i,
                onTap: () {
                  Navigator.pop(context);

                  final resourceScreen = switch (i) { //M2
                    4 => const LocationsScreen(),
                    5 => const AssetsListScreen(),
                    6 => const EventsListScreen(),
                    _ => null,
                  };

                  if (resourceScreen != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => resourceScreen,
                      ),
                    );
                  } else {
                    setState(() {
                      _selectedIndex = i;
                    });
                  }
                },
              ),
          ],
        ),
      ),

      body: switch (_selectedIndex) {
        0 => const AdminDashboardScreen(),
        1 => const ReportQueueScreen(),
        2 => const WorkOrderListScreen(),
        3 => const TechnicianListScreen(),
        7 => const AnnouncementScreen(),
        8 => const NotificationScreen(),
        _ => const ProfileScreen(),
      },
    );
  }
}