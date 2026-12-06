/**
 * submitOrder – Firebase Callable Function
 *
 * Called by the Flutter app when a user taps Subscribe or One-time Payment.
 * Talks to Pesapal, writes a pending payment record to RTDB, and returns
 * the Pesapal redirect URL + orderTrackingId for the in-app WebView.
 *
 * Expected call data:
 * {
 *   userId        : string
 *   policyId      : string
 *   planId        : string
 *   amount        : number   (KES, integer)
 *   billingPeriod : "monthly" | "yearly"
 *   beneficiariesCount : number
 *   type          : "subscription" | "one_time"
 *   description   : string   (e.g. "Maishafiti – Family Plan (Yearly)")
 *   billingAddress: {
 *     phone_number  : string  (0712345678 format, will be normalised)
 *     email_address : string
 *     first_name    : string
 *     last_name     : string
 *   }
 * }
 *
 * Returns:
 * { paymentId, orderTrackingId, redirectUrl }
 */

const {onCall, HttpsError} = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const {v4: uuidv4} = require("uuid");
const pesapal = require("./pesapalClient");

/**
 * Normalise Kenyan phone numbers to 254XXXXXXXXX.
 * @param {string} raw Raw phone number string
 * @return {string} Normalised phone number
 */
function normalisePhone(raw) {
  const digits = raw.replace(/\D/g, "");
  if (digits.startsWith("254")) return digits;
  if (digits.startsWith("0")) return "254" + digits.slice(1);
  return "254" + digits;
}

exports.submitOrder = onCall(
    {secrets: ["PESAPAL_IPN_ID", "PESAPAL_CALLBACK_URL"]},
    async (request) => {
      // Read secrets at invocation time (injected by Firebase runtime)
      const IPN_ID = process.env.PESAPAL_IPN_ID || "";
      const CALLBACK_URL = process.env.PESAPAL_CALLBACK_URL ||
        "https://pesapalcallback-744034422987.us-central1.run.app";
      const data = request.data;

      // Validate
      const required = [
        "userId", "policyId", "planId", "amount",
        "billingPeriod", "beneficiariesCount", "type", "description",
        "billingAddress",
      ];
      for (const field of required) {
        if (data[field] === undefined || data[field] === null) {
          throw new HttpsError("invalid-argument", `Missing field: ${field}`);
        }
      }
      if (!["subscription", "one_time"].includes(data.type)) {
        throw new HttpsError(
            "invalid-argument",
            "type must be subscription or one_time",
        );
      }
      if (!["monthly", "yearly"].includes(data.billingPeriod)) {
        throw new HttpsError(
            "invalid-argument",
            "billingPeriod must be monthly or yearly",
        );
      }
      if (typeof data.amount !== "number" || data.amount <= 0) {
        throw new HttpsError(
            "invalid-argument",
            "amount must be a positive number",
        );
      }

      const firestore = admin.firestore();
      const paymentId = uuidv4();
      const mid = `MSF-${data.userId.slice(0, 8)}-${Date.now()}`;
      const merchantReference = mid;

      // ── Write pending payment record
      const paymentRef = firestore.collection("payments").doc(paymentId);
      await paymentRef.set({
        userId: data.userId,
        type: data.type,
        method: "pesapal",
        policyId: data.policyId,
        planId: data.planId,
        amount: data.amount,
        billingPeriod: data.billingPeriod,
        beneficiariesCount: data.beneficiariesCount,
        status: "pending",
        merchantReference,
        createdAt: Date.now(),
        updatedAt: Date.now(),
        subscriptionId: null,
        issuedPolicyId: null,
      });

      // ── Build Pesapal order
      const ba = data.billingAddress;
      const orderBody = {
        id: merchantReference,
        currency: "KES",
        amount: data.amount,
        description: data.description.slice(0, 100),
        callback_url: CALLBACK_URL,
        notification_id: IPN_ID,
        billing_address: {
          phone_number: normalisePhone(ba.phone_number || ""),
          email_address: ba.email_address || "",
          first_name: ba.first_name || "",
          last_name: ba.last_name || "",
          country_code: "KE",
        },
      };

      let pesapalResponse;
      try {
        pesapalResponse = await pesapal.post(
            "/api/Transactions/SubmitOrderRequest",
            orderBody,
        );
      } catch (err) {
        // Roll back pending record on Pesapal failure
        await paymentRef.update({status: "failed", updatedAt: Date.now()});
        throw new HttpsError(
            "internal",
            `Pesapal SubmitOrderRequest failed: ${err.message}`,
        );
      }

      if (!pesapalResponse.redirect_url || !pesapalResponse.order_tracking_id) {
        await paymentRef.update({status: "failed", updatedAt: Date.now()});
        throw new HttpsError(
            "internal",
            `Unexpected Pesapal response: ${JSON.stringify(pesapalResponse)}`,
        );
      }

      const orderTrackingId = pesapalResponse.order_tracking_id;

      // ── Write Pesapal transaction record
      await firestore.collection("pesapalTransactions")
          .doc(orderTrackingId).set({
            userId: data.userId,
            paymentId,
            merchantReference,
            amount: data.amount,
            currency: "KES",
            paymentMethod: null,
            confirmationCode: null,
            paymentAccount: null,
            statusCode: null,
            statusDescription: "PENDING",
            ipnNotified: false,
            callbackNotified: false,
            rawStatusResponse: null,
            createdAt: Date.now(),
            updatedAt: Date.now(),
          });

      // Store orderTrackingId so status updates can link back
      await paymentRef.update({orderTrackingId});

      return {
        paymentId,
        orderTrackingId,
        redirectUrl: pesapalResponse.redirect_url,
      };
    },
);
