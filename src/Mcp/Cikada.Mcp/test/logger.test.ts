import assert from 'node:assert/strict';
import { test } from 'node:test';
import { formatLog } from '../src/logger.js';

const env = { SENTRY_ENVIRONMENT: 'test', SENTRY_RELEASE: 'v1.2.3' };
const now = new Date('2026-11-29T10:00:00.000Z');

test('a request line is Serilog compact JSON with level by status', () => {
  const ok = JSON.parse(formatLog({ msg: 'request', method: 'POST', path: '/mcp', status: 200, ms: 5 }, env, now));
  assert.deepEqual(ok, { '@t': '2026-11-29T10:00:00.000Z', '@m': 'POST /mcp 200 in 5 ms', method: 'POST', path: '/mcp', status: 200, ms: 5, Module: 'mcp', Environment: 'test', Release: 'v1.2.3' });
  assert.equal(JSON.parse(formatLog({ msg: 'request', method: 'POST', path: '/mcp', status: 401, ms: 1 }, env, now))['@l'], 'Warning');
  assert.equal(JSON.parse(formatLog({ msg: 'request', method: 'POST', path: '/mcp', status: 500, ms: 1 }, env, now))['@l'], 'Error');
});

test('an Error becomes @x with its stack; Environment and Release are omitted when unset', () => {
  const line = JSON.parse(formatLog({ msg: 'error', path: '/mcp', error: new Error('boom') }, {}, now));
  assert.equal(line['@l'], 'Error');
  assert.match(line['@x'], /^Error: boom\n\s+at /);
  assert.equal('Environment' in line, false);
  assert.equal('Release' in line, false);
});