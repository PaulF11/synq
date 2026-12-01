const test = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const { createApp } = require('../src/app');

process.env.JWT_SECRET = 'test-secret-that-is-long-enough';

test('database failures during session lookup are not reported as invalid tokens', async () => {
  const pool = {
    execute: async () => {
      const error = new Error('Database access denied');
      error.code = 'ER_DBACCESS_DENIED_ERROR';
      throw error;
    },
  };
  const token = jwt.sign({ sub: 'student-id' }, process.env.JWT_SECRET);
  const response = await request(createApp(pool))
    .get('/api/profile/me')
    .set('Authorization', `Bearer ${token}`);

  assert.equal(response.status, 503);
  assert.equal(response.body.error, 'Database is unavailable or inaccessible');
});
