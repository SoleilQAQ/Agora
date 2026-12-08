import '../models/grade.dart';

/// 无学期信息的课程归入该分组
const String unknownSemester = '未知学期';

/// 课程归属学期：优先 counted，其次第一条有学期的 attempt
String semesterOf(CourseGrade course) {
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
  return unknownSemester;
}

/// 学期倒序，未知学期放最后
int compareSemesters(String a, String b) {
  if (a == unknownSemester && b == unknownSemester) return 0;
  if (a == unknownSemester) return 1;
  if (b == unknownSemester) return -1;
  return b.compareTo(a);
}

/// 按学期分组，一门课只出现在一个学期
Map<String, List<CourseGrade>> groupCoursesBySemester(
  List<CourseGrade> courses,
) {
  final groups = <String, List<CourseGrade>>{};
  for (final course in courses) {
    groups.putIfAbsent(semesterOf(course), () => []).add(course);
  }
  final sortedKeys = groups.keys.toList()..sort(compareSemesters);
  return {for (final key in sortedKeys) key: groups[key]!};
}
