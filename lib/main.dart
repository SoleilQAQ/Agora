import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/services.dart';
import 'screens/screens.dart';
import 'models/account.dart';
import 'widgets/watermelon_loader.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化版本信息
  await UpdateService.initVersionInfo();

  // 注意：不再在启动时自动清理 APK，避免清理用户刚下载但还未安装的更新包
  // APK 会在用户点击安装后自动清理，或在应用更新成功后清理旧版本

  // 初始化主题服务
  await ThemeService().init();

  // 初始化账号管理器
  await AccountManager().init();

  // 初始化小组件服务
  await WidgetService.initialize();

  // 延迟初始化通知服务（减少启动时间和内存占用）
  // 通知服务会在首次使用时自动初始化

  // 设置系统UI样式
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  // 启用边缘到边缘显示
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const AgoraApp());
}

/// 阿果拉应用主入口
class AgoraApp extends StatefulWidget {
  const AgoraApp({super.key});

  @override
  State<AgoraApp> createState() => _AgoraAppState();
}

class _AgoraAppState extends State<AgoraApp> {
  // 默认种子色 - 当系统不支持动态取色时使用
  // TODO 修改
  static const Color _defaultSeedColor = Color(0xFF1A73E8);

  final ThemeService _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    _themeService.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _themeService.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 使用 DynamicColorBuilder 支持莫奈取色
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        // 优先使用系统动态颜色，否则使用默认种子色
        final lightColorScheme =
            lightDynamic ??
            ColorScheme.fromSeed(
              seedColor: _defaultSeedColor,
              brightness: Brightness.light,
            );
        final darkColorScheme =
            darkDynamic ??
            ColorScheme.fromSeed(
              seedColor: _defaultSeedColor,
              brightness: Brightness.dark,
            );

        return MaterialApp(
          title: '阿果拉',
          debugShowCheckedModeBanner: false,
          // 本地化配置 - 支持中文
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: _buildTheme(lightColorScheme),
          darkTheme: _buildTheme(darkColorScheme),
          themeMode: _themeService.themeMode,
          home: const AppNavigator(),
        );
      },
    );
  }

  /// 构建主题（支持动态 ColorScheme）
  ThemeData _buildTheme(ColorScheme colorScheme) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      // 全局页面过渡动画 - Material You 推荐的动画
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      // 现代化卡片
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        color: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
      ),
      // FAB 样式
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      // 现代化按钮
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.5)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      // 现代化 AppBar
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurface),
      ),
      // 现代化输入框
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.error, width: 1),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
      ),
      // 现代化底部导航
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 80,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.primary,
            );
          }
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: colorScheme.onSurfaceVariant,
          );
        }),
      ),
      // 现代化底部弹窗
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        dragHandleColor: colorScheme.outline.withValues(alpha: 0.4),
        dragHandleSize: const Size(40, 4),
        showDragHandle: true,
      ),
      // 现代化对话框
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      // 现代化 Snackbar
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      // 列表项
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      ),
      // 分割线
      dividerTheme: DividerThemeData(
        color: colorScheme.outline.withValues(alpha: 0.1),
        thickness: 1,
        space: 1,
      ),
      // 扩展面板
      expansionTileTheme: ExpansionTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      // Chip 样式
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide.none,
      ),
    );
  }
}

/// 应用导航器 - 处理登录状态
class AppNavigator extends StatefulWidget {
  const AppNavigator({super.key});

  @override
  State<AppNavigator> createState() => _AppNavigatorState();
}

class _AppNavigatorState extends State<AppNavigator>
    with SingleTickerProviderStateMixin {
  // 教务系统服务实例
  late final JwxtService _jwxtService;

  // 数据管理器
  DataManager? _dataManager;

  bool _isLoggedIn = false;
  bool _isLoading = true;
  String? _loadingMessage;

  /// 当前加载阶段的进度（0.0–1.0）。由真实加载流程的阶段划分得到，
  /// 不是字节百分比；`null` 表示这一阶段拿不到总量
  /// （例如「正在检查登录状态...」），加载页会退回原有的不确定态 UI。
  double? _loadingProgress;

  String? _loginErrorMessage; // 登录失败的错误消息（传递给登录页面）

  // 静默登录失败最大次数
  static const int _maxSilentLoginFailures = 10;

  // 是否有保存的凭据（用于无感登录）
  // ignore: unused_field
  bool _hasCredentials = false;

  // 加载动画控制器
  late AnimationController _loadingAnimationController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    // const nativeBaseUrl = 'http://10.0.2.2:8000'; emu ip
    const nativeBaseUrl = 'https://agora.byteflow.asia';
    const proxyBaseUrl = 'https://agora.byteflow.asia';
    _jwxtService = JwxtService(baseUrl: kIsWeb ? proxyBaseUrl : nativeBaseUrl);

    // 初始化动画
    _loadingAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(
        parent: _loadingAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(
        parent: _loadingAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    // 设置自动重登回调
    _jwxtService.setAutoReloginCallback(_performAutoRelogin);

    _tryAutoLogin();
  }

  /// 执行无感自动重登（Cookie 失效时调用）
  Future<bool> _performAutoRelogin() async {
    try {
      // 从 AccountManager 获取当前活跃账号
      final accountManager = AccountManager();
      final activeAccount = accountManager.activeAccount;

      if (activeAccount == null) {
        debugPrint('无保存的账号，无法自动重登');
        return false;
      }

      debugPrint('正在执行无感自动重登...');
      final result = await _jwxtService.autoLogin(
        username: activeAccount.username,
        password: activeAccount.password,
      );

      if (result is LoginSuccess) {
        debugPrint('无感自动重登教务系统成功');
        // 重置失败计数
        await AuthStorage.resetSilentLoginFailCount();

        // 如果有学习通账号，同时重新登录学习通
        if (activeAccount.xuexitong != null) {
          final xxtSuccess = await XxtService().login(
            activeAccount.xuexitong!.username,
            activeAccount.xuexitong!.password,
          );
          if (xxtSuccess) {
            debugPrint('无感重登学习通成功');
          } else {
            debugPrint('无感重登学习通失败，但继续使用教务系统');
          }
        }

        return true;
      } else {
        debugPrint('无感自动重登失败');
        // 增加失败计数
        final failCount = await AuthStorage.incrementSilentLoginFailCount();
        debugPrint('静默登录失败次数: $failCount');

        // 如果失败次数达到上限，返回登录页面
        if (failCount >= _maxSilentLoginFailures) {
          debugPrint('静默登录失败次数达到上限，返回登录页面');
          if (mounted) {
            setState(() {
              _isLoggedIn = false;
              _loginErrorMessage = '登录凭证已失效，请重新登录';
            });
          }
        }
        return false;
      }
    } catch (e) {
      debugPrint('无感自动重登异常: $e');
      // 增加失败计数
      final failCount = await AuthStorage.incrementSilentLoginFailCount();
      if (failCount >= _maxSilentLoginFailures && mounted) {
        setState(() {
          _isLoggedIn = false;
          _loginErrorMessage = '登录凭证已失效，请重新登录';
        });
      }
      return false;
    }
  }

  /// 尝试自动登录
  Future<void> _tryAutoLogin() async {
    setState(() {
      _isLoading = true;
      _loadingMessage = '正在检查登录状态...';
      // 这一步有多少活是未知的（可能直接就进主页），不假造进度。
      _loadingProgress = null;
    });

    try {
      // 检查是否选择仅使用学习通功能
      final skipJwxtLogin = await AuthStorage.getSkipJwxtLogin();
      if (skipJwxtLogin) {
        // 跳过教务系统登录,直接进入应用
        // 创建一个占位的DataManager以支持MainShell的基本功能
        _initDataManager();

        if (mounted) {
          setState(() {
            _isLoggedIn = true;
            _isLoading = false;
          });
        }
        return;
      }

      // 从 AccountManager 获取当前活跃账号
      final accountManager = AccountManager();
      final activeAccount = accountManager.activeAccount;

      if (activeAccount != null) {
        // 有活跃账号，直接进入主页（无感登录）
        // 有保存的凭据，直接进入主页（无感登录）
        // Cookie 失效时会通过 _performAutoRelogin 在后台自动处理
        _hasCredentials = true;
        _initDataManager();

        // 启用延迟刷新模式，先加载缓存数据，10秒后再从网络刷新
        _dataManager?.initialize(delayedRefresh: true);

        if (mounted) {
          setState(() {
            _isLoggedIn = true;
            _isLoading = false;
          });
        }

        // 在后台静默执行登录以获取/刷新 Cookie
        _performSilentLogin(
          activeAccount.username,
          activeAccount.password,
          activeAccount.xuexitong,
        );
        return;
      }
    } catch (e) {
      debugPrint('检查账号失败: $e');
    }

    // 没有活跃账号，显示登录页面
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 后台静默登录（不影响前端显示）
  Future<void> _performSilentLogin(
    String username,
    String password,
    XuexitongAccount? xuexitong,
  ) async {
    try {
      debugPrint('正在后台静默登录教务系统...');
      final result = await _jwxtService.autoLogin(
        username: username,
        password: password,
      );

      if (result is LoginSuccess) {
        debugPrint('后台静默登录教务系统成功');
        await AuthStorage.resetSilentLoginFailCount();

        // 如果有学习通账号，同时登录学习通
        if (xuexitong != null) {
          debugPrint('正在后台静默登录学习通...');
          final xxtSuccess = await XxtService().login(
            xuexitong.username,
            xuexitong.password,
          );
          if (xxtSuccess) {
            debugPrint('后台静默登录学习通成功');
          } else {
            debugPrint('后台静默登录学习通失败');
          }
        }
      } else {
        debugPrint('后台静默登录教务系统失败');
        final failCount = await AuthStorage.incrementSilentLoginFailCount();
        debugPrint('静默登录失败次数: $failCount');

        // 达到失败上限，返回登录页面
        if (failCount >= _maxSilentLoginFailures && mounted) {
          setState(() {
            _isLoggedIn = false;
            _loginErrorMessage = '登录凭证已失效，请重新登录';
          });
        }
      }
    } catch (e) {
      debugPrint('后台静默登录异常: $e');
      final failCount = await AuthStorage.incrementSilentLoginFailCount();
      if (failCount >= _maxSilentLoginFailures && mounted) {
        setState(() {
          _isLoggedIn = false;
          _loginErrorMessage = '登录凭证已失效，请重新登录';
        });
      }
    }
  }

  /// 初始化数据管理器
  void _initDataManager() {
    _dataManager?.dispose();
    _dataManager = DataManager(jwxtService: _jwxtService);
  }

  @override
  void dispose() {
    _loadingAnimationController.dispose();
    _dataManager?.dispose();
    _jwxtService.setAutoReloginCallback(null); // 清除回调
    _jwxtService.dispose();
    super.dispose();
  }

  void _onLoginSuccess() {
    _initDataManager();
    // 重置失败计数和错误消息
    AuthStorage.resetSilentLoginFailCount();
    setState(() {
      _isLoggedIn = true;
      _loginErrorMessage = null;
    });
  }

  /// 切换账号（使用存储的账号密码自动登录）
  Future<void> _onSwitchAccount() async {
    // 显示加载状态
    setState(() {
      _isLoading = true;
      _loadingMessage = '正在切换账号...';
      _loadingProgress = 0.12;
    });

    // 1. 完全清除所有服务状态
    await _jwxtService.logout();
    XxtService().clearSession();

    // 2. 清除数据管理器
    _dataManager?.dispose();
    _dataManager = null;

    // 3. 清除所有数据缓存
    await AuthStorage.clearAllDataCache();

    // 4. 获取当前活跃账号
    final accountManager = AccountManager();
    final activeAccount = accountManager.activeAccount;

    if (activeAccount == null) {
      // 没有活跃账号，跳转到登录页面
      await AuthStorage.setSkipJwxtLogin(false);
      setState(() {
        _isLoading = false;
        _isLoggedIn = false;
        _loginErrorMessage = null;
      });
      return;
    }

    // 5. 判断是否为纯学习通账号（教务系统账号密码为空）
    final isXuexitongOnly = activeAccount.username.isEmpty || activeAccount.password.isEmpty;

    if (isXuexitongOnly) {
      // 纯学习通账号模式
      debugPrint('账号切换：检测到纯学习通账号');
      await AuthStorage.setSkipJwxtLogin(true);

      // 登录学习通
      if (activeAccount.xuexitong != null) {
        setState(() {
          _loadingMessage = '正在登录学习通...';
          // 纯学习通账号：只有「登录学习通」这一大步
          _loadingProgress = 0.55;
        });

        final xxtSuccess = await XxtService().login(
          activeAccount.xuexitong!.username,
          activeAccount.xuexitong!.password,
        );

        if (xxtSuccess) {
          debugPrint('账号切换：学习通登录成功');
        } else {
          debugPrint('账号切换：学习通登录失败');
          if (mounted) {
            setState(() {
              _isLoading = false;
              _isLoggedIn = false;
              _loginErrorMessage = '学习通登录失败，请检查账号密码';
            });
          }
          return;
        }
      }

      // 初始化数据管理器（学习通模式）
      _initDataManager();

      if (mounted) {
        setState(() {
          _isLoggedIn = true;
          _isLoading = false;
          _loginErrorMessage = null;
        });
      }
      return;
    }

    // 6. 教务系统账号模式
    await AuthStorage.setSkipJwxtLogin(false);

    // 保存新账号的凭据到 AuthStorage（用于自动登录）
    await AuthStorage.saveCredentials(
      username: activeAccount.username,
      password: activeAccount.password,
    );

    try {
      // 7. 使用新账号登录教务系统
      setState(() {
        _loadingMessage = '正在登录教务系统...';
        _loadingProgress = 0.45;
      });

      final result = await _jwxtService.autoLogin(
        username: activeAccount.username,
        password: activeAccount.password,
      );

      if (result is! LoginSuccess) {
        debugPrint('账号切换：教务系统登录失败');
        if (mounted) {
          setState(() {
            _isLoading = false;
            _isLoggedIn = false;
            _loginErrorMessage = '账号切换：教务系统登录失败';
          });
        }
        return;
      }

      debugPrint('账号切换：教务系统登录成功');
      await AuthStorage.resetSilentLoginFailCount();

      // 8. 更新账号管理器中的显示名称（如果获取到了用户名）
      if (_jwxtService.currentUser?.name != null) {
        await accountManager.updateDisplayName(
          activeAccount.id,
          _jwxtService.currentUser!.name,
        );
      }

      // 9. 如果有学习通账号，登录学习通
      if (activeAccount.xuexitong != null) {
        setState(() {
          _loadingMessage = '正在登录学习通...';
          _loadingProgress = 0.78;
        });

        final xxtSuccess = await XxtService().login(
          activeAccount.xuexitong!.username,
          activeAccount.xuexitong!.password,
        );

        if (xxtSuccess) {
          debugPrint('账号切换：学习通登录成功');
        } else {
          debugPrint('账号切换：学习通登录失败，但继续使用教务系统');
        }
      }

      // 10. 重新初始化数据管理器
      _initDataManager();
      await _dataManager?.initialize(delayedRefresh: false);

      if (mounted) {
        setState(() {
          _isLoggedIn = true;
          _isLoading = false;
          _loginErrorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('账号切换异常: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoggedIn = false;
          _loginErrorMessage = '登录失败: $e';
        });
      }
    }
  }

  void _onLogout() async {
    await _jwxtService.logout();
    await AuthStorage.clearCredentials();
    await AuthStorage.clearAllDataCache(); // 清除所有数据缓存
    await AuthStorage.resetSilentLoginFailCount(); // 重置失败计数
    await AuthStorage.setSkipJwxtLogin(false); // 清除跳过登录标志
    XxtService().clearSession(); // 清除学习通登录状态
    _dataManager?.dispose();
    _dataManager = null;
    setState(() {
      _isLoggedIn = false;
      _loginErrorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // 显示加载中
    if (_isLoading) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colorScheme.primary.withValues(alpha: 0.1),
                colorScheme.surface,
                colorScheme.secondary.withValues(alpha: 0.05),
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '阿果拉',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '校园服务聚合平台',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 48),
                  if (_loadingProgress == null) ...[
                    // 降级路径：这一阶段的进度未知（例如「正在检查登录状态...」），
                    // 沿用原有的脉冲 Logo，不假造百分比。
                    AnimatedBuilder(
                      animation: _loadingAnimationController,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _pulseAnimation.value,
                          child: Opacity(
                            opacity: _fadeAnimation.value,
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    colorScheme.primary,
                                    colorScheme.tertiary,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(36),
                                boxShadow: [
                                  BoxShadow(
                                    color: colorScheme.primary.withValues(
                                      alpha: 0.4,
                                    ),
                                    blurRadius: 30,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.school_rounded,
                                size: 56,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 48),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        _loadingMessage ?? '加载中...',
                        key: ValueKey(_loadingMessage),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ] else
                    // 有真实阶段进度：换成「西瓜果冻」加载组件，进度推进时
                    // 会给瓜体一次形变冲击。进度只来自真实加载阶段。
                    WatermelonLoader(
                      progress: _loadingProgress!,
                      message: _loadingMessage ?? '加载中...',
                      size: 150,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 根据登录状态显示不同页面
    if (_isLoggedIn && _dataManager != null) {
      return MainShell(
        dataManager: _dataManager!,
        onLogout: _onLogout,
        onSwitchAccount: _onSwitchAccount,
      );
    } else {
      return LoginScreen(
        jwxtService: _jwxtService,
        onLoginSuccess: _onLoginSuccess,
        errorMessage: _loginErrorMessage,
      );
    }
  }
}
