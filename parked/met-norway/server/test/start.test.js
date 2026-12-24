import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { get, until } from './helpers.js';

const main = fileURLToPath(new URL('../src/main.js', import.meta.url));

for (const signal of ['SIGINT', 'SIGTERM']) {
  test(`starts from the environment, warns about the default agent and stops on ${signal}`, async (t) => {
    const child = spawn(process.execPath, [main], { env: { PORT: '0', UPSTREAM_URL: 'http://127.0.0.1:1' } });
    t.after(() => child.kill('SIGKILL'));
    let output = '';
    child.stdout.on('data', (chunk) => (output += chunk));
    child.stderr.on('data', (chunk) => (output += chunk));

    await until(() => /listening on \S+/.test(output));
    const [, url] = /listening on (\S+)/.exec(output);
    assert.match(url, /^http:\/\/127\.0\.0\.1:\d+$/);
    assert.equal(output.match(/warning: using the default user agent/g).length, 1);
    assert.equal((await get(url, '/health')).status, 200);

    const exit = new Promise((resolve) => child.on('exit', (code) => resolve(code)));
    child.kill(signal);
    assert.equal(await exit, 0);
  });
}
