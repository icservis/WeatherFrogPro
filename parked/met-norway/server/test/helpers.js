// A stub weather service, a controllable clock and a raw HTTP client. Everything stays on this machine.

import { readFileSync } from 'node:fs';
import { createServer, request } from 'node:http';
import { gunzipSync, gzipSync } from 'node:zlib';

import { createApp } from '../src/app.js';

export const MINUTE = 60_000;
export const HOUR = 60 * MINUTE;
export const START = Date.UTC(2031, 4, 10, 12, 0, 0);

export const fixture = (name) => readFileSync(new URL(`../../Fixtures/${name}.json`, import.meta.url));

// Places the fixtures were saved for.
export const OSLO = '/v1/forecast?lat=59.91&lon=10.75';
export const PRAGUE = '/v1/forecast?lat=50.09&lon=14.42';
export const LONGYEARBYEN = '/v1/forecast?lat=78.22&lon=15.63';
export const SUN = '/v1/sun?lat=50.09&lon=14.42&date=2026-12-24&offset=%2B01:00';

const FIXTURE_BY_LAT = { 59.91: 'oslo', 50.09: 'prague', 78.22: 'longyearbyen' };

async function listen(t, handler) {
  const server = createServer(handler);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => {
    server.closeAllConnections();
    server.close();
  });
  return `http://127.0.0.1:${server.address().port}`;
}

function serveFixture(stub, req, res) {
  const url = new URL(req.url, 'http://stub');
  const kind = url.pathname.includes('sunrise') ? 'sun' : 'forecast';
  const name = FIXTURE_BY_LAT[url.searchParams.get('lat')] ?? 'prague';
  const body = fixture(`${kind}-${name === 'oslo' && kind === 'sun' ? 'prague' : name}`);
  res.writeHead(200, {
    'Content-Type': 'application/json',
    'Content-Encoding': 'gzip',
    'Last-Modified': new Date(stub.lastModified).toUTCString(),
    ...(stub.expires !== null && { Expires: new Date(stub.expires).toUTCString() }),
  });
  res.end(gzipSync(body));
}

export async function setup(t, { limits, random = () => 0, fetch, upstreamUrl } = {}) {
  const context = { now: START, logs: [], received: 0 };
  context.stub = {
    requests: [],
    lastModified: START - HOUR,
    expires: START, // already over, so the minimum cache time decides
    respond: null, // set to (req, res) to answer differently
  };
  const stubUrl = await listen(t, (req, res) => {
    context.stub.requests.push({ url: req.url, method: req.method, headers: req.headers });
    (context.stub.respond ?? ((q, s) => serveFixture(context.stub, q, s)))(req, res);
  });
  const app = createApp({
    upstreamUrl: upstreamUrl ?? `${stubUrl}/weatherapi`,
    userAgent: 'stub-agent/1.0',
    clock: () => context.now,
    random,
    fetch,
    limits,
    log: (line) => context.logs.push(line),
  });
  context.url = await listen(t, (req, res) => {
    context.received++;
    app(req, res);
  });
  context.get = (path, options) => get(context.url, path, options);
  return context;
}

export function get(baseUrl, path, { method = 'GET', headers = {} } = {}) {
  const { hostname, port } = new URL(baseUrl);
  return new Promise((resolve, reject) => {
    const req = request({ hostname, port, path, method, headers }, (res) => {
      const chunks = [];
      res.on('data', (chunk) => chunks.push(chunk));
      res.on('end', () => {
        const raw = Buffer.concat(chunks);
        const body = res.headers['content-encoding'] === 'gzip' && raw.length ? gunzipSync(raw) : raw;
        resolve({ status: res.statusCode, headers: res.headers, raw, body, text: body.toString() });
      });
    });
    req.on('error', reject);
    req.end();
  });
}

export const answer = (status, headers = {}, body = '') => (req, res) => {
  res.writeHead(status, headers);
  res.end(body);
};

export async function until(check) {
  while (!check()) await new Promise((resolve) => setTimeout(resolve, 5));
}
