const fs = require('fs');
const tls = require('tls');
const crypto = require('crypto');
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
  const poolLimit = Number(process.env.DB_POOL_LIMIT || 10);
  if (!Number.isInteger(connectTimeout) || connectTimeout < 1) {
    throw new Error('DB_CONNECT_TIMEOUT_MS must be a positive integer');
  }
  if (!Number.isInteger(poolLimit) || poolLimit < 1 || poolLimit > 20) {
    throw new Error('DB_POOL_LIMIT must be an integer from 1 to 20');
  }
  return mysql.createPool({
    host,
    port: Number(process.env.DB_PORT || process.env.MYSQL_PORT || 3306),
    user: process.env.DB_USER || process.env.MYSQL_USER,
    password: process.env.DB_PASSWORD || process.env.MYSQL_PASSWORD,
    database: process.env.DB_NAME || process.env.MYSQL_DATABASE || 'defaultdb',
    ssl: createSslConfig(),
    connectTimeout,
    enableKeepAlive: true,
    keepAliveInitialDelay: 10_000,
    waitForConnections: true,
    connectionLimit: poolLimit,
    queueLimit: 0,
  });
}

function getTlsDiagnostics() {
  const caPath = process.env.DB_SSL_CA_PATH;
  const diagnostics = {
    sslEnabled: process.env.DB_SSL === 'true',
    caPathConfigured: Boolean(caPath),
    caFilePresent: false,
    caFileReadable: false,
    caPemParseable: false,
    caFingerprint256: null,
    caSubject: null,
    caIssuer: null,
    rejectUnauthorized: true,
    nodeVersion: process.version,
    opensslVersion: process.versions.openssl,
  };
  if (!caPath) return diagnostics;

  try {
    const stats = fs.statSync(caPath);
    diagnostics.caFilePresent = stats.isFile();
    fs.accessSync(caPath, fs.constants.R_OK);
    diagnostics.caFileReadable = true;
    const ca = fs.readFileSync(caPath);
    tls.createSecureContext({ ca });
    diagnostics.caPemParseable = true;
    diagnostics.caFingerprint256 = crypto.createHash('sha256').update(ca).digest('hex');
    const certificate = new crypto.X509Certificate(ca);
    diagnostics.caSubject = certificate.subject;
    diagnostics.caIssuer = certificate.issuer;
  } catch (_error) {
    // Health diagnostics intentionally distinguish file/PEM failures by booleans.
  }
  return diagnostics;
}

module.exports = { createPool, createSslConfig, getTlsDiagnostics };
