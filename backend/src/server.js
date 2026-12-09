require('dotenv').config();
const { createPool } = require('./config/db');
const { createApp } = require('./app');

function validateProductionEnvironment() {
  if (process.env.NODE_ENV !== 'production') return;
  const required = ['JWT_SECRET', 'DB_HOST', 'DB_PORT', 'DB_NAME', 'DB_USER', 'DB_PASSWORD', 'DB_SSL', 'DB_SSL_CA_PATH'];
  const missing = required.filter((key) => !process.env[key]);
  if (missing.length) throw new Error(`Missing required production environment variables: ${missing.join(', ')}`);
  if (process.env.DB_SSL !== 'true') throw new Error('Production database SSL must be enabled');
}

validateProductionEnvironment();
const pool = createPool();
const app = createApp(pool);
const port = Number(process.env.PORT || 3000);

const server = app.listen(port, '0.0.0.0', () => {
  console.log(`SYNQ backend listening on http://0.0.0.0:${port}`);
  if (!pool) console.warn('Database is not configured. Set backend/.env before live authentication.');
});

let shuttingDown = false;
async function shutdown(signal) {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(`SYNQ backend shutting down after ${signal}`);
  server.close(async () => {
    if (pool?.end) {
      try {
        await pool.end();
      } catch (_error) {
        // Pool shutdown errors must not prevent process exit.
      }
    }
  });
}

process.once('SIGTERM', () => shutdown('SIGTERM'));
process.once('SIGINT', () => shutdown('SIGINT'));
