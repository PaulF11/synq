const test = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const { createApp } = require('../src/app');

process.env.JWT_SECRET = 'test-secret-that-is-long-enough';

function createPool(passwordHash) {
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql, values) => {
      statements.push({ sql, values });
      if (sql.includes('SELECT password_hash')) {
        return [[{ password_hash: passwordHash }]];
      }
      return [{ affectedRows: 1 }];
    },
  };
  return {
    statements,
    execute: async (sql) => {
      assert.match(sql, /FROM synq_sessions/);
      return [[{
        id: 'student-id',
        full_name: 'Student Example',
        email: 'student@example.test',
        username: null,
        program: null,
        avatar_url: null,
        qr_identifier: 'a'.repeat(32),
      }]];
    },
    getConnection: async () => connection,
  };
}

function authenticatedRequest(pool) {
  const token = jwt.sign({ sub: 'student-id' }, process.env.JWT_SECRET);
  return request(createApp(pool))
    .post('/api/profile/password')
    .set('Authorization', `Bearer ${token}`);
}

test('authenticated student can change password without revoking current session', async () => {
  const passwordHash = await bcrypt.hash('old-password', 4);
  const pool = createPool(passwordHash);
  const response = await authenticatedRequest(pool).send({
    currentPassword: 'old-password',
    newPassword: 'new-password',
  });

  assert.equal(response.status, 204);
  const update = pool.statements.find(({ sql }) =>
    sql.includes('UPDATE synq_students SET password_hash'),
  );
  assert.ok(update);
  assert.notEqual(update.values[0], passwordHash);
  assert.equal(await bcrypt.compare('new-password', update.values[0]), true);
  const sessionsUpdate = pool.statements.find(({ sql }) =>
    sql.includes('UPDATE synq_sessions'),
  );
  assert.ok(sessionsUpdate);
  assert.match(sessionsUpdate.sql, /token_hash <> \?/);
});

test('wrong current password does not update the account', async () => {
  const passwordHash = await bcrypt.hash('old-password', 4);
  const pool = createPool(passwordHash);
  const response = await authenticatedRequest(pool).send({
    currentPassword: 'incorrect-password',
    newPassword: 'new-password',
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.error, 'Current password is incorrect');
  assert.equal(
    pool.statements.some(({ sql }) =>
      sql.includes('UPDATE synq_students SET password_hash'),
    ),
    false,
  );
});
