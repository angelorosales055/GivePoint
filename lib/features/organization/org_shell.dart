import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/org_centers_provider.dart';
import '../../widgets/account_tab.dart';
import '../shared/conversations_screen.dart';
import 'notifications_screen.dart';
import 'org_dashboard_screen.dart';
import 'org_map_screen.dart';

class OrgShell extends StatefulWidget {
  const OrgShell({super.key, this.tileLayerOverride});

  final Widget? tileLayerOverride;

  @override
  State<OrgShell> createState() => _OrgShellState();
}

class _OrgShellState extends State<OrgShell> {
  int _index = 0;
  bool _mapMounted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationsProvider>().loadNotifications();
      _tryLoadChats(silent: true);
    });
  }

  void _tryLoadChats({bool silent = false}) {
    try {
      context.read<ChatProvider>().loadConversations(silent: silent);
    } on ProviderNotFoundException {
      // Safe no-op in standalone widget tests.
    }
  }

  void _onSelectTab(int index) {
    setState(() {
      _index = index;
      if (index == 1) _mapMounted = true;
    });
    if (index == 0) {
      context.read<OrgCentersProvider>().loadCenters();
    } else if (index == 1) {
      context.read<OrgCentersProvider>().loadMapCenters();
    } else if (index == 2) {
      _tryLoadChats();
    } else if (index == 3) {
      context.read<NotificationsProvider>().loadNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = context.watch<NotificationsProvider>().unreadCount;
    int unreadMessages = 0;
    try {
      unreadMessages = context.watch<ChatProvider>().totalUnread;
    } on ProviderNotFoundException {
      unreadMessages = 0;
    }

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          const OrgDashboardScreen(),
          if (_mapMounted)
            OrgMapScreen(tileLayerOverride: widget.tileLayerOverride)
          else
            const SizedBox.shrink(),
          const ConversationsScreen(),
          const NotificationsScreen(),
          const AccountTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onSelectTab,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Centers',
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadMessages > 0,
              label: Text('$unreadMessages'),
              child: const Icon(Icons.chat_bubble_outline_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: unreadMessages > 0,
              label: Text('$unreadMessages'),
              child: const Icon(Icons.chat_bubble_rounded),
            ),
            label: 'Messages',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
            label: 'Updates',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            label: 'Account',
          ),
        ],
      ),
    );
  }
}
