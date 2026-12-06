/**
 * Pesapal API 3.0 client helpers.
 * Sandbox base URL is used when PESAPAL_ENV !== "production".
 */

const axios = require("axios");

const SANDBOX_BASE = "https://cybqa.pesapal.com/pesapalv3";
const LIVE_BASE = "https://pay.pesapal.com/v3";

// Credentials must be provided via environment variables / Cloud Secret Manager.
const CONSUMER_KEY = process.env.PESAPAL_CONSUMER_KEY || "";
const CONSUMER_SECRET = process.env.PESAPAL_CONSUMER_SECRET || "";

/**
 * Get the Pesapal base URL for the current environment.
 * @return {string} Base URL
 */
function baseUrl() {
  return process.env.PESAPAL_ENV === "production" ? LIVE_BASE : SANDBOX_BASE;
}

/**
 * Fetch a short-lived Bearer token from Pesapal.
 * Tokens expire in ~5 minutes so we fetch one per request.
 * @return {Promise<string>} Bearer token string
 */
async function getToken() {
  const url = `${baseUrl()}/api/Auth/RequestToken`;
  const response = await axios.post(
      url,
      {consumer_key: CONSUMER_KEY, consumer_secret: CONSUMER_SECRET},
      {headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
      }},
  );
  if (!response.data || !response.data.token) {
    throw new Error(`Pesapal auth failed: ${JSON.stringify(response.data)}`);
  }
  return response.data.token;
}

/**
 * Authenticated Pesapal POST.
 * @param {string} path API path
 * @param {object} body Request body
 * @return {Promise<object>} Response data
 */
async function post(path, body) {
  const token = await getToken();
  const response = await axios.post(`${baseUrl()}${path}`, body, {
    headers: {
      "Content-Type": "application/json",
      "Accept": "application/json",
      "Authorization": `Bearer ${token}`,
    },
  });
  return response.data;
}

/**
 * Authenticated Pesapal GET.
 * @param {string} path API path
 * @return {Promise<object>} Response data
 */
async function get(path) {
  const token = await getToken();
  const response = await axios.get(`${baseUrl()}${path}`, {
    headers: {
      "Content-Type": "application/json",
      "Accept": "application/json",
      "Authorization": `Bearer ${token}`,
    },
  });
  return response.data;
}

module.exports = {getToken, post, get, baseUrl};
