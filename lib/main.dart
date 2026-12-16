import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/constants/api_config.dart';
import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'models/user.dart';
import 'providers/admin_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/centers_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/org_centers_provider.dart';
import 'providers/saved_centers_provider.dart';
import 'providers/theme_provider.dart';
import 'services/admin_service.dart';
import 'services/auth_service.dart';
import 'services/centers_service.dart';
import 'services/chat_service.dart';
import 'services/local_notification_service.dart';
import 'services/location_service.dart';
import 'services/notifications_service.dart';
import 'services/org_service.dart';
import 'services/saved_centers_service.dart';
import 'widgets/sponsor_ad_banner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final capturedInitialUri = kIsWeb ? Uri.base : null;
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  }
  runApp(GivePointRoot(initialUri: capturedInitialUri));
}

class GivePointRoot extends StatefulWidget {
  const GivePointRoot({
    super.key,
    this.initialUri,
    this.authProviderOverride,
    this.centersProviderOverride,
    this.savedCentersProviderOverride,
    this.orgCentersProviderOverride,
    this.notificationsProviderOverride,
    this.adminProviderOverride,
    this.themeProviderOverride,
    this.chatProviderOverride,
  });

  final Uri? initialUri;

  final AuthProvider? authProviderOverride;
  final CentersProvider? centersProviderOverride;
  final SavedCentersProvider? savedCentersProviderOverride;
  final OrgCentersProvider? orgCentersProviderOverride;
  final NotificationsProvider? notificationsProviderOverride;
  final AdminProvider? adminProviderOverride;
  final ThemeProvider? themeProviderOverride;
  final ChatProvider? chatProviderOverride;

  @override
  State<GivePointRoot> createState() => _GivePointRootState();
}

class _GivePointRootState extends State<GivePointRoot>
    with WidgetsBindingObserver {
  static const MethodChannel _deepLinkChannel =
      MethodChannel('com.givepoint.app/deep_links');

  late final TokenStorage _tokenStorage;
  late final ApiClient _apiClient;
  late final AuthProvider _authProvider;
  late final CentersProvider _centersProvider;
  late final SavedCentersProvider _savedCentersProvider;
  late final OrgCentersProvider _orgCentersProvider;
  late final NotificationsProvider _notificationsProvider;
  late final AdminProvider _adminProvider;
  late final ThemeProvider _themeProvider;
  late final ChatProvider _chatProvider;
  late final LocalNotificationService _localNotifications;
  late final AppRouter _appRouter;

  Timer? _notifPollTimer;
  int? _pollingForUserId;
  bool _notifSeeded = false;
  final Set<int> _seenNotificationIds = <int>{};
  bool _isPollingNotifs = false;

  @override
  void initState() {
    super.initState();
    _tokenStorage = SecureTokenStorage();
    _apiClient = ApiClient(tokenStorage: _tokenStorage);
    _themeProvider = widget.themeProviderOverride ?? ThemeProvider();
    if (widget.themeProviderOverride == null) {
      _themeProvider.initialize();
    }
    final authService = AuthService(
      apiClient: _apiClient,
      tokenStorage: _tokenStorage,
    );
    _apiClient.setTokenRefresher(authService.refreshAccessToken);
    _authProvider = widget.authProviderOverride ??
        AuthProvider(
          authService: authService,
          initialUri: widget.initialUri,
        );
    _centersProvider = widget.centersProviderOverride ??
        CentersProvider(
          centersService: CentersService(apiClient: _apiClient),
          locationService: LocationService(),
        );
    _savedCentersProvider = widget.savedCentersProviderOverride ??
        SavedCentersProvider(
          service: SavedCentersService(apiClient: _apiClient),
        );
    _orgCentersProvider = widget.orgCentersProviderOverride ??
        OrgCentersProvider(
          service: OrgService(apiClient: _apiClient),
        );
    _notificationsProvider = widget.notificationsProviderOverride ??
        NotificationsProvider(
          service: NotificationsService(apiClient: _apiClient),
        );
    _adminProvider = widget.adminProviderOverride ??
        AdminProvider(
          service: AdminService(apiClient: _apiClient),
        );
    _chatProvider = widget.chatProviderOverride ??
        ChatProvider(
          service: ChatService(apiClient: _apiClient),
        );
    _localNotifications = LocalNotificationService();

    _authProvider.addListener(_syncRoleSessionState);
    _apiClient.setUnauthorizedHandler(() {
      _authProvider.handleSessionExpired();
    });
    _appRouter = AppRouter(_authProvider);
    WidgetsBinding.instance.addObserver(this);
    if (widget.authProviderOverride == null) {
      _initAndroidDeepLinks();
      _authProvider.initialize();
    }
  }

  void _initAndroidDeepLinks() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _deepLinkChannel.setMethodCallHandler((call) async {
      if (call.method == 'onLink') {
        final raw = call.arguments as String?;
        if (raw != null && raw.isNotEmpty) {
          _handleIncomingDeepLink(raw);
        }
      }
    });
    _deepLinkChannel.invokeMethod<String>('getInitialLink').then((raw) {
      if (raw != null && raw.isNotEmpty) {
        _handleIncomingDeepLink(raw);
      }
    }).catchError((_) {});
  }

  void _handleIncomingDeepLink(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    if (AuthProvider.hasOAuthPayload(uri)) {
      _authProvider.handleGoogleOAuthUri(uri);
    } else if (uri.host == 'payment-return') {
      _authProvider.refreshProfileSilently();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.authProviderOverride == null) {
      final user = _authProvider.user;
      if (user != null) {
        _pollNotificationsAndChat(user);
      }
    }
  }

  void _syncRoleSessionState() {
    final user = _authProvider.user;
    if (user == null) {
      _stopNotificationPolling();
      SponsorAdBanner.invalidateCache();
      _localNotifications.clearAll();
      _centersProvider.reset();
      _savedCentersProvider.clear();
      _orgCentersProvider.clear();
      _notificationsProvider.clear();
      _adminProvider.clear();
      _chatProvider.clear();
      return;
    }

    // Start live local notification polling in real app runs (skip in widget test overrides)
    if (widget.authProviderOverride == null && _pollingForUserId != user.id) {
      _startNotificationPolling(user);
    }
  }

  void _startNotificationPolling(UserModel user) {
    _stopNotificationPolling();
    _pollingForUserId = user.id;
    _notifSeeded = false;
    _seenNotificationIds.clear();

    _localNotifications.requestPermission();
    _pollNotificationsAndChat(user);
    _notifPollTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _pollNotificationsAndChat(user),
    );
  }

  void _stopNotificationPolling() {
    _notifPollTimer?.cancel();
    _notifPollTimer = null;
    _pollingForUserId = null;
    _notifSeeded = false;
    _seenNotificationIds.clear();
  }

  Future<void> _pollNotificationsAndChat(UserModel user) async {
    if (_isPollingNotifs || _authProvider.user?.id != user.id) return;
    _isPollingNotifs = true;
    try {
      final loaded =
          await _notificationsProvider.loadNotifications(silent: true);
      if (user.role == UserRole.donor || user.role == UserRole.organization) {
        await _chatProvider.loadConversations(silent: true);
      }

      if (!loaded) return;

      final items = _notificationsProvider.notifications;
      if (!_notifSeeded) {
        for (final n in items) {
          _seenNotificationIds.add(n.id);
        }
        _notifSeeded = true;
        return;
      }

      final freshUnread = items
          .where((n) => !n.isRead && !_seenNotificationIds.contains(n.id))
          .toList()
        ..sort((a, b) => a.id.compareTo(b.id));

      final authToken = await _tokenStorage.readToken();
      for (final n in freshUnread) {
        _seenNotificationIds.add(n.id);
        final isChatAlert = n.conversationId != null &&
            (n.type == 'chat_message' ||
                n.type == 'donation_offer' ||
                n.type == 'donation_offer_status');
        final senderName = _extractSenderFromTitle(n.title);
        await _localNotifications.show(
          id: n.id,
          title: n.title,
          body: n.message,
          conversationId: isChatAlert ? n.conversationId : null,
          senderName: isChatAlert ? senderName : null,
          apiBaseUrl: isChatAlert ? ApiConfig.baseUrl : null,
          apiKey: isChatAlert ? ApiConfig.supabasePublishableKey : null,
          authToken: isChatAlert ? authToken : null,
        );
      }
    } catch (_) {
      // Non-blocking background poll.
    } finally {
      _isPollingNotifs = false;
    }
  }

  String _extractSenderFromTitle(String title) {
    for (final prefix in const [
      'Message from ',
      'New message from ',
      'Donation offer from ',
    ]) {
      if (title.startsWith(prefix)) {
        final name = title.substring(prefix.length).trim();
        if (name.isNotEmpty) return name;
      }
    }
    return title;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _deepLinkChannel.setMethodCallHandler(null);
    }
    _stopNotificationPolling();
    _authProvider.removeListener(_syncRoleSessionState);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: _apiClient),
        ChangeNotifierProvider<ThemeProvider>.value(value: _themeProvider),
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<CentersProvider>.value(value: _centersProvider),
        ChangeNotifierProvider<SavedCentersProvider>.value(
          value: _savedCentersProvider,
        ),
        ChangeNotifierProvider<OrgCentersProvider>.value(
          value: _orgCentersProvider,
        ),
        ChangeNotifierProvider<NotificationsProvider>.value(
          value: _notificationsProvider,
        ),
        ChangeNotifierProvider<AdminProvider>.value(value: _adminProvider),
        ChangeNotifierProvider<ChatProvider>.value(value: _chatProvider),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp.router(
            title: 'GivePoint',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const _GivePointScrollBehavior(),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeProvider.themeMode,
            routerConfig: _appRouter.router,
          );
        },
      ),
    );
  }
}

class _GivePointScrollBehavior extends MaterialScrollBehavior {
  const _GivePointScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}
