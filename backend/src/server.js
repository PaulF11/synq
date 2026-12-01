require('dotenv').config();
const { createPool } = require('./config/db');
const { createApp } = require('./app');

const pool = createPool();
if (!process.env.JWT_SECRET && process.env.NODE_ENV === 'production') {
  throw new Error('JWT_SECRET is required in production');
}
const app = createApp(pool);
const port = Number(process.env.PORT || 3000);

app.listen(port, () => {
  console.log(`SYNQ backend listening on http://localhost:${port}`);
  if (!pool) console.warn('Database is not configured. Set backend/.env before live authentication.');
});
