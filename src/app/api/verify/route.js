import { refuseUnlessSignedIn } from '../../../utils/session';
import { errorResponse, json, readJson, RequestError } from '../../../utils/http';
import { rateLimit, rateLimitResponse, getClientIdentifier } from '../../../utils/rateLimit';
import { gradeWork, readKey, readWork } from '../../../utils/grading';

export const maxDuration = 60;

export async function POST(request) {
  try {
    const refusal = refuseUnlessSignedIn(request);
    if (refusal) return refusal;
    const limit = rateLimit(getClientIdentifier(request));
    if (!limit.allowed) return rateLimitResponse(limit.resetIn);

    const { extractedText, keyText } = await readJson(request);
    let key;
    try {
      key = JSON.parse(keyText);
    } catch {
      throw new RequestError('The answer key could not be read.');
    }
    return json({ result: await gradeWork(readKey(key), readWork(extractedText)) });
  } catch (error) {
    return errorResponse(error);
  }
}
