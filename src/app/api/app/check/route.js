// The iPhone app's one endpoint. Nothing here stores the work or the answer key: the only
// thing kept is how many checks an Apple Account has used this month.
import { errorResponse, json, readJson, RequestError } from '../../../../utils/http';
import { rateLimit, getClientIdentifier, rateLimitResponse } from '../../../../utils/rateLimit';
import { gradeWork, readKey, readWork } from '../../../../utils/grading';
import { identifyAppCaller } from '../../../../utils/appStore';
import { returnCheck, takeCheck } from '../../../../utils/appUsage';

export const maxDuration = 60;

export async function POST(request) {
  try {
    const limit = rateLimit(`app:${getClientIdentifier(request)}`);
    if (!limit.allowed) return rateLimitResponse(limit.resetIn);

    const body = await readJson(request);
    const key = readKey(body.key);
    const work = readWork(body.work);
    const caller = await identifyAppCaller(body);

    const { outcome, used } = await takeCheck(caller);
    const allowance = (count) => ({ plan: caller.plan, used: count, limit: caller.limit, resetsAt: nextMonth() });
    if (outcome === 'limit') {
      throw new RequestError('You have used all your checks for this month.', 402, { code: 'allowance_used', allowance: allowance(used) });
    }
    if (outcome !== 'ok') {
      throw new RequestError('Checking is very busy today. Please try again tomorrow.', 503, { code: 'busy' });
    }

    try {
      return json({ result: await gradeWork(key, work), allowance: allowance(used) });
    } catch (error) {
      await returnCheck(caller); // a check that failed isn't counted against the person
      throw error;
    }
  } catch (error) {
    return errorResponse(error);
  }
}

function nextMonth(now = new Date()) {
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 1)).toISOString().replace('.000Z', 'Z');
}
