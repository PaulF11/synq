const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const { createMaterialStorage } = require('../src/services/material-storage');

test('local material storage preserves exact bytes and supports delete', async () => {
  const directory = await fs.mkdtemp(path.join(os.tmpdir(), 'synq-material-'));
  const previous = process.env.MATERIAL_STORAGE;
  delete process.env.MATERIAL_STORAGE;
  try {
    const storage = createMaterialStorage({ uploadsDirectory: directory });
    const bytes = Buffer.from([0, 1, 2, 255, 10, 13]);
    await storage.put('qa-material.bin', bytes);
    const loaded = await storage.get('qa-material.bin');
    assert.equal(storage.kind, 'local');
    assert.deepEqual(loaded, bytes);
    await storage.delete('qa-material.bin');
    await assert.rejects(storage.get('qa-material.bin'), (error) => error.code === 'ENOENT');
  } finally {
    if (previous === undefined) delete process.env.MATERIAL_STORAGE;
    else process.env.MATERIAL_STORAGE = previous;
    await fs.rm(directory, { recursive: true, force: true });
  }
});

test('R2 storage refuses activation when configuration is incomplete', () => {
  const previous = { ...process.env };
  process.env.MATERIAL_STORAGE = 'r2';
  delete process.env.R2_ENDPOINT;
  delete process.env.R2_BUCKET;
  delete process.env.R2_ACCESS_KEY_ID;
  delete process.env.R2_SECRET_ACCESS_KEY;
  try {
    assert.throws(
      () => createMaterialStorage({ uploadsDirectory: '/tmp/synq-unused' }),
      /R2 storage requires R2_ENDPOINT/,
    );
  } finally {
    process.env = previous;
  }
});
