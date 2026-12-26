import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hbou_campus_ios/data/hbou_config.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 河小东社区内置浏览器；与 Android 版加载同一在线页面和分享码。
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => CommunityScreenState();
}

class CommunityScreenState extends State<CommunityScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  String? _error;
  bool _canGoBack = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFFFFF))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            setState(() => _progress = p);
          },
          onPageStarted: (_) => setState(() {
            _error = null;
            _progress = 0;
          }),
          onPageFinished: (_) async {
            if (!mounted) return;
            setState(() => _progress = 100);
            final back = await _controller.canGoBack();
            if (mounted) setState(() => _canGoBack = back);
          },
          onWebResourceError: (e) {
            if (e.isForMainFrame == true && mounted) {
              setState(() => _error = '社区暂时打不开，请检查网络后重试');
            }
          },
          onNavigationRequest: (req) {
            final uri = Uri.tryParse(req.url);
            if (uri == null) return NavigationDecision.prevent;
            if (uri.host == 'hbou-campus-forum.app.workbuddy.host') {
              return NavigationDecision.navigate;
            }
            // 微信唤起、tel/mailto 与站外链接交系统浏览器，不把登录态带出受信任域
            unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(HbouConfig.communityUrl));
  }

  Future<void> _reload() async {
    setState(() => _error = null);
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (_error != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off, size: 48, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _reload, child: const Text('重新加载')),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => unawaited(
                      launchUrl(
                        Uri.parse(HbouConfig.communityUrl),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    icon: const Icon(Icons.open_in_browser),
                    label: const Text('用 Safari 打开社区'),
                  ),
                ],
              ),
            ),
          )
        else
          WebViewWidget(controller: _controller),
        if (_progress < 100 && _error == null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              value: _progress <= 0 ? null : _progress / 100.0,
              color: const Color(0xFF465FFF),
              backgroundColor: Colors.transparent,
            ),
          ),
      ],
    );
  }

  Future<bool> goBackOrPop() async {
    if (_canGoBack) {
      await _controller.goBack();
      return false;
    }
    return true;
  }
}
