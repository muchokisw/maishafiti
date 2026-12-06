const {setGlobalOptions} = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

setGlobalOptions({maxInstances: 10});

// ── Pesapal payments ────────────────────────────────────────────────────────
const {submitOrder} = require("./payments/pesapal/submitOrder");
const {pesapalCallback} = require("./payments/pesapal/pesapalCallback");
const {pesapalIPN} = require("./payments/pesapal/pesapalIPN");
const {registerIPN} = require("./payments/pesapal/registerIPN");

exports.submitOrder = submitOrder;
exports.pesapalCallback = pesapalCallback;
exports.pesapalIPN = pesapalIPN;
exports.registerIPN = registerIPN;

