const admin = require('firebase-admin');

const { getEnv } = require('./env');

function tryInitFirebase() {
  if (admin.apps.length > 0) return admin;

  const raw = getEnv('FIREBASE_SERVICE_ACCOUNT_JSON', { required: false, defaultValue: '' });
  const projectId = getEnv('FIREBASE_PROJECT_ID', { required: false, defaultValue: '' });

  if (!raw) return null;

  let serviceAccount;
  try {
    serviceAccount = JSON.parse(raw);
  } catch (_) {
    return null;
  }

  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    projectId: projectId || undefined,
  });

  return admin;
}

module.exports = {
  tryInitFirebase,
};
