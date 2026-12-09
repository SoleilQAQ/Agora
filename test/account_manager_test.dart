import 'dart:convert';

import 'package:agora/models/account.dart';
import 'package:agora/services/account_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manager = AccountManager();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await manager.init();
  });

  setUp(() async {
    await manager.clearAll();
  });

  test('添加账号后成为活跃账号并持久化', () async {
    final a = await manager.addAccount(
      username: 's001',
      password: 'p1',
      xuexitong: const XuexitongAccount(username: '138', password: 'x1'),
    );
    expect(manager.activeAccount?.id, a.id);
    expect(manager.accountCount, 1);

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getKeys().map((k) => prefs.get(k).toString()).join();
    expect(raw, contains('s001'));
    // 密码不再明文落到 SharedPreferences
    expect(raw, isNot(contains('"p1"')));
    expect(raw, isNot(contains('"x1"')));

    // 密码在安全存储里
    const secure = FlutterSecureStorage();
    final all = await secure.readAll();
    expect(all.values, contains('p1'));
    expect(all.values, contains('x1'));
  });

  test('同用户名再次添加只更新，不新增', () async {
    await manager.addAccount(username: 's001', password: 'old');
    await manager.addAccount(username: 's001', password: 'new');
    expect(manager.accountCount, 1);
    expect(manager.activeAccount?.password, 'new');
  });

  test('连续快速添加多个账号 id 不重复', () async {
    final ids = <String>{};
    for (var i = 0; i < 20; i++) {
      final acc = await manager.addAccount(username: 'user$i', password: 'p$i');
      ids.add(acc.id);
    }
    expect(ids.length, 20);
    expect(manager.accountCount, 20);
  });

  test('切换与删除活跃账号', () async {
    final a = await manager.addAccount(username: 's001', password: 'p1');
    final b = await manager.addAccount(username: 's002', password: 'p2');
    expect(manager.activeAccount?.id, b.id);

    await manager.switchAccount(a.id);
    expect(manager.activeAccount?.id, a.id);

    await manager.deleteAccount(a.id);
    expect(manager.accountCount, 1);
    expect(manager.activeAccount?.id, b.id);
  });

  test('移除学习通配置', () async {
    final a = await manager.addAccount(
      username: 's001',
      password: 'p1',
      xuexitong: const XuexitongAccount(username: '138', password: 'x1'),
    );
    await manager.updateXuexitong(a.id, null);
    expect(manager.activeAccount?.hasXuexitong, isFalse);
  });

  test('旧版明文账号加载时迁入安全存储', () async {
    final legacy = Account(
      id: 'legacy1',
      username: 's009',
      password: 'old_pw',
      xuexitong: const XuexitongAccount(username: '139', password: 'old_xx'),
      createdAt: DateTime.utc(2026, 1, 1),
      isActive: true,
    ).toJson();
    SharedPreferences.setMockInitialValues({
      'accounts_list': jsonEncode([legacy]),
      'active_account_id': 'legacy1',
    });
    FlutterSecureStorage.setMockInitialValues({});

    await manager.reloadForTest();

    // 内存中密码可用，调用方无感
    expect(manager.activeAccount?.id, 'legacy1');
    expect(manager.activeAccount?.password, 'old_pw');
    expect(manager.activeAccount?.xuexitong?.password, 'old_xx');

    // SharedPreferences 已去掉明文
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getKeys().map((k) => prefs.get(k).toString()).join();
    expect(raw, contains('s009'));
    expect(raw, isNot(contains('old_pw')));
    expect(raw, isNot(contains('old_xx')));

    // 安全存储里有
    final all = await const FlutterSecureStorage().readAll();
    expect(all.values, containsAll(['old_pw', 'old_xx']));

    // 再加载一次（模拟下次启动）仍能补回密码
    await manager.reloadForTest();
    expect(manager.activeAccount?.password, 'old_pw');
    expect(manager.activeAccount?.xuexitong?.password, 'old_xx');
  });

  test('Account JSON 往返一致', () {
    final a = Account(
      id: '1',
      username: 's001',
      password: 'p1',
      xuexitong: const XuexitongAccount(username: '138', password: 'x1'),
      createdAt: DateTime.utc(2026, 1, 1),
      isActive: true,
    );
    final b = Account.fromJson(
      jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>,
    );
    expect(b.username, 's001');
    expect(b.password, 'p1');
    expect(b.xuexitong?.password, 'x1');
    expect(b.isActive, isTrue);
  });

  test('Account.toString 不含密码', () {
    final a = Account(
      id: '1',
      username: 's001',
      password: 'SECRET_PW',
      createdAt: DateTime.utc(2026, 1, 1),
    );
    expect(a.toString(), isNot(contains('SECRET_PW')));
  });
}
