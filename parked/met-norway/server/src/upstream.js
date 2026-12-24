// One request to the weather service, with a time limit, a size limit and a shape check.

const REDIRECTS = new Set([301, 302, 303, 307, 308]);
const MAX_REDIRECTS = 2;

const isObject = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);

const SHAPES = {
  forecast: (json) => {
    const series = json.properties.timeseries;
    return Array.isArray(series) && series.length > 0 && isObject(series[0]?.data);
  },
  sun: (json) => json.properties.body === 'Sun',
};

function parseBody(body, kind) {
  try {
    const json = JSON.parse(body.toString('utf8'));
    if (json?.type === 'Feature' && isObject(json.properties) && SHAPES[kind](json)) return json;
  } catch {
    // Not JSON: reported by the caller.
  }
  return null;
}

async function readLimited(response, maxBytes) {
  const chunks = [];
  let size = 0;
  // Leaving the loop by throwing cancels the stream.
  for await (const chunk of response.body ?? []) {
    size += chunk.length;
    if (size > maxBytes) throw new RangeError('too large');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

const discard = (response) => response.body?.cancel().catch(() => {});

// Resolves to { type: 'ok' | 'notModified' | 'failed' } and never rejects.
export async function callUpstream({ fetch, url, kind, headers, timeoutMs, maxBytes, takeSlot }) {
  const signal = AbortSignal.timeout(timeoutMs);
  let target = url;
  try {
    for (let hop = 0; ; hop++) {
      const response = await fetch(target, { headers, signal, redirect: 'manual' });
      const { status } = response;

      if (status === 200 || status === 203) {
        const body = await readLimited(response, maxBytes);
        const json = parseBody(body, kind);
        if (!json) return { type: 'failed', reason: 'unexpected body' };
        return { type: 'ok', status, body, json, headers: response.headers };
      }

      await discard(response);
      if (status === 304) return { type: 'notModified', headers: response.headers };

      if (REDIRECTS.has(status)) {
        const location = response.headers.get('location');
        const next = location && new URL(location, target);
        if (!next || next.origin !== new URL(url).origin) return { type: 'failed', reason: 'redirect refused' };
        if (hop >= MAX_REDIRECTS || !takeSlot()) return { type: 'failed', reason: 'redirect not followed' };
        target = next.href;
        continue;
      }

      return { type: 'failed', status, headers: response.headers, reason: `status ${status}` };
    }
  } catch (error) {
    // Only the error's kind is kept: messages can contain the address, and so the coordinates.
    const reason = error instanceof RangeError ? 'response too large' : (error.cause?.code ?? error.name);
    return { type: 'failed', reason };
  }
}
