import 'package:flutter/material.dart';
import 'report_queue_screen.dart';
import 'work_order_list_screen.dart';
import 'technician_list_screen.dart';
import 'announcement_screen.dart';
import 'notification_screen.dart';
import 'admin_dashboard_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {

  int _selectedIndex = 0;

  final _titles = [
    'Dashboard',
    'Reports',
    'WorkOrders',
    'Technicians',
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
    Icons.event,
    Icons.campaign,
    Icons.notifications,
    Icons.person,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
      ),

      drawer: Drawer(
        child: ListView(
          children: [
            const DrawerHeader(
              child: Text('TARFix Admin'),
            ),

            for (int i = 0; i < _titles.length; i++)
              ListTile(
                leading: Icon(_icons[i]),
                title: Text(_titles[i]),
                selected: _selectedIndex == i,
                onTap: () {
                  setState(() {
                    _selectedIndex = i;
                  });

                  Navigator.pop(context);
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
        5 => const AnnouncementScreen(),
        6 => const NotificationScreen(),
        _ => Center(
          child: Text(_titles[_selectedIndex]),
        ),
      },
    );
  }
}