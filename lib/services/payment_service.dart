import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Unified Pesapal payment service.
/// Calls the `submitOrder` Cloud Function and provides a stream
/// to track the payment status in RTDB.
class PaymentService {
  static FirebaseFunctions get _functions => FirebaseFunctions.instance;

  /// Submit a payment order to Pesapal via Cloud Function.
  ///
  /// [policy]      — the policy map from RTDB
  /// [amount]      — KES amount (integer)
  /// [billingPeriod] — 'yearly' | 'monthly'
  /// [beneficiariesCount] — 1 for individual
  /// [type]        — 'subscription' | 'one_time'
  /// [billingAddress] — phone, email, firstName, lastName
  ///
  /// Returns { paymentId, orderTrackingId, redirectUrl }
  static Future<Map<String, dynamic>> submitOrder({
    required Map<dynamic, dynamic> policy,
    required int amount,
    required String billingPeriod,
    required int beneficiariesCount,
    required String type,
    required Map<String, String> billingAddress,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not authenticated');

    final policyId = policy['id']?.toString() ?? '';
    final policyName = policy['name']?.toString() ?? 'Policy';
    final periodLabel = billingPeriod == 'yearly' ? 'Yearly' : 'Monthly';
    final planType =
        beneficiariesCount > 1
            ? (policy['category']?.toString().toLowerCase() == 'corporate'
                ? 'Corporate'
                : 'Family')
            : 'Individual';
    final description = 'Maishafiti – $policyName $planType ($periodLabel)'
        .substring(
          0,
          'Maishafiti – $policyName $planType ($periodLabel)'.length.clamp(
            0,
            100,
          ),
        );

    // Coerce numerics through toString() to prevent Int64 web serialization errors.
    final int safeAmount = int.tryParse(amount.toString()) ?? 0;
    final int safeBeneficiaries =
        int.tryParse(beneficiariesCount.toString()) ?? 1;

    final callable = _functions.httpsCallable('submitOrder');
    final result = await callable.call({
      'userId': user.uid,
      'policyId': policyId,
      'planId': '${policyId}_${billingPeriod}',
      'amount': safeAmount,
      'billingPeriod': billingPeriod,
      'beneficiariesCount': safeBeneficiaries,
      'type': type,
      'description': description,
      'billingAddress': {
        'phone_number': billingAddress['phone'] ?? '',
        'email_address': billingAddress['email'] ?? user.email ?? '',
        'first_name': billingAddress['firstName'] ?? '',
        'last_name': billingAddress['lastName'] ?? '',
      },
    });

    return Map<String, dynamic>.from(result.data as Map);
  }

  /// Stream the status of a payment from Firestore.
  /// Emits the payment map whenever it changes.
  static Stream<Map<String, dynamic>?> paymentStatusStream(
    String userId,
    String paymentId,
  ) {
    return FirebaseFirestore.instance
        .collection('payments')
        .doc(paymentId)
        .snapshots()
        .map((doc) => doc.exists ? doc.data() : null);
  }
}
