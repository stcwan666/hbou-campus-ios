/// 河北东方学院定制版常量，与 Android 版 HBOUCampus 保持一致。
class HbouConfig {
  static const String baseUrl = 'http://219.148.95.56:10000';
  static const String communityUrl =
      'https://hbou-campus-forum.app.workbuddy.host/?sharecode=7VPOAU7P6T&v=1.3.14-ios';
  static const String usageEventsEndpoint =
      'https://hbou-campus-forum.app.workbuddy.host/.cloud/database/rest/usage_events';
  static const String accessKey =
      'wbpk_yO25HzORODceJirkAyQOo5_GdFesJ4c0KVHE7Keyro8H2RRljc8VWc7';

  /// HBOU 十节作息（与 data/model/PeriodPresets.kt 的 HBOU 一致）。
  static const List<String> periodTimes = [
    '08:10–08:55',
    '09:05–09:50',
    '10:10–10:55',
    '11:05–11:50',
    '14:00–14:45',
    '14:55–15:40',
    '16:00–16:45',
    '16:55–17:40',
    '19:00–19:45',
    '19:55–20:40',
  ];

  /// 校历回落值：2026-2027 学年第一学期第 1 周周一。
  static final DateTime fallbackTermStart = DateTime(2026, 8, 31);
  static const int fallbackTotalWeeks = 20;
}
