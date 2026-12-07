/// 成绩模型
library;

/// 等级制成绩的教务口径
///
/// 绩点为教务实测值：优 4.5 / 合格 4.0 / 良 3.5 / 中 2.5。
/// 注意：「良」的绩点低于「合格」，这是教务的真实口径，不是笔误。
/// 模型层只描述等级与绩点，颜色等展示逻辑由界面层据此决定。
enum GradeLevel {
  /// 优
  excellent('优', 4.5),

  /// 合格
  qualified('合格', 4.0),

  /// 良
  good('良', 3.5),

  /// 中
  medium('中', 2.5),

  /// 不及格
  failed('不及格', 0.0);

  const GradeLevel(this.label, this.gpa);

  /// 标准标签
  final String label;

  /// 教务口径绩点
  final double gpa;

  /// 成绩文本到等级的映射（含常见同义写法）
  static final Map<String, GradeLevel> _byLabel = {
    '优': excellent,
    '优秀': excellent,
    '合格': qualified,
    '及格': qualified,
    '良': good,
    '良好': good,
    '中': medium,
    '中等': medium,
    '不及格': failed,
    '不合格': failed,
    '差': failed,
  };

  /// 根据成绩文本解析等级；非等级制成绩返回 null
  static GradeLevel? fromScore(String score) => _byLabel[score];
}

/// 单门课程成绩
class Grade {
  /// 课程名称
  final String courseName;

  /// 课程代码
  final String? courseCode;

  /// 成绩
  final String score;

  /// 绩点
  final double? gpa;

  /// 学分
  final double credit;

  /// 课程性质（必修/选修）
  final String? courseType;

  /// 考试性质（正常/补考/重修）
  final String? examType;

  /// 学期
  final String? semester;

  /// 教师
  final String? teacher;

  const Grade({
    required this.courseName,
    this.courseCode,
    required this.score,
    this.gpa,
    required this.credit,
    this.courseType,
    this.examType,
    this.semester,
    this.teacher,
  });

  /// 等级制成绩的等级；百分制或未知值返回 null
  GradeLevel? get level => GradeLevel.fromScore(score);

  /// 是否及格
  bool get isPassed {
    // 已知的等级制成绩：按等级判断
    final gradeLevel = level;
    if (gradeLevel != null) {
      return gradeLevel != GradeLevel.failed;
    }

    // 百分制成绩
    final numScore = double.tryParse(score);
    if (numScore != null) {
      return numScore >= 60;
    }

    // 未知的非数字成绩不再默认及格：优先参考绩点。
    // 只有绩点也缺失时才沿用旧的兜底（视为及格），
    // 避免上游漏传绩点时把正常课程误判为挂科。
    if (gpa != null) {
      return gpa! > 0;
    }
    return true;
  }

  /// 参与平均分计算的分数（教务口径）
  ///
  /// 百分制直接取数字；等级制按「绩点 × 10 + 50」折算
  /// （如「优」且绩点 4.5 → 95）。该值只用于汇总计算，
  /// 不应替换成绩列表中展示的原始成绩文本。
  /// 两者都无法换算时返回 null，该行不计入平均分。
  double? get scoreForAverage {
    final numScore = double.tryParse(score);
    if (numScore != null) return numScore;

    if (level != null && gpa != null) {
      return gpa! * 10 + 50;
    }
    return null;
  }

  /// 按教务口径计算一组成绩的平均分
  ///
  /// 计入行按行算术平均（不按学分加权）；缺考/缓考等成绩为 "0"
  /// 的行照常计入。[grades] 中无法换算为分数的行会被跳过。
  static double? averageScoreOf(Iterable<Grade> grades) {
    var count = 0;
    var total = 0.0;
    for (final grade in grades) {
      final value = grade.scoreForAverage;
      if (value != null) {
        total += value;
        count++;
      }
    }
    return count > 0 ? total / count : null;
  }

  /// 从 JSON 创建
  factory Grade.fromJson(Map<String, dynamic> json) {
    return Grade(
      courseName: json['courseName'] as String,
      courseCode: json['courseCode'] as String?,
      score: json['score'] as String,
      gpa: (json['gpa'] as num?)?.toDouble(),
      credit: (json['credit'] as num).toDouble(),
      courseType: json['courseType'] as String?,
      examType: json['examType'] as String?,
      semester: json['semester'] as String?,
      teacher: json['teacher'] as String?,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'courseName': courseName,
      'courseCode': courseCode,
      'score': score,
      'gpa': gpa,
      'credit': credit,
      'courseType': courseType,
      'examType': examType,
      'semester': semester,
      'teacher': teacher,
    };
  }

  @override
  String toString() {
    return 'Grade(courseName: $courseName, score: $score, credit: $credit)';
  }
}

/// 学期成绩汇总
class SemesterGrades {
  /// 学期
  final String semester;

  /// 成绩列表
  final List<Grade> grades;

  const SemesterGrades({required this.semester, required this.grades});

  /// 学期总学分
  double get totalCredits {
    return grades.fold(0.0, (sum, g) => sum + g.credit);
  }

  /// 学期已获学分（及格的课程）
  double get earnedCredits {
    return grades
        .where((g) => g.isPassed)
        .fold(0.0, (sum, g) => sum + g.credit);
  }

  /// 学期平均绩点
  double? get averageGpa {
    final gradesWithGpa = grades.where((g) => g.gpa != null).toList();
    if (gradesWithGpa.isEmpty) return null;

    var totalPoints = 0.0;
    var totalCredits = 0.0;

    for (final grade in gradesWithGpa) {
      totalPoints += grade.gpa! * grade.credit;
      totalCredits += grade.credit;
    }

    return totalCredits > 0 ? totalPoints / totalCredits : null;
  }

  /// 学期平均成绩（教务口径：计入行按行算术平均）
  double? get averageScore => Grade.averageScoreOf(grades);

  /// 从 JSON 创建
  factory SemesterGrades.fromJson(Map<String, dynamic> json) {
    return SemesterGrades(
      semester: json['semester'] as String,
      grades: (json['grades'] as List<dynamic>)
          .map((e) => Grade.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'semester': semester,
      'grades': grades.map((g) => g.toJson()).toList(),
    };
  }
}
