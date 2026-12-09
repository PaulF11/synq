const fs = require('fs');
const mysql = require('mysql2/promise');

function createSslConfig() {
  if (process.env.DB_SSL !== 'true') return undefined;
  if (!process.env.DB_SSL_CA_PATH) return { rejectUnauthorized: true };
  return {
    ca: fs.readFileSync(process.env.DB_SSL_CA_PATH),
    rejectUnauthorized: true,
  };
}

function createPool() {
  const host = process.env.DB_HOST || process.env.MYSQL_HOST;
  if (!host) return null;
  const isAivenHost = host.endsWith('.aivencloud.com');
  if (isAivenHost && process.env.DB_SSL !== 'true') {
    throw new Error('Aiven MySQL connections require DB_SSL=true');
  }
  if (isAivenHost && !process.env.DB_SSL_CA_PATH) {
    throw new Error('Aiven MySQL connections require DB_SSL_CA_PATH');
  }
  const connectTimeout = Number(process.env.DB_CONNECT_TIMEOUT_MS || 10000);
  if (!Number.isInteger(connectTimeout) || connectTimeout < 1) {
    throw new Error('DB_CONNECT_TIMEOUT_MS must be a positive integer');
  }
  return mysql.createPool({
    host,
    port: Number(process.env.DB_PORT || process.env.MYSQL_PORT || 3306),
    user: process.env.DB_USER || process.env.MYSQL_USER,
    password: process.env.DB_PASSWORD || process.env.MYSQL_PASSWORD,
    database: process.env.DB_NAME || process.env.MYSQL_DATABASE || 'defaultdb',
    ssl: createSslConfig(),
    connectTimeout,
    waitForConnections: true,
    connectionLimit: 10,
    queueLimit: 0,
  });
}

module.exports = { createPool, createSslConfig };
