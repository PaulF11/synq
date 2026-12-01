const test = require('node:test');
const assert = require('node:assert/strict');
const { migrate } = require('../src/migrate');

test('migration runner refuses a database other than defaultdb before connecting', async () => {
  await assert.rejects(
    migrate({ database: 'synq' }),
    /Refusing to migrate unexpected database/,
  );
});
