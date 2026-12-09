import 'package:agora/services/auth_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AuthStorage 凭据读写', () {
    test('未保存时 getCredentials 返回 null', () async {
      expect(await AuthStorage.getCredentials(), isNull);
      expect(await AuthStorage.hasCredentials(), isFalse);
    });

    test('保存后可读回，并记住账号', () async {
      await AuthStorage.saveCredentials(username: 's001', password: 'p@ss');
      final c = await AuthStorage.getCredentials();
      expect(c, isNotNull);
      expect(c!.username, 's001');
      expect(c.password, 'p@ss');
      expect(await AuthStorage.getRememberedUsername(), 's001');

      // 密码不在 SharedPreferences，只在安全存储
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getKeys().map((k) => prefs.get(k).toString()).join();
      expect(raw, isNot(contains('p@ss')));
      final all = await const FlutterSecureStorage().readAll();
      expect(all.values, contains('p@ss'));
    });

    test('clearCredentials 清除密码但保留记忆的账号', () async {
      await AuthStorage.saveCredentials(username: 's001', password: 'p@ss');
      await AuthStorage.clearCredentials();
      expect(await AuthStorage.getCredentials(), isNull);
      expect(await AuthStorage.getRememberedUsername(), 's001');
    });
  });

  group('旧版明文迁移', () {
    test('旧明文密码读取时迁入安全存储并删除旧键', () async {
      SharedPreferences.setMockInitialValues({
        'auth_username': 's001',
        AuthStorage.legacyPasswordKeyForTest: 'legacy_pw',
        'auth_remember_me': true,
      });
      FlutterSecureStorage.setMockInitialValues({});

      final c = await AuthStorage.getCredentials();
      expect(c?.password, 'legacy_pw');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(AuthStorage.legacyPasswordKeyForTest), isFalse);
      final all = await const FlutterSecureStorage().readAll();
      expect(all.values, contains('legacy_pw'));

      // 再读一次仍可用（来自安全存储）
      expect((await AuthStorage.getCredentials())?.password, 'legacy_pw');
    });
  });

  group('静默登录失败计数（自动重登上限判定依赖它）', () {
    test('递增、重置', () async {
      expect(await AuthStorage.incrementSilentLoginFailCount(), 1);
      expect(await AuthStorage.incrementSilentLoginFailCount(), 2);
      await AuthStorage.resetSilentLoginFailCount();
      expect(await AuthStorage.incrementSilentLoginFailCount(), 1);
    });

    test('保存凭据会把失败计数归零', () async {
      await AuthStorage.incrementSilentLoginFailCount();
      await AuthStorage.incrementSilentLoginFailCount();
      await AuthStorage.saveCredentials(username: 's001', password: 'p');
      expect(await AuthStorage.incrementSilentLoginFailCount(), 1);
    });
  });
}
