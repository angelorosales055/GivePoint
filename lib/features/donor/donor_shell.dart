import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/center_model.dart';
import '../../providers/centers_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/saved_centers_provider.dart';
import '../../widgets/account_tab.dart';
import '../../widgets/donor_impact_card.dart';
import '../shared/conversations_screen.dart';
import 'map_screen.dart';
import 'saved_centers_screen.dart';

class DonorShell extends StatefulWidget {
  const DonorShell({super.key});

  @override
  State<DonorShell> createState() => _DonorShellState();
}

class _DonorShellState extends State<DonorShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    setState(() => _index = index);
    if (index == 1) {
      _tryLoadChats();
    } else if (index == 2) {
      final centers = context.read<CentersProvider>();
      context.read<SavedCentersProvider>().loadSavedCenters(
            lat: centers.currentLocation.latitude,
            lng: centers.currentLocation.longitude,
          );
    } else if (index == 3) {
      DonorImpactCard.notifyChanged();
    }
  }

  void _routeFromSaved(CenterModel center) {
    setState(() => _index = 0);
    context.read<CentersProvider>().startRouteTo(center);
  }

  @override
  Widget build(BuildContext context) {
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
          const DonorMapScreen(),
          const ConversationsScreen(),
          SavedCentersScreen(onRouteToCenter: _routeFromSaved),
          const AccountTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onSelectTab,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            label: 'Explore',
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
          const NavigationDestination(
            icon: Icon(Icons.favorite_border_rounded),
            label: 'Saved',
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
