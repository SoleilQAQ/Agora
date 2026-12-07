/// 成绩模型（后端聚合口径）
///
/// 数据来源：`GET /api/academic/grades` 新契约。所有统计量（平均分、
/// 平均绩点、总学分、已获学分）均由后端 `stats` 给出，客户端只做展示，
/// 不再做任何本地换算或及格判定。
library;

/// 后端成绩响应
class GradesData {
  /// 请求是否成功
  final bool success;

  /// 聚合口径：`max`（默认，一门课一条）或 `all`（一行一条）
  final String caliber;

  /// 查询的学期；空字符串表示全部学期
  final String semester;

  /// 上游表头（原样保留）
  final List<String> headers;

  /// 上游原始成绩行（中文表头，始终是全量 `all` 口径）。
  ///
  /// 仅供未来的「完整成绩记录」页与老版本兼容，不参与主列表与统计。
  final List<Map<String, dynamic>> rows;

  /// 上游页面片段
  final String? htmlSample;

  /// 上游行数
  final int rowCount;

  /// 无法完整解析的行数
  final int malformedRows;

  /// `rows` 的口径说明（当前固定为 `all`）
  final String? legacyRowsCaliber;

  /// 按 [caliber] 聚合后的课程列表
  final List<CourseGrade> courses;

  /// 后端统计
  final GradeStats stats;

  /// 服务端缓存命中（正常现象，不代表失败）
  final bool cached;

  /// 上游失败、服务端回退了缓存
  final bool fallback;

  /// 回退原因（仅当 [fallback] 为 true 时可能出现）
  final String? fallbackReason;

  const GradesData({
    required this.success,
    required this.caliber,
    required this.semester,
    required this.headers,
    required this.rows,
    required this.htmlSample,
    required this.rowCount,
    required this.malformedRows,
    required this.legacyRowsCaliber,
    required this.courses,
    required this.stats,
    required this.cached,
    required this.fallback,
    required this.fallbackReason,
  });

  /// 是否没有任何课程与原始行
  bool get isEmpty => courses.isEmpty && rows.isEmpty;

  /// 空响应
  factory GradesData.empty({String caliber = 'max', String semester = ''}) {
    return GradesData(
      success: true,
      caliber: caliber,
      semester: semester,
      headers: const [],
      rows: const [],
      htmlSample: null,
      rowCount: 0,
      malformedRows: 0,
      legacyRowsCaliber: 'all',
      courses: const [],
      stats: GradeStats.empty(caliber: caliber),
      cached: false,
      fallback: false,
      fallbackReason: null,
    );
  }

  /// 从后端 JSON 创建
  factory GradesData.fromJson(Map<String, dynamic> json) {
    final coursesJson = json['courses'];
    final rowsJson = json['rows'];
    final headersJson = json['headers'];
    final statsJson = json['stats'];

    final rows = <Map<String, dynamic>>[];
    if (rowsJson is List) {
      for (final item in rowsJson) {
        if (item is Map) {
          rows.add(item.cast<String, dynamic>());
        }
      }
    }

    return GradesData(
      success: json['success'] == true,
      caliber: json['caliber'] as String? ?? 'max',
      semester: json['semester'] as String? ?? '',
      headers: headersJson is List
          ? headersJson.map((e) => e.toString()).toList()
          : const [],
      rows: rows,
      htmlSample: json['html_sample'] as String?,
      rowCount: (json['row_count'] as num?)?.toInt() ?? rows.length,
      malformedRows: (json['malformed_rows'] as num?)?.toInt() ?? 0,
      legacyRowsCaliber: json['legacyRowsCaliber'] as String?,
      courses: coursesJson is List
          ? coursesJson
              .whereType<Map>()
              .map((e) => CourseGrade.fromJson(e.cast<String, dynamic>()))
              .toList()
          : const [],
      stats: statsJson is Map
          ? GradeStats.fromJson(statsJson.cast<String, dynamic>())
          : GradeStats.empty(caliber: json['caliber'] as String? ?? 'max'),
      cached: json['cached'] == true,
      fallback: json['fallback'] == true,
      fallbackReason: json['fallback_reason'] as String?,
    );
  }

  /// 转换为后端 JSON（用于客户端缓存）
  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'caliber': caliber,
      'semester': semester,
      'headers': headers,
      'rows': rows,
      'html_sample': htmlSample,
      'row_count': rowCount,
      'malformed_rows': malformedRows,
      'legacyRowsCaliber': legacyRowsCaliber,
      'courses': courses.map((e) => e.toJson()).toList(),
      'stats': stats.toJson(),
      'cached': cached,
      'fallback': fallback,
      if (fallbackReason != null) 'fallback_reason': fallbackReason,
    };
  }
}

/// 聚合后的一门课程
class CourseGrade {
  /// 课程代码
  final String? courseCode;

  /// 课程名称
  final String? courseName;

  /// 学分
  final double? credit;

  /// 该课的修读行数
  final int attemptCount;

  /// 计入统计的那一行；整组尝试全是缺考/缓考时为 null
  final GradeRow? counted;

  /// 该课全部修读行（后端输入顺序，不是时间序）
  final List<GradeRow> attempts;

  const CourseGrade({
    required this.courseCode,
    required this.courseName,
    required this.credit,
    required this.attemptCount,
    required this.counted,
    required this.attempts,
  });

  /// 用于展示的课程名称
  String get displayName {
    final name = courseName;
    if (name != null && name.isNotEmpty) return name;
    final code = courseCode;
    if (code != null && code.isNotEmpty) return code;
    return '未知课程';
  }

  /// 从后端 JSON 创建
  factory CourseGrade.fromJson(Map<String, dynamic> json) {
    final attemptsJson = json['attempts'];
    final countedJson = json['counted'];

    return CourseGrade(
      courseCode: json['courseCode'] as String?,
      courseName: json['courseName'] as String?,
      credit: (json['credit'] as num?)?.toDouble(),
      attemptCount: (json['attemptCount'] as num?)?.toInt() ?? 0,
      counted: countedJson is Map
          ? GradeRow.fromJson(countedJson.cast<String, dynamic>())
          : null,
      attempts: attemptsJson is List
          ? attemptsJson
              .whereType<Map>()
              .map((e) => GradeRow.fromJson(e.cast<String, dynamic>()))
              .toList()
          : const [],
    );
  }

  /// 转换为后端 JSON（用于客户端缓存）
  Map<String, dynamic> toJson() {
    return {
      'courseCode': courseCode,
      'courseName': courseName,
      'credit': credit,
      'attemptCount': attemptCount,
      'counted': counted?.toJson(),
      'attempts': attempts.map((e) => e.toJson()).toList(),
    };
  }
}

/// 单条修读行
class GradeRow {
  /// 课程代码
  final String? courseCode;

  /// 课程名称
  final String? courseName;

  /// 学分
  final double? credit;

  /// 原始成绩文本
  final String? score;

  /// 数字成绩（无法解析时为 null）
  final double? scoreValue;

  /// 原始绩点文本
  final String? gpa;

  /// 数字绩点（无法解析时为 null）
  final double? gpaValue;

  /// 开课学期
  final String? semester;

  /// 补重学期
  final String? makeupSemester;

  /// 考试性质
  final String? attemptType;

  /// 成绩标识原文（缺考、缓考、作弊等）
  final String? gradeFlag;

  /// 输入行位置（稳定标识，不代表修读次序）
  final int rowOrdinal;

  /// 是否计入统计分母
  final bool countedInDenominator;

  /// 是否通过：true 通过 / false 不通过 / null 未知
  final bool? passed;

  /// 判定原因（不透明字符串，已知值由界面映射）
  final String? passReason;

  const GradeRow({
    required this.courseCode,
    required this.courseName,
    required this.credit,
    required this.score,
    required this.scoreValue,
    required this.gpa,
    required this.gpaValue,
    required this.semester,
    required this.makeupSemester,
    required this.attemptType,
    required this.gradeFlag,
    required this.rowOrdinal,
    required this.countedInDenominator,
    required this.passed,
    required this.passReason,
  });

  /// 从后端 JSON 创建
  factory GradeRow.fromJson(Map<String, dynamic> json) {
    return GradeRow(
      courseCode: json['courseCode'] as String?,
      courseName: json['courseName'] as String?,
      credit: (json['credit'] as num?)?.toDouble(),
      score: json['score'] as String?,
      scoreValue: (json['scoreValue'] as num?)?.toDouble(),
      gpa: json['gpa'] as String?,
      gpaValue: (json['gpaValue'] as num?)?.toDouble(),
      semester: json['semester'] as String?,
      makeupSemester: json['makeupSemester'] as String?,
      attemptType: json['attemptType'] as String?,
      gradeFlag: json['gradeFlag'] as String?,
      rowOrdinal: (json['rowOrdinal'] as num?)?.toInt() ?? 0,
      countedInDenominator: json['countedInDenominator'] == true,
      passed: json['passed'] as bool?,
      passReason: json['passReason'] as String?,
    );
  }

  /// 转换为后端 JSON（用于客户端缓存）
  Map<String, dynamic> toJson() {
    return {
      'courseCode': courseCode,
      'courseName': courseName,
      'credit': credit,
      'score': score,
      'scoreValue': scoreValue,
      'gpa': gpa,
      'gpaValue': gpaValue,
      'semester': semester,
      'makeupSemester': makeupSemester,
      'attemptType': attemptType,
      'gradeFlag': gradeFlag,
      'rowOrdinal': rowOrdinal,
      'countedInDenominator': countedInDenominator,
      'passed': passed,
      'passReason': passReason,
    };
  }
}

/// 后端成绩统计
class GradeStats {
  /// 统计口径
  final String caliber;

  /// 不同课程数（两种口径相同）
  final int courseCount;

  /// 计入统计的行数
  final int countedRowCount;

  /// 计入行 Σ学分；无学分信息时为 null
  final double? totalCredits;

  /// 已获学分（按课程去重）
  final double? earnedCredits;

  /// 学分加权平均绩点
  final double? gpa;

  /// 按行算术平均成绩
  final double? averageScore;

  /// 无法判定或整组异常的修读行
  final List<GradeRow> unresolved;

  const GradeStats({
    required this.caliber,
    required this.courseCount,
    required this.countedRowCount,
    required this.totalCredits,
    required this.earnedCredits,
    required this.gpa,
    required this.averageScore,
    required this.unresolved,
  });

  /// 空统计
  factory GradeStats.empty({String caliber = 'max'}) {
    return GradeStats(
      caliber: caliber,
      courseCount: 0,
      countedRowCount: 0,
      totalCredits: null,
      earnedCredits: null,
      gpa: null,
      averageScore: null,
      unresolved: const [],
    );
  }

  /// 从后端 JSON 创建
  factory GradeStats.fromJson(Map<String, dynamic> json) {
    final unresolvedJson = json['unresolved'];
    return GradeStats(
      caliber: json['caliber'] as String? ?? 'max',
      courseCount: (json['courseCount'] as num?)?.toInt() ?? 0,
      countedRowCount: (json['countedRowCount'] as num?)?.toInt() ?? 0,
      totalCredits: (json['totalCredits'] as num?)?.toDouble(),
      earnedCredits: (json['earnedCredits'] as num?)?.toDouble(),
      gpa: (json['gpa'] as num?)?.toDouble(),
      averageScore: (json['averageScore'] as num?)?.toDouble(),
      unresolved: unresolvedJson is List
          ? unresolvedJson
              .whereType<Map>()
              .map((e) => GradeRow.fromJson(e.cast<String, dynamic>()))
              .toList()
          : const [],
    );
  }

  /// 转换为后端 JSON（用于客户端缓存）
  Map<String, dynamic> toJson() {
    return {
      'caliber': caliber,
      'courseCount': courseCount,
      'countedRowCount': countedRowCount,
      'totalCredits': totalCredits,
      'earnedCredits': earnedCredits,
      'gpa': gpa,
      'averageScore': averageScore,
      'unresolved': unresolved.map((e) => e.toJson()).toList(),
    };
  }
}
