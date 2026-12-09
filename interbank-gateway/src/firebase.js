import admin from 'firebase-admin';
import fs from 'node:fs';
import path from 'node:path';

/**
 * Resolve Firebase service account credentials from environment variables or file.
 */
function loadCredential() {
  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();
  if (rawJson) {
    return admin.credential.cert(JSON.parse(rawJson));
  }

  const rawBase64 = process.env.FIREBASE_SERVICE_ACCOUNT_BASE64?.trim();
  if (rawBase64) {
    const decoded = Buffer.from(rawBase64, 'base64').toString('utf8');
    return admin.credential.cert(JSON.parse(decoded));
  }

  const keyPath =
    process.env.GOOGLE_APPLICATION_CREDENTIALS?.trim() ||
    path.resolve(process.cwd(), 'serviceAccountKey.json');

  if (fs.existsSync(keyPath)) {
    const fileContent = fs.readFileSync(keyPath, 'utf8');
    return admin.credential.cert(JSON.parse(fileContent));
  }

  return admin.credential.applicationDefault();
}

export function getFirebaseServices() {
  if (!admin.apps.length) {
    admin.initializeApp({
      credential: loadCredential(),
      projectId: process.env.FIREBASE_PROJECT_ID || 'my-bank-app-600ec',
    });
  }

  return {
    db: admin.firestore(),
    auth: admin.auth(),
    FieldValue: admin.firestore.FieldValue,
    Timestamp: admin.firestore.Timestamp,
  };
}
