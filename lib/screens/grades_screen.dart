/// 成绩单页面
/// 主列表与统计均来自后端成绩聚合接口（caliber=max）
library;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/services.dart';

/// 成绩单屏幕
class GradesScreen extends StatefulWidget {
  final DataManager dataManager;

  const GradesScreen({super.key, required this.dataManager});

  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen>
    with AutomaticKeepAliveClientMixin {
  static const String _unknownSemester = '未知学期';

  String? _selectedSemester;

  @override
  bool get wantKeepAlive => false; // 禁用以减少内存占用

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.dataManager,
      builder: (context, child) {
        final isLoading =
            widget.dataManager.gradesState == LoadingState.loading;
        final hasError = widget.dataManager.gradesState == LoadingState.error;
        final data = widget.dataManager.grades;

        // 按 counted 成绩所在学期分组；counted 为 null 时按 attempts
        // 第一条有学期的记录归组，一门课只出现在一个学期。
        final groups = data == null
            ? const <String, List<CourseGrade>>{}
            : _groupCoursesBySemester(data.courses);
        final semesters = groups.keys.toList();
        final selectedSemester = semesters.contains(_selectedSemester)
            ? _selectedSemester
            : (semesters.isNotEmpty ? semesters.first : null);
        final currentCourses = selectedSemester == null
            ? const <CourseGrade>[]
            : (groups[selectedSemester] ?? const <CourseGrade>[]);

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: () => widget.dataManager.loadGrades(forceRefresh: true),
            child: CustomScrollView(
              slivers: [
                // 顶部区域
                SliverAppBar(
                  expandedHeight: 120,
                  pinned: true,
                  backgroundColor: colorScheme.surface,
                  flexibleSpace: FlexibleSpaceBar(
                    title: Text(
                      '成绩单',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                  ),
                  actions: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: isLoading
                            ? null
                            : () => widget.dataManager.loadGrades(
                                forceRefresh: true,
                              ),
                      ),
                    ),
                  ],
                ),

                // 内容区域
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // 加载状态
                      if (isLoading && data == null) ...[
                        _buildLoadingState(colorScheme),
                      ],

                      // 错误状态
                      if (hasError && data == null) ...[
                        _buildErrorState(theme, colorScheme),
                      ],

                      // 数据内容
                      if (data != null && data.courses.isNotEmpty) ...[
                        // 刷新时的加载提示条
                        if (isLoading)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '正在刷新成绩数据...',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // 后端回退提示条（上游失败，展示服务端缓存）
                        if (data.fallback)
                          _buildFallbackBanner(theme, colorScheme, data),

                        // 总成绩汇总卡片（全部来自后端 stats）
                        _buildOverallStatisticsCard(
                          theme,
                          colorScheme,
                          data.stats,
                        ),
                        const SizedBox(height: 16),

                        // 学期选择器
                        _buildSemesterSelector(
                          colorScheme,
                          semesters,
                          selectedSemester,
                        ),
                        const SizedBox(height: 20),

                        // 成绩列表标题
                        Row(
                          children: [
                            Text(
                              '课程成绩',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 成绩列表：caliber=max 时一门课一张卡
                        ...currentCourses.map(
                          (course) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildCourseCard(
                              theme,
                              colorScheme,
                              course,
                            ),
                          ),
                        ),
                      ],

                      // 空状态
                      if (data != null &&
                          data.courses.isEmpty &&
                          !isLoading)
                        _buildEmptyState(theme, colorScheme),

                      const SizedBox(height: 80), // 底部留白
                    ]),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 按学期分组，学期倒序，未知学期放最后
  Map<String, List<CourseGrade>> _groupCoursesBySemester(
    List<CourseGrade> courses,
  ) {
    final groups = <String, List<CourseGrade>>{};
    for (final course in courses) {
      final semester = _semesterOf(course);
      groups.putIfAbsent(semester, () => []).add(course);
    }

    final sortedKeys = groups.keys.toList()..sort(_compareSemesters);
    return {for (final key in sortedKeys) key: groups[key]!};
  }

  /// 课程归属学期：优先 counted，其次第一条有学期的 attempt
  String _semesterOf(CourseGrade course) {
    final countedSemester = course.counted?.semester;
    if (countedSemester != null && countedSemester.isNotEmpty) {
      return countedSemester;
    }
    for (final attempt in course.attempts) {
      final semester = attempt.semester;
      if (semester != null && semester.isNotEmpty) {
        return semester;
      }
    }
    return _unknownSemester;
  }

  static int _compareSemesters(String a, String b) {
    if (a == _unknownSemester && b == _unknownSemester) return 0;
    if (a == _unknownSemester) return 1;
    if (b == _unknownSemester) return -1;
    return b.compareTo(a); // 学期倒序
  }

  /// passReason 按不透明字符串处理：absent/deferred 映射中文；
  /// unknown 优先显示 gradeFlag 原文；其余值（含未来枚举）原样展示，绝不抛错。
  String _statusLabel(GradeRow row) {
    final reason = row.passReason;
    if (reason == 'absent') return '缺考';
    if (reason == 'deferred') return '缓考';
    if (reason == 'unknown') {
      final flag = row.gradeFlag?.trim();
      if (flag != null && flag.isNotEmpty) return flag;
      return 'unknown';
    }
    if (reason != null && reason.isNotEmpty) return reason;

    if (row.passed == true) return '通过';
    if (row.passed == false) return '不通过';
    return '未知';
  }

  /// counted 为空（整组缺考/缓考）时的语义标签
  String _abnormalGroupLabel(List<GradeRow> attempts) {
    final reasons = attempts.map((e) => e.passReason).toSet();
    final hasAbsent = reasons.contains('absent');
    final hasDeferred = reasons.contains('deferred');
    if (hasAbsent && hasDeferred) return '缺考/缓考';
    if (hasAbsent) return '缺考';
    if (hasDeferred) return '缓考';
    return '无有效成绩';
  }

  Color _statusColor(ColorScheme colorScheme, GradeRow? row) {
    if (row == null) return colorScheme.onSurfaceVariant;
    if (row.passReason == 'deferred') return Colors.orange;
    if (row.passReason == 'absent') return colorScheme.error;
    if (row.passed == true) return Colors.green;
    if (row.passed == false) return colorScheme.error;
    return colorScheme.onSurfaceVariant;
  }

  /// 成绩展示文本：后端原始成绩，不做任何换算
  String _scoreText(GradeRow? row) {
    if (row == null) return '--';
    final score = row.score?.trim();
    if (score != null && score.isNotEmpty) return score;
    final value = row.scoreValue;
    if (value != null) return value.toString();
    return '--';
  }

  Color _scoreColor(ColorScheme colorScheme, GradeRow row) {
    if (row.passed == false) return colorScheme.error;

    final score = row.scoreValue;
    if (score != null) {
      if (score >= 90) return Colors.green;
      if (score >= 80) return colorScheme.primary;
      if (score >= 70) return Colors.orange;
      if (score >= 60) return Colors.amber;
      return colorScheme.error;
    }

    final gpa = row.gpaValue;
    if (gpa != null) {
      if (gpa >= 4.0) return Colors.green;
      if (gpa >= 3.0) return colorScheme.primary;
      if (gpa >= 2.0) return Colors.orange;
      if (gpa > 0) return Colors.amber;
      return colorScheme.error;
    }

    if (row.passed == true) return Colors.green;
    return colorScheme.onSurfaceVariant;
  }

  Widget _buildLoadingState(ColorScheme colorScheme) {
    return Column(
      children: [
        const SizedBox(height: 40),
        // 加载动画
        SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(
            strokeWidth: 4,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 24),
        // 加载文本
        Text(
          '正在加载成绩数据',
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '请稍候...',
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildErrorState(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      children: [
        const SizedBox(height: 40),
        // 错误图标
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: colorScheme.errorContainer.withValues(alpha: 0.3),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: colorScheme.error,
          ),
        ),
        const SizedBox(height: 24),
        // 错误标题
        Text(
          '加载失败',
          style: theme.textTheme.titleLarge?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        // 错误信息
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            widget.dataManager.errorMessage ?? '请检查网络连接后重试',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 32),
        // 重试按钮
        FilledButton.tonalIcon(
          onPressed: () => widget.dataManager.loadGrades(forceRefresh: true),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('重新加载'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme colorScheme) {
    return FutureBuilder<bool>(
      future: AuthStorage.getSkipJwxtLogin(),
      builder: (context, snapshot) {
        final skipJwxtLogin = snapshot.data ?? false;

        return Card(
          elevation: 0,
          color: colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(
                  Icons.school_outlined,
                  size: 64,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  skipJwxtLogin ? '仅学习通模式' : '暂无成绩数据',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  skipJwxtLogin ? '登录教务系统后可查看成绩' : '成绩数据可能还未录入',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (!skipJwxtLogin) ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () =>
                        widget.dataManager.loadGrades(forceRefresh: true),
                    icon: const Icon(Icons.refresh),
                    label: const Text('刷新'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// 服务端回退提示（cached 命中是正常缓存，不提示）
  Widget _buildFallbackBanner(
    ThemeData theme,
    ColorScheme colorScheme,
    GradesData data,
  ) {
    final reason = data.fallbackReason;
    final message = reason != null && reason.isNotEmpty
        ? '教务系统暂时不可用，显示服务端缓存数据（$reason）'
        : '教务系统暂时不可用，显示服务端缓存数据';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: colorScheme.tertiary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSemesterSelector(
    ColorScheme colorScheme,
    List<String> semesters,
    String? selectedSemester,
  ) {
    return SizedBox(
      height: 48,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        // 性能优化
        cacheExtent: 150,
        addRepaintBoundaries: true,
        itemCount: semesters.length,
        itemBuilder: (context, index) {
          final semester = semesters[index];
          final isSelected = semester == selectedSemester;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(semester),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedSemester = semester;
                });
              },
              selectedColor: colorScheme.primary,
              labelStyle: TextStyle(
                color: isSelected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurface,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              side: BorderSide.none,
              backgroundColor: colorScheme.surfaceContainerHigh,
            ),
          );
        },
      ),
    );
  }

  /// 总成绩汇总卡片：平均分 / 平均绩点 / 总学分 / 已获学分全部读后端 stats
  Widget _buildOverallStatisticsCard(
    ThemeData theme,
    ColorScheme colorScheme,
    GradeStats stats,
  ) {
    return Card(
      elevation: 0,
      color: colorScheme.tertiaryContainer.withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题
            Row(
              children: [
                Icon(
                  Icons.analytics_outlined,
                  color: colorScheme.tertiary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '总成绩汇总',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.tertiary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${stats.courseCount}门课程',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.tertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 统计数据（null 显示 --，不拿 0 顶替）
            Row(
              children: [
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '平均分',
                  stats.averageScore?.toStringAsFixed(1) ?? '--',
                ),
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '平均绩点',
                  stats.gpa?.toStringAsFixed(2) ?? '--',
                ),
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '总学分',
                  stats.totalCredits?.toStringAsFixed(0) ?? '--',
                ),
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '已获学分',
                  stats.earnedCredits?.toStringAsFixed(0) ?? '--',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 构建总成绩统计项
  Widget _buildOverallStatItem(
    ThemeData theme,
    ColorScheme colorScheme,
    String label,
    String value,
  ) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.tertiary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// 一门课一张卡。
  /// 仅有 0~1 条修读记录时平铺展示（无展开箭头）；多条时用 ExpansionTile
  /// 按后端顺序列出全部 attempts。
  Widget _buildCourseCard(
    ThemeData theme,
    ColorScheme colorScheme,
    CourseGrade course,
  ) {
    final counted = course.counted;
    // counted 为空时仍取该组第一条尝试用于状态标签（通常为缺考/缓考），
    // 但不展示为有效成绩。
    final displayRow =
        counted ?? (course.attempts.isNotEmpty ? course.attempts.first : null);
    final statusLabel = counted == null
        ? _abnormalGroupLabel(course.attempts)
        : _statusLabel(counted);

    // 单条修读记录：平铺卡片。原展开区才可见的学期/补重/考试性质/
    // 成绩标识以信息标签并入 header，不重复大成绩块。
    if (course.attempts.length <= 1) {
      final attempt = course.attempts.isNotEmpty ? course.attempts.first : null;

      return Card(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCourseCardHeader(
                theme,
                colorScheme,
                course,
                displayRow,
                statusLabel,
                infoTexts: attempt == null
                    ? const []
                    : _attemptInfoChips(attempt),
              ),
              if (attempt == null) ...[
                const SizedBox(height: 8),
                Text(
                  '暂无修读记录',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        // rowOrdinal 仅作稳定标识；课程编号缺失时用它区分不同课程
        key: ValueKey(
          '${course.courseCode ?? ''}-'
          '${course.attempts.isNotEmpty ? course.attempts.first.rowOrdinal : -1}',
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: colorScheme.onSurfaceVariant,
        collapsedIconColor: colorScheme.onSurfaceVariant,
        title: _buildCourseCardHeader(
          theme,
          colorScheme,
          course,
          displayRow,
          statusLabel,
        ),
        children: [
          ...course.attempts.map(
            (attempt) => _buildAttemptRow(theme, colorScheme, attempt),
          ),
        ],
      ),
    );
  }

  /// 课程卡片 header：成绩块 + 课程名 + 学分/绩点/状态标签。
  /// [infoTexts] 为附加信息标签（平铺卡片用于承载单条修读记录的信息）。
  Widget _buildCourseCardHeader(
    ThemeData theme,
    ColorScheme colorScheme,
    CourseGrade course,
    GradeRow? displayRow,
    String statusLabel, {
    List<String> infoTexts = const [],
  }) {
    final counted = course.counted;
    final countedGpa = counted?.gpa;
    final scoreText = counted == null ? '--' : _scoreText(displayRow);
    final scoreColor = counted == null
        ? colorScheme.onSurfaceVariant
        : _scoreColor(colorScheme, counted);

    return Row(
      children: [
        // 成绩显示
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: scoreColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.center,
          child: Text(
            scoreText,
            style: TextStyle(
              color: scoreColor,
              fontWeight: FontWeight.bold,
              fontSize: scoreText.length > 3
                  ? 12
                  : (scoreText.length > 2 ? 14 : 20),
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 14),
        // 课程信息
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                course.displayName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (course.credit != null)
                    _buildInfoChip(theme, colorScheme, '${course.credit}学分'),
                  if (countedGpa != null && countedGpa.isNotEmpty)
                    _buildInfoChip(theme, colorScheme, '绩点$countedGpa'),
                  _buildStatusChip(theme, colorScheme, statusLabel, displayRow),
                  if (counted == null)
                    _buildInfoChip(theme, colorScheme, '无有效成绩'),
                  for (final text in infoTexts)
                    _buildInfoChip(theme, colorScheme, text),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 单条修读记录的信息标签：学期 / 补重学期 / 考试性质 / 成绩标识。
  /// 与展开区 attempt 行的标签口径保持一致。
  List<String> _attemptInfoChips(GradeRow attempt) {
    return [
      if (attempt.semester != null && attempt.semester!.isNotEmpty)
        attempt.semester!,
      if (attempt.makeupSemester != null && attempt.makeupSemester!.isNotEmpty)
        '补重 ${attempt.makeupSemester}',
      if (attempt.attemptType != null && attempt.attemptType!.isNotEmpty)
        attempt.attemptType!,
      if (attempt.gradeFlag != null && attempt.gradeFlag!.isNotEmpty)
        attempt.gradeFlag!,
    ];
  }

  /// 单条修读记录（保持后端输入顺序，不显示「第 N 次修读」）
  Widget _buildAttemptRow(
    ThemeData theme,
    ColorScheme colorScheme,
    GradeRow attempt,
  ) {
    final scoreText = _scoreText(attempt);
    final scoreColor = _scoreColor(colorScheme, attempt);
    final infoChips = _attemptInfoChips(attempt);
    final detail = <String>[
      '成绩 $scoreText',
      if (attempt.gpa != null && attempt.gpa!.isNotEmpty)
        '绩点 ${attempt.gpa}',
      if (attempt.credit != null) '${attempt.credit} 学分',
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scoreColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              scoreText,
              style: TextStyle(
                color: scoreColor,
                fontWeight: FontWeight.bold,
                fontSize: scoreText.length > 3
                    ? 11
                    : (scoreText.length > 2 ? 12 : 16),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (infoChips.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: infoChips
                        .map(
                          (text) => _buildInfoChip(theme, colorScheme, text),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildStatusChip(
            theme,
            colorScheme,
            _statusLabel(attempt),
            attempt,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(ThemeData theme, ColorScheme colorScheme, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.outline.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildStatusChip(
    ThemeData theme,
    ColorScheme colorScheme,
    String label,
    GradeRow? row,
  ) {
    final statusColor = _statusColor(colorScheme, row);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: statusColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
