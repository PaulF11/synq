const crypto = require('crypto');
const jwt = require('jsonwebtoken');

function tokenHash(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

async function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Authentication required' });

  try {
    jwt.verify(token, process.env.JWT_SECRET);
  } catch (_error) {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT s.id, s.full_name, s.email, s.username, s.program, s.avatar_url, s.qr_identifier
       FROM synq_sessions x
       JOIN synq_students s ON s.id = x.student_id
       WHERE x.token_hash = ? AND x.revoked_at IS NULL AND x.expires_at > NOW()`,
      [tokenHash(token)],
    );
    if (!rows.length) return res.status(401).json({ error: 'Session is invalid or expired' });
    req.student = rows[0];
    req.token = token;
    return next();
  } catch (error) {
    return next(error);
  }
}

module.exports = { requireAuth, tokenHash };
