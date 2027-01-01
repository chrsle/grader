// The browser's calls to this site's own API.
import { API_ENDPOINTS, API_FETCH_TIMEOUT_MS } from './constants';

/** Sent when the sign-in has ended, so the page can ask for the access code again. */
export const SIGNED_OUT_EVENT = 'grader:signed-out';

const wait = (seconds) => new Promise(resolve => setTimeout(resolve, seconds * 1000));

async function call(path, { method = 'GET', body } = {}, retries = 2) {
  const response = await fetch(path, {
    method,
    headers: body ? { 'Content-Type': 'application/json' } : undefined,
    body: body && JSON.stringify(body),
    signal: AbortSignal.timeout(API_FETCH_TIMEOUT_MS),
  });
  // A whole class can outrun the rate limit. Wait as told instead of failing the paper.
  if (response.status === 429 && retries > 0) {
    await wait(Number(response.headers.get('Retry-After')) || 5);
    return call(path, { method, body }, retries - 1);
  }
  const data = await response.json().catch(() => ({}));
  if (response.status === 401 && path !== API_ENDPOINTS.SESSION) window.dispatchEvent(new Event(SIGNED_OUT_EVENT));
  if (!response.ok) throw new Error(data.error || `The server answered with error ${response.status}.`);
  return data;
}

export const getSession = () => call(API_ENDPOINTS.SESSION);
export const signIn = (code) => call(API_ENDPOINTS.SESSION, { method: 'POST', body: { code } }, 0);
export const signOut = () => call(API_ENDPOINTS.SESSION, { method: 'DELETE' });

export const verifyWork = (extractedText, keyText) =>
  call(API_ENDPOINTS.VERIFY, { method: 'POST', body: { extractedText, keyText } }).then(data => data.result);
export const generatePractice = (request) =>
  call(API_ENDPOINTS.GENERATE_PRACTICE, { method: 'POST', body: request }).then(data => data.problems);

export const getKeys = () => call(API_ENDPOINTS.KEYS);
export const saveKeyText = (keyText) => call(API_ENDPOINTS.KEYS, { method: 'POST', body: { keyText } });
export const deleteKey = (id) => call(`${API_ENDPOINTS.KEYS}?id=${encodeURIComponent(id)}`, { method: 'DELETE' });
export const saveResult = (result) => call(API_ENDPOINTS.RESULTS, { method: 'POST', body: result });
