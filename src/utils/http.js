/** An error whose message is safe and useful to show to the person. */
export class RequestError extends Error {
  constructor(message, status = 400, details = {}) {
    super(message);
    this.status = status;
    this.details = details;
  }
}

export const json = (body, status = 200, headers = {}) =>
  Response.json(body, { status, headers });

export async function readJson(request) {
  try {
    const body = await request.json();
    if (body && typeof body === 'object') return body;
  } catch { /* fall through */ }
  throw new RequestError('The request was not valid JSON.');
}

/** Turns anything a route throws into a response, without leaking internals. */
export function errorResponse(error) {
  if (error instanceof RequestError) {
    return json({ error: error.message, ...error.details }, error.status);
  }
  console.error(error);
  return json({ error: 'Something went wrong on our side. Please try again.' }, 500);
}
