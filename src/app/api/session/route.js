import { createSession, hasSession, isAccessCode, isConfigured, needsSignIn, sessionCookie, SESSION_SECONDS } from '../../../utils/session';
import { errorResponse, json, readJson } from '../../../utils/http';
import { rateLimit, rateLimitResponse, getClientIdentifier } from '../../../utils/rateLimit';

export async function GET(request) {
  return json({ signedIn: hasSession(request), required: needsSignIn() });
}

export async function POST(request) {
  try {
    const limit = rateLimit(`sign-in:${getClientIdentifier(request)}`);
    if (!limit.allowed) return rateLimitResponse(limit.resetIn);

    if (!isConfigured()) {
      return json({ error: 'This site has no access code yet. Set API_SECRET_KEY (at least 16 characters) on the server.' }, 503);
    }
    const { code } = await readJson(request);
    if (needsSignIn() && !isAccessCode(code)) {
      return json({ error: 'That access code is not right.' }, 401);
    }
    return json({ signedIn: true }, 200, { 'Set-Cookie': sessionCookie(createSession(), SESSION_SECONDS) });
  } catch (error) {
    return errorResponse(error);
  }
}

export async function DELETE() {
  return json({ signedIn: false }, 200, { 'Set-Cookie': sessionCookie('', 0) });
}
