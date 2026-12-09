const test = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const { createApp } = require('../src/app');

process.env.JWT_SECRET = 'test-secret-that-is-long-enough';
process.env.CORS_ORIGIN = 'http://localhost';

test('healthz reports server liveness without a database', async () => {
  const response = await request(createApp(null)).get('/healthz');
  assert.equal(response.status, 200);
  assert.deepEqual(response.body, { status: 'ok', backend: 'ok' });
});

test('health reports unavailable database without credentials', async () => {
  const response = await request(createApp(null)).get('/api/health');
  assert.equal(response.status, 503);
  assert.equal(response.body.backend, 'ok');
  assert.deepEqual(response.body.database, {
    connection: 'not_configured',
    query: 'not_run',
  });
  assert.equal(response.body.liveDatabase, false);
});

test('health reports successful database connection and query', async () => {
  const pool = {
    getConnection: async () => ({
      execute: async (sql) => {
        assert.equal(sql, 'SELECT 1');
      },
      release: () => {},
    }),
  };
  const response = await request(createApp(pool)).get('/api/health');

  assert.equal(response.status, 200);
  assert.equal(response.body.backend, 'ok');
  assert.deepEqual(response.body.database, { connection: 'ok', query: 'ok' });
  assert.equal(response.body.liveDatabase, true);
});

test('health distinguishes a connected database with a failed query', async () => {
  const pool = {
    getConnection: async () => ({
      execute: async () => {
        const error = new Error('Query failed');
        error.code = 'ER_PARSE_ERROR';
        throw error;
      },
      release: () => {},
    }),
  };
  const response = await request(createApp(pool)).get('/api/health');

  assert.equal(response.status, 503);
  assert.equal(response.body.backend, 'ok');
  assert.deepEqual(response.body.database, { connection: 'ok', query: 'failed' });
  assert.equal(response.body.liveDatabase, false);
});

test('unknown routes return JSON 404', async () => {
  const response = await request(createApp(null)).get('/api/not-a-route');
  assert.equal(response.status, 404);
  assert.equal(response.body.error, 'Not found');
});

test('authentication reports unconfigured database instead of crashing', async () => {
  const response = await request(createApp(null))
    .post('/api/auth/login')
    .send({ email: 'student@example.test', password: 'a-valid-test-password' });
  assert.equal(response.status, 503);
  assert.equal(response.body.error, 'Database is not configured');
});

test('registration reports inaccessible database instead of an internal server error', async () => {
  const pool = {
    execute: async () => {
      const error = new Error('Database access denied');
      error.code = 'ER_DBACCESS_DENIED_ERROR';
      throw error;
    },
  };
  const response = await request(createApp(pool))
    .post('/api/auth/register')
    .send({
      fullName: 'Local Smoke Test',
      email: 'student@example.test',
      password: 'a-valid-test-password',
    });

  assert.equal(response.status, 503);
  assert.equal(response.body.error, 'Database is unavailable or inaccessible');
});

test('invalid input returns a validation response', async () => {
  const response = await request(createApp(null))
    .post('/api/auth/login')
    .send({ email: 'not-an-email', password: '' });
  assert.equal(response.status, 400);
  assert.equal(response.body.error, 'Validation failed');
});

test('missing public avatar returns JSON 404', async () => {
  const response = await request(createApp(null))
    .get('/api/profile/avatar/missing.png');
  assert.equal(response.status, 404);
  assert.equal(response.body.error, 'Avatar not found');
});
