// Builds the request handler from injected options.

import { promisify } from 'node:util';
import { gunzip } from 'node:zlib';

import { createForecastCache, DEFAULT_LIMITS } from './forecast-cache.js';
import { BadInput, forecastParams, sunParams } from './params.js';

const decompress = promisify(gunzip);

const ROUTES = {
  '/v1/forecast': { kind: 'forecast', upstreamPath: '/locationforecast/2.0/complete', params: forecastParams },
  '/v1/sun': { kind: 'sun', upstreamPath: '/sunrise/3.0/sun', params: sunParams },
  '/health': {},
};

const ERRORS = {
  502: 'the weather service did not answer',
  503: 'too many requests to the weather service, try again later',
};

function acceptsGzip(header = '') {
  const weights = new Map(
    header.split(',').map((part) => {
      const [name, ...params] = part.trim().toLowerCase().split(';');
      const q = params.map((p) => p.trim()).find((p) => p.startsWith('q='));
      return [name.trim(), q ? Number(q.slice(2)) : 1];
    }),
  );
  return (weights.get('gzip') ?? weights.get('*') ?? 0) > 0;
}

function send(res, status, headers, body) {
  res.writeHead(status, {
    'X-Content-Type-Options': 'nosniff',
    ...headers,
    ...(body && { 'Content-Length': body.length }),
  });
  // Node leaves the body out by itself for HEAD.
  res.end(body);
}

function sendJson(res, status, value, headers) {
  send(res, status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...headers },
    Buffer.from(JSON.stringify(value)));
}

export function createApp({
  upstreamUrl,
  userAgent,
  clock = Date.now,
  random = Math.random,
  fetch = globalThis.fetch,
  limits: overrides = {},
  log = console.log,
}) {
  const limits = { ...DEFAULT_LIMITS, ...overrides };
  const base = upstreamUrl.replace(/\/+$/, '');
  const lookup = createForecastCache({ userAgent, clock, random, fetch, limits, log });

  async function sendEntry(req, res, { entry, state }) {
    const now = clock();
    const stale = state === 'stale';
    const expires = stale ? now + limits.staleExpiresMs : entry.expiresAt;
    const headers = {
      'Last-Modified': new Date(entry.lastModified).toUTCString(),
      Expires: new Date(expires).toUTCString(),
      'Cache-Control': `public, max-age=${Math.max(0, Math.floor((expires - now) / 1000))}`,
      Vary: 'Accept-Encoding',
      ...(stale && { 'X-Forecast-Stale': '1' }),
    };

    if (entry.lastModified <= Date.parse(req.headers['if-modified-since'] ?? '')) {
      return send(res, 304, headers);
    }

    headers['Content-Type'] = 'application/json';
    if (acceptsGzip(req.headers['accept-encoding'])) {
      return send(res, 200, { ...headers, 'Content-Encoding': 'gzip' }, entry.gzipped);
    }
    return send(res, 200, headers, await decompress(entry.gzipped));
  }

  // Returns the cache state for the log line.
  async function respond(req, res, route, queryString) {
    if (!route) return sendJson(res, 404, { error: 'not found' });
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      return sendJson(res, 405, { error: 'only GET and HEAD are allowed' }, { Allow: 'GET, HEAD' });
    }
    if (req.url.length > limits.maxUrlLength) return sendJson(res, 400, { error: 'the address is too long' });
    if (!route.kind) return sendJson(res, 200, { ok: true });

    let params;
    try {
      params = route.params(queryString);
    } catch (error) {
      if (error instanceof BadInput) return sendJson(res, 400, { error: error.message });
      throw error;
    }

    // Built from the fixed base and the checked values only.
    const query = new URLSearchParams(params).toString();
    const result = await lookup({ key: `${route.kind}?${query}`, kind: route.kind, url: `${base}${route.upstreamPath}?${query}` });

    if (!result.entry) {
      return sendJson(res, result.status, { error: ERRORS[result.status] },
        result.retryAfter && { 'Retry-After': String(result.retryAfter) });
    }
    await sendEntry(req, res, result);
    return result.state;
  }

  return async function handle(req, res) {
    const started = performance.now();
    const mark = req.url.indexOf('?');
    const path = mark === -1 ? req.url : req.url.slice(0, mark);
    const route = Object.hasOwn(ROUTES, path) ? ROUTES[path] : undefined;

    let state;
    try {
      state = await respond(req, res, route, mark === -1 ? '' : req.url.slice(mark + 1));
    } catch (error) {
      log(`internal error: ${error.name}`);
      if (res.headersSent) res.destroy();
      else sendJson(res, 500, { error: 'internal error' });
    }
    // An unknown path is not logged as sent: it could hold coordinates.
    log(`${req.method} ${route ? path : '(unknown)'} ${res.statusCode} ${Math.round(performance.now() - started)}ms ${state ?? '-'}`);
  };
}
