import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../services/payment_service.dart';
import '../../../services/theme_notifier.dart';
import 'payment_result_page.dart';

/// Full-screen page that hosts the Pesapal WebView.
/// On Android/iOS the WebView is wrapped in a scrollable container.
/// On web the iframe renders natively.
class PesapalPage extends StatefulWidget {
  final String redirectUrl;
  final String paymentId;
  final String orderTrackingId;

  const PesapalPage({
    super.key,
    required this.redirectUrl,
    required this.paymentId,
    required this.orderTrackingId,
  });

  @override
  State<PesapalPage> createState() => _PesapalPageState();
}

class _PesapalPageState extends State<PesapalPage> {
  static const Color _themeColor = Color(0xFFC62828);

  late final WebViewController _controller;
  StreamSubscription<Map<String, dynamic>?>? _rtdbSub;
  bool _navigated = false;
  bool _warningDismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController();

    if (!kIsWeb) {
      _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      _controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (nav) {
            if (nav.url.contains('maishafiti://payment/result') ||
                nav.url.contains('/pesapalCallback')) {
              final isSuccess = nav.url.contains('success');
              _finishPayment(isSuccess ? 'success' : 'failed');
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    } else {
      // Web: poll RTDB since iframe can't intercept navigation.
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      _rtdbSub = PaymentService.paymentStatusStream(
        uid,
        widget.paymentId,
      ).listen((payment) {
        final s = payment?['status']?.toString() ?? '';
        if (s == 'completed' || s == 'failed') {
          _rtdbSub?.cancel();
          _finishPayment(s == 'completed' ? 'success' : 'failed');
        }
      });
    }
  }

  void _dismissWarning() {
    _controller.loadRequest(Uri.parse(widget.redirectUrl));
    setState(() => _warningDismissed = true);
  }

  @override
  void dispose() {
    _rtdbSub?.cancel();
    super.dispose();
  }

  void _finishPayment(String status) {
    if (_navigated || !mounted) return;
    _navigated = true;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder:
            (_) => PaymentResultPage(
              status: status,
              orderTrackingId: widget.orderTrackingId,
              paymentId: widget.paymentId,
              userId: uid,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: _themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder:
                (context, mode, _) => IconButton(
                  icon: Icon(
                    mode == ThemeMode.light
                        ? Icons.brightness_4
                        : Icons.brightness_6,
                    color: _themeColor,
                  ),
                  onPressed: () => ThemeNotifier.toggleTheme(),
                ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                child: const Text(
                  'Complete Payment',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: _themeColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Expanded(
                child:
                    _warningDismissed
                        ? (kIsWeb
                            ? WebViewWidget(controller: _controller)
                            : SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: SizedBox(
                                height: MediaQuery.of(context).size.height,
                                child: WebViewWidget(controller: _controller),
                              ),
                            ))
                        : const SizedBox.expand(),
              ),
            ],
          ),
          if (!_warningDismissed) ...[
            Positioned.fill(
              child: GestureDetector(
                onTap: _dismissWarning,
                child: Container(color: Colors.black26),
              ),
            ),
            Positioned(
              bottom: 24,
              left: 12,
              right: 12,
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(28),
                ),
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Preview Version',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _themeColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'This is a preview version of MaishaFiti.\nPlease do not complete any payments.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _themeColor,
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: _dismissWarning,
                        child: const Text(
                          'Got it',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
