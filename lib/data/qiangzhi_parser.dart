import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:hbou_campus_ios/data/models.dart';

/// 河北东方学院强智教务（jsxsd）课表 HTML 解析，移植自 QiangzhiCourseParser.kt。
class QiangzhiParser {
  static final RegExp _timetableId = RegExp(
    r'''id\s*=\s*["'](?:timetable|kbtable)["']''',
    caseSensitive: false,
  );
  static final RegExp _blockSeparator = RegExp(
    r'''[-—–－]{5,}\s*(?:<br\s*/?>)?\s*''',
    caseSensitive: false,
  );
  static final RegExp _bracket = RegExp(r'\[([^\]]*)\]');
  static final RegExp _plainSection = RegExp(
    r'(\d{1,2})\s*[-~—–至到]\s*(\d{1,2})\s*节',
  );
  static final RegExp _anyWeekExpression = RegExp(
    r'\d{1,2}(?:\s*[-~—–至到]\s*\d{1,2})?\s*[周]?(?:\s*[（(][^）)]*[）)])?',
  );

  static const Map<String, int> _cnNum = {
    '一': 1,
    '二': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
  };

  static bool hasTimetable(String html) => _timetableId.hasMatch(html);

  static bool looksLikeLogin(String html) {
    final head = html.trimLeft().substring(
      0,
      html.length > 6000 ? 6000 : html.length,
    );
    if (head.startsWith('{')) {
      return head.contains('请先登录') ||
          head.contains('登录超时') ||
          head.contains('重新登录');
    }
    return head.contains('name="loginForm"') ||
        head.contains("name='loginForm'") ||
        head.contains('LoginToXk') ||
        (head.contains('name="userAccount"') &&
            head.contains('name="userPassword"')) ||
        head.contains('id="showMsg"');
  }

  static List<TermOption> termOptions(String html) {
    final doc = html_parser.parse(html);
    final select = doc.querySelector("select[name='xnxq01id']");
    if (select == null) return const [];
    final out = <TermOption>[];
    for (final o in select.querySelectorAll('option')) {
      final v = o.attributes['value']?.trim() ?? '';
      if (TermSpec.parse(v) == null) continue;
      out.add(
        TermOption(v, o.text.trim(), o.attributes.containsKey('selected')),
      );
    }
    return out;
  }

  static String selectValue(String html, String name) {
    final doc = html_parser.parse(html);
    final select = doc.querySelector("select[name='$name']");
    if (select == null) return '';
    final picked =
        select.querySelector('option[selected]') ??
        select.querySelector('option');
    return picked?.attributes['value']?.trim() ?? '';
  }

  static Map<String, String> formFields(String html) {
    final doc = html_parser.parse(html);
    dom.Element? form;
    for (final f in doc.querySelectorAll('form')) {
      if ((f.attributes['action'] ?? '').toLowerCase().contains('xskb_list')) {
        form = f;
        break;
      }
    }
    form ??= doc.getElementById('Form1') ?? doc.querySelector('form');
    if (form == null) return {};
    final out = <String, String>{};
    for (final el in form.querySelectorAll('input[name]')) {
      final type = (el.attributes['type'] ?? '').toLowerCase();
      if (const {'button', 'submit', 'reset', 'image'}.contains(type)) continue;
      if (const {'checkbox', 'radio'}.contains(type) &&
          !el.attributes.containsKey('checked')) {
        continue;
      }
      out[el.attributes['name']!] = el.attributes['value'] ?? '';
    }
    for (final s in form.querySelectorAll('select[name]')) {
      final options = s.querySelectorAll('option');
      dom.Element? picked;
      for (final o in options) {
        if (o.attributes.containsKey('selected')) {
          picked = o;
          break;
        }
      }
      picked ??= options.isNotEmpty ? options.first : null;
      out[s.attributes['name']!] = picked?.attributes['value'] ?? '';
    }
    return out;
  }

  static CalendarInfo? parseCalendar(String html) {
    final doc = html_parser.parse(html);
    final table = doc.getElementById('kbtable');
    if (table == null) return null;
    final date = RegExp(r'(\d{4})\D+(\d{1,2})\D+(\d{1,2})');
    DateTime? start;
    var maxWeek = 0;
    for (final row in table.querySelectorAll('tr')) {
      final cells = row.children
          .where((e) => e.localName == 'td' || e.localName == 'th')
          .toList();
      if (cells.length < 2) continue;
      final week = int.tryParse(cells[0].text.trim());
      if (week == null || week < 1 || week > 60) continue;
      if (week > maxWeek) maxWeek = week;
      final source = (cells[1].attributes['title'] ?? '').trim().isEmpty
          ? cells[1].text
          : cells[1].attributes['title']!;
      final m = date.firstMatch(source);
      if (m == null) continue;
      final d = DateTime.tryParse(
        '${m.group(1)!.padLeft(4, '0')}-${m.group(2)!.padLeft(2, '0')}-'
        '${m.group(3)!.padLeft(2, '0')}',
      );
      if (d == null) continue;
      if (week == 1) start = d;
    }
    if (start == null || maxWeek < 1) return null;
    return CalendarInfo(start, maxWeek);
  }

  static List<CourseBlock> parse(String html) {
    final doc = html_parser.parse(html);
    final table =
        doc.getElementById('timetable') ?? doc.getElementById('kbtable');
    if (table == null) return const [];
    final result = <String, _Candidate>{};
    for (final tr in table.querySelectorAll('tr')) {
      final cells = tr.children
          .where((e) => e.localName == 'td' || e.localName == 'th')
          .toList();
      if (cells.length < 3) continue;
      final range = parsePeriodLabel(cells[0].text);
      if (range == null) continue;
      for (var i = 0; i < cells.length - 1 && i < 7; i++) {
        final day = i + 1;
        for (final c in _readCell(cells[i + 1], day, range)) {
          final key = [
            c.name,
            '$day',
            '${c.start}',
            '${c.end}',
            c.weeks.join(','),
            c.place,
            c.teacher,
          ].join('|');
          result.putIfAbsent(key, () => c);
        }
      }
    }
    final list = result.values.toList()
      ..sort((a, b) {
        final d = a.day.compareTo(b.day);
        if (d != 0) return d;
        final s = a.start.compareTo(b.start);
        if (s != 0) return s;
        return a.name.compareTo(b.name);
      });
    return list
        .map(
          (c) => CourseBlock(
            name: c.name,
            place: c.place,
            teacher: c.teacher,
            campus: c.campus,
            day: c.day,
            start: c.start,
            end: c.end,
            weeks: c.weeks,
            weeksText: c.weeksText,
          ),
        )
        .toList();
  }

  static List<_Candidate> _readCell(dom.Element cell, int day, List<int> row) {
    final divs = cell.querySelectorAll('div.kbcontent');
    final sources = divs.isNotEmpty
        ? divs.map((d) => d.innerHtml).toList()
        : [cell.innerHtml];
    final chosen = <String, _Candidate>{};
    for (final source in sources) {
      for (final raw in source.split(_blockSeparator)) {
        if (raw.trim().isEmpty) continue;
        final c = _parseBlock(raw, day, row);
        if (c == null) continue;
        final key = '${c.name}|${c.weeks.join(',')}';
        final prev = chosen[key];
        if (prev == null || c.score > prev.score) chosen[key] = c;
      }
    }
    return chosen.values.toList();
  }

  static _Candidate? _parseBlock(String raw, int day, List<int> row) {
    final frag = html_parser.parseFragment(raw);
    final fonts = <String, String>{};
    for (final f in frag.querySelectorAll('font[title]')) {
      final title = f.attributes['title']?.trim() ?? '';
      if (title.isNotEmpty) {
        fonts[title] = f.text.replaceAll('\u00a0', ' ').trim();
      }
    }
    String value(bool Function(String) predicate) {
      for (final e in fonts.entries) {
        if (predicate(e.key)) return e.value.trim();
      }
      return '';
    }

    final plainFont =
        frag.querySelector('font:not([title]):not([name])')?.text.trim() ?? '';
    final clone = html_parser.parseFragment(raw);
    for (final f in clone.querySelectorAll('font[title], font[name]')) {
      f.remove();
    }
    var name = plainFont.isEmpty
        ? (clone.text ?? '').replaceAll('\u00a0', ' ').trim()
        : plainFont;
    name = name.replaceAll(
      RegExp(r'^[\s◆◇■□▲△▼▽★☆※●○]+|[\s◆◇■□▲△▼▽★☆※●○]+$'),
      '',
    );
    if (name.isEmpty) return null;

    var timeText = value((t) => t.contains('周次') || t.contains('节次'));
    if (timeText.isEmpty) {
      final m = _anyWeekExpression.firstMatch(
        (frag.text ?? '').replaceAll('\u00a0', ' '),
      );
      timeText = m?.group(0)?.trim() ?? '';
    }
    if (timeText.isEmpty) return null;

    final weeks = parseWeeks(timeText);
    if (weeks.isEmpty) return null;

    final explicit = _sectionsFromText(timeText);
    final int start;
    final int end;
    if (explicit != null) {
      start = explicit[0];
      end = explicit[1];
    } else {
      start = row.first;
      end = row.last;
    }
    if (start <= 0 || end < start) return null;

    final teacher = value((t) => t.contains('教师') || t.contains('老师'));
    final building = value((t) => t.contains('教学楼'));
    final room = value((t) => t.contains('教室') || t.contains('地点'));
    final place = () {
      if (building.isNotEmpty && room.isNotEmpty) {
        return room.contains(building) ? room : '$building $room';
      }
      if (room.isNotEmpty) return room;
      return building;
    }();
    final campus = value((t) => t.contains('校区'));
    final score =
        (teacher.isNotEmpty ? 4 : 0) +
        (explicit != null ? 3 : 0) +
        (place.isNotEmpty ? 1 : 0) +
        (end > start ? 1 : 0);

    return _Candidate(
      name: name,
      place: place,
      teacher: teacher,
      campus: campus,
      day: day,
      start: start,
      end: end,
      weeks: weeks,
      weeksText: timeText.replaceAll(_bracket, '').trim(),
      score: score,
    );
  }

  /// 表头节次文字 → [起, 止]。
  static List<int>? parsePeriodLabel(String text) {
    final t = text.replaceAll('\u00a0', ' ').trim();
    final classic = RegExp(r'第?\s*(\d{1,2})\s*[-—~–至到]\s*(\d{1,2})\s*节')
        .firstMatch(t);
    if (classic != null) {
      final a = int.parse(classic.group(1)!);
      final b = int.parse(classic.group(2)!);
      if (a >= 1 && a <= 30 && b >= a && b <= 30) return [a, b];
    }
    final parens = RegExp(
      r'[(（]\s*0*(\d{1,2})\s*[,，、]\s*0*(\d{1,2})\s*小节\s*[)）]',
    ).firstMatch(t);
    if (parens != null) {
      final a = int.parse(parens.group(1)!);
      final b = int.parse(parens.group(2)!);
      if (a >= 1 && a <= 30 && b >= a && b <= 30) return [a, b];
    }
    final loose = RegExp(r'第\s*([一二三四五六七八九十\d]+)\s*大节').firstMatch(t);
    if (loose != null) {
      final raw = loose.group(1)!;
      final n = int.tryParse(raw) ?? _cnNum[raw];
      if (n != null && n >= 1 && n <= 15) return [n * 2 - 1, n * 2];
    }
    final single = RegExp(r'第\s*(\d{1,2})\s*节').firstMatch(t);
    if (single != null) {
      final a = int.parse(single.group(1)!);
      if (a >= 1 && a <= 30) return [a, a];
    }
    return null;
  }

  /// 周次文字 → 升序去重周次列表；支持 1-16(周)、1-8(周),10-16(双)、第1-16周(单)。
  static List<int> parseWeeks(String text) {
    var t = text.replaceAllMapped(_bracket, (_) => ' ');
    t = t.replaceAllMapped(_plainSection, (_) => ' ');
    final out = <int>{};
    for (final part in t.split(RegExp(r'[,，;；、/\n]'))) {
      final p = part.trim();
      if (p.isEmpty) continue;
      final parity = p.contains('单') ? 1 : (p.contains('双') ? 0 : -1);
      var s = p
          .replaceAll('第', '')
          .replaceAll('周', '')
          .replaceAll('节', '')
          .replaceAll('至', '-')
          .replaceAll('到', '-')
          .replaceAll('~', '-')
          .replaceAll('—', '-')
          .replaceAll('–', '-');
      s = s.replaceAll(RegExp(r'[(（][^）)]*[）)]'), ' ');
      final nums = RegExp(r'\d+')
          .allMatches(s)
          .map((m) => int.tryParse(m.group(0)!) ?? 0)
          .where((n) => n > 0)
          .toList();
      if (nums.isEmpty) continue;
      final List<int> range = nums.length >= 2 && s.contains('-')
          ? (() {
              final lo = nums[0] < nums[1] ? nums[0] : nums[1];
              final hi = nums[0] > nums[1] ? nums[0] : nums[1];
              return hi - lo > 520 || hi > 520
                  ? <int>[]
                  : List.generate(hi - lo + 1, (i) => lo + i);
            })()
          : nums;
      for (final w in range) {
        if (w <= 0 || w > 520) continue;
        if (parity >= 0 && w % 2 != parity) continue;
        out.add(w);
      }
    }
    final list = out.toList()..sort();
    return list;
  }

  static List<int>? _sectionsFromText(String text) {
    final br = _bracket.firstMatch(text)?.group(1);
    if (br != null) {
      final nums = RegExp(r'\d{1,2}')
          .allMatches(br)
          .map((m) => int.parse(m.group(0)!))
          .toList();
      if (nums.isNotEmpty) {
        final a = nums.reduce((x, y) => x < y ? x : y);
        final b = nums.reduce((x, y) => x > y ? x : y);
        if (a >= 1 && a <= 30 && b >= a && b <= 30) return [a, b];
      }
    }
    final m = _plainSection.firstMatch(text);
    if (m != null) {
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(2)!);
      if (a >= 1 && a <= 30 && b >= a && b <= 30) return [a, b];
    }
    return null;
  }
}

class _Candidate {
  final String name;
  final String place;
  final String teacher;
  final String campus;
  final int day;
  final int start;
  final int end;
  final List<int> weeks;
  final String weeksText;
  final int score;

  const _Candidate({
    required this.name,
    required this.place,
    required this.teacher,
    required this.campus,
    required this.day,
    required this.start,
    required this.end,
    required this.weeks,
    required this.weeksText,
    required this.score,
  });
}
