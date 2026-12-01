const express = require('express');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT id, type, title, body, is_read, created_at
       FROM synq_notifications WHERE recipient_id=? ORDER BY created_at DESC`,
      [req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post('/:id/read', async (req, res, next) => {
  try {
    const [result] = await req.app.locals.pool.execute(
      'UPDATE synq_notifications SET is_read=1 WHERE id=? AND recipient_id=?',
      [req.params.id, req.student.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Notification not found' });
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

module.exports = router;
