// Sign-in for the website. One access code (API_SECRET_KEY) protects the whole site,
// because every check costs money and the results are about children. The browser gets a
// signed, HTTP-only cookie; the code itself is never sent to a browser.
import { createHmac, timingSafeEqual } from 'crypto';
import { json } from './http';

export const SESSION_COOKIE = 'grader_session';
export const SESSION_SECONDS = 30 * 24 * 60 * 60;
const MIN_CODE_LENGTH = 16;

const accessCode = () => process.env.API_SECRET_KEY || '';
const isProduction = () => process.env.NODE_ENV === 'production';

/** Local development works without a code. A deployed site never does. */
export const needsSignIn = () => Boolean(accessCode()) || isProduction();

export const isConfigured = () => !isProduction() || accessCode().length >= MIN_CODE_LENGTH;

const sign = (text) => createHmac('sha256', accessCode()).update(text).digest();
const same = (a, b) => a.length === b.length && timingSafeEqual(a, b);

export const isAccessCode = (code) =>
  typeof code === 'string' && Boolean(accessCode()) && same(sign(`code.${code}`), sign(`code.${accessCode()}`));

export function createSession(now = Date.now()) {
  const expires = Math.floor(now / 1000) + SESSION_SECONDS;
  return `${expires}.${sign(`session.${expires}`).toString('hex')}`;
}

export function hasSession(request, now = Date.now()) {
  if (!needsSignIn()) return true;
  if (!isConfigured()) return false;
  const cookie = (request.headers.get('cookie') || '').split(/;\s*/)
    .find(c => c.startsWith(`${SESSION_COOKIE}=`))?.slice(SESSION_COOKIE.length + 1) || '';
  const [expires, signature = ''] = cookie.split('.');
  return Number(expires) > now / 1000 && same(Buffer.from(signature, 'hex'), sign(`session.${expires}`));
}

export function sessionCookie(value, maxAge) {
  return `${SESSION_COOKIE}=${value}; Path=/; HttpOnly; SameSite=Strict; Max-Age=${maxAge}${isProduction() ? '; Secure' : ''}`;
}

/** The refusal to send when the caller isn't signed in, or null when they are. */
export function refuseUnlessSignedIn(request) {
  return hasSession(request) ? null : json({ error: 'Please sign in again.' }, 401);
}
