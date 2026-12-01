const express = require('express');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT s.id, s.full_name, s.avatar_url,
              COALESCE(l.points,0) AS points,
              RANK() OVER (ORDER BY COALESCE(l.points,0) DESC, s.full_name ASC) AS position
       FROM synq_students s
       LEFT JOIN synq_leaderboard l ON l.student_id=s.id
       ORDER BY points DESC, s.full_name ASC`,
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

module.exports = router;
