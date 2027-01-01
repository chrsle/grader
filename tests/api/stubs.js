// Real HTTP servers standing in for OpenAI and Supabase, so the routes and both client
// libraries run unchanged and nothing leaves the machine.
import { createServer } from 'http';

async function serve(handler) {
  const server = createServer(async (req, res) => {
    let text = '';
    for await (const chunk of req) text += chunk;
    const [status, body] = handler({ method: req.method, url: req.url, headers: req.headers, body: text ? JSON.parse(text) : null });
    res.writeHead(status, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(body));
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  return { url: `http://127.0.0.1:${server.address().port}`, close: () => server.close() };
}

export async function startOpenAI() {
  const stub = { requests: [], reply: null, status: 200, finishReason: 'stop' };
  const server = await serve((request) => {
    stub.requests.push(request);
    if (stub.status !== 200) return [stub.status, { error: { message: "secret student text" } }];
    const content = typeof stub.reply === 'string' ? stub.reply : JSON.stringify(stub.reply);
    return [200, { choices: [{ message: { role: 'assistant', content }, finish_reason: stub.finishReason }] }];
  });
  return Object.assign(stub, server);
}

/** Answers the few calls the site makes. The counting function itself is tested in tests/db. */
export async function startSupabase() {
  const stub = { requests: [], keys: [], used: {}, down: false };
  const server = await serve((request) => {
    stub.requests.push(request);
    if (stub.down) return [500, { message: 'down' }];
    const path = request.url.replace('/rest/v1/', '').split('?')[0];
    if (path === 'rpc/grader_take_check') {
      const { p_account, p_limit, p_daily_cap } = request.body;
      const used = stub.used[p_account] ?? 0;
      if (used >= p_limit) return [200, { outcome: 'limit', used }];
      if (p_daily_cap < 1) return [200, { outcome: 'busy', used }];
      return [200, { outcome: 'ok', used: (stub.used[p_account] = used + 1) }];
    }
    if (path === 'rpc/grader_return_check') return [200, (stub.used[request.body.p_account] -= 1, null)];
    if (path === 'answer_keys' && request.method === 'GET') return [200, stub.keys];
    if (path === 'answer_keys' && request.method === 'POST') {
      const row = { id: stub.keys.length + 1, created_at: '2027-01-01T00:00:00Z', ...request.body };
      stub.keys.unshift(row);
      return [201, row];
    }
    if (path === 'answer_keys' && request.method === 'DELETE') {
      stub.keys = stub.keys.filter(k => !request.url.includes(`id=eq.${k.id}`));
      return [200, []];
    }
    if (path === 'test_results') return [201, null];
    return [404, {}];
  });
  return Object.assign(stub, server);
}

let address = 0;
/** A request from a fresh address, so tests don't share a rate limit. */
export const request = (path, { method = 'POST', body, headers = {}, ip = `10.0.0.${++address}` } = {}) =>
  new Request(`http://localhost${path}`, {
    method, body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
    headers: { 'x-forwarded-for': ip, ...headers },
  });
