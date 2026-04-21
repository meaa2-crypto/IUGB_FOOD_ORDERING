const { tryInitFirebase } = require('../config/firebase');

function chunk(arr, size) {
  const out = [];
  for (let i = 0; i < arr.length; i += size) out.push(arr.slice(i, i + size));
  return out;
}

async function sendToDeviceTokens(tokens, { title, body, data }) {
  const admin = tryInitFirebase();
  if (!admin) return { ok: false, skipped: true, reason: 'firebase_not_configured' };

  const cleanTokens = Array.from(new Set((tokens || []).map((t) => String(t || '').trim()).filter(Boolean)));
  if (cleanTokens.length === 0) return { ok: true, sent: 0, failed: 0 };

  const messageBase = {
    notification: {
      title: String(title || ''),
      body: String(body || ''),
    },
    data: Object.fromEntries(
      Object.entries(data || {}).map(([k, v]) => [String(k), String(v)])
    ),
  };

  let sent = 0;
  let failed = 0;

  // FCM limits: sendEachForMulticast max 500 tokens
  for (const batch of chunk(cleanTokens, 500)) {
    const res = await admin.messaging().sendEachForMulticast({
      ...messageBase,
      tokens: batch,
    });
    sent += res.successCount;
    failed += res.failureCount;
  }

  return { ok: failed === 0, sent, failed };
}

module.exports = {
  sendToDeviceTokens,
};
