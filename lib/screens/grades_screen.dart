/// 成绩单页面
/// 展示学期成绩和统计信息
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
        final grades = widget.dataManager.grades;

        // 初始化选中学期
        if (_selectedSemester == null && grades != null && grades.isNotEmpty) {
          _selectedSemester = grades.first.semester;
        }

        final currentGrades = grades?.isNotEmpty == true
            ? grades!.firstWhere(
                (g) => g.semester == _selectedSemester,
                orElse: () => grades.first,
              )
            : null;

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
                      if (isLoading && grades == null) ...[
                        _buildLoadingState(colorScheme),
                      ],

                      // 错误状态
                      if (hasError && grades == null) ...[
                        _buildErrorState(theme, colorScheme),
                      ],

                      // 数据内容
                      if (grades != null && grades.isNotEmpty) ...[
                        // 刷新时的加载提示条
                        if (isLoading)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer.withValues(alpha: 0.5),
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
                        
                        // 刷新失败提示条（当前展示的是上次缓存）
                        if (widget.dataManager.gradesRefreshFailed)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.errorContainer.withValues(
                                alpha: 0.4,
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.cloud_off_rounded,
                                  size: 18,
                                  color: colorScheme.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '刷新失败，显示的是上次缓存',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onErrorContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // 总成绩汇总卡片
                        _buildOverallStatisticsCard(theme, colorScheme, grades),
                        const SizedBox(height: 16),

                        // 学期选择器
                        _buildSemesterSelector(theme, colorScheme, grades),
                        const SizedBox(height: 20),

                        // 当前学期统计卡片
                        if (currentGrades != null)
                          _buildStatisticsCard(
                            theme,
                            colorScheme,
                            currentGrades,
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
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${currentGrades?.grades.length ?? 0}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 成绩列表
                        if (currentGrades != null)
                          ...currentGrades.grades.map(
                            (grade) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _buildGradeCard(theme, colorScheme, grade),
                            ),
                          ),
                      ],

                      // 空状态
                      if (grades != null && grades.isEmpty && !isLoading)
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

  Widget _buildSemesterSelector(
    ThemeData theme,
    ColorScheme colorScheme,
    List<SemesterGrades> grades,
  ) {
    return SizedBox(
      height: 48,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        // 性能优化
        cacheExtent: 150,
        addRepaintBoundaries: true,
        itemCount: grades.length,
        itemBuilder: (context, index) {
          final semester = grades[index].semester;
          final isSelected = semester == _selectedSemester;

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

  /// 构建所有学期总成绩汇总卡片
  Widget _buildOverallStatisticsCard(
    ThemeData theme,
    ColorScheme colorScheme,
    List<SemesterGrades> allGrades,
  ) {
    // 使用 DataManager 的方法保持一致性
    final overallAvgScore = widget.dataManager.calculateOverallAverageScore();
    final overallAvgGpa = widget.dataManager.calculateOverallGpa();
    final totalCredits = widget.dataManager.calculateTotalCredits();
    final earnedCredits = allGrades.fold(0.0, (sum, sg) => sum + sg.earnedCredits);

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
                    '${allGrades.length}学期',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.tertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 统计数据
            Row(
              children: [
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '平均分',
                  overallAvgScore?.toStringAsFixed(1) ?? '--',
                ),
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '平均绩点',
                  overallAvgGpa?.toStringAsFixed(2) ?? '--',
                ),
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '总学分',
                  totalCredits.toStringAsFixed(0),
                ),
                _buildOverallStatItem(
                  theme,
                  colorScheme,
                  '已获学分',
                  earnedCredits.toStringAsFixed(0),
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

  Widget _buildStatisticsCard(
    ThemeData theme,
    ColorScheme colorScheme,
    SemesterGrades grades,
  ) {
    final avgGpa = grades.averageGpa;
    final avgScore = grades.averageScore; // 加权平均成绩
    final totalCredits = grades.totalCredits;
    final earnedCredits = grades.earnedCredits;
    final passRate = grades.grades.isEmpty
        ? 0.0
        : grades.grades.where((g) => g.isPassed).length / grades.grades.length;

    return Card(
      elevation: 0,
      color: colorScheme.primaryContainer.withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // GPA 大字显示
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '平均绩点',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        avgGpa?.toStringAsFixed(2) ?? '--',
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                // GPA 进度圆环（满分 5.0）
                SizedBox(
                  width: 80,
                  height: 80,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: (avgGpa ?? 0) / 5.0,
                        strokeWidth: 8,
                        backgroundColor: colorScheme.outline.withValues(
                          alpha: 0.2,
                        ),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.primary,
                        ),
                        strokeCap: StrokeCap.round,
                      ),
                      Text(
                        '${((avgGpa ?? 0) / 5.0 * 100).toInt()}%',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // 统计数据行（第一行）
            Row(
              children: [
                _buildStatItem(
                  theme,
                  colorScheme,
                  Icons.grade_outlined,
                  '平均分',
                  avgScore?.toStringAsFixed(0) ?? '--',
                ),
                _buildStatItem(
                  theme,
                  colorScheme,
                  Icons.school_outlined,
                  '总学分',
                  totalCredits.toStringAsFixed(0),
                ),
                _buildStatItem(
                  theme,
                  colorScheme,
                  Icons.check_circle_outline,
                  '已获学分',
                  earnedCredits.toStringAsFixed(0),
                ),
                _buildStatItem(
                  theme,
                  colorScheme,
                  Icons.check_circle_outline,
                  '通过率',
                  '${(passRate * 100).toInt()}%',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    ThemeData theme,
    ColorScheme colorScheme,
    IconData icon,
    String label,
    String value,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(16),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Icon(icon, size: 20, color: colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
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
      ),
    );
  }

  Widget _buildGradeCard(
    ThemeData theme,
    ColorScheme colorScheme,
    Grade grade,
  ) {
    // 根据成绩确定颜色
    Color scoreColor;
    final numScore = double.tryParse(grade.score);
    if (numScore != null) {
      if (numScore >= 90) {
        scoreColor = Colors.green;
      } else if (numScore >= 80) {
        scoreColor = colorScheme.primary;
      } else if (numScore >= 70) {
        scoreColor = Colors.orange;
      } else if (numScore >= 60) {
        scoreColor = Colors.amber;
      } else {
        scoreColor = colorScheme.error;
      }
    } else {
      // 等级制成绩：等级与绩点口径来自模型层的 GradeLevel，
      // 颜色按绩点从高到低排列（优 > 合格 > 良 > 中 > 不及格）。
      final level = grade.level;
      if (level == GradeLevel.excellent) {
        scoreColor = Colors.green;
      } else if (level == GradeLevel.qualified) {
        scoreColor = colorScheme.primary;
      } else if (level == GradeLevel.good) {
        scoreColor = Colors.orange;
      } else if (level == GradeLevel.medium) {
        scoreColor = Colors.amber;
      } else {
        // 不及格或无法识别的等级
        scoreColor = colorScheme.error;
      }
    }

    // 处理成绩显示文本，长文本使用缩写
    String displayScore = grade.score;
    double scoreFontSize = 22; // 默认字号
    if (grade.score == '不合格' || grade.score == '不及格') {
      displayScore = '不及格';
      scoreFontSize = 14;
    } else if (grade.score.length > 3) {
      scoreFontSize = 16;
    }

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showGradeDetail(grade),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // 成绩显示
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  displayScore,
                  style: TextStyle(
                    color: scoreColor,
                    fontWeight: FontWeight.bold,
                    fontSize: scoreFontSize,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 16),
              // 课程信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      grade.courseName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _buildInfoChip(theme, colorScheme, '${grade.credit}学分'),
                        const SizedBox(width: 8),
                        if (grade.gpa != null)
                          _buildInfoChip(theme, colorScheme, '绩点${grade.gpa}'),
                      ],
                    ),
                  ],
                ),
              ),
              // 课程类型
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: grade.courseType == '必修'
                      ? colorScheme.primaryContainer
                      : colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  grade.courseType ?? '未知',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: grade.courseType == '必修'
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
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

  void _showGradeDetail(Grade grade) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outline.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              grade.courseName,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            _buildDetailRow(Icons.score_outlined, '成绩', grade.score),
            if (grade.gpa != null)
              _buildDetailRow(Icons.star_outline, '绩点', grade.gpa.toString()),
            _buildDetailRow(Icons.school_outlined, '学分', '${grade.credit}'),
            if (grade.courseType != null)
              _buildDetailRow(
                Icons.category_outlined,
                '课程性质',
                grade.courseType!,
              ),
            if (grade.examType != null)
              _buildDetailRow(
                Icons.assignment_outlined,
                '考试类型',
                grade.examType!,
              ),
            if (grade.teacher != null)
              _buildDetailRow(Icons.person_outline, '教师', grade.teacher!),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: colorScheme.primary),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
