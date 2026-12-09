/// 账号管理服务
/// 处理多账号的存储、切换和管理
///
/// 密码（教务、学习通）只存放在系统安全存储（Keychain / Keystore）中，
/// SharedPreferences 里的账号 JSON 只保留空字符串占位。
/// 加载时从安全存储补回内存；旧版明文数据会在首次加载时自动迁移。
library;

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/account.dart';

/// 账号管理服务
class AccountManager extends ChangeNotifier {
  static const String _keyAccounts = 'accounts_list';
  static const String _keyActiveAccountId = 'active_account_id';

  /// 安全存储键前缀
  static const String _securePwPrefix = 'account_pw_';
  static const String _secureXxtPwPrefix = 'account_xxt_pw_';

  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  /// 单例模式
  static final AccountManager _instance = AccountManager._internal();
  factory AccountManager() => _instance;
  AccountManager._internal();

  /// 所有账号列表
  List<Account> _accounts = [];
  List<Account> get accounts => List.unmodifiable(_accounts);

  /// 当前活跃账号
  Account? _activeAccount;
  Account? get activeAccount => _activeAccount;

  /// 是否已初始化
  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// 仅测试用：清空内存状态并重新从存储加载（单例 init 只跑一次）
  @visibleForTesting
  Future<void> reloadForTest() async {
    _accounts = [];
    _activeAccount = null;
    _initialized = false;
    await init();
  }

  /// 初始化账号管理器
  Future<void> init() async {
    if (_initialized) return;

    await _loadAccounts();
    _initialized = true;
  }

  /// 从存储加载账号列表
  Future<void> _loadAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accountsJson = prefs.getString(_keyAccounts);
      final activeId = prefs.getString(_keyActiveAccountId);

      if (kDebugMode) {
        debugPrint(
          'AccountManager: 加载账号数据（hasData=${accountsJson != null && accountsJson.isNotEmpty}, hasActiveId=${activeId != null}）',
        );
      }

      if (accountsJson != null && accountsJson.isNotEmpty) {
        final List<dynamic> jsonList = jsonDecode(accountsJson);
        final parsed = jsonList
            .map((json) => Account.fromJson(json as Map<String, dynamic>))
            .toList();

        // 从安全存储补回密码；旧版明文则保留并标记需要迁移
        var needsMigration = false;
        final restored = <Account>[];
        for (final a in parsed) {
          final securePw = await _secure.read(key: '$_securePwPrefix${a.id}');
          var account = a;
          if (securePw != null) {
            account = account.copyWith(password: securePw);
          } else if (a.password.isNotEmpty) {
            needsMigration = true;
          }

          final xxt = a.xuexitong;
          if (xxt != null) {
            final secureXxtPw =
                await _secure.read(key: '$_secureXxtPwPrefix${a.id}');
            if (secureXxtPw != null) {
              account = account.copyWith(
                xuexitong: xxt.copyWith(password: secureXxtPw),
              );
            } else if (xxt.password.isNotEmpty) {
              needsMigration = true;
            }
          }
          restored.add(account);
        }
        _accounts = restored;

        debugPrint('AccountManager: 解析了 ${_accounts.length} 个账号');
        if (kDebugMode) {
          for (final account in _accounts) {
            debugPrint(
              'AccountManager: 账号 id=${account.id}, hasXuexitong=${account.hasXuexitong}',
            );
          }
        }

        // 设置活跃账号
        if (activeId != null && _accounts.isNotEmpty) {
          final activeIndex = _accounts.indexWhere((a) => a.id == activeId);
          if (activeIndex >= 0) {
            _activeAccount = _accounts[activeIndex];
          } else {
            _activeAccount = _accounts.first;
          }
          // 更新活跃状态
          _accounts = _accounts.map((a) {
            return a.copyWith(isActive: a.id == _activeAccount!.id);
          }).toList();
          _activeAccount =
              _accounts.firstWhere((a) => a.id == _activeAccount!.id);
        } else if (_accounts.isNotEmpty) {
          _accounts[0] = _accounts[0].copyWith(isActive: true);
          _activeAccount = _accounts[0];
        }

        if (needsMigration) {
          debugPrint('AccountManager: 迁移旧版明文密码到安全存储');
          await _saveAccounts();
        }

        if (kDebugMode) {
          debugPrint('AccountManager: 活跃账号 id=${_activeAccount?.id}');
        }
      }

      debugPrint('AccountManager: 加载完成，共 ${_accounts.length} 个账号');
    } catch (e) {
      debugPrint('AccountManager: 加载账号失败: $e');
    }
  }

  /// 去掉密码后的 JSON（密码字段保留空字符串，兼容旧版解析）
  Map<String, dynamic> _strippedJson(Account a) {
    final json = a.toJson();
    json['password'] = '';
    final xxt = json['xuexitong'];
    if (xxt is Map<String, dynamic>) {
      xxt['password'] = '';
    }
    return json;
  }

  /// 保存账号列表到存储
  Future<void> _saveAccounts() async {
    try {
      // 先写安全存储，再写去密码的 JSON，避免中途失败导致密码丢失
      for (final a in _accounts) {
        await _secure.write(key: '$_securePwPrefix${a.id}', value: a.password);
        final xxt = a.xuexitong;
        if (xxt != null) {
          await _secure.write(
            key: '$_secureXxtPwPrefix${a.id}',
            value: xxt.password,
          );
        } else {
          await _secure.delete(key: '$_secureXxtPwPrefix${a.id}');
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final jsonList = _accounts.map(_strippedJson).toList();
      await prefs.setString(_keyAccounts, jsonEncode(jsonList));

      if (_activeAccount != null) {
        await prefs.setString(_keyActiveAccountId, _activeAccount!.id);
      } else {
        await prefs.remove(_keyActiveAccountId);
      }

      debugPrint('保存了 ${_accounts.length} 个账号');
    } catch (e) {
      debugPrint('保存账号失败: $e');
    }
  }

  /// 删除某账号在安全存储中的密码
  Future<void> _deleteSecrets(String accountId) async {
    try {
      await _secure.delete(key: '$_securePwPrefix$accountId');
      await _secure.delete(key: '$_secureXxtPwPrefix$accountId');
    } catch (e) {
      debugPrint('删除账号密码失败: $e');
    }
  }

  /// 生成唯一 ID
  /// 进程内单调递增计数器，保证同一时刻连续生成的 id 也不重复。
  /// 格式仍为 `<时间戳>_<后缀>`，与已存储的旧 id 兼容（id 只作不透明字符串比较）。
  static int _idCounter = 0;

  String _generateId() {
    _idCounter++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  /// 添加新账号
  Future<Account> addAccount({
    required String username,
    required String password,
    String? displayName,
    String? schoolName,
    XuexitongAccount? xuexitong,
    bool setAsActive = true,
  }) async {
    // 确保已初始化
    if (!_initialized) {
      await init();
    }

    // 检查是否已存在相同用户名的账号
    final existingIndex = _accounts.indexWhere((a) => a.username == username);

    if (existingIndex >= 0) {
      // 更新现有账号
      final existing = _accounts[existingIndex];
      final updated = existing.copyWith(
        password: password,
        displayName: displayName ?? existing.displayName,
        schoolName: schoolName ?? existing.schoolName,
        xuexitong: xuexitong,
        lastLoginAt: DateTime.now(),
        isActive: setAsActive,
      );
      _accounts[existingIndex] = updated;

      if (setAsActive) {
        await switchAccount(updated.id);
      } else {
        await _saveAccounts();
        notifyListeners();
      }

      return updated;
    }

    // 创建新账号
    final account = Account(
      id: _generateId(),
      username: username,
      password: password,
      displayName: displayName,
      schoolName: schoolName,
      xuexitong: xuexitong,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isActive: setAsActive,
    );

    // 如果设为活跃账号，先将其他账号设为非活跃
    if (setAsActive) {
      _accounts = _accounts.map((a) => a.copyWith(isActive: false)).toList();
      _activeAccount = account;
    }

    _accounts.add(account);
    await _saveAccounts();
    notifyListeners();

    return account;
  }

  /// 更新账号信息
  Future<void> updateAccount(Account account) async {
    final index = _accounts.indexWhere((a) => a.id == account.id);
    if (index < 0) return;

    _accounts[index] = account;

    if (account.isActive) {
      _activeAccount = account;
    }

    await _saveAccounts();
    notifyListeners();
  }

  /// 删除账号
  Future<void> deleteAccount(String accountId) async {
    final account = _accounts.firstWhere(
      (a) => a.id == accountId,
      orElse: () => throw Exception('账号不存在'),
    );

    _accounts.removeWhere((a) => a.id == accountId);

    // 如果删除的是活跃账号，切换到第一个账号
    if (account.isActive && _accounts.isNotEmpty) {
      _accounts[0] = _accounts[0].copyWith(isActive: true);
      _activeAccount = _accounts[0];
    } else if (_accounts.isEmpty) {
      _activeAccount = null;
    }

    await _deleteSecrets(accountId);
    await _saveAccounts();
    notifyListeners();
  }

  /// 切换账号
  Future<Account?> switchAccount(String accountId) async {
    final index = _accounts.indexWhere((a) => a.id == accountId);
    if (index < 0) return null;

    // 更新所有账号的活跃状态
    _accounts = _accounts.map((a) {
      return a.copyWith(
        isActive: a.id == accountId,
        lastLoginAt: a.id == accountId ? DateTime.now() : a.lastLoginAt,
      );
    }).toList();

    _activeAccount = _accounts[index];

    await _saveAccounts();
    notifyListeners();

    return _activeAccount;
  }

  /// 更新账号的学习通配置
  Future<void> updateXuexitong(
    String accountId,
    XuexitongAccount? xuexitong,
  ) async {
    final index = _accounts.indexWhere((a) => a.id == accountId);
    if (index < 0) return;

    _accounts[index] = _accounts[index].copyWith(
      xuexitong: xuexitong,
      clearXuexitong: xuexitong == null,
    );

    if (_activeAccount?.id == accountId) {
      _activeAccount = _accounts[index];
    }

    await _saveAccounts();
    notifyListeners();
  }

  /// 更新账号显示名称
  Future<void> updateDisplayName(String accountId, String? displayName) async {
    final index = _accounts.indexWhere((a) => a.id == accountId);
    if (index < 0) return;

    _accounts[index] = _accounts[index].copyWith(displayName: displayName);

    if (_activeAccount?.id == accountId) {
      _activeAccount = _accounts[index];
    }

    await _saveAccounts();
    notifyListeners();
  }

  /// 获取账号
  Account? getAccount(String accountId) {
    try {
      return _accounts.firstWhere((a) => a.id == accountId);
    } catch (_) {
      return null;
    }
  }

  /// 根据用户名获取账号
  Account? getAccountByUsername(String username) {
    try {
      return _accounts.firstWhere((a) => a.username == username);
    } catch (_) {
      return null;
    }
  }

  /// 是否有多个账号
  bool get hasMultipleAccounts => _accounts.length > 1;

  /// 账号数量
  int get accountCount => _accounts.length;

  /// 清除所有账号
  Future<void> clearAll() async {
    final ids = _accounts.map((a) => a.id).toList();
    _accounts.clear();
    _activeAccount = null;

    for (final id in ids) {
      await _deleteSecrets(id);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAccounts);
    await prefs.remove(_keyActiveAccountId);

    notifyListeners();
  }
}
