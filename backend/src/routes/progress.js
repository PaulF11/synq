const express = require("express");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

router.get("/me", async (req, res, next) => {
  try {
    const [summaryRows] = await req.app.locals.pool.execute(
      `SELECT COUNT(*) AS attempt_count,
              COALESCE(AVG(score),0) AS average_score,
              COALESCE(MAX(score),0) AS best_score
       FROM synq_quiz_attempts a
       WHERE a.student_id=?
         AND NOT EXISTS (
           SELECT 1 FROM synq_quiz_challenges c
           WHERE c.inviter_attempt_id=a.id OR c.invitee_attempt_id=a.id
         )`,
      [req.student.id],
    );
    const [subjectRows] = await req.app.locals.pool.execute(
      `SELECT q.subject, COUNT(*) AS attempt_count,
              ROUND(AVG(a.score),1) AS average_score
       FROM synq_quiz_attempts a
       JOIN synq_quizzes q ON q.id=a.quiz_id
       WHERE a.student_id=?
         AND NOT EXISTS (
           SELECT 1 FROM synq_quiz_challenges c
           WHERE c.inviter_attempt_id=a.id OR c.invitee_attempt_id=a.id
         )
       GROUP BY q.subject`,
      [req.student.id],
    );
    const [historyRows] = await req.app.locals.pool.execute(
      `SELECT a.id, a.score, a.completed_at, q.title, q.subject
       FROM synq_quiz_attempts a
       JOIN synq_quizzes q ON q.id=a.quiz_id
       WHERE a.student_id=?
         AND NOT EXISTS (
           SELECT 1 FROM synq_quiz_challenges c
           WHERE c.inviter_attempt_id=a.id OR c.invitee_attempt_id=a.id
         )
       ORDER BY a.completed_at DESC`,
      [req.student.id],
    );
    res.json({
      summary: summaryRows[0],
      subjects: subjectRows,
      history: historyRows,
    });
  } catch (error) {
    next(error);
  }
});

module.exports = router;
