import { initializeApp, cert, getApps } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';

function ensureFirebaseInit() {
  if (getApps().length > 0) {
    return true;
  }

  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (!rawJson) {
    return false;
  }

  try {
    const serviceAccount = JSON.parse(rawJson);
    initializeApp({
      credential: cert(serviceAccount),
    });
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
    const res = await getMessaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: stringData,
      android: {
        notification: {
          channelId: 'eazzio_school_alerts_v5',
          sound: 'default',
        },
      },
    });
    if (res.failureCount > 0) {
      console.error('[FCM] Partial failure:', res.responses.map((r) => r.error?.message).filter(Boolean));
    }
  } catch (err) {
    console.error('[FCM] Push send failed:', err.message);
  }
}
