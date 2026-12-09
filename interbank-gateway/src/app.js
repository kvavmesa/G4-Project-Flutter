import 'dotenv/config';
import cors from 'cors';
import express from 'express';
import { getFirebaseServices } from './firebase.js';
import { createGatewayHandlers } from './gateway.js';

export function buildConfig(env = process.env) {
  return {
    bankCode: String(env.BANK_CODE || 'MYBANK').trim().toUpperCase(),
    bankName: String(env.BANK_NAME || 'My Bank').trim(),
    khqrGui: String(env.KHQR_GUI || 'mybank@khqr').trim().toLowerCase(),
    interbankSecret: String(env.INTERBANK_SECRET || '').trim(),
    partnerBankCode: String(env.PARTNER_BANK_CODE || 'DEMOBANK').trim().toUpperCase(),
    partnerGatewayUrl: String(
      env.PARTNER_GATEWAY_URL ||
        'https://rxlluffdibfoclobmsne.supabase.co/functions/v1/interbank_gateway'
    ).trim(),
  };
}

export function createApp({ db, auth, serverTimestamp, fetchImpl, config } = {}) {
  const app = express();
  app.use(cors());
  app.use(express.json({ limit: '1mb' }));

  const resolvedConfig = config || buildConfig();
  let services;
  if (!db || !auth || !serverTimestamp) {
    services = getFirebaseServices();
  }

  const handlers = createGatewayHandlers({
    db: db || services.db,
    auth: auth || services.auth,
    serverTimestamp: serverTimestamp || (() => services.FieldValue.serverTimestamp()),
    fetchImpl,
    config: resolvedConfig,
  });

  app.get('/', (_req, res) => {
    res.json({
      ok: true,
      service: 'MYBANK Interbank Gateway',
      bankCode: resolvedConfig.bankCode,
      khqrGui: resolvedConfig.khqrGui,
      partnerBankCode: resolvedConfig.partnerBankCode,
      endpoints: [
        'GET /health',
        'POST /interbank_gateway',
        'POST /api/interbank/lookup',
        'POST /api/interbank/transfer',
      ],
    });
  });

  app.get('/health', (_req, res) => {
    res.json({
      ok: true,
      bankCode: resolvedConfig.bankCode,
      khqrGui: resolvedConfig.khqrGui,
      partnerBankCode: resolvedConfig.partnerBankCode,
    });
  });

  // Partner-facing unified gateway (DEMOBANK -> MYBANK)
  app.post('/interbank_gateway', handlers.handlePartnerGateway);

  // App-facing authenticated outbound endpoints (Flutter -> Gateway -> DEMOBANK)
  app.post('/api/interbank/lookup', handlers.handleOutboundLookup);
  app.post('/api/interbank/transfer', handlers.handleOutboundTransfer);
  app.post('/api/interbank/seed', handlers.handleSeedBanks);

  return app;
}

let cachedApp;
export default function handler(req, res) {
  if (!cachedApp) {
    cachedApp = createApp();
  }
  return cachedApp(req, res);
}
