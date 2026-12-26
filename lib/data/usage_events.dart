import 'dart:convert';

import 'package:hbou_campus_ios/data/hbou_config.dart';
import 'package:hbou_campus_ios/data/store.dart';
import 'package:http/http.dart' as http;

/// 匿名使用统计：与 Android 版复用同一张 usage_events 表，无界面、失败静默。
class UsageEvents {
  final AppStore store;

  UsageEvents(this.store);

  Future<void> report(String eventName, String module) async {
    if (!store.usageEnabled) return;
    try {
      await http
          .post(
            Uri.parse(HbouConfig.usageEventsEndpoint),
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'x-wb-webapp-access-key': HbouConfig.accessKey,
            },
            body: jsonEncode({
              'event_name': eventName,
              'anon_id': store.anonId,
              'app_version': '1.3.14-ios',
              'module': module,
              'result': 'ok',
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      // 静默，绝不影响 App 功能
    }
  }
}
