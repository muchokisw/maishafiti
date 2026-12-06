/**
 * registerIPN – Firebase Callable Function (run once)
 *
 * Registers the pesapalIPN Cloud Function URL with Pesapal and returns
 * the ipn_id. Store this value as PESAPAL_IPN_ID in your environment.
 *
 * Call this once from a trusted admin context or the Firebase console.
 * The IPN URL must be publicly reachable before calling this.
 *
 * Expected call data: { ipnUrl: string }
 * Returns: { ipnId, url, status }
 */

const {onCall, HttpsError} = require("firebase-functions/v2/https");
const pesapal = require("./pesapalClient");

exports.registerIPN = onCall(async (request) => {
  const {ipnUrl} = request.data;
  if (!ipnUrl) {
    throw new HttpsError("invalid-argument", "ipnUrl is required");
  }

  let result;
  try {
    result = await pesapal.post("/api/URLSetup/RegisterIPN", {
      url: ipnUrl,
      ipn_notification_type: "POST",
    });
  } catch (err) {
    throw new HttpsError(
        "internal",
        `Pesapal RegisterIPN failed: ${err.message}`,
    );
  }

  return {
    ipnId: result.ipn_id,
    url: result.url,
    status: result.ipn_status_description,
  };
});
