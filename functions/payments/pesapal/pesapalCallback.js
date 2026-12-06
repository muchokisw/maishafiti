/**
 * pesapalCallback – Firebase HTTP Function
 *
 * Pesapal redirects the WebView here after the user completes payment.
 * Query params: OrderTrackingId, OrderMerchantReference, OrderNotificationType
 *
 * The callback page must NOT return JSON — it should redirect to a deep-link
 * URL that brings the Flutter app back to the foreground result page.
 */

const {onRequest} = require("firebase-functions/v2/https");
const {fetchAndStore} = require("./transactionStatus");

// Deep-link scheme (set in AndroidManifest / Info.plist)
const DEEPLINK_SCHEME =
  process.env.APP_DEEPLINK_SCHEME || "maishafiti://payment";

exports.pesapalCallback = onRequest(async (req, res) => {
  const orderTrackingId = req.query.OrderTrackingId;
  const merchantReference = req.query.OrderMerchantReference;

  if (!orderTrackingId) {
    return res.status(400).send("Missing OrderTrackingId");
  }

  let statusCode = null;
  try {
    const statusData = await fetchAndStore(orderTrackingId);
    statusCode = statusData.status_code;
  } catch (err) {
    console.error("pesapalCallback fetchAndStore error:", err.message);
    // Redirect to failure even if status fetch fails — app will re-check RTDB
    return res.redirect(
        `${DEEPLINK_SCHEME}/result?status=error&ref=${merchantReference || ""}`,
    );
  }

  // Redirect user back to the app via deep link
  const outcome = statusCode === 1 ? "success" : "failed";
  const ref = merchantReference || "";
  return res.redirect(
      `${DEEPLINK_SCHEME}/result?status=${outcome}` +
      `&trackingId=${orderTrackingId}&ref=${ref}`,
  );
});
