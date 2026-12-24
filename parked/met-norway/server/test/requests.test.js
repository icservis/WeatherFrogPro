import assert from 'node:assert/strict';
import { test } from 'node:test';
import { gunzipSync } from 'node:zlib';

import { fixture, HOUR, OSLO, PRAGUE, setup, START, SUN } from './helpers.js';

test('health answers without calling upstream', async (t) => {
  const app = await setup(t);
  const res = await app.get('/health');
  assert.equal(res.status, 200);
  assert.equal(res.text, '{"ok":true}');
  assert.equal(app.stub.requests.length, 0);
});

test('forecast and sun pass the JSON through unchanged, gzipped or plain', async (t) => {
  const app = await setup(t);
  for (const [path, name] of [[PRAGUE, 'forecast-prague'], [SUN, 'sun-prague']]) {
    const zipped = await app.get(path, { headers: { 'accept-encoding': 'br, gzip;q=0.8' } });
    assert.equal(zipped.status, 200);
    assert.equal(zipped.headers['content-encoding'], 'gzip');
    assert.equal(zipped.headers['content-type'], 'application/json');
    assert.equal(zipped.headers.vary, 'Accept-Encoding');
    assert.equal(Number(zipped.headers['content-length']), zipped.raw.length);
    assert.deepEqual(gunzipSync(zipped.raw), fixture(name));

    for (const headers of [{}, { 'accept-encoding': 'gzip;q=0' }]) {
      const plain = await app.get(path, { headers });
      assert.equal(plain.headers['content-encoding'], undefined);
      assert.equal(plain.headers.vary, 'Accept-Encoding');
      assert.deepEqual(plain.raw, fixture(name));
    }
  }
});

test('upstream gets only the checked values, our user agent and no caller headers', async (t) => {
  const app = await setup(t);
  const res = await app.get('/v1/forecast?lat=59.9123456&lon=10.7461&altitude=9000&callback=x', {
    headers: { 'user-agent': 'caller', cookie: 'a=1', 'x-forwarded-for': '10.0.0.1', authorization: 'Bearer z' },
  });
  assert.equal(res.status, 200);
  const [{ url, headers, method }] = app.stub.requests;
  assert.equal(method, 'GET');
  assert.equal(url, '/weatherapi/locationforecast/2.0/complete?lat=59.91&lon=10.75');
  assert.equal(headers['user-agent'], 'stub-agent/1.0');
  assert.equal(headers['accept-encoding'], 'gzip');
  for (const name of ['cookie', 'x-forwarded-for', 'authorization', 'if-modified-since']) {
    assert.equal(headers[name], undefined, name);
  }
});

test('the offset survives the round trip and coordinates are normalised', async (t) => {
  const app = await setup(t);
  assert.equal((await app.get('/v1/sun?lat=-0.001&lon=14.4000&date=2028-02-29&offset=%2B01:00&x=1')).status, 200);
  assert.equal((await app.get('/v1/sun?lat=0&lon=14.4&date=2028-02-29&offset=-03:30')).status, 200);
  const sent = app.stub.requests.map((r) => new URL(r.url, 'http://stub'));
  assert.equal(sent[0].pathname, '/weatherapi/sunrise/3.0/sun');
  assert.match(sent[0].search, /offset=%2B01%3A00/);
  assert.deepEqual(Object.fromEntries(sent[0].searchParams), { lat: '0', lon: '14.4', date: '2028-02-29', offset: '+01:00' });
  assert.equal(sent[1].searchParams.get('offset'), '-03:30');
});

test('a bare plus is refused with a hint', async (t) => {
  const app = await setup(t);
  const res = await app.get('/v1/sun?lat=50.09&lon=14.42&date=2026-12-24&offset=+01:00');
  assert.equal(res.status, 400);
  assert.match(JSON.parse(res.text).error, /offset.*%2B/);
  assert.equal(app.stub.requests.length, 0);
});

test('bad input gives 400 and never reaches upstream', async (t) => {
  const app = await setup(t);
  const forecast = [
    '', '?lat=50', '?lon=14', '?lat=&lon=14', '?lat=abc&lon=14', '?lat=1e1&lon=14', '?lat=0x10&lon=14',
    '?lat=.5&lon=14', '?lat=5.&lon=14', '?lat=%2B50&lon=14', '?lat=+50&lon=14', '?lat=NaN&lon=14',
    '?lat=Infinity&lon=14', '?lat=90.001&lon=14', '?lat=-91&lon=14', '?lat=50&lon=180.5', '?lat=50&lon=-181',
    '?lat=50,1&lon=14', '?lat=50&lat=51&lon=14', '?lat=50&lon=14&x=1&x=2', '?lat=50%20&lon=14',
    `?lat=50&lon=14&pad=${'a'.repeat(600)}`,
  ].map((query) => `/v1/forecast${query}`);

  const sun = [
    ['date', '2026-02-29'], ['date', '2026-13-01'], ['date', '2026-04-31'], ['date', '2026-1-1'],
    ['date', 'today'], ['date', ''], ['offset', '01:00'], ['offset', '%2B1:00'], ['offset', '%2B14:01'],
    ['offset', '-12:01'], ['offset', '%2B01:60'], ['offset', 'Z'], ['offset', ''],
  ].map(([name, value]) => {
    const values = { lat: '50', lon: '14', date: '2026-12-24', offset: '%2B01:00', [name]: value };
    return `/v1/sun?${Object.entries(values).map((pair) => pair.join('=')).join('&')}`;
  });
  sun.push('/v1/sun?lat=50&lon=14&date=2026-12-24', '/v1/sun?lat=50&lon=14&offset=%2B01:00');

  for (const path of [...forecast, ...sun]) {
    const res = await app.get(path);
    assert.equal(res.status, 400, path);
    assert.equal(typeof JSON.parse(res.text).error, 'string', path);
  }
  assert.equal(app.stub.requests.length, 0);
});

test('the edges of the ranges are accepted', async (t) => {
  const app = await setup(t);
  for (const path of [
    '/v1/forecast?lat=-90&lon=180',
    '/v1/forecast?lat=90&lon=-180',
    '/v1/sun?lat=1&lon=1&date=2026-12-24&offset=%2B14:00',
    '/v1/sun?lat=1&lon=1&date=2026-12-24&offset=-12:00',
  ]) {
    assert.equal((await app.get(path)).status, 200, path);
  }
});

test('only GET and HEAD, only known paths', async (t) => {
  const app = await setup(t);
  for (const method of ['POST', 'PUT', 'DELETE', 'OPTIONS']) {
    const res = await app.get(PRAGUE, { method });
    assert.equal(res.status, 405);
    assert.equal(res.headers.allow, 'GET, HEAD');
  }
  for (const path of ['/', '/v1', '/v1/forecast/', '/v2/forecast', '/health/x', '/constructor', '/__proto__']) {
    assert.equal((await app.get(path)).status, 404, path);
  }
  assert.equal(app.stub.requests.length, 0);
});

test('HEAD has the headers of GET and no body', async (t) => {
  const app = await setup(t);
  const headers = { 'accept-encoding': 'gzip' };
  const full = await app.get(PRAGUE, { headers });
  const head = await app.get(PRAGUE, { method: 'HEAD', headers });
  assert.equal(head.status, 200);
  assert.equal(head.raw.length, 0);
  for (const name of ['content-length', 'content-encoding', 'expires', 'last-modified', 'cache-control', 'vary']) {
    assert.equal(head.headers[name], full.headers[name], name);
  }
});

test('If-Modified-Since from the client gives 304 when nothing is newer', async (t) => {
  const app = await setup(t);
  const first = await app.get(PRAGUE);
  const modified = first.headers['last-modified'];
  assert.equal(modified, new Date(START - HOUR).toUTCString());

  const same = await app.get(PRAGUE, { headers: { 'if-modified-since': modified } });
  assert.equal(same.status, 304);
  assert.equal(same.raw.length, 0);
  assert.equal(same.headers.expires, first.headers.expires);
  assert.equal(same.headers['cache-control'], first.headers['cache-control']);

  for (const since of [new Date(START - 2 * HOUR).toUTCString(), 'nonsense']) {
    assert.equal((await app.get(PRAGUE, { headers: { 'if-modified-since': since } })).status, 200, since);
  }
});

test('no log line holds a coordinate, a query or an address', async (t) => {
  const app = await setup(t);
  await app.get(OSLO);
  await app.get(OSLO);
  await app.get(SUN);
  await app.get('/v1/forecast?lat=59.91&lon=abc');
  await app.get('/v1/forecast/59.91/10.75?lat=59.91');
  await app.get('/59.91,10.75', { method: 'POST' });
  app.stub.respond = (req, res) => res.destroy();
  await app.get(PRAGUE);
  app.now += 2 * HOUR;
  app.stub.respond = (req, res) => res.writeHead(403).end();
  await app.get(OSLO);
  assert.ok(app.logs.length >= 8);
  for (const line of app.logs) {
    assert.doesNotMatch(line, /59\.91|10\.75|50\.09|14\.42|lat|lon=|\?|127\.0\.0\.1/i, line);
  }
  assert.match(app.logs[0], /^GET \/v1\/forecast 200 \d+ms miss$/);
  assert.match(app.logs[1], /^GET \/v1\/forecast 200 \d+ms hit$/);
});
