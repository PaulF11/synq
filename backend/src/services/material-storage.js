const fs = require('node:fs/promises');
const path = require('node:path');

function createLocalMaterialStorage(directory) {
  return {
    kind: 'local',
    async put(key, buffer) {
      await fs.writeFile(path.join(directory, key), buffer);
    },
    async get(key) {
      return fs.readFile(path.join(directory, key));
    },
    async delete(key) {
      try {
        await fs.unlink(path.join(directory, key));
      } catch (error) {
        if (error.code !== 'ENOENT') throw error;
      }
    },
  };
}

function createR2MaterialStorage() {
  const {
    S3Client,
    PutObjectCommand,
    GetObjectCommand,
    DeleteObjectCommand,
  } = require('@aws-sdk/client-s3');
  const endpoint = process.env.R2_ENDPOINT;
  const bucket = process.env.R2_BUCKET;
  const accessKeyId = process.env.R2_ACCESS_KEY_ID;
  const secretAccessKey = process.env.R2_SECRET_ACCESS_KEY;
  if (!endpoint || !bucket || !accessKeyId || !secretAccessKey) {
    throw new Error('R2 storage requires R2_ENDPOINT, R2_BUCKET, R2_ACCESS_KEY_ID, and R2_SECRET_ACCESS_KEY');
  }

  const client = new S3Client({
    region: 'auto',
    endpoint,
    forcePathStyle: true,
    credentials: { accessKeyId, secretAccessKey },
  });

  return {
    kind: 'r2',
    async put(key, buffer) {
      await client.send(new PutObjectCommand({ Bucket: bucket, Key: key, Body: buffer }));
    },
    async get(key) {
      const result = await client.send(new GetObjectCommand({ Bucket: bucket, Key: key }));
      return Buffer.from(await result.Body.transformToByteArray());
    },
    async delete(key) {
      await client.send(new DeleteObjectCommand({ Bucket: bucket, Key: key }));
    },
  };
}

function createMaterialStorage(options = {}) {
  const directory = options.directory;
  if (process.env.MATERIAL_STORAGE === 'r2') return createR2MaterialStorage();
  if (options.uploadsDirectory) {
    const fsSync = require('node:fs');
    fsSync.mkdirSync(options.uploadsDirectory, { recursive: true });
  }
  return createLocalMaterialStorage(directory || options.uploadsDirectory);
}

module.exports = { createMaterialStorage, createLocalMaterialStorage };
