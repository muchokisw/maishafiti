import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../services/payment_service.dart';
import 'pesapal_page.dart';

/// Bottom sheet that collects plan configuration before routing to payment.
///
/// Shows:
///   - Monthly / Yearly billing toggle (yearly default)
///   - Dependants / Members +/- counter (only for family / corporate plans)
///   - First name, last name and phone fields
///   - "Pay KES X" button → navigates to [PesapalPage]
class PaymentSheet extends StatefulWidget {
  /// The raw policy document from RTDB.
  final Map<dynamic, dynamic> policy;

  /// Unit price per member per month (KES).
  final int unitPrice;

  /// 'individual' | 'family' | 'corporate'
  final String planType;

  /// Display label for the member counter ('Dependants' / 'Members').
  final String? countLabel;

  const PaymentSheet({
    super.key,
    required this.policy,
    required this.unitPrice,
    required this.planType,
    this.countLabel,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<dynamic, dynamic> policy,
    required int unitPrice,
    required String planType,
    String? countLabel,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      builder:
          (_) => PaymentSheet(
            policy: policy,
            unitPrice: unitPrice,
            planType: planType,
            countLabel: countLabel,
          ),
    );
  }

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  static const Color _themeColor = Color(0xFFC62828);

  // ── Billing ───────────────────────────────────────────────────────────────
  bool _yearly = true;
  int _memberCount = 1;

  // ── Form ──────────────────────────────────────────────────────────────────
  final _formKey = GlobalKey<FormState>();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  // ── State ─────────────────────────────────────────────────────────────────
  bool _loading = false;
  String? _error;

  bool get _isMultiMember =>
      widget.planType == 'family' || widget.planType == 'corporate';

  int get _totalAmount {
    final base = widget.unitPrice * (_isMultiMember ? _memberCount : 1);
    return _yearly ? base * 12 : base;
  }

  @override
  void initState() {
    super.initState();
    // Pre-fill name from Firebase Auth display name if available
    final user = FirebaseAuth.instance.currentUser;
    if (user?.displayName != null) {
      final parts = user!.displayName!.split(' ');
      _firstNameCtrl.text = parts.first;
      if (parts.length > 1) _lastNameCtrl.text = parts.last;
    }
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _proceed() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      final result = await PaymentService.submitOrder(
        policy: widget.policy,
        amount: _totalAmount,
        billingPeriod: _yearly ? 'yearly' : 'monthly',
        beneficiariesCount: _isMultiMember ? _memberCount : 1,
        type: 'one_time',
        billingAddress: {
          'phone': _phoneCtrl.text.trim(),
          'email': user?.email ?? '',
          'firstName': _firstNameCtrl.text.trim(),
          'lastName': _lastNameCtrl.text.trim(),
        },
      );

      final redirectUrl = result['redirectUrl'] as String;
      final paymentId = result['paymentId'] as String;
      final orderTrackingId = result['orderTrackingId'] as String;

      if (!mounted) return;
      Navigator.of(context).pop(); // close sheet
      Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              (_) => PesapalPage(
                redirectUrl: redirectUrl,
                paymentId: paymentId,
                orderTrackingId: orderTrackingId,
              ),
        ),
      );
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final String policyName = widget.policy['name']?.toString() ?? 'Policy';

    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isLight ? Colors.white : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(28),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Drag handle ───────────────────────────────────────────
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // ── Header ───────────────────────────────────────────────
                Text(
                  'Plan Details',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _themeColor,
                  ),
                ),
                Text(
                  policyName,
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 20),

                // ── Billing toggle ────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'Billing period',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _themeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final isYearly in [true, false]) ...[
                      if (!isYearly) const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setState(() => _yearly = isYearly),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                _yearly == isYearly
                                    ? _themeColor
                                    : (isLight
                                        ? Colors.grey[100]
                                        : Colors.grey[800]),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isYearly ? 'Yearly' : 'Monthly',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _yearly == isYearly ? Colors.white : null,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),

                // ── Member counter (family / corporate only) ──────────────
                if (_isMultiMember) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      widget.countLabel ?? 'Members',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _themeColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _MemberCounter(
                    count: _memberCount,
                    onChanged: (v) => setState(() => _memberCount = v),
                    isLight: isLight,
                  ),
                  const SizedBox(height: 24),
                ],

                // ── Name & phone ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'Your details',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _themeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _firstNameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDecoration('First name'),
                        validator:
                            (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Required'
                                    : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lastNameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDecoration('Last name'),
                        validator:
                            (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Required'
                                    : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: _inputDecoration(
                    'Phone number (e.g. 0712345678)',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Required';
                    if (v.trim().length < 9)
                      return 'Enter a valid phone number';
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // ── Error ─────────────────────────────────────────────────
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Pay button ────────────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _loading ? null : _proceed,
                    style: FilledButton.styleFrom(
                      backgroundColor: _themeColor,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(56),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child:
                        _loading
                            ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                            : Text(
                              'Pay KES ${_fmt(_totalAmount)}',
                              style: const TextStyle(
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
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isLight ? Colors.grey[100] : Colors.grey[800],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: _themeColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
    );
  }
}

// ── Member +/- counter ────────────────────────────────────────────────────────

class _MemberCounter extends StatelessWidget {
  final int count;
  final ValueChanged<int> onChanged;
  final bool isLight;

  const _MemberCounter({
    required this.count,
    required this.onChanged,
    required this.isLight,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _CountBtn(
          icon: Icons.remove,
          onPressed: count > 1 ? () => onChanged(count - 1) : null,
          isLight: isLight,
        ),
        const SizedBox(width: 16),
        Text(
          '$count',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(width: 16),
        _CountBtn(
          icon: Icons.add,
          onPressed: () => onChanged(count + 1),
          isLight: isLight,
        ),
      ],
    );
  }
}

class _CountBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isLight;

  const _CountBtn({
    required this.icon,
    required this.onPressed,
    required this.isLight,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isLight ? Colors.grey[200] : Colors.grey[800],
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            icon,
            size: 18,
            color: onPressed == null ? Colors.grey[400] : null,
          ),
        ),
      ),
    );
  }
}

String _fmt(int amount) {
  if (amount >= 1000) {
    final s = amount.toString();
    final buf = StringBuffer();
    final int rem = s.length % 3;
    if (rem > 0) {
      buf.write(s.substring(0, rem));
      if (s.length > rem) buf.write(',');
    }
    for (int i = rem; i < s.length; i += 3) {
      buf.write(s.substring(i, i + 3));
      if (i + 3 < s.length) buf.write(',');
    }
    return buf.toString();
  }
  return amount.toString();
}
