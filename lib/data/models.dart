import 'package:hbou_campus_ios/data/hbou_config.dart';

/// 学期标识，例如 2026-2027 学年第 1 学期 -> (2026, 1)。
class TermSpec {
  final int xnm;
  final int term;

  const TermSpec(this.xnm, this.term);

  String get value => '$xnm-${xnm + 1}-$term';

  String get label => '$xnm-${xnm + 1} 学年第 $term 学期';

  static TermSpec? parse(String raw) {
    final m = RegExp(r'^(\d{4})-(\d{4})-([1-3])$').firstMatch(raw.trim());
    if (m == null) return null;
    final xnm = int.parse(m.group(1)!);
    if (int.parse(m.group(2)!) != xnm + 1) return null;
    return TermSpec(xnm, int.parse(m.group(3)!));
  }

  /// 按当前日期推断学期（读不到教务教学周历时的回落）。
  static TermSpec autoTerm([DateTime? now]) {
    final d = now ?? DateTime.now();
    final year = d.month >= 8 ? d.year : d.year - 1;
    return TermSpec(year, d.month >= 8 ? 1 : 2);
  }

  @override
  bool operator ==(Object other) =>
      other is TermSpec && other.xnm == xnm && other.term == term;

  @override
  int get hashCode => Object.hash(xnm, term);
}

class TermOption {
  final String value;
  final String label;
  final bool selected;

  const TermOption(this.value, this.label, this.selected);

  TermSpec? get spec => TermSpec.parse(value);
}

class CalendarInfo {
  final DateTime startDate;
  final int totalWeeks;

  const CalendarInfo(this.startDate, this.totalWeeks);
}

/// 一条课程块：day 1=周一…7=周日，start/end 为节次（1..10）。
class CourseBlock {
  final String name;
  final String place;
  final String teacher;
  final String campus;
  final int day;
  final int start;
  final int end;
  final List<int> weeks;
  final String weeksText;

  const CourseBlock({
    required this.name,
    required this.place,
    required this.teacher,
    required this.campus,
    required this.day,
    required this.start,
    required this.end,
    required this.weeks,
    required this.weeksText,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'place': place,
    'teacher': teacher,
    'campus': campus,
    'day': day,
    'start': start,
    'end': end,
    'weeks': weeks,
    'weeksText': weeksText,
  };

  factory CourseBlock.fromJson(Map<String, dynamic> j) => CourseBlock(
    name: (j['name'] as String?) ?? '',
    place: (j['place'] as String?) ?? '',
    teacher: (j['teacher'] as String?) ?? '',
    campus: (j['campus'] as String?) ?? '',
    day: (j['day'] as num?)?.toInt() ?? 1,
    start: (j['start'] as num?)?.toInt() ?? 1,
    end: (j['end'] as num?)?.toInt() ?? 1,
    weeks: ((j['weeks'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .toList(),
    weeksText: (j['weeksText'] as String?) ?? '',
  );

  bool runsOnWeek(int week) => weeks.isEmpty || weeks.contains(week);

  String get timeLabel {
    final s = start - 1;
    final e = end - 1;
    if (s < 0 || s >= HbouConfig.periodTimes.length) return '$start-$end 节';
    if (e >= HbouConfig.periodTimes.length) return HbouConfig.periodTimes[s];
    return '${HbouConfig.periodTimes[s].split('–').first}–'
        '${HbouConfig.periodTimes[e].split('–').last}';
  }
}

class QiangzhiSchedule {
  final String html;
  final TermSpec term;
  final DateTime? startDate;
  final int? totalWeeks;

  const QiangzhiSchedule({
    required this.html,
    required this.term,
    this.startDate,
    this.totalWeeks,
  });
}

class ScheduleSnapshot {
  final TermSpec term;
  final DateTime termStart;
  final int totalWeeks;
  final List<CourseBlock> courses;
  final DateTime syncedAt;

  const ScheduleSnapshot({
    required this.term,
    required this.termStart,
    required this.totalWeeks,
    required this.courses,
    required this.syncedAt,
  });

  int currentWeek([DateTime? now]) {
    final d = now ?? DateTime.now();
    final monday = DateTime(termStart.year, termStart.month, termStart.day);
    final days = d.difference(monday).inDays;
    return (days ~/ 7) + 1;
  }

  Map<String, dynamic> toJson() => {
    'term': term.value,
    'termStart': termStart.toIso8601String().substring(0, 10),
    'totalWeeks': totalWeeks,
    'courses': courses.map((c) => c.toJson()).toList(),
    'syncedAt': syncedAt.toIso8601String(),
  };

  factory ScheduleSnapshot.fromJson(Map<String, dynamic> j) {
    final term =
        TermSpec.parse((j['term'] as String?) ?? '') ?? TermSpec.autoTerm();
    return ScheduleSnapshot(
      term: term,
      termStart: DateTime.parse(
        (j['termStart'] as String?) ??
            HbouConfig.fallbackTermStart.toIso8601String().substring(0, 10),
      ),
      totalWeeks:
          (j['totalWeeks'] as num?)?.toInt() ?? HbouConfig.fallbackTotalWeeks,
      courses: ((j['courses'] as List?) ?? const [])
          .map((e) => CourseBlock.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      syncedAt:
          DateTime.tryParse((j['syncedAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}
