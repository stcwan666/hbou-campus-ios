import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' show parse;
import 'package:hbou_campus_ios/data/hbou_config.dart';
import 'package:hbou_campus_ios/data/models.dart';
import 'package:hbou_campus_ios/data/qiangzhi_parser.dart';

/// 河北东方学院强智教务客户端，移植自 QiangzhiClient.kt。
/// 会话 Cookie 仅保存在内存；账号密码保存在本地偏好设置以便自动重登。
class QiangzhiClient {
  final String base;
  final Map<String, String> _cookies = {};
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);

  QiangzhiClient({String? baseUrl}) : base = baseUrl ?? HbouConfig.baseUrl;

  String lastResult = '';
  bool get signedIn => _cookies.isNotEmpty;

  void clear() {
    _cookies.clear();
    lastResult = '';
  }

  void dispose() => _http.close(force: true);

  static String _b64(String s) => base64Encode(utf8.encode(s));

  Uri _resolve(String path) {
    final u = Uri.parse(base + path);
    final origin = Uri.parse(base);
    if (u.scheme != origin.scheme ||
        u.host != origin.host ||
        u.port != origin.port) {
      throw const FormatException('教务链接超出当前学校范围');
    }
    return u;
  }

  String _cookieHeader() =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  void _saveCookies(HttpClientResponse r) {
    for (final raw in r.headers['set-cookie'] ?? const <String>[]) {
      final pair = raw.split(';').first.trim();
      final idx = pair.indexOf('=');
      if (idx <= 0) continue;
      final k = pair.substring(0, idx).trim();
      final v = pair.substring(idx + 1).trim();
      if (v.isEmpty || v.toLowerCase() == 'deleted') {
        _cookies.remove(k);
      } else {
        _cookies[k] = v;
      }
    }
  }

  Future<String> _request(
    String path, {
    Map<String, String>? form,
    String? referer,
  }) async {
    var target = _resolve(path);
    var body = form;
    for (var hop = 0; hop < 6; hop++) {
      final req = await _http.openUrl(body == null ? 'GET' : 'POST', target);
      req.followRedirects = false;
      req.headers.set(
        'User-Agent',
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148',
      );
      if (referer != null && referer.isNotEmpty) {
        req.headers.set('Referer', _resolve(referer).toString());
      }
      final ck = _cookieHeader();
      if (ck.isNotEmpty) req.headers.set('Cookie', ck);
      if (body != null) {
        req.headers.set(
          'Content-Type',
          'application/x-www-form-urlencoded; charset=UTF-8',
        );
        req.write(Uri(queryParameters: body).query);
      }
      final r = await req.close().timeout(const Duration(seconds: 40));
      _saveCookies(r);
      if (r.statusCode >= 300 && r.statusCode < 400) {
        final loc = r.headers.value('location');
        r.drain<void>();
        if (loc == null || loc.isEmpty) throw '学校返回空跳转';
        if (r.statusCode == 307 || r.statusCode == 308) {
          throw '教务提交被重定向';
        }
        final next = target.resolve(loc);
        target = _resolve(next.toString().replaceFirst(base, ''));
        body = null;
        continue;
      }
      final bytes = await r.expand((c) => c).toList();
      final text = utf8.decode(bytes, allowMalformed: true);
      if (r.statusCode < 200 || r.statusCode >= 300) {
        throw '教务请求失败（HTTP ${r.statusCode}）';
      }
      return text.replaceFirst('\uFEFF', '');
    }
    throw '教务页面跳转过多';
  }

  /// 登录：POST /jsxsd/xk/LoginToXk，encoded=base64(学号)%%%base64(密码)。
  Future<void> login(String account, String password) async {
    final acc = account.trim();
    if (acc.isEmpty || password.isEmpty) throw '账号和密码不能为空';
    clear();
    try {
      await _request('/jsxsd/');
      final body = await _request(
        '/jsxsd/xk/LoginToXk',
        form: {
          'loginMethod': 'LoginToXk',
          'userAccount': acc,
          'userPassword': '',
          'encoded': '${_b64(acc)}%%%${_b64(password)}',
        },
        referer: '/jsxsd/',
      );
      if (QiangzhiParser.looksLikeLogin(body)) {
        final doc = parse(body);
        final msg = doc.querySelector('#showMsg')?.text.trim() ?? '';
        throw msg.isEmpty ? '学号或密码错误，或教务系统拒绝登录' : msg;
      }
      if (!signedIn) throw '登录失败，未建立有效会话';
      lastResult = '强智教务登录成功';
    } catch (e) {
      lastResult = e.toString();
      rethrow;
    }
  }

  Future<QiangzhiSchedule> schedule(
    String account,
    String password, {
    TermSpec? wanted,
  }) async {
    if (!signedIn) await login(account, password);
    var initial = await _fetchTimetable();
    if (QiangzhiParser.looksLikeLogin(initial)) {
      await login(account, password);
      initial = await _fetchTimetable();
    }
    if (QiangzhiParser.looksLikeLogin(initial)) {
      throw '教务登录已失效，请重新登录';
    }

    final options = QiangzhiParser.termOptions(initial);
    if (options.isEmpty) throw '未读取到学期列表，请确认已登录教务系统';
    final defaultOption = options.firstWhere(
      (o) => o.selected,
      orElse: () => options.first,
    );
    final chosen = wanted == null
        ? defaultOption
        : options.firstWhere(
            (o) => o.value == wanted.value,
            orElse: () => throw '教务系统没有 ${wanted.label} 的课表',
          );
    final target = chosen.value;
    final posted = await _postTimetable(initial, target);
    if (posted == null) throw '读取整学期课表失败，请稍后重试';
    final confirmed = QiangzhiParser.termOptions(posted)
        .where((o) => o.selected)
        .toList();
    if (confirmed.isEmpty || confirmed.first.value != target) {
      throw '教务返回的学期与所选学期不一致，已停止导入';
    }
    if (!QiangzhiParser.hasTimetable(posted)) {
      throw '教务课表页面无法识别，请稍后重试';
    }
    final calendar = await _fetchCalendar(target);
    final term = TermSpec.parse(target) ?? wanted ?? TermSpec.autoTerm();
    return QiangzhiSchedule(
      html: posted,
      term: term,
      startDate: calendar?.startDate,
      totalWeeks: calendar?.totalWeeks,
    );
  }

  Future<String> _fetchTimetable() => _request('/jsxsd/xskb/xskb_list.do');

  Future<String?> _postTimetable(String initialHtml, String target) async {
    final fields = QiangzhiParser.formFields(initialHtml);
    if ((fields['kbjcmsid'] ?? '').trim().isEmpty) {
      fields['kbjcmsid'] = QiangzhiParser.selectValue(initialHtml, 'kbjcmsid');
    }
    if ((fields['kbjcmsid'] ?? '').trim().isEmpty) return null;
    fields['xnxq01id'] = target;
    fields['zc'] = '';
    fields['sfFD'] = '1';
    fields['demo'] = '';
    fields['cj0701id'] = '';
    try {
      final posted = await _request(
        '/jsxsd/xskb/xskb_list.do',
        form: fields,
        referer: '/jsxsd/xskb/xskb_list.do',
      );
      if (QiangzhiParser.looksLikeLogin(posted)) return null;
      if (!QiangzhiParser.hasTimetable(posted)) return null;
      return posted;
    } catch (_) {
      return null;
    }
  }

  Future<CalendarInfo?> _fetchCalendar(String termValue) async {
    try {
      final html = await _request(
        '/jsxsd/jxzl/jxzl_query',
        form: {'xnxq01id': termValue},
      );
      if (QiangzhiParser.looksLikeLogin(html)) return null;
      return QiangzhiParser.parseCalendar(html);
    } catch (_) {
      return null;
    }
  }
}
