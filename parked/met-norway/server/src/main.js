// Reads the environment, starts listening and shuts down cleanly.

import { createServer } from 'node:http';

import { createApp } from './app.js';

const DEFAULT_USER_AGENT = 'forecast-client-test/0.1';
const SHUTDOWN_GRACE_MS = 5000;

const port = Number(process.env.PORT || 8787);
const host = process.env.HOST || '127.0.0.1';
const upstreamUrl = process.env.UPSTREAM_URL || 'https://api.met.no/weatherapi';
const userAgent = process.env.MET_USER_AGENT || DEFAULT_USER_AGENT;

function fail(message) {
  console.error(message);
  process.exit(1);
}

if (!Number.isInteger(port) || port < 0 || port > 65535) fail('PORT must be a number from 0 to 65535');
if (!URL.canParse(upstreamUrl) || !['http:', 'https:'].includes(new URL(upstreamUrl).protocol)) fail('UPSTREAM_URL must be an http or https address');
if (!/^[\x20-\x7e]+$/.test(userAgent)) fail('MET_USER_AGENT must be plain printable ASCII');
if (userAgent === DEFAULT_USER_AGENT) {
  console.warn('warning: using the default user agent. MET requires an identifying agent with contact details before real use; set MET_USER_AGENT.');
}

const server = createServer(createApp({ upstreamUrl, userAgent }));
server.on('error', (error) => fail(`cannot listen: ${error.code ?? error.name}`));
server.listen(port, host, () => {
  const address = server.address();
  const shown = address.family === 'IPv6' ? `[${address.address}]` : address.address;
  console.log(`listening on http://${shown}:${address.port}`);
});

function shutDown(signal) {
  console.log(`${signal} received, stopping`);
  server.close(() => process.exit(0));
  server.closeIdleConnections();
  setTimeout(() => server.closeAllConnections(), SHUTDOWN_GRACE_MS).unref();
}

process.once('SIGINT', shutDown);
process.once('SIGTERM', shutDown);
