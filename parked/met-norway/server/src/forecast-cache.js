// Decides for each request: answer from memory, ask the weather service, or fall back to an old answer.

import { promisify } from 'node:util';
import { gzip } from 'node:zlib';

import { Lru } from './lru.js';
import { callUpstream } from './upstream.js';

const compress = promisify(gzip);

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;

export const DEFAULT_LIMITS = {
  maxEntries: 2000,
  maxBytes: 2 * 1024 * 1024,
  timeoutMs: 10_000,
  callsPerSecond: 10,
  maxUrlLength: 512,
  staleMaxAgeMs: 48 * HOUR,
  staleExpiresMs: 5 * MINUTE,
  retryFailedMs: MINUTE,
  backoffMs: MINUTE,
  jitterMs: 5 * MINUTE,
  nordicMinimumMs: 30 * MINUTE,
  minimumMs: 3 * HOUR,
};

function httpDate(text) {
  const time = Date.parse(text ?? '');
  return Number.isNaN(time) ? null : time;
}

// Only the Nordic model reports a chance of precipitation for the first step.
function isNordic(json) {
  const details = json.properties.timeseries[0].data.next_1_hours?.details;
  return details !== undefined && Object.hasOwn(details, 'probability_of_precipitation');
}

export function createForecastCache({ userAgent, clock, random, fetch, limits, log }) {
  const entries = new Lru(limits.maxEntries);
  const failures = new Lru(limits.maxEntries); // key -> time of the next allowed attempt
  const inflight = new Map();
  let recentCalls = [];
  let backoffUntil = 0;

  function takeSlot() {
    const now = clock();
    recentCalls = recentCalls.filter((time) => now - time < 1000);
    if (recentCalls.length >= limits.callsPerSecond) return false;
    recentCalls.push(now);
    return true;
  }

  function fallback(entry, status, waitMs) {
    if (entry && clock() - entry.validatedAt <= limits.staleMaxAgeMs) return { entry, state: 'stale' };
    return { status, retryAfter: waitMs === undefined ? undefined : Math.max(1, Math.ceil(waitMs / 1000)) };
  }

  function expiry(headers, minimumMs) {
    const now = clock();
    const upstream = httpDate(headers.get('expires')) ?? 0;
    return Math.max(upstream, now + minimumMs) + Math.floor(random() * limits.jitterMs);
  }

  function noteFailure(key, result) {
    const now = clock();
    failures.set(key, now + limits.retryFailedMs);
    if (result.status === 429) {
      const header = result.headers.get('retry-after')?.trim() ?? '';
      const until = /^\d+$/.test(header) ? now + Number(header) * 1000 : (httpDate(header) ?? now + limits.backoffMs);
      backoffUntil = Math.max(backoffUntil, until);
      log(`upstream 429: too many requests, pausing for ${Math.max(0, Math.ceil((until - now) / 1000))} s`);
    } else if (result.status === 403) {
      backoffUntil = Math.max(backoffUntil, now + limits.backoffMs); // refused for every place, so stop asking for a while
      log('upstream 403: THE USER AGENT WAS REFUSED. Set MET_USER_AGENT to an identifying value with contact details.');
    } else {
      log(`upstream failed: ${result.reason}`);
    }
  }

  async function refresh({ key, url, kind }, old) {
    const headers = { 'user-agent': userAgent, 'accept-encoding': 'gzip' };
    if (old?.upstreamLastModified) headers['if-modified-since'] = old.upstreamLastModified;

    const result = await callUpstream({
      fetch, url, kind, headers, takeSlot, timeoutMs: limits.timeoutMs, maxBytes: limits.maxBytes,
    });

    if (result.type === 'notModified' && old) {
      const entry = { ...old, validatedAt: clock(), expiresAt: expiry(result.headers, old.minimumMs) };
      entries.set(key, entry);
      failures.delete(key);
      return { entry, state: 'renewed' };
    }

    if (result.type === 'ok') {
      if (result.status === 203) log('upstream 203: this product version is deprecated or in beta, check the MET documentation');
      const minimumMs = kind === 'forecast' && isNordic(result.json) ? limits.nordicMinimumMs : limits.minimumMs;
      const upstreamLastModified = result.headers.get('last-modified');
      const entry = {
        gzipped: await compress(result.body),
        upstreamLastModified,
        // HTTP dates have no milliseconds.
        lastModified: Math.floor((httpDate(upstreamLastModified) ?? clock()) / 1000) * 1000,
        validatedAt: clock(),
        expiresAt: expiry(result.headers, minimumMs),
        minimumMs,
      };
      entries.set(key, entry);
      failures.delete(key);
      return { entry, state: 'miss' };
    }

    noteFailure(key, result.type === 'failed' ? result : { reason: '304 without a cached answer' });
    return fallback(old, 502);
  }

  // Resolves to { entry, state } or { status, retryAfter }.
  return function lookup(request) {
    const { key } = request;
    const now = clock();
    const entry = entries.get(key);
    if (entry && now < entry.expiresAt) return { entry, state: 'hit' };

    const running = inflight.get(key);
    if (running) return running;

    if (now < backoffUntil) return fallback(entry, 503, backoffUntil - now);
    if (now < (failures.get(key) ?? 0)) return fallback(entry, 502);
    if (!takeSlot()) return fallback(entry, 503, 1000);

    const pending = refresh(request, entry).finally(() => inflight.delete(key));
    inflight.set(key, pending);
    return pending;
  };
}
