import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import 'admin_dashboard_screen.dart';
import 'admin_map_screen.dart';
import 'listings_management_screen.dart';
import 'registrations_list_screen.dart';
import 'users_management_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, this.tileLayerOverride});

  final Widget? tileLayerOverride;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;
  bool _mapMounted = false;

  void _selectTab(int tab) {
    setState(() {
      _index = tab;
      if (tab == 4) _mapMounted = true;
    });
    final admin = context.read<AdminProvider>();
    switch (tab) {
      case 0:
        admin.loadOverview();
      case 1:
        admin.loadRegistrations();
      case 2:
        admin.loadListings();
      case 3:
        admin.loadUsers();
      case 4:
        admin.loadListings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          AdminDashboardScreen(onNavigateTab: _selectTab),
          const RegistrationsListScreen(),
          const ListingsManagementScreen(),
          const UsersManagementScreen(),
          if (_mapMounted)
            AdminMapScreen(tileLayerOverride: widget.tileLayerOverride)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.verified_outlined),
            label: 'Reviews',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_rounded),
            label: 'Listings',
          ),
          NavigationDestination(
            icon: Icon(Icons.group_outlined),
            label: 'Users',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
        ],
      ),
    );
  }
}
