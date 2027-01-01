import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import plan from '../../shared/app-plan.json';
import contract from '../../shared/check-case.json';
import { makeChain, signToken } from './apple';
import { request, startOpenAI, startSupabase } from './stubs';

const apple = vi.hoisted(() => ({ root: null }));
vi.mock('../../src/utils/appleRoot', () => ({ get APPLE_ROOT() { return apple.root; } }));
const { POST } = await import('../../src/app/api/app/check/route');

const APP_ID = 1234567890;
const DAY = 86_400_000;
const key = [{ number: '1', text: '2 + 2', answer: '4' }];
let chain, openai, supabase;

beforeAll(async () => {
  chain = makeChain();
  apple.root = chain.root;
  openai = await startOpenAI();
  supabase = await startSupabase();
  Object.assign(process.env, {
    OPENAI_BASE_URL: openai.url, OPENAI_API_KEY: 'test', SUPABASE_URL: supabase.url, SUPABASE_SERVICE_ROLE_KEY: 'test',
    API_SECRET_KEY: 'a-long-test-access-code', APP_STORE_APP_ID: String(APP_ID),
  });
  vi.spyOn(console, 'error').mockImplementation(() => {});
});
afterAll(() => { openai.close(); supabase.close(); });
beforeEach(() => {
  Object.assign(openai, { requests: [], status: 200, reply: { answers: [{ number: '1', studentAnswer: '4', verdict: 'correct', explanation: 'Right.' }] } });
  Object.assign(supabase, { requests: [], used: {}, down: false });
});

const download = (changes = {}, signer = chain) => signToken(signer, {
  receiptType: 'Production', appAppleId: APP_ID, bundleId: plan.bundleId, applicationVersion: '1',
  appTransactionId: 'download-1', receiptCreationDate: Date.now(), ...changes,
});
const subscription = (changes = {}, signer = chain) => signToken(signer, {
  environment: 'Production', bundleId: plan.bundleId, productId: plan.subscriptionProductIds[0], type: 'Auto-Renewable Subscription',
  transactionId: '1', originalTransactionId: '1', appTransactionId: 'download-1', signedDate: Date.now(), expiresDate: Date.now() + 20 * DAY, ...changes,
});
const check = async (body = {}) => {
  const response = await POST(request('/api/app/check', { body: { appTransaction: download(), key, work: '1. 4', ...body } }));
  return { status: response.status, ...(await response.json()) };
};
const useUp = (count) => { supabase.used[Object.keys(supabase.used)[0]] = count; };

describe('a free user', () => {
  it('gets a checked paper and sees what is left', async () => {
    const reply = await check();
    expect(reply).toMatchObject({ status: 200, allowance: { plan: 'free', used: 1, limit: plan.freeChecksPerMonth } });
    expect(reply.result[0]).toMatchObject({ questionNumber: '1', correct: true });
    expect(reply.allowance.resetsAt).toMatch(/^\d{4}-\d\d-01T00:00:00Z$/);
  });

  it('gets exactly the replies the iPhone app is tested against', async () => {
    const atReset = ({ allowance, ...reply }) => {
      expect(allowance.resetsAt).toMatch(/^\d{4}-\d\d-01T00:00:00Z$/);
      return { ...reply, allowance: { ...allowance, resetsAt: contract.reply.allowance.resetsAt } };
    };
    expect(atReset(await check(contract.request))).toEqual({ status: 200, ...contract.reply });
    useUp(plan.freeChecksPerMonth);
    expect(atReset(await check(contract.request))).toEqual({ status: 402, ...contract.refusal });
  });

  it('is stopped at the limit by the server, before anything is spent', async () => {
    await check();
    useUp(plan.freeChecksPerMonth);
    openai.requests = [];
    expect(await check()).toMatchObject({ status: 402, code: 'allowance_used', allowance: { used: plan.freeChecksPerMonth } });
    expect(openai.requests).toHaveLength(0);
  });

  it('is not charged for a check that fails', async () => {
    openai.status = 401;
    expect((await check()).status).toBe(502);
    expect(Object.values(supabase.used)).toEqual([0]);
  });
});

describe('a subscriber', () => {
  it('gets the larger allowance, in the store and in review builds', async () => {
    expect((await check({ subscription: subscription() })).allowance).toMatchObject({ plan: 'plus', limit: plan.plusChecksPerMonth });
    const sandbox = { appTransaction: download({ receiptType: 'Sandbox', appAppleId: undefined }), subscription: subscription({ environment: 'Sandbox' }) };
    expect((await check(sandbox)).allowance.plan).toBe('plus');
  });

  it.each(plan.subscriptionProductIds)('can have either plan: %s', async (productId) => {
    expect((await check({ subscription: subscription({ productId }) })).allowance.plan).toBe('plus');
  });

  it.each([
    ['expired', { expiresDate: Date.now() - 1000 }],
    ['no expiry', { expiresDate: undefined }],
    ['refunded', { revocationDate: Date.now() - 1000 }],
    ['another product', { productId: 'com.chrsle.grader.other' }],
    ["someone else's", { appTransactionId: 'download-2' }],
    ['not tied to a download', { appTransactionId: undefined }],
    ['another app', { bundleId: 'com.example.other' }],
  ])('is treated as free when the subscription is %s', async (_, changes) => {
    expect((await check({ subscription: subscription(changes) })).allowance.plan).toBe('free');
  });
});

describe('anyone else', () => {
  it('is refused, and nothing is spent or counted', async () => {
    const other = makeChain();
    const [head, body, signature] = download().split('.');
    const edited = Buffer.from(JSON.stringify({ ...JSON.parse(Buffer.from(body, 'base64url')), appTransactionId: 'mine' })).toString('base64url');
    const bad = [
      undefined, '', 'nonsense', 42, 'a.b.c',
      `${head}.${edited}.${signature}`,                         // edited after signing
      download({}, other),                                      // signed by someone else
      download({}, { ...other, x5c: chain.x5c }),               // wearing Apple's certificates
      download({ bundleId: 'com.example.other' }),
      download({ appAppleId: 1 }),
      download({ appTransactionId: undefined }),
      download({ receiptType: 'Xcode' }), download({ receiptType: 'LocalTesting' }),
      signToken(chain, { bundleId: plan.bundleId }, 'none'),
    ];
    for (const appTransaction of bad) {
      expect(await check({ appTransaction })).toMatchObject({ status: 401, code: 'app_not_verified' });
    }
    expect(openai.requests).toHaveLength(0);
    expect(supabase.requests).toHaveLength(0);
  });

  it('cannot use a subscription receipt as proof of a download', async () => {
    expect((await check({ appTransaction: subscription() })).status).toBe(401);
  });
});

describe('the ceiling on spending', () => {
  it('stops every check at the daily cap, including a cap of zero', async () => {
    vi.stubEnv('APP_DAILY_CHECK_CAP', '0');
    expect(await check()).toMatchObject({ status: 503, code: 'busy' });
    vi.unstubAllEnvs();
    expect(openai.requests).toHaveLength(0);
  });

  it('checks nothing when usage cannot be counted', async () => {
    supabase.down = true;
    expect((await check()).status).toBe(500);
    expect(openai.requests).toHaveLength(0);
  });
});

it('stores no work, answers or App Store IDs', async () => {
  await check({ work: '1. a very private answer', subscription: subscription() });
  const stored = JSON.stringify(supabase.requests.map(r => r.body));
  expect(stored).not.toMatch(/private|download-1|2 \+ 2/);
  expect(Object.keys(supabase.requests[0].body)).toEqual(['p_account', 'p_limit', 'p_daily_cap']);
  expect(supabase.requests[0].body.p_account).toMatch(/^[0-9a-f]{64}$/);
});
