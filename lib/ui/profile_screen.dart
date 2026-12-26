import 'package:flutter/material.dart';
import 'package:hbou_campus_ios/data/models.dart';

/// 我的：教务账号、课表同步、匿名统计开关与版本信息。
class ProfileScreen extends StatelessWidget {
  final String account;
  final ScheduleSnapshot? snapshot;
  final bool syncing;
  final String status;
  final bool usageEnabled;
  final ValueChanged<bool> onUsageChanged;
  final ValueChanged<String> onLogin;
  final VoidCallback onSync;
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.account,
    required this.snapshot,
    required this.syncing,
    required this.status,
    required this.usageEnabled,
    required this.onUsageChanged,
    required this.onLogin,
    required this.onSync,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          elevation: 0,
          color: const Color(0xFFF3F5FF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFF465FFF),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text(
                      '河',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '河小东 · 河北东方学院',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        account.isEmpty ? '未登录教务' : '学号 $account',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              status,
              style: const TextStyle(fontSize: 12, color: Color(0xFF465FFF)),
            ),
          ),
        ListTile(
          tileColor: const Color(0xFFF7F8FC),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          leading: const Icon(Icons.login, color: Color(0xFF465FFF)),
          title: const Text('教务账号与密码'),
          subtitle: Text(account.isEmpty ? '点击登录' : '点击修改并重新同步'),
          onTap: () => _showLoginDialog(context),
        ),
        const SizedBox(height: 10),
        ListTile(
          tileColor: const Color(0xFFF7F8FC),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          leading: const Icon(Icons.sync, color: Color(0xFF465FFF)),
          title: const Text('同步课表'),
          subtitle: Text(
            snapshot == null
                ? '尚未同步'
                : '上次同步 ${snapshot!.syncedAt.toLocal().toString().substring(0, 16)}',
          ),
          trailing: syncing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: syncing ? null : onSync,
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          tileColor: const Color(0xFFF7F8FC),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          secondary: const Icon(
            Icons.analytics_outlined,
            color: Color(0xFF465FFF),
          ),
          title: const Text('匿名使用统计'),
          subtitle: const Text('仅上报启动与模块点击，不含学号、课表与隐私数据'),
          value: usageEnabled,
          onChanged: onUsageChanged,
        ),
        if (account.isNotEmpty) ...[
          const SizedBox(height: 10),
          ListTile(
            tileColor: const Color(0xFFFFF3F3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: const Icon(Icons.logout, color: Colors.redAccent),
            title: const Text('退出教务登录'),
            onTap: onLogout,
          ),
        ],
        const SizedBox(height: 24),
        const Center(
          child: Text(
            '河小东校园 iOS 核心功能版 · v1.3.14',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        const SizedBox(height: 6),
        const Center(
          child: Text(
            '未签名 IPA 仅供个人自签安装使用',
            style: TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ),
      ],
    );
  }

  void _showLoginDialog(BuildContext context) {
    final accCtrl = TextEditingController(text: account);
    final pwdCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('登录强智教务'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: accCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '学号'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pwdCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: '教务密码'),
            ),
            const SizedBox(height: 8),
            const Text(
              '账号仅保存在本机，用于自动同步课表',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final acc = accCtrl.text.trim();
              final pwd = pwdCtrl.text;
              if (acc.isEmpty || pwd.isEmpty) return;
              Navigator.pop(ctx);
              onLogin('$acc\n$pwd');
            },
            child: const Text('登录并同步'),
          ),
        ],
      ),
    );
  }
}
