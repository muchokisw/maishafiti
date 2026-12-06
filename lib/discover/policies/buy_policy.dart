import 'package:flutter/material.dart';
import 'package:maishafiti/services/theme_notifier.dart';
import 'payment/payment_sheet.dart';

class BuyPolicyPage extends StatelessWidget {
  final Map<dynamic, dynamic> policy;

  const BuyPolicyPage({super.key, required this.policy});

  static const Color _themeColor = Color(0xFFC62828);

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final cardColor = isLight ? Colors.grey[100]! : Colors.grey[900]!;

    final String name = policy['name']?.toString() ?? 'Policy';
    final int price = int.tryParse(policy['price']?.toString() ?? '') ?? 0;
    final String category =
        (policy['category']?.toString() ?? 'individual').toLowerCase();
    final bool isCorporate = category == 'corporate';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: _themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              return IconButton(
                icon: Icon(
                  mode == ThemeMode.light
                      ? Icons.brightness_4
                      : Icons.brightness_6,
                  color: _themeColor,
                ),
                onPressed: () => ThemeNotifier.toggleTheme(),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isCorporate) ...[
              _PolicyCard(
                cardColor: cardColor,
                icon: Icons.person,
                title: 'Individual',
                policyName: name,
                yearlyPrice: price * 12,
                onSelect:
                    () => PaymentSheet.show(
                      context,
                      policy: policy,
                      unitPrice: price,
                      planType: 'individual',
                    ),
              ),
              const SizedBox(height: 16),
              _PolicyCard(
                cardColor: cardColor,
                icon: Icons.people,
                title: 'Family',
                policyName: name,
                yearlyPrice: price * 12,
                onSelect:
                    () => PaymentSheet.show(
                      context,
                      policy: policy,
                      unitPrice: price,
                      planType: 'family',
                      countLabel: 'Dependants',
                    ),
              ),
            ] else ...[
              _PolicyCard(
                cardColor: cardColor,
                icon: Icons.domain,
                title: 'Corporate',
                policyName: name,
                yearlyPrice: price * 12,
                onSelect:
                    () => PaymentSheet.show(
                      context,
                      policy: policy,
                      unitPrice: price,
                      planType: 'corporate',
                      countLabel: 'Members',
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Policy card (devices_page style) ─────────────────────────────────────────

class _PolicyCard extends StatelessWidget {
  final Color cardColor;
  final IconData icon;
  final String title;
  final String policyName;
  final int yearlyPrice;
  final VoidCallback onSelect;

  static const Color _themeColor = Color(0xFFC62828);

  const _PolicyCard({
    required this.cardColor,
    required this.icon,
    required this.title,
    required this.policyName,
    required this.yearlyPrice,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: _themeColor, size: 36),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: _themeColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '$policyName — KES ${_fmt(yearlyPrice)}/year',
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FilledButton(
                  onPressed: onSelect,
                  style: FilledButton.styleFrom(
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('Select Plan'),
                ),
              ],
            ),
          ],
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
