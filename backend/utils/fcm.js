import admin from 'firebase-admin';

let initialized = false;

function ensureFirebaseInit() {
  if (initialized || admin.apps.length > 0) {
    initialized = true;
    return true;
  }

  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (!rawJson) {
    return false;
  }

  try {
    const serviceAccount = JSON.parse(rawJson);
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
    initialized = true;
    return true;
  } catch (err) {
    console.error('[FCM] Failed to initialize firebase-admin:', err.message);
    return false;
  }
}

/**
 * Sends an FCM push notification to a list of registration tokens.
 * Non-blocking and safe: never throws to callers.
 */
export async function sendPushToTokens(tokens, { title, body, data = {} }) {
  if (!Array.isArray(tokens) || tokens.length === 0) return;
  if (!ensureFirebaseInit()) return;

  const stringData = Object.fromEntries(
    Object.entries(data).map(([k, v]) => [k, String(v)])
  );

  try {
    await admin.messaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: stringData,
      android: {
        notification: {
          channelId: 'eazzio_school_alerts_v3',
          sound: 'default',
        },
      },
    });
  } catch (err) {
    console.error('[FCM] Push send failed:', err.message);
  }
}
