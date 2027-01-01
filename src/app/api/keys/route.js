import { refuseUnlessSignedIn } from '../../../utils/session';
import { errorResponse, json, readJson, RequestError } from '../../../utils/http';
import { rateLimit, rateLimitResponse, getClientIdentifier } from '../../../utils/rateLimit';
import { deleteKey, getKeys, saveKeyText } from '../../../utils/supabase-server';

const MAX_KEY_LENGTH = 100_000;

const handle = (action) => async (request) => {
  try {
    const refusal = refuseUnlessSignedIn(request);
    if (refusal) return refusal;
    const limit = rateLimit(`storage:${getClientIdentifier(request)}`);
    if (!limit.allowed) return rateLimitResponse(limit.resetIn);
    return json(await action(request));
  } catch (error) {
    return errorResponse(error);
  }
};

export const GET = handle(() => getKeys());

export const POST = handle(async (request) => {
  const { keyText } = await readJson(request);
  if (typeof keyText !== 'string' || keyText.length > MAX_KEY_LENGTH) throw new RequestError('That answer key is too long to save.');
  return saveKeyText(keyText);
});

export const DELETE = handle(async (request) => {
  const id = new URL(request.url).searchParams.get('id');
  if (!id) throw new RequestError('Which key?');
  await deleteKey(id);
  return { deleted: id };
});
