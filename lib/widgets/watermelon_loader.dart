import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 「西瓜果冻」加载指示器：纯 Flutter 自绘（`CustomPainter` + 弹簧阻尼形变），
/// 不引入任何新依赖。
///
/// 造型是一块切开的西瓜：深绿瓜皮 + 条纹、红色瓜瓤、黑色瓜籽。瓜体平时持续
/// 轻微呼吸/晃动；真实进度推进时会被「踢」一下——先压扁再回弹（弹簧-阻尼模型）。
///
/// API 刻意保持窄而稳定：只依赖基本类型，组件自身不持有外部状态。
/// 将来若把内部实现整体换成 WebView / three.js，调用方不需要改动。
class WatermelonLoader extends StatefulWidget {
  const WatermelonLoader({
    super.key,
    required this.progress,
    this.message,
    this.size = 120,
  });

  /// 真实进度，0.0–1.0。
  ///
  /// 传负数（推荐 -1）表示进度未知：此时不会假造百分比，只播放不定量循环动效。
  final double progress;

  /// 加载阶段文案，例如「正在登录学习通...」。
  final String? message;

  /// 图形边长（逻辑像素）。组件总高度约为 `size + size * 0.14 + 文案高度`，
  /// 放进布局时请留出余量（父级只给 `size` 高度会溢出）。
  final double size;

  @override
  State<WatermelonLoader> createState() => _WatermelonLoaderState();
}

class _WatermelonLoaderState extends State<WatermelonLoader>
    with SingleTickerProviderStateMixin {
  /// 呼吸/晃动的基准周期（秒）。
  static const double _breathPeriod = 2.4;

  /// 弹簧参数：阻尼比约 0.48，压下去后回弹一两次即稳定。
  static const double _springStiffness = 130;
  static const double _springDamping = 11;

  /// 单步积分上限（秒）：掉帧时也不会让弹簧发散。
  static const double _maxStep = 1 / 120;

  late final AnimationController _clock;
  final _JellyFrame _frame = _JellyFrame();
  final _Repaint _repaint = _Repaint();

  Duration _lastElapsed = Duration.zero;
  double _elapsed = 0;

  /// 弹簧状态：冲击位移与速度，静止在 0。
  double _impact = 0;
  double _impactVelocity = 0;

  bool _reduceMotion = false;

  /// 进度未知（传负数 / NaN）时不假造百分比，只走循环动效。
  bool get _isIndeterminate =>
      !(widget.progress.isFinite && widget.progress >= 0);

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onFrame);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant WatermelonLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      // 进度前进、回退、跳变都转成一次形变冲击。
      _kick(widget.progress - oldWidget.progress);
    }
    _recomputeFrame();
  }

  @override
  void dispose() {
    // 无论何时被 dispose，时钟与重绘信号都成对释放。
    _clock.removeListener(_onFrame);
    _clock.dispose();
    _repaint.dispose();
    super.dispose();
  }

  /// 让时钟与系统的「关闭动画」设置保持一致（幂等）。
  void _syncClock() {
    if (_reduceMotion) {
      if (_clock.isAnimating) {
        _clock.stop();
      }
      _lastElapsed = Duration.zero;
      _impact = 0;
      _impactVelocity = 0;
    } else if (!_clock.isAnimating) {
      _lastElapsed = Duration.zero;
      _clock.repeat();
    }
    _recomputeFrame();
  }

  void _onFrame() {
    final elapsed = _clock.lastElapsedDuration;
    if (elapsed == null) {
      return;
    }
    var dt =
        (elapsed - _lastElapsed).inMicroseconds /
        Duration.microsecondsPerSecond;
    _lastElapsed = elapsed;
    if (dt <= 0 || dt > 0.25) {
      // 首帧或长时间掉帧：按一步算，避免弹簧被过大的 dt 拉飞。
      dt = _maxStep;
    }
    _elapsed += dt;

    // 半隐式欧拉 + 子步积分。这里不调用 setState：画布通过 _repaint 重绘。
    var remaining = dt;
    while (remaining > 0) {
      final step = remaining < _maxStep ? remaining : _maxStep;
      final acceleration =
          -_springStiffness * _impact - _springDamping * _impactVelocity;
      _impactVelocity += acceleration * step;
      _impact += _impactVelocity * step;
      remaining -= step;
    }
    if (_impact.abs() < 1e-4 && _impactVelocity.abs() < 1e-3) {
      _impact = 0;
      _impactVelocity = 0;
    }

    _recomputeFrame();
    _repaint.mark();
  }

  /// 把一次进度变化变成冲击：前进先压扁，回退先拉长。
  void _kick(double delta) {
    if (!delta.isFinite || delta == 0) {
      return;
    }
    final magnitude = delta.abs() < 1 ? delta.abs() : 1.0;
    final strength = (magnitude * 1.2).clamp(0.05, 0.24);
    _impact = delta > 0 ? strength : -strength;
    _impactVelocity = 0;
  }

  void _recomputeFrame() {
    if (_reduceMotion) {
      // 关闭动画：完全静态，只保留图形与文字。
      _frame.reset();
      return;
    }
    final phase = 2 * math.pi * _elapsed / _breathPeriod;
    final breath = math.sin(phase);
    final amplitude = _isIndeterminate ? 0.05 : 0.022;
    final squash = (amplitude * breath + _impact).clamp(-0.3, 0.3);
    final sway = _isIndeterminate ? math.sin(phase * 0.5 + 1.1) * 0.04 : 0.0;
    _frame
      ..time = _elapsed
      ..squash = squash
      ..rotation = (_impact * 0.3).clamp(-0.08, 0.08) + sway
      ..lift = -_impact * 0.12;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final side = widget.size < 1 ? 1.0 : widget.size;
    final progress = _isIndeterminate ? -1.0 : widget.progress.clamp(0.0, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          // 图形本身是纯装饰，交给 screen reader 的是下面的文案。
          child: ExcludeSemantics(
            child: CustomPaint(
              size: Size.square(side),
              isComplex: false,
              willChange: true,
              painter: _WatermelonPainter(
                repaint: _repaint,
                frame: _frame,
                palette: _MelonPalette.from(theme),
                size: side,
                progress: progress,
                reduceMotion: _reduceMotion,
              ),
            ),
          ),
        ),
        if (widget.message != null) ...[
          SizedBox(height: side * 0.14),
          Text(
            widget.message!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// 某一帧的形变量，由 [_WatermelonLoaderState] 原地更新，供画师读取。
class _JellyFrame {
  /// 累计动画时间（秒），用于循环相位。
  double time = 0;

  /// > 0 表示横向变胖、纵向变矮。
  double squash = 0;

  /// 轻微倾斜（弧度）。
  double rotation = 0;

  /// 垂直位移，以瓜半径为单位。
  double lift = 0;

  void reset() {
    time = 0;
    squash = 0;
    rotation = 0;
    lift = 0;
  }
}

/// 逐帧重绘信号：只在物理量更新后通知，避免每帧重建 widget 与画师。
class _Repaint extends ChangeNotifier {
  void mark() {
    notifyListeners();
  }
}

/// 西瓜配色。瓜皮/瓜瓤是图形自身的颜色，但会随深浅色模式调整明度；
/// 圆环与影子取自 [ColorScheme]，不硬编码与主题冲突的颜色。
@immutable
class _MelonPalette {
  const _MelonPalette({
    required this.rind,
    required this.rindStripe,
    required this.rindEdge,
    required this.innerRind,
    required this.fleshLight,
    required this.fleshDeep,
    required this.seed,
    required this.shadow,
    required this.ringTrack,
    required this.ringProgress,
  });

  factory _MelonPalette.from(ThemeData theme) {
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return _MelonPalette(
      rind: isDark ? const Color(0xFF3E9E4B) : const Color(0xFF2E7D32),
      rindStripe: isDark ? const Color(0xFF20542A) : const Color(0xFF17481C),
      rindEdge: isDark ? const Color(0xFF63C66F) : const Color(0xFF43A047),
      innerRind: isDark ? const Color(0xFFD8F0DA) : const Color(0xFFF1F8E9),
      fleshLight: isDark ? const Color(0xFFFF8078) : const Color(0xFFF4685F),
      fleshDeep: isDark ? const Color(0xFFCB3129) : const Color(0xFFC62828),
      seed: isDark ? const Color(0xFF1C1310) : const Color(0xFF2B2118),
      shadow: scheme.shadow,
      ringTrack: scheme.primary.withValues(alpha: isDark ? 0.18 : 0.12),
      ringProgress: scheme.primary,
    );
  }

  final Color rind;
  final Color rindStripe;
  final Color rindEdge;
  final Color innerRind;
  final Color fleshLight;
  final Color fleshDeep;
  final Color seed;
  final Color shadow;
  final Color ringTrack;
  final Color ringProgress;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is _MelonPalette &&
        other.rind == rind &&
        other.rindStripe == rindStripe &&
        other.rindEdge == rindEdge &&
        other.innerRind == innerRind &&
        other.fleshLight == fleshLight &&
        other.fleshDeep == fleshDeep &&
        other.seed == seed &&
        other.shadow == shadow &&
        other.ringTrack == ringTrack &&
        other.ringProgress == ringProgress;
  }

  @override
  int get hashCode => Object.hash(
    rind,
    rindStripe,
    rindEdge,
    innerRind,
    fleshLight,
    fleshDeep,
    seed,
    shadow,
    ringTrack,
    ringProgress,
  );
}

/// 一颗瓜籽：中心、朝向（沿半径向外）与自身尺寸。
class _Seed {
  const _Seed({required this.center, required this.angle, required this.rect});

  final Offset center;
  final double angle;
  final Rect rect;
}

class _WatermelonPainter extends CustomPainter {
  _WatermelonPainter({
    required Listenable repaint,
    required this.frame,
    required this.palette,
    required this.size,
    required this.progress,
    required this.reduceMotion,
  }) : _melonRadius = _atLeastOne(size) * 0.30,
       _ringRadius = _atLeastOne(size) * 0.44,
       _rindPaint = Paint()..color = palette.rind,
       _rindEdgePaint = Paint()
         ..color = palette.rindEdge
         ..style = PaintingStyle.stroke
         ..strokeWidth = _atLeastOne(size) * 0.012,
       _innerRindPaint = Paint()..color = palette.innerRind,
       _fleshPaint = Paint(),
       _fleshRimPaint = Paint()
         ..color = palette.fleshDeep
         ..style = PaintingStyle.stroke
         ..strokeWidth = _atLeastOne(size) * 0.010,
       _stripePaint = Paint()
         ..color = palette.rindStripe
         ..style = PaintingStyle.stroke
         ..strokeCap = StrokeCap.round,
       _seedPaint = Paint()..color = palette.seed,
       _shadowPaint = Paint()
         ..color = palette.shadow.withValues(alpha: 0.18)
         ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
       _ringTrackPaint = Paint()
         ..color = palette.ringTrack
         ..style = PaintingStyle.stroke
         ..strokeWidth = _atLeastOne(size) * 0.018,
       _ringProgressPaint = Paint()
         ..color = palette.ringProgress
         ..style = PaintingStyle.stroke
         ..strokeCap = StrokeCap.round
         ..strokeWidth = _atLeastOne(size) * 0.018,
       super(repaint: repaint) {
    // 形状、纹理、画笔都只算一次，逐帧只靠 canvas 变换体现形变。
    final r = _melonRadius;
    _outerPath = _halfDisc(r);
    _innerRindPath = _halfDisc(r * 0.88);
    _fleshPath = _halfDisc(r * 0.80);
    // 描边只走弧线（不闭合），否则会在切口那条平边上压出一道横线。
    _rindArcPath = _halfArc(r);
    _fleshArcPath = _halfArc(r * 0.80);

    _fleshPaint.shader =
        RadialGradient(
          radius: 1,
          colors: [palette.fleshLight, palette.fleshDeep],
        ).createShader(
          Rect.fromCircle(center: Offset(0, -r * 0.25), radius: r * 0.95),
        );

    // 条纹：从内皮一侧划到最外沿，并向瓜顶收拢，越靠近瓜顶越窄。
    const stripeCount = 11;
    _stripePaths = <Path>[];
    _stripeWidths = <double>[];
    for (var i = 0; i < stripeCount; i++) {
      final t = i / (stripeCount - 1);
      final angle = math.pi * (1.08 + 0.84 * t);
      final lean = (math.pi * 1.5 - angle) * 0.22;
      final start = _polar(r * 0.90, angle);
      final control = _polar(r * 0.955, angle + lean * 0.5);
      final end = _polar(r * 0.985, angle + lean);
      _stripePaths.add(
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
      );
      final closeness =
          1 - ((angle - math.pi * 1.5).abs() / (math.pi * 0.5)).clamp(0.0, 1.0);
      _stripeWidths.add(r * (0.030 + 0.030 * closeness));
    }

    _seeds = <_Seed>[
      for (final unit in _seedUnits)
        _Seed(
          center: Offset(unit.dx * r, unit.dy * r),
          angle: math.atan2(unit.dy, unit.dx),
          rect: Rect.fromCenter(
            center: Offset.zero,
            width: r * 0.10,
            height: r * 0.062,
          ),
        ),
    ];

    _shineRect = Rect.fromCenter(
      center: Offset.zero,
      width: r * 0.85,
      height: r * 2.6,
    );
    _shinePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x00FFFFFF), Color(0x33FFFFFF), Color(0x00FFFFFF)],
        stops: [0.0, 0.5, 1.0],
      ).createShader(_shineRect);
  }

  final _JellyFrame frame;
  final _MelonPalette palette;

  /// 组件请求的边长（用于 shouldRepaint 比较）。
  final double size;

  /// 归一化进度：`0.0`–`1.0`，负数表示未知。
  final double progress;
  final bool reduceMotion;

  final double _melonRadius;
  final double _ringRadius;

  final Paint _rindPaint;
  final Paint _rindEdgePaint;
  final Paint _innerRindPaint;
  final Paint _fleshPaint;
  final Paint _fleshRimPaint;
  final Paint _stripePaint;
  final Paint _seedPaint;
  final Paint _shadowPaint;
  final Paint _ringTrackPaint;
  final Paint _ringProgressPaint;

  late final Path _outerPath;
  late final Path _innerRindPath;
  late final Path _fleshPath;
  late final Path _rindArcPath;
  late final Path _fleshArcPath;
  late final List<Path> _stripePaths;
  late final List<double> _stripeWidths;
  late final List<_Seed> _seeds;
  late final Rect _shineRect;
  late final Paint _shinePaint;

  /// 瓜籽位置（以瓜半径为 1，y 为负表示在瓜顶方向）。
  static const List<Offset> _seedUnits = <Offset>[
    Offset(-0.42, -0.30),
    Offset(0.05, -0.52),
    Offset(0.44, -0.28),
    Offset(-0.30, -0.13),
    Offset(0.17, -0.22),
    Offset(0.34, -0.09),
    Offset(-0.11, -0.35),
  ];

  static double _atLeastOne(double value) => value < 1 ? 1.0 : value;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final center = Offset(canvasSize.width / 2, canvasSize.height / 2);
    final r = _melonRadius;
    final melonCenter = center + Offset(0, r * 0.5);
    final scaleX = 1 + frame.squash;
    final scaleY = 1 - frame.squash;

    _paintRing(canvas, center);

    // 影子贴住瓜的平边并随之压扁，但不跟着旋转，看起来才是「放着」的。
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(melonCenter.dx, melonCenter.dy + r * 0.05),
        width: r * 1.9 * scaleX,
        height: r * 0.22 * scaleY,
      ),
      _shadowPaint,
    );

    canvas.save();
    canvas.translate(melonCenter.dx, melonCenter.dy + frame.lift * r);
    canvas.rotate(frame.rotation);
    // 以平边中点为支点做近似等体积的压扁/拉长，这是「果冻感」的主要来源。
    canvas.scale(scaleX, scaleY);
    _paintMelon(canvas);
    canvas.restore();
  }

  /// 进度环：确定态画真实进度，不确定态只画一段循环转动的弧。
  void _paintRing(Canvas canvas, Offset center) {
    final rect = Rect.fromCircle(center: center, radius: _ringRadius);
    canvas.drawCircle(center, _ringRadius, _ringTrackPaint);
    if (progress >= 0) {
      if (progress > 0) {
        canvas.drawArc(
          rect,
          -math.pi / 2,
          2 * math.pi * progress,
          false,
          _ringProgressPaint,
        );
      }
    } else {
      final start = reduceMotion
          ? -math.pi / 2
          : -math.pi / 2 + (frame.time / 1.4) * 2 * math.pi;
      canvas.drawArc(rect, start, math.pi * 0.6, false, _ringProgressPaint);
    }
  }

  void _paintMelon(Canvas canvas) {
    // 三层同心半圆：瓜皮 → 白色内皮 → 瓜瓤。
    canvas.drawPath(_outerPath, _rindPaint);
    canvas.drawPath(_innerRindPath, _innerRindPaint);
    canvas.drawPath(_fleshPath, _fleshPaint);
    canvas.drawPath(_fleshArcPath, _fleshRimPaint);

    canvas.save();
    canvas.clipPath(_outerPath);
    for (var i = 0; i < _stripePaths.length; i++) {
      _stripePaint.strokeWidth = _stripeWidths[i];
      canvas.drawPath(_stripePaths[i], _stripePaint);
    }
    canvas.restore();

    canvas.drawPath(_rindArcPath, _rindEdgePaint);

    canvas.save();
    canvas.clipPath(_fleshPath);
    for (final seed in _seeds) {
      canvas.save();
      canvas.translate(seed.center.dx, seed.center.dy);
      canvas.rotate(seed.angle);
      canvas.drawOval(seed.rect, _seedPaint);
      canvas.restore();
    }
    if (progress < 0 && !reduceMotion) {
      // 不确定态：一道高光沿瓜瓤循环扫过，只表示「还在加载」。
      const cycle = 1.6;
      final phase = (frame.time % cycle) / cycle;
      canvas.save();
      canvas.translate((phase * 2 - 1) * _melonRadius * 1.9, 0);
      canvas.drawRect(_shineRect, _shinePaint);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WatermelonPainter oldDelegate) {
    // 形变通过 repaint 信号逐帧刷新，这里只比较不变量。
    return oldDelegate.progress != progress ||
        oldDelegate.size != size ||
        oldDelegate.reduceMotion != reduceMotion ||
        oldDelegate.palette != palette ||
        !identical(oldDelegate.frame, frame);
  }
}

/// 上半圆（平边落在 x 轴上，圆心为原点）。
Path _halfDisc(double radius) {
  return Path()
    ..addArc(
      Rect.fromCircle(center: Offset.zero, radius: radius),
      math.pi,
      math.pi,
    )
    ..close();
}

/// 上半圆的弧线本身（不闭合），用于描边。
Path _halfArc(double radius) {
  return Path()..addArc(
    Rect.fromCircle(center: Offset.zero, radius: radius),
    math.pi,
    math.pi,
  );
}

Offset _polar(double radius, double angle) =>
    Offset(radius * math.cos(angle), radius * math.sin(angle));
