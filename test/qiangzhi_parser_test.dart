import 'package:flutter_test/flutter_test.dart';
import 'package:hbou_campus_ios/data/qiangzhi_parser.dart';

void main() {
  test('parseWeeks 支持范围、单双周与多段', () {
    expect(
      QiangzhiParser.parseWeeks('1-16(周)'),
      List.generate(16, (i) => i + 1),
    );
    expect(QiangzhiParser.parseWeeks('1-8(周),10-16(双)'), [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      10,
      12,
      14,
      16,
    ]);
    expect(QiangzhiParser.parseWeeks('第1-16周(单)'), [1, 3, 5, 7, 9, 11, 13, 15]);
    expect(QiangzhiParser.parseWeeks('3,5,9'), [3, 5, 9]);
  });

  test('parsePeriodLabel 识别常见节次表头', () {
    expect(QiangzhiParser.parsePeriodLabel('第1-2节'), [1, 2]);
    expect(QiangzhiParser.parsePeriodLabel('第一大节(01,02小节)'), [1, 2]);
    expect(QiangzhiParser.parsePeriodLabel('第 3 节'), [3, 3]);
  });

  test('parse 读取强智详细课表 #timetable', () {
    const html = '''
      <table id="timetable">
        <tr><th>节次</th><th>周一</th><th>周二</th></tr>
        <tr>
          <td>第1-2节</td>
          <td><div class="kbcontent">
            <font>高等数学</font>
            <font title="教师">张老师</font>
            <font title="教学楼">明科楼</font>
            <font title="教室">1309</font>
            <font title="周次(节次)">1-16(周)[01-02节]</font>
          </div></td>
          <td>&nbsp;</td>
        </tr>
      </table>
    ''';
    final courses = QiangzhiParser.parse(html);
    expect(courses.length, 1);
    expect(courses.first.name, '高等数学');
    expect(courses.first.teacher, '张老师');
    expect(courses.first.place, '明科楼 1309');
    expect(courses.first.day, 1);
    expect(courses.first.start, 1);
    expect(courses.first.end, 2);
    expect(courses.first.weeks.length, 16);
  });

  test('termOptions 与 formFields 读取学期与隐藏字段', () {
    const html = '''
      <form id="Form1" action="/jsxsd/xskb/xskb_list.do">
        <input type="hidden" name="kbjcmsid" value="abc123">
        <select name="xnxq01id">
          <option value="2026-2027-1" selected>2026-2027学年第一学期</option>
          <option value="2026-2027-2">2026-2027学年第二学期</option>
        </select>
      </form>
    ''';
    final opts = QiangzhiParser.termOptions(html);
    expect(opts.length, 2);
    expect(opts.first.value, '2026-2027-1');
    expect(opts.first.selected, true);
    expect(QiangzhiParser.formFields(html)['kbjcmsid'], 'abc123');
  });

  test('looksLikeLogin 识别未登录页面', () {
    expect(
      QiangzhiParser.looksLikeLogin('<form name="loginForm"></form>'),
      true,
    );
    expect(
      QiangzhiParser.looksLikeLogin('<table id="timetable"></table>'),
      false,
    );
  });
}
