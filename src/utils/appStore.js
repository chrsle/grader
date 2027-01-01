// Who is calling from the iPhone app, and have they paid? Answered only by tokens Apple
// signed, so the app needs no account and holds no secret.
import { createHmac } from 'crypto';
import { Environment, SignedDataVerifier, VerificationException } from '@apple/app-store-server-library';
import plan from '../../shared/app-plan.json';
import { APPLE_ROOT } from './appleRoot';
import { RequestError } from './http';

// App Review and TestFlight use Sandbox. Never add Environment.XCODE or LOCAL_TESTING:
// the library accepts those without checking any signature.
function verifiers() {
  const appAppleId = Number(process.env.APP_STORE_APP_ID);
  return [
    ...(appAppleId ? [new SignedDataVerifier([APPLE_ROOT], false, Environment.PRODUCTION, plan.bundleId, appAppleId)] : []),
    new SignedDataVerifier([APPLE_ROOT], false, Environment.SANDBOX, plan.bundleId),
  ];
}

async function verify(token, method) {
  if (typeof token !== 'string' || token.length > 20_000) return null;
  for (const verifier of verifiers()) {
    try {
      return await verifier[method](token);
    } catch (error) {
      if (!(error instanceof VerificationException)) throw error;
    }
  }
  return null;
}

/**
 * @returns {Promise<{account: string, plan: 'free' | 'plus', limit: number}>} `account` is
 *   an unguessable code for this Apple Account in this app, not anything about the person.
 */
export async function identifyAppCaller({ appTransaction, subscription }, now = Date.now()) {
  const secret = process.env.API_SECRET_KEY;
  if (!secret) throw new RequestError('The app service is not set up yet.', 503);

  const app = await verify(appTransaction, 'verifyAndDecodeAppTransaction');
  if (!app?.appTransactionId) {
    throw new RequestError('We could not confirm this copy of the app with the App Store.', 401, { code: 'app_not_verified' });
  }

  const bought = subscription ? await verify(subscription, 'verifyAndDecodeTransaction') : null;
  const subscribed = bought !== null
    && plan.subscriptionProductIds.includes(bought.productId)
    && bought.appTransactionId === app.appTransactionId // someone else's receipt doesn't count
    && !bought.revocationDate
    && bought.expiresDate > now;

  return {
    account: createHmac('sha256', secret).update(`app.${app.receiptType}.${app.appTransactionId}`).digest('hex'),
    plan: subscribed ? 'plus' : 'free',
    limit: subscribed ? plan.plusChecksPerMonth : plan.freeChecksPerMonth,
  };
}
