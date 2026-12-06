/**
 * Shared helper: fetch Pesapal transaction status and update RTDB.
 * Called by both pesapalCallback and pesapalIPN.
 *
 * Returns the Pesapal status response object.
 */

const admin = require("firebase-admin");
const pesapal = require("./pesapalClient");

/**
 * @param {string} orderTrackingId
 * @return {Promise<object>} Pesapal GetTransactionStatus response
 */
async function fetchAndStore(orderTrackingId) {
  const db = admin.database();
  const firestore = admin.firestore();

  // ── Fetch status from Pesapal ──────────────────────────────────────────
  const statusPath = `/api/Transactions/GetTransactionStatus` +
    `?orderTrackingId=${orderTrackingId}`;
  const statusData = await pesapal.get(statusPath);

  const txRef = db.ref(`pesapalTransactions/${orderTrackingId}`);
  const txSnap = await txRef.once("value");

  if (!txSnap.exists()) {
    // Unknown transaction — log and bail
    console.warn(`pesapalTransactions/${orderTrackingId} not found`);
    return statusData;
  }

  const tx = txSnap.val();

  // ── Update transaction record ──────────────────────────────────────────
  const txUpdate = {
    paymentMethod: statusData.payment_method || null,
    confirmationCode: statusData.confirmation_code || null,
    paymentAccount: statusData.payment_account || null,
    statusCode: statusData.status_code != null ? statusData.status_code : null,
    statusDescription: statusData.payment_status_description || null,
    rawStatusResponse: JSON.stringify(statusData),
    updatedAt: Date.now(),
  };

  // ── Update parent payment record ───────────────────────────────────────
  // statusCode: 0=INVALID, 1=COMPLETED, 2=FAILED, 3=REVERSED
  const statusCode = statusData.status_code;
  let paymentStatus = "pending";
  if (statusCode === 1) paymentStatus = "completed";
  else if (statusCode === 2 || statusCode === 0) paymentStatus = "failed";
  else if (statusCode === 3) paymentStatus = "failed"; // reversed

  const paymentRef = db.ref(`payments/${tx.userId}/${tx.paymentId}`);
  const paymentSnap = await paymentRef.once("value");

  if (paymentSnap.exists()) {
    const payment = paymentSnap.val();

    // Idempotency: only process if not already completed
    if (payment.status !== "completed") {
      await paymentRef.update({
        status: paymentStatus,
        paymentMethod: statusData.payment_method || payment.method,
        updatedAt: Date.now(),
      });

      // ── Provision subscription on success ───────────────────────────────
      if (statusCode === 1) {
        await createSubscription({
          firestore, payment, tx, statusData, paymentRef,
        });
      }
    }
  }

  await txRef.update(txUpdate);
  return statusData;
}

/**
 * Write userSubscriptions + issuedPolicies on successful payment.
 */
async function createSubscription({
  firestore, payment, tx, statusData, paymentRef,
}) {
  const now = Date.now();
  const subscriptionRef = firestore.collection("userSubscriptions").doc();
  const subscriptionId = subscriptionRef.id;
  const issuedPolicyRef = firestore.collection("issuedPolicies").doc();
  const issuedPolicyId = issuedPolicyRef.id;

  // Calculate dates
  const startDate = new Date(now).toISOString();
  const msPerDay = 86400000;
  const daysToAdd = payment.billingPeriod === "yearly" ? 365 : 30;
  const endDate = new Date(now + daysToAdd * msPerDay).toISOString();
  const nextBillingDate = payment.type === "subscription" ?
    new Date(now + daysToAdd * msPerDay).toISOString() :
    null;

  // Generate a human-readable policy number
  const policyNumber =
    `MSF-${tx.userId.slice(0, 6).toUpperCase()}-${Date.now()}`;

  await subscriptionRef.set({
    userId: tx.userId,
    planId: payment.planId,
    policyId: payment.policyId,
    issuedPolicyId,
    status: "active",
    paymentMethod: statusData.payment_method || "pesapal",
    billingPeriod: payment.billingPeriod,
    beneficiariesCount: payment.beneficiariesCount,
    nextBillingDate,
    cancelledAt: null,
    paymentId: tx.paymentId,
    createdAt: now,
  });

  await issuedPolicyRef.set({
    userId: tx.userId,
    policyNumber,
    policyId: payment.policyId,
    premium: payment.amount,
    startDate,
    endDate,
    issuedAt: new Date(now).toISOString(),
    paymentMethod: statusData.payment_method || "pesapal",
    beneficiariesCount: payment.beneficiariesCount,
  });

  // Link back to payment record
  await paymentRef.update({subscriptionId, issuedPolicyId});
}

module.exports = {fetchAndStore};
