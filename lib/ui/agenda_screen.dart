import 'package:flutter/material.dart';
import 'package:hbou_campus_ios/data/models.dart';

/// 今日日程：按节次列出当天课程。
class AgendaScreen extends StatelessWidget {
  final ScheduleSnapshot? snapshot;
  final VoidCallback onSync;
  final bool syncing;

  const AgendaScreen({
    super.key,
    required this.snapshot,
    required this.onSync,
    required this.syncing,
  });

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final week = s?.currentWeek() ?? 1;
    final day = DateTime.now().weekday;
    final courses =
        s == null
              ? <CourseBlock>[]
              : s.courses
                    .where((c) => c.day == day && c.runsOnWeek(week))
                    .toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '今日日程',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s == null
                            ? '尚未同步课表'
                            : '第 $week 周 · 星期${'一二三四五六日'[day - 1]}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                if (syncing)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  IconButton.filledTonal(
                    onPressed: onSync,
                    icon: const Icon(Icons.refresh),
                    tooltip: '同步课表',
                  ),
              ],
            ),
          ),
        ),
        if (courses.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.coffee_outlined, size: 48, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('今天没有课，好好休息', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate((_, i) {
              final c = courses[i];
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: Card(
                  elevation: 0,
                  color: const Color(0xFFF5F7FF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Container(
                      width: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF465FFF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${c.start}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    title: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      [
                        c.timeLabel,
                        if (c.place.isNotEmpty) c.place,
                        if (c.teacher.isNotEmpty) c.teacher,
                      ].join(' · '),
                    ),
                  ),
                ),
              );
            }, childCount: courses.length),
          ),
      ],
    );
  }
}
