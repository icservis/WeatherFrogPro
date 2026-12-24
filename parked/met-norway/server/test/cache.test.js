import assert from 'node:assert/strict';
import { test } from 'node:test';

import { answer, fixture, HOUR, LONGYEARBYEN, MINUTE, OSLO, PRAGUE, setup, START, SUN, until } from './helpers.js';

const expiresIn = (res) => Date.parse(res.headers.expires) - START;

test('minimum cache time: 30 minutes for the Nordic model, 3 hours elsewhere and for the sun', async (t) => {
  const app = await setup(t);
  for (const [path, minimum] of [[OSLO, 30 * MINUTE], [PRAGUE, 3 * HOUR], [LONGYEARBYEN, 3 * HOUR], [SUN, 3 * HOUR]]) {
    const res = await app.get(path);
    assert.equal(expiresIn(res), minimum, path);
    assert.equal(res.headers['cache-control'], `public, max-age=${minimum / 1000}`);
  }
  app.now += 30 * MINUTE - 1;
  await app.get(OSLO);
  assert.equal(app.stub.requests.length, 4);
  app.now += 1;
  await app.get(OSLO);
  await app.get(PRAGUE);
  assert.equal(app.stub.requests.length, 5);
});

test('a later upstream Expires wins over the minimum', async (t) => {
  const app = await setup(t);
  app.stub.expires = START + 5 * HOUR;
  assert.equal(expiresIn(await app.get(OSLO)), 5 * HOUR);
});

test('a random delay of up to 5 minutes is added', async (t) => {
  const app = await setup(t, { random: () => 0.5 });
  app.stub.expires = null;
  assert.equal(expiresIn(await app.get(OSLO)), 30 * MINUTE + 150_000);
});

test('upstream 304 renews the entry', async (t) => {
  const app = await setup(t);
  const first = await app.get(OSLO);
  app.now += HOUR;
  app.stub.respond = answer(304);
  const renewed = await app.get(OSLO);
  assert.equal(renewed.status, 200);
  assert.deepEqual(renewed.body, fixture('forecast-oslo'));
  assert.equal(renewed.headers['x-forecast-stale'], undefined);
  assert.equal(renewed.headers['last-modified'], first.headers['last-modified']);
  assert.equal(app.stub.requests[1].headers['if-modified-since'], first.headers['last-modified']);
  assert.equal(expiresIn(renewed), HOUR + 30 * MINUTE);
  assert.match(app.logs.at(-1), / renewed$/);
  await app.get(OSLO);
  assert.equal(app.stub.requests.length, 2);
});

test('simultaneous requests for one place share one upstream call', async (t) => {
  const app = await setup(t);
  let release;
  app.stub.respond = (req, res) => {
    release = () => res.writeHead(200).end(fixture('forecast-prague'));
  };
  const all = Promise.all([1, 2, 3, 4, 5].map(() => app.get(PRAGUE)));
  await until(() => release && app.received === 5);
  release();
  for (const res of await all) assert.equal(res.status, 200);
  assert.equal(app.stub.requests.length, 1);
});

test('the least recently used entry is evicted', async (t) => {
  const app = await setup(t, { limits: { maxEntries: 2 } });
  await app.get(OSLO);
  await app.get(PRAGUE);
  await app.get(OSLO);
  await app.get(LONGYEARBYEN); // evicts Prague
  await app.get(OSLO);
  assert.equal(app.stub.requests.length, 3);
  await app.get(PRAGUE);
  assert.equal(app.stub.requests.length, 4);
});

const FAILURES = {
  'server error': answer(500, {}, 'secret stack trace'),
  'unavailable': answer(503),
  forbidden: answer(403),
  'too many requests': answer(429),
  'client error': answer(422),
  'dropped connection': (req, res) => res.destroy(),
  'not JSON': answer(200, {}, '<html>'),
  'wrong shape': answer(200, {}, '{"type":"Feature","properties":{}}'),
  'empty series': answer(200, {}, '{"type":"Feature","properties":{"timeseries":[]}}'),
  'too large': answer(200, {}, ' '.repeat(3 * 1024 * 1024)),
  timeout: () => {},
  '304 to nothing': answer(304),
};

for (const [name, respond] of Object.entries(FAILURES)) {
  test(`upstream ${name}: old answer marked stale, else 502`, async (t) => {
    const app = await setup(t, { limits: { timeoutMs: 100 } });
    await app.get(OSLO);
    app.now += HOUR;
    app.stub.respond = respond;

    // '304 to nothing' is a normal renewal for a cached place.
    if (name !== '304 to nothing') {
      const old = await app.get(OSLO);
      assert.equal(old.status, 200);
      assert.equal(old.headers['x-forecast-stale'], '1');
      assert.equal(Date.parse(old.headers.expires), app.now + 5 * MINUTE);
      assert.equal(old.headers['cache-control'], 'public, max-age=300');
      assert.deepEqual(old.body, fixture('forecast-oslo'));
      assert.match(app.logs.at(-1), / stale$/);
      app.now += 2 * MINUTE; // past the pause that a 429 causes
    }

    const none = await app.get(PRAGUE);
    assert.equal(none.status, 502);
    assert.equal(none.text, '{"error":"the weather service did not answer"}');
    assert.equal(none.headers['cache-control'], 'no-store');
  });
}

test('a network error is a 502', async (t) => {
  const app = await setup(t, { upstreamUrl: 'http://127.0.0.1:1/weatherapi' });
  assert.equal((await app.get(PRAGUE)).status, 502);
});

test('403 is logged clearly', async (t) => {
  const app = await setup(t);
  app.stub.respond = answer(403);
  await app.get(PRAGUE);
  assert.ok(app.logs.some((line) => /403.*USER AGENT WAS REFUSED/.test(line)));
});

test('403 pauses calls for every place, then tries again', async (t) => {
  const app = await setup(t);
  app.stub.respond = answer(403);
  await app.get(PRAGUE);
  const calls = app.stub.requests.length;
  const other = await app.get(OSLO);
  assert.equal(other.status, 503);
  assert.ok(Number(other.headers['retry-after']) > 0);
  assert.equal(app.stub.requests.length, calls);
  app.now += 60_000;
  await app.get(OSLO);
  assert.equal(app.stub.requests.length, calls + 1);
});

test('an old answer is served for 48 hours and no longer', async (t) => {
  const app = await setup(t);
  await app.get(OSLO);
  app.stub.respond = answer(500);
  app.now = START + 48 * HOUR;
  assert.equal((await app.get(OSLO)).headers['x-forecast-stale'], '1');
  app.now += 1;
  assert.equal((await app.get(OSLO)).status, 502);
});

test('a stale answer can also be a 304 to the client', async (t) => {
  const app = await setup(t);
  const first = await app.get(OSLO);
  app.now += HOUR;
  app.stub.respond = answer(500);
  const res = await app.get(OSLO, { headers: { 'if-modified-since': first.headers['last-modified'] } });
  assert.equal(res.status, 304);
  assert.equal(res.headers['x-forecast-stale'], '1');
});

test('a failed place waits 60 seconds before upstream is asked again', async (t) => {
  const app = await setup(t);
  app.stub.respond = answer(500);
  await app.get(PRAGUE);
  app.now += MINUTE - 1;
  assert.equal((await app.get(PRAGUE)).status, 502);
  assert.equal(app.stub.requests.length, 1);
  app.now += 1;
  app.stub.respond = null;
  assert.equal((await app.get(PRAGUE)).status, 200);
  assert.equal(app.stub.requests.length, 2);
});

for (const [name, retryAfter, pause] of [
  ['seconds', '120', 120_000],
  ['a date', new Date(START + 5 * MINUTE).toUTCString(), 5 * MINUTE],
  ['nothing', undefined, MINUTE],
]) {
  test(`after a 429 with Retry-After as ${name}, upstream is left alone`, async (t) => {
    const app = await setup(t);
    await app.get(OSLO);
    app.now = START + HOUR;
    app.stub.expires = null;
    app.stub.respond = answer(429, retryAfter ? { 'retry-after': retryAfter } : {});
    // The stubbed date is relative to START, so move it along with the clock.
    if (name === 'a date') app.stub.respond = answer(429, { 'retry-after': new Date(app.now + pause).toUTCString() });
    assert.equal((await app.get(PRAGUE)).status, 502);

    app.now += pause - 1000;
    const other = await app.get(LONGYEARBYEN);
    assert.equal(other.status, 503);
    assert.equal(other.headers['retry-after'], '1');
    assert.equal((await app.get(OSLO)).headers['x-forecast-stale'], '1');
    assert.equal(app.stub.requests.length, 2);

    app.now += 1000;
    app.stub.respond = null;
    assert.equal((await app.get(LONGYEARBYEN)).status, 200);
  });
}

test('at most 10 upstream calls a second', async (t) => {
  const app = await setup(t);
  await app.get(OSLO);
  app.now += HOUR;
  for (let i = 0; i < 10; i++) {
    assert.equal((await app.get(`/v1/forecast?lat=${i}&lon=0`)).status, 200);
  }
  const refused = await app.get(PRAGUE);
  assert.equal(refused.status, 503);
  assert.equal(refused.headers['retry-after'], '1');
  const old = await app.get(OSLO);
  assert.equal(old.status, 200);
  assert.equal(old.headers['x-forecast-stale'], '1');
  assert.equal(app.stub.requests.length, 11);

  app.now += 1000;
  assert.equal((await app.get(PRAGUE)).status, 200);
});

test('a redirect on the same host is followed, to another host it is not', async (t) => {
  const app = await setup(t);
  const elsewhere = await setup(t);
  app.stub.respond = answer(302, { location: `${elsewhere.url}/health` });
  assert.equal((await app.get(OSLO)).status, 502);
  assert.equal(elsewhere.received, 0);

  app.stub.respond = (req, res) => {
    if (req.url.startsWith('/moved')) res.writeHead(200).end(fixture('forecast-prague'));
    else res.writeHead(301, { location: '/moved' }).end();
  };
  assert.equal((await app.get(PRAGUE)).status, 200);
});

test('a 203 from upstream is used and logged', async (t) => {
  const app = await setup(t);
  app.stub.respond = answer(203, {}, fixture('forecast-prague'));
  assert.equal((await app.get(PRAGUE)).status, 200);
  assert.ok(app.logs.some((line) => line.startsWith('upstream 203')));
});
