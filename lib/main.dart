import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hbou_campus_ios/data/hbou_config.dart';
import 'package:hbou_campus_ios/data/models.dart';
import 'package:hbou_campus_ios/data/qiangzhi_client.dart';
import 'package:hbou_campus_ios/data/qiangzhi_parser.dart';
import 'package:hbou_campus_ios/data/store.dart';
import 'package:hbou_campus_ios/data/usage_events.dart';
import 'package:hbou_campus_ios/ui/agenda_screen.dart';
import 'package:hbou_campus_ios/ui/community_screen.dart';
import 'package:hbou_campus_ios/ui/profile_screen.dart';
import 'package:hbou_campus_ios/ui/schedule_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.open();
  final usage = UsageEvents(store);
  await usage.report('app_open', 'app');
  runApp(HbouApp(store: store, usage: usage));
}

class HbouApp extends StatelessWidget {
  final AppStore store;
  final UsageEvents usage;

  const HbouApp({super.key, required this.store, required this.usage});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '河小东校园',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF465FFF)),
        scaffoldBackgroundColor: const Color(0xFFFAFBFE),
      ),
      home: HomeShell(store: store, usage: usage),
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppStore store;
  final UsageEvents usage;

  const HomeShell({super.key, required this.store, required this.usage});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _client = QiangzhiClient();
  final _communityKey = GlobalKey<CommunityScreenState>();
  int _tab = 0;
  int _week = 1;
  bool _syncing = false;
  bool _ready = false;
  String _status = '';
  ScheduleSnapshot? _snapshot;

  AppStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final snap = _store.snapshot;
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _week = snap?.currentWeek() ?? 1;
      _ready = true;
    });
    if (_store.hasCredentials) {
      await _sync(silent: true);
    }
  }

  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }

  Future<void> _sync({
    String? account,
    String? password,
    bool silent = false,
  }) async {
    final acc = account ?? _store.account;
    final pwd = password ?? _store.password;
    if (acc.isEmpty || pwd.isEmpty) {
      if (!silent) setState(() => _tab = 3);
      return;
    }
    setState(() => _syncing = true);
    try {
      final result = await _client.schedule(acc, pwd, wanted: _snapshot?.term);
      final courses = QiangzhiParser.parse(result.html);
      final snap = ScheduleSnapshot(
        term: result.term,
        termStart: result.startDate ?? HbouConfig.fallbackTermStart,
        totalWeeks: result.totalWeeks ?? HbouConfig.fallbackTotalWeeks,
        courses: courses,
        syncedAt: DateTime.now(),
      );
      await _store.saveCredentials(acc, pwd);
      await _store.saveSnapshot(snap);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _week = snap.currentWeek();
        _status = '同步成功：${snap.term.label}，共 ${courses.length} 条课程';
      });
      await widget.usage.report('module_click', 'schedule_sync');
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = '同步失败：$e');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _onLoginPayload(String payload) async {
    final parts = payload.split('\n');
    if (parts.length < 2) return;
    _client.clear();
    await _sync(account: parts[0], password: parts[1]);
  }

  Future<void> _logout() async {
    _client.clear();
    await _store.clearCredentials();
    setState(() => _status = '已退出教务登录');
  }

  void _selectTab(int index) {
    HapticFeedback.selectionClick();
    setState(() => _tab = index);
    final names = ['schedule', 'agenda', 'community', 'profile'];
    widget.usage.report('module_click', names[index]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab != 2,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _tab != 2) return;
        final shouldPop =
            await _communityKey.currentState?.goBackOrPop() ?? true;
        if (shouldPop && mounted) {
          setState(() => _tab = 0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            '河小东校园',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          centerTitle: true,
          backgroundColor: const Color(0xFFFAFBFE),
          scrolledUnderElevation: 0,
          actions: [
            if (_syncing)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              IconButton(
                onPressed: _sync,
                icon: const Icon(Icons.refresh),
                tooltip: '同步课表',
              ),
          ],
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator())
            : IndexedStack(
                index: _tab,
                children: [
                  ScheduleScreen(
                    snapshot: _snapshot,
                    selectedWeek: _week,
                    onWeekChanged: (w) =>
                        setState(() => _week = w.clamp(1, 30).toInt()),
                    onSync: _sync,
                    syncing: _syncing,
                    onLogin: () => setState(() => _tab = 3),
                  ),
                  AgendaScreen(
                    snapshot: _snapshot,
                    onSync: _sync,
                    syncing: _syncing,
                  ),
                  CommunityScreen(key: _communityKey),
                  ProfileScreen(
                    account: _store.account,
                    snapshot: _snapshot,
                    syncing: _syncing,
                    status: _status,
                    usageEnabled: _store.usageEnabled,
                    onUsageChanged: (v) => _store.setUsageEnabled(v),
                    onLogin: _onLoginPayload,
                    onSync: _sync,
                    onLogout: _logout,
                  ),
                ],
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: '课程表',
            ),
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: '今日',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum),
              label: '社区',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: '我的',
            ),
          ],
        ),
      ),
    );
  }
}
