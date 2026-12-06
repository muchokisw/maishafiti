/**
 * pesapalIPN – Firebase HTTP Function
 *
 * Pesapal server-to-server IPN (Instant Payment Notification).
 * Fires whenever a transaction status changes — even if the user closed
 * the app or lost connection.
 *
 * Pesapal expects a JSON 200 response within ~10 seconds.
 */

const {onRequest} = require("firebase-functions/v2/https");
const {fetchAndStore} = require("./transactionStatus");
const admin = require("firebase-admin");

exports.pesapalIPN = onRequest(async (req, res) => {
  // Pesapal can send GET or POST depending on registration
  const orderTrackingId =
    req.query.OrderTrackingId ||
    (req.body && req.body.OrderTrackingId);
  const merchantReference =
    req.query.OrderMerchantReference ||
    (req.body && req.body.OrderMerchantReference);

  if (!orderTrackingId) {
    return res.status(400).json({error: "Missing OrderTrackingId"});
  }

  try {
    await fetchAndStore(orderTrackingId);

    // Mark IPN as received on the transaction record
    await admin.firestore()
        .collection("pesapalTransactions")
        .doc(orderTrackingId)
        .update({ipnNotified: true, updatedAt: Date.now()});
  } catch (err) {
    console.error("pesapalIPN error:", err.message);
    // Respond 500 so Pesapal retries
    return res.status(500).json({
      orderNotificationType: "IPNCHANGE",
      orderTrackingId,
      orderMerchantReference: merchantReference || "",
      status: 500,
    });
  }

  // Required IPN acknowledgement response
  return res.status(200).json({
    orderNotificationType: "IPNCHANGE",
    orderTrackingId,
    orderMerchantReference: merchantReference || "",
    status: 200,
  });
});
