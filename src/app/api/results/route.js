import { refuseUnlessSignedIn } from '../../../utils/session';
import { errorResponse, json, readJson, RequestError } from '../../../utils/http';
import { rateLimit, rateLimitResponse, getClientIdentifier } from '../../../utils/rateLimit';
import { saveResult } from '../../../utils/supabase-server';

const MAX_RESULT_LENGTH = 200_000;

export async function POST(request) {
  try {
    const refusal = refuseUnlessSignedIn(request);
    if (refusal) return refusal;
    const limit = rateLimit(`storage:${getClientIdentifier(request)}`);
    if (!limit.allowed) return rateLimitResponse(limit.resetIn);

    const { testType, studentName, studentAnswers, verificationResult } = await readJson(request);
    if (!testType || !studentName || !Array.isArray(verificationResult)) {
      throw new RequestError('testType, studentName and verificationResult are required.');
    }
    if (JSON.stringify([studentAnswers, verificationResult]).length > MAX_RESULT_LENGTH) {
      throw new RequestError('That result is too long to save.');
    }
    await saveResult({ testType: String(testType), studentName: String(studentName), studentAnswers, verificationResult });
    return json({ saved: true });
  } catch (error) {
    return errorResponse(error);
  }
}
