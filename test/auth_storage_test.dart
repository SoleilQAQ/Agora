import 'package:agora/services/auth_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
    });

    test('clearCredentials 清除密码但保留记忆的账号', () async {
      await AuthStorage.saveCredentials(username: 's001', password: 'p@ss');
      await AuthStorage.clearCredentials();
      expect(await AuthStorage.getCredentials(), isNull);
      expect(await AuthStorage.getRememberedUsername(), 's001');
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
