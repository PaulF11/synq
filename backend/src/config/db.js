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
  return mysql.createPool({
    host,
    port: Number(process.env.DB_PORT || process.env.MYSQL_PORT || 3306),
    user: process.env.DB_USER || process.env.MYSQL_USER,
    password: process.env.DB_PASSWORD || process.env.MYSQL_PASSWORD,
    database: process.env.DB_NAME || process.env.MYSQL_DATABASE || 'defaultdb',
    ssl: createSslConfig(),
    waitForConnections: true,
    connectionLimit: 10,
    queueLimit: 0,
  });
}

module.exports = { createPool, createSslConfig };
