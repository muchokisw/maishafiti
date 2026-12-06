import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../services/payment_service.dart';

/// Displayed after the Pesapal WebView redirects back to the app.
/// Listens to RTDB for the definitive payment status and shows
/// success or failure accordingly.
class PaymentResultPage extends StatefulWidget {
  final String status; // 'success' | 'failed' | 'error'
  final String orderTrackingId;
  final String paymentId;
  final String userId;

  const PaymentResultPage({
    super.key,
    required this.status,
    required this.orderTrackingId,
    required this.paymentId,
    required this.userId,
  });

  @override
  State<PaymentResultPage> createState() => _PaymentResultPageState();
}

class _PaymentResultPageState extends State<PaymentResultPage> {
  static const Color _themeColor = Color(0xFFC62828);

  String _resolvedStatus = 'pending';
  StreamSubscription<Map<String, dynamic>?>? _sub;

  @override
  void initState() {
    super.initState();
    // Use the URL-reported status as initial hint but confirm from RTDB
    _resolvedStatus = widget.status == 'success' ? 'completed' : 'pending';

    final uid =
        widget.userId.isNotEmpty
            ? widget.userId
            : FirebaseAuth.instance.currentUser?.uid ?? '';

    if (uid.isNotEmpty && widget.paymentId.isNotEmpty) {
      _sub = PaymentService.paymentStatusStream(uid, widget.paymentId).listen((
        payment,
      ) {
        if (payment == null) return;
        final s = payment['status']?.toString() ?? 'pending';
        if (s == 'completed' || s == 'failed') {
          setState(() => _resolvedStatus = s);
          _sub?.cancel();
        }
      });

      // Timeout after 30 s — fall back to URL-reported status
      Future.delayed(const Duration(seconds: 30), () {
        if (_resolvedStatus == 'pending' && mounted) {
          setState(() {
            _resolvedStatus =
                widget.status == 'success' ? 'completed' : 'failed';
          });
          _sub?.cancel();
        }
      });
    } else {
      _resolvedStatus = widget.status == 'success' ? 'completed' : 'failed';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  bool get _isSuccess => _resolvedStatus == 'completed';
  bool get _isPending => _resolvedStatus == 'pending';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isPending) ...[
                const CircularProgressIndicator(color: _themeColor),
                const SizedBox(height: 24),
                const Text(
                  'Confirming payment…',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This may take a few seconds.',
                  textAlign: TextAlign.center,
                ),
              ] else ...[
                Icon(
                  _isSuccess ? Icons.check_circle : Icons.cancel,
                  size: 80,
                  color: _isSuccess ? Colors.green : _themeColor,
                ),
                const SizedBox(height: 24),
                Text(
                  _isSuccess ? 'Payment Successful!' : 'Payment Failed',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _isSuccess
                      ? 'Your policy is now active. You can view it in the You tab.'
                      : 'Your payment could not be processed. Please try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      // Pop back to the policy details
                      Navigator.of(
                        context,
                      ).popUntil((route) => route.isFirst || _isSuccess);
                      if (!_isSuccess) Navigator.of(context).pop();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _isSuccess ? Colors.green : _themeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(48),
                      ),
                    ),
                    child: Text(
                      _isSuccess ? 'Done' : 'Try Again',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                if (!_isSuccess) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: _themeColor),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
