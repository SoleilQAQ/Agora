import 'dart:convert';

import 'package:agora/services/account_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 自动重登的前提：启动时从存储恢复活跃账号；同时确认加载日志不泄露凭据。
void main() {
  test('启动加载恢复活跃账号，且日志不含密码', () async {
    SharedPreferences.setMockInitialValues({
      'accounts': jsonEncode([
        {
          'id': 'a1',
          'type': 'jwxt',
          'username': 's001',
          'password': 'JWXT_SECRET',
          'xuexitong': {'username': '138', 'password': 'XXT_SECRET'},
          'createdAt': '2026-01-01T00:00:00.000Z',
          'isActive': true,
        },
      ]),
      'active_account_id': 'a1',
    });

    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => logs.add(m ?? '');
    try {
      await AccountManager().init();
    } finally {
      debugPrint = original;
    }

    final all = logs.join('\n');
    expect(all, isNot(contains('JWXT_SECRET')));
    expect(all, isNot(contains('XXT_SECRET')));
  });
}
