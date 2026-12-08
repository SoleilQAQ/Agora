import 'package:agora/models/grade.dart';
import 'package:agora/utils/grade_grouping.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row({
  String code = 'C1',
  String? semester,
  double? score,
  int ordinal = 0,
}) => {
  'courseCode': code,
  'courseName': '课程$code',
  'credit': 2,
  'score': score?.toString(),
  'scoreValue': score,
  'semester': semester,
  'rowOrdinal': ordinal,
  'countedInDenominator': score != null,
  'passed': score == null ? null : score >= 60,
};

Map<String, dynamic> _fixture() => {
  'success': true,
  'caliber': 'max',
  'semester': '',
  'headers': ['课程代码', '成绩'],
  'rows': [
    {'课程代码': 'C1', '成绩': '90'},
  ],
  'row_count': 1,
  'courses': [
    {
      'courseCode': 'C1',
      'courseName': '课程C1',
      'credit': 2,
      'attemptCount': 2,
      'counted': _row(semester: '2025-2026-1', score: 90, ordinal: 1),
      'attempts': [
        _row(semester: '2024-2025-2', score: 50),
        _row(semester: '2025-2026-1', score: 90, ordinal: 1),
      ],
    },
    {
      'courseCode': 'C2',
      'courseName': '课程C2',
      'attemptCount': 1,
      'counted': null,
      'attempts': [_row(code: 'C2', semester: '2024-2025-2')],
    },
    {
      'courseCode': 'C3',
      'attemptCount': 1,
      'counted': null,
      'attempts': [_row(code: 'C3')],
    },
  ],
  'stats': {
    'caliber': 'max',
    'courseCount': 67,
    'countedRowCount': 67,
    'totalCredits': 145.5,
    'earnedCredits': 145.5,
    'gpa': 2.8172,
    'averageScore': 80.0896,
    'unresolved': [_row(code: 'C2', semester: '2024-2025-2')],
  },
  'cached': true,
  'fallback': false,
};

void main() {
  group('GradesData.fromJson', () {
    test('max 口径 stats 原样透传', () {
      final data = GradesData.fromJson(_fixture());
      expect(data.caliber, 'max');
      expect(data.stats.courseCount, 67);
      expect(data.stats.totalCredits, 145.5);
      expect(data.stats.gpa, closeTo(2.8172, 1e-9));
      expect(data.stats.averageScore, closeTo(80.0896, 1e-9));
      expect(data.stats.unresolved, hasLength(1));
      expect(data.courses, hasLength(3));
      expect(data.cached, isTrue);
      expect(data.isEmpty, isFalse);
    });

    test('counted 为 null', () {
      final c2 = GradesData.fromJson(_fixture()).courses[1];
      expect(c2.counted, isNull);
      expect(c2.attempts, hasLength(1));
      expect(c2.credit, isNull);
    });

    test('stats 为 null 或缺失时回退为空统计', () {
      for (final value in [null, 'bad']) {
        final json = _fixture()..['stats'] = value;
        final data = GradesData.fromJson(json);
        expect(data.stats.courseCount, 0);
        expect(data.stats.gpa, isNull);
        expect(data.stats.caliber, 'max');
      }
      final missing = _fixture()..remove('stats');
      expect(GradesData.fromJson(missing).stats.averageScore, isNull);
    });

    test('toJson 往返一致', () {
      final data = GradesData.fromJson(_fixture());
      final again = GradesData.fromJson(data.toJson());
      expect(again.toJson(), data.toJson());
    });

    test('非法字段容错', () {
      final data = GradesData.fromJson({
        'courses': 'x',
        'rows': [1, {}],
      });
      expect(data.success, isFalse);
      expect(data.courses, isEmpty);
      expect(data.rows, hasLength(1));
      expect(data.rowCount, 1);
    });
  });

  group('学期分组', () {
    final courses = GradesData.fromJson(_fixture()).courses;

    test('优先 counted 学期，其次 attempts，缺失归未知', () {
      expect(semesterOf(courses[0]), '2025-2026-1');
      expect(semesterOf(courses[1]), '2024-2025-2');
      expect(semesterOf(courses[2]), unknownSemester);
    });

    test('学期倒序、未知学期最后、一门课只出现一次', () {
      final groups = groupCoursesBySemester(courses);
      expect(groups.keys.toList(), [
        '2025-2026-1',
        '2024-2025-2',
        unknownSemester,
      ]);
      final total = groups.values.fold<int>(0, (s, l) => s + l.length);
      expect(total, courses.length);
    });

    test('空列表', () {
      expect(groupCoursesBySemester(const []), isEmpty);
    });
  });
}
