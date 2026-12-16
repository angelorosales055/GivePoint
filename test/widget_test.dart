import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/main.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/services/auth_service.dart';

class _SmokeAuthService extends AuthService {
  _SmokeAuthService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
          tokenStorage: InMemoryTokenStorage(),
        );

  @override
  Future<UserModel?> restoreSession() async => null;

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [];
}

void main() {
  testWidgets('App starts on Welcome screen when unauthenticated',
      (tester) async {
    final authProvider = AuthProvider(authService: _SmokeAuthService());
    await authProvider.initialize();

    await tester.pumpWidget(GivePointRoot(authProviderOverride: authProvider));
    await tester.pumpAndSettle();

    expect(find.text('GivePoint'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });
}
