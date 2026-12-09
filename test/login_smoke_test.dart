import 'package:agora/config/api_config.dart';
import 'package:agora/screens/login_screen.dart';
import 'package:agora/services/account_manager.dart';
import 'package:agora/services/jwxt_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('无账号时登录页可正常渲染', (tester) async {
    await AccountManager().init();
    var loggedIn = false;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          jwxtService: JwxtService(baseUrl: ApiConfig.baseUrl),
          onLoginSuccess: () => loggedIn = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(TextFormField), findsWidgets);
    expect(loggedIn, isFalse);
  });
}
