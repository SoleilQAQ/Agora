/// 登录页面
/// Material You Design 风格的现代化登录界面
library;

import 'package:material_ui/material_ui.dart';

import '../models/account.dart';
import '../services/services.dart';

/// 登录页面
class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;
  final JwxtService jwxtService;
  final String? errorMessage; // 可选的错误消息（从静默登录失败传入）

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
    required this.jwxtService,
    this.errorMessage,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberPassword = true;
  bool _skipJwxtLogin = false; // 仅使用学习通功能
  String? _errorMessage;

  // 动画控制器
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _animationController.forward();
    _loadSavedCredentials();
    _loadSkipJwxtLoginFlag();
    // 显示传入的错误消息
    if (widget.errorMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _errorMessage = widget.errorMessage;
          });
        }
      });
    }
  }

  Future<void> _loadSkipJwxtLoginFlag() async {
    final skip = await AuthStorage.getSkipJwxtLogin();
    if (mounted) {
      setState(() {
        _skipJwxtLogin = skip;
      });
    }
  }

  Future<void> _loadSavedCredentials() async {
    // 从 AccountManager 获取当前活跃账号
    final accountManager = AccountManager();
    final activeAccount = accountManager.activeAccount;

    if (activeAccount != null && mounted) {
      setState(() {
        _usernameController.text = activeAccount.username;
        _passwordController.text = activeAccount.password;
        _rememberPassword = true;
      });
      return;
    }

    // 如果没有活跃账号,尝试加载记忆的账号
    final rememberedUsername = await AuthStorage.getRememberedUsername();
    if (rememberedUsername != null && mounted) {
      setState(() {
        _usernameController.text = rememberedUsername;
        _rememberPassword = false;
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    // 如果选择仅使用学习通功能,创建本地用户账号
    if (_skipJwxtLogin) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      try {
        final username = _usernameController.text.trim();
        final password = _passwordController.text;

        // 创建本地用户账号,教务系统账号密码为空,绑定学习通账号
        await AccountManager().addAccount(
          username: '', // 教务系统账号为空
          password: '', // 教务系统密码为空
          displayName: '本地用户',
          setAsActive: true,
          xuexitong: XuexitongAccount(username: username, password: password),
        );

        // 设置跳过教务系统登录标志
        await AuthStorage.setSkipJwxtLogin(true);

        if (mounted) {
          widget.onLoginSuccess();
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _errorMessage = '创建本地用户失败: $e';
          });
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await widget.jwxtService.autoLogin(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        onProgress: (message) {
          if (mounted) {
            setState(() {
              _errorMessage = message;
            });
          }
        },
      );

      if (!mounted) return;

      if (result is LoginSuccess) {
        // 如果不记住密码,只保存用户名
        if (!_rememberPassword) {
          await AuthStorage.saveRememberedUsername(
            _usernameController.text.trim(),
          );
        }

        // 添加或更新账号到账号管理器
        final username = _usernameController.text.trim();
        final password = _passwordController.text;
        final displayName = widget.jwxtService.currentUser?.name;
        await AccountManager().addAccount(
          username: username,
          password: password,
          displayName: displayName,
          setAsActive: true,
        );

        widget.onLoginSuccess();
      } else if (result is LoginFailure) {
        setState(() {
          _errorMessage = result.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = '登录失败: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary.withValues(alpha: 0.08),
              colorScheme.surface,
              colorScheme.secondary.withValues(alpha: 0.05),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Logo 和标题
                      _buildHeader(colorScheme),
                      const SizedBox(height: 32),
                      // 登录表单卡片
                      _buildLoginCard(theme, colorScheme, size),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }


  Widget _buildHeader(ColorScheme colorScheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Logo - 使用应用图标前景
        Hero(
          tag: 'app_logo',
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
             /* gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colorScheme.primaryContainer,
                  colorScheme.tertiaryContainer,
                ],
              ),*/
              color: Color.alphaBlend(colorScheme.primary.withValues(alpha: 0.18), colorScheme.surfaceContainerHigh),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.22),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/app_icon_foreground.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        // 应用名和副标题
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '阿果拉',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '校园服务聚合平台',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoginCard(ThemeData theme, ColorScheme colorScheme, Size size) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Card(
        elevation: 0,
        color: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.1)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 标题
                Text(
                  _skipJwxtLogin ? '登录学习通账号' : '登录教务系统',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _skipJwxtLogin ? '使用手机号和学习通密码登录' : '使用学号和教务系统密码登录',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),

                // 学号输入框
                TextFormField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: _skipJwxtLogin ? '手机号' : '学号',
                    hintText: _skipJwxtLogin ? '请输入手机号' : '请输入学号',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                  ),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (_skipJwxtLogin) return null; // 跳过验证
                    if (value == null || value.isEmpty) {
                      return '请输入学号';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // 密码输入框
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: '密码',
                    hintText: _skipJwxtLogin ? '请输入学习通密码' : '请输入密码',
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                  ),
                  obscureText: _obscurePassword,
                  onFieldSubmitted: (_) => _login(),
                  validator: (value) {
                    if (_skipJwxtLogin) return null; // 跳过验证
                    if (value == null || value.isEmpty) {
                      return '请输入密码';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // 记住密码
                Transform.translate(
                  offset: const Offset(-8, 0),
                  child: Row(
                    children: [
                      SizedBox(
                        height: 32,
                        width: 32,
                        child: Checkbox(
                          value: _rememberPassword,
                          onChanged: (value) {
                            setState(() {
                              _rememberPassword = value ?? true;
                            });
                          },
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _rememberPassword = !_rememberPassword;
                            });
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '记住密码',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                '勾选后下次打开可无感登录',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.outline,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // 仅使用学习通功能
                Transform.translate(
                  offset: const Offset(-8, 0),
                  child: Row(
                    children: [
                      SizedBox(
                        height: 32,
                        width: 32,
                        child: Checkbox(
                          value: _skipJwxtLogin,
                          onChanged: (value) {
                            setState(() {
                              _skipJwxtLogin = value ?? false;
                            });
                          },
                          materialTapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _skipJwxtLogin = !_skipJwxtLogin;
                            });
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '仅使用学习通功能',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                '跳过教务系统登录，不查看课表和成绩',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.outline,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 错误信息
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _errorMessage!.contains('正在')
                          ? colorScheme.primaryContainer.withValues(alpha: 0.5)
                          : colorScheme.errorContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _errorMessage!.contains('正在')
                              ? Icons.info_outline
                              : Icons.error_outline,
                          size: 18,
                          color: _errorMessage!.contains('正在')
                              ? colorScheme.primary
                              : colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _errorMessage!.contains('正在')
                                  ? colorScheme.onPrimaryContainer
                                  : colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // 登录按钮
                FilledButton(
                  onPressed: _isLoading
                      ? null
                      : _login,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: _isLoading
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : Text(_skipJwxtLogin ? '登录学习通' : '登录'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
