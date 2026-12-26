import 'package:flutter/material.dart';
import 'package:hbou_campus_ios/data/hbou_config.dart';
import 'package:hbou_campus_ios/data/models.dart';

/// 周课表：7 天 × HBOU 10 节，支持周次切换与课程详情。
class ScheduleScreen extends StatelessWidget {
  final ScheduleSnapshot? snapshot;
  final int selectedWeek;
  final ValueChanged<int> onWeekChanged;
  final VoidCallback onSync;
  final bool syncing;
  final VoidCallback onLogin;

  const ScheduleScreen({
    super.key,
    required this.snapshot,
    required this.selectedWeek,
    required this.onWeekChanged,
    required this.onSync,
    required this.syncing,
    required this.onLogin,
  });

  static const _days = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    if (s == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 56,
                color: Color(0xFF465FFF),
              ),
              const SizedBox(height: 16),
              const Text(
                '还没有课表',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                '登录河北东方学院教务账号，同步本赛季课表',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onLogin,
                icon: const Icon(Icons.login),
                label: const Text('去登录教务'),
              ),
            ],
          ),
        ),
      );
    }

    final courses = s.courses.where((c) => c.runsOnWeek(selectedWeek)).toList();
    final maxWeeks = s.totalWeeks > 0 ? s.totalWeeks : 20;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.term.label,
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    Text(
                      '第 $selectedWeek 周',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => onWeekChanged(selectedWeek - 1),
                icon: const Icon(Icons.chevron_left),
              ),
              TextButton(
                onPressed: () => onWeekChanged(s.currentWeek()),
                child: const Text('本周'),
              ),
              IconButton(
                onPressed: () => onWeekChanged(selectedWeek + 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LinearProgressIndicator(
            value: (selectedWeek.clamp(1, maxWeeks)) / maxWeeks,
            backgroundColor: const Color(0xFFE9ECF5),
            color: const Color(0xFF465FFF),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 44,
                  child: Column(
                    children: [
                      const SizedBox(height: 34),
                      for (var p = 1; p <= 10; p++)
                        SizedBox(
                          height: 68,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$p',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                HbouConfig.periodTimes[p - 1].split('–').first,
                                style: const TextStyle(
                                  fontSize: 9,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                for (var day = 1; day <= 7; day++)
                  Expanded(
                    child: _DayColumn(
                      day: day,
                      label: _days[day - 1],
                      isToday:
                          DateTime.now().weekday == day &&
                          selectedWeek == s.currentWeek(),
                      courses: courses.where((c) => c.day == day).toList(),
                      onTap: (c) => _showCourse(context, c),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showCourse(BuildContext context, CourseBlock c) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _row(Icons.schedule, '第 ${c.start}–${c.end} 节 · ${c.timeLabel}'),
            if (c.place.isNotEmpty) _row(Icons.place_outlined, c.place),
            if (c.teacher.isNotEmpty) _row(Icons.person_outline, c.teacher),
            if (c.weeksText.isNotEmpty) _row(Icons.repeat, c.weeksText),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF465FFF)),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

class _DayColumn extends StatelessWidget {
  final int day;
  final String label;
  final bool isToday;
  final List<CourseBlock> courses;
  final ValueChanged<CourseBlock> onTap;

  const _DayColumn({
    required this.day,
    required this.label,
    required this.isToday,
    required this.courses,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isToday ? const Color(0xFF465FFF) : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '周$label',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isToday ? Colors.white : Colors.black87,
            ),
          ),
        ),
        Stack(
          children: [
            for (var p = 1; p <= 10; p++)
              Positioned(
                top: (p - 1) * 68.0,
                left: 1,
                right: 1,
                height: 66,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.grey.shade200,
                        width: 0.6,
                      ),
                    ),
                  ),
                ),
              ),
            for (final c in courses)
              Positioned(
                top: (c.start - 1) * 68.0 + 2,
                left: 1,
                right: 1,
                height: (c.end - c.start + 1) * 68.0 - 6,
                child: GestureDetector(
                  onTap: () => onTap(c),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF1FF),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFF465FFF),
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.name,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2B3A8C),
                          ),
                        ),
                        if (c.place.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              c.place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 8,
                                color: Color(0xFF5B68A8),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
