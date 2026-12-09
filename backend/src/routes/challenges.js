const express = require("express");
const crypto = require("crypto");
const { z } = require("zod");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

const challengeSelect = `SELECT c.id, c.quiz_id, q.title AS quiz_title, q.subject,
       c.inviter_id, inviter.full_name AS inviter_name, c.invitee_id,
       invitee.full_name AS invitee_name, c.status, c.inviter_elapsed_ms,
       c.invitee_elapsed_ms, c.created_at, c.accepted_at, c.completed_at,
       ia.score AS inviter_score, ea.score AS invitee_score,
       CASE
         WHEN c.status<>'completed' OR ia.id IS NULL OR ea.id IS NULL THEN NULL
         WHEN ia.score>ea.score THEN c.inviter_id
         WHEN ea.score>ia.score THEN c.invitee_id
         WHEN c.inviter_elapsed_ms<c.invitee_elapsed_ms THEN c.inviter_id
         WHEN c.invitee_elapsed_ms<c.inviter_elapsed_ms THEN c.invitee_id
         ELSE NULL
       END AS winner_id,
       (c.status='completed' AND ia.score=ea.score AND c.inviter_elapsed_ms=c.invitee_elapsed_ms) AS is_tie
       FROM synq_quiz_challenges c
       JOIN synq_quizzes q ON q.id=c.quiz_id
       JOIN synq_students inviter ON inviter.id=c.inviter_id
       JOIN synq_students invitee ON invitee.id=c.invitee_id
       LEFT JOIN synq_quiz_attempts ia ON ia.id=c.inviter_attempt_id
       LEFT JOIN synq_quiz_attempts ea ON ea.id=c.invitee_attempt_id`;

router.get("/", async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `${challengeSelect}
       WHERE c.inviter_id=? OR c.invitee_id=?
       ORDER BY c.created_at DESC LIMIT 100`,
      [req.student.id, req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post("/", async (req, res, next) => {
  try {
    const input = z
      .object({
        studentId: z.string().uuid(),
        quizId: z.string().uuid(),
      })
      .parse(req.body);
    if (input.studentId === req.student.id) {
      return res.status(400).json({ error: "You cannot challenge yourself" });
    }
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const first =
        req.student.id < input.studentId ? req.student.id : input.studentId;
      const second =
        req.student.id < input.studentId ? input.studentId : req.student.id;
      const [students] = await connection.execute(
        "SELECT id FROM synq_students WHERE id IN (?, ?) ORDER BY id FOR UPDATE",
        [first, second],
      );
      if (students.length !== 2) {
        await connection.rollback();
        return res.status(404).json({ error: "Student not found" });
      }
      const [friendships] = await connection.execute(
        "SELECT 1 FROM synq_friendships WHERE student_a=? AND student_b=? LIMIT 1",
        [first, second],
      );
      if (!friendships.length) {
        await connection.rollback();
        return res
          .status(403)
          .json({ error: "Challenge an accepted connection only" });
      }
      const [quizzes] = await connection.execute(
        "SELECT id FROM synq_quizzes WHERE id=? AND published=1",
        [input.quizId],
      );
      if (!quizzes.length) {
        await connection.rollback();
        return res.status(404).json({ error: "Published quiz not found" });
      }
      const [existing] = await connection.execute(
        `SELECT id FROM synq_quiz_challenges
         WHERE quiz_id=? AND status IN ('pending','accepted')
           AND ((inviter_id=? AND invitee_id=?) OR (inviter_id=? AND invitee_id=?))
         LIMIT 1 FOR UPDATE`,
        [
          input.quizId,
          req.student.id,
          input.studentId,
          input.studentId,
          req.student.id,
        ],
      );
      if (existing.length) {
        await connection.rollback();
        return res
          .status(409)
          .json({ error: "An active challenge for this quiz already exists" });
      }
      const id = crypto.randomUUID();
      await connection.execute(
        `INSERT INTO synq_quiz_challenges (id, quiz_id, inviter_id, invitee_id, status)
         VALUES (?, ?, ?, ?, 'pending')`,
        [id, input.quizId, req.student.id, input.studentId],
      );
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, 'quiz_challenge', 'Quiz challenge', ?)`,
        [
          crypto.randomUUID(),
          input.studentId,
          `${req.student.full_name} challenged you to a quiz.`,
        ],
      );
      await connection.commit();
      return res.status(201).json({ id, status: "pending" });
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
  } catch (error) {
    next(error);
  }
});

router.post("/:challengeId/respond", async (req, res, next) => {
  try {
    const params = z
      .object({ challengeId: z.string().uuid() })
      .parse(req.params);
    const input = z
      .object({ status: z.enum(["accepted", "declined"]) })
      .parse(req.body);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [rows] = await connection.execute(
        `SELECT id, inviter_id, invitee_id FROM synq_quiz_challenges
         WHERE id=? AND invitee_id=? AND status='pending' FOR UPDATE`,
        [params.challengeId, req.student.id],
      );
      if (!rows.length) {
        await connection.rollback();
        return res
          .status(404)
          .json({ error: "Pending quiz challenge not found" });
      }
      const challenge = rows[0];
      await connection.execute(
        `UPDATE synq_quiz_challenges SET status=?,
           accepted_at=CASE WHEN ?='accepted' THEN NOW() ELSE accepted_at END
         WHERE id=? AND invitee_id=? AND status='pending'`,
        [input.status, input.status, challenge.id, req.student.id],
      );
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, ?, ?, ?)`,
        [
          crypto.randomUUID(),
          challenge.inviter_id,
          input.status === "accepted"
            ? "quiz_challenge_accepted"
            : "quiz_challenge_declined",
          input.status === "accepted"
            ? "Challenge accepted"
            : "Challenge declined",
          `${req.student.full_name} ${input.status} your quiz challenge.`,
        ],
      );
      await connection.commit();
      return res.json({ id: challenge.id, status: input.status });
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
  } catch (error) {
    return next(error);
  }
});

router.post("/:challengeId/submit", async (req, res, next) => {
  try {
    const params = z
      .object({ challengeId: z.string().uuid() })
      .parse(req.params);
    const input = z
      .object({
        attemptKey: z.string().uuid(),
        elapsedMs: z.number().int().min(1).max(86400000),
        answers: z
          .array(
            z.object({
              questionId: z.string().uuid(),
              selectedOption: z.number().int().min(0),
            }),
          )
          .min(1),
      })
      .parse(req.body);

    const db = req.app.locals.pool;
    const connection = await db.getConnection();
    try {
      await connection.beginTransaction();
      const [challengeRows] = await connection.execute(
        `SELECT id, quiz_id, inviter_id, invitee_id, status,
                inviter_attempt_id, invitee_attempt_id
         FROM synq_quiz_challenges
         WHERE id=? AND (inviter_id=? OR invitee_id=?) FOR UPDATE`,
        [params.challengeId, req.student.id, req.student.id],
      );
      if (!challengeRows.length) {
        await connection.rollback();
        return res.status(404).json({ error: "Quiz challenge not found" });
      }
      const challenge = challengeRows[0];
      if (challenge.status !== "accepted") {
        await connection.rollback();
        return res.status(409).json({ error: "Challenge must be accepted before submission" });
      }

      const isInviter = challenge.inviter_id === req.student.id;
      const existingAttemptId = isInviter
        ? challenge.inviter_attempt_id
        : challenge.invitee_attempt_id;
      if (existingAttemptId) {
        await connection.rollback();
        return res.status(409).json({ error: "You have already submitted this challenge" });
      }

      const [questionRows] = await connection.execute(
        "SELECT id, correct_option, options FROM synq_quiz_questions WHERE quiz_id=?",
        [challenge.quiz_id],
      );
      if (!questionRows.length) {
        await connection.rollback();
        return res.status(400).json({ error: "Challenge quiz has no questions" });
      }
      const submittedIds = new Set(input.answers.map((answer) => answer.questionId));
      if (
        submittedIds.size !== input.answers.length ||
        submittedIds.size !== questionRows.length ||
        questionRows.some((question) => !submittedIds.has(question.id))
      ) {
        await connection.rollback();
        return res.status(400).json({ error: "Submit exactly one answer for every quiz question" });
      }

      const correctById = new Map(
        questionRows.map((question) => [question.id, question.correct_option]),
      );
      let correct = 0;
      const answerRows = input.answers.map((answer) => {
        const isCorrect = correctById.get(answer.questionId) === answer.selectedOption;
        if (isCorrect) correct += 1;
        const question = questionRows.find((row) => row.id === answer.questionId);
        const options = Array.isArray(question?.options)
          ? question.options
          : JSON.parse(question?.options || "[]");
        if (answer.selectedOption >= options.length) {
          throw Object.assign(new Error("Selected option is invalid"), { code: "CHALLENGE_INVALID_OPTION" });
        }
        return { ...answer, isCorrect };
      });

      const [duplicates] = await connection.execute(
        "SELECT id FROM synq_quiz_attempts WHERE student_id=? AND attempt_key=? LIMIT 1 FOR UPDATE",
        [req.student.id, input.attemptKey],
      );
      if (duplicates.length) {
        await connection.rollback();
        return res.status(409).json({ error: "This quiz attempt has already been submitted" });
      }

      const score = Math.round((correct / questionRows.length) * 100);
      const attemptId = crypto.randomUUID();
      await connection.execute(
        `INSERT INTO synq_quiz_attempts
         (id, quiz_id, student_id, attempt_key, score)
         VALUES (?, ?, ?, ?, ?)`,
        [attemptId, challenge.quiz_id, req.student.id, input.attemptKey, score],
      );
      for (const answer of answerRows) {
        await connection.execute(
          `INSERT INTO synq_quiz_answers
           (id, attempt_id, question_id, selected_option, is_correct)
           VALUES (?, ?, ?, ?, ?)`,
          [crypto.randomUUID(), attemptId, answer.questionId, answer.selectedOption, answer.isCorrect],
        );
      }
      await connection.execute(
        `INSERT INTO synq_leaderboard (student_id, points)
         VALUES (?, ?)
         ON DUPLICATE KEY UPDATE points=points+VALUES(points)`,
        [req.student.id, Math.max(1, Math.round(score / 10))],
      );

      if (isInviter) {
        await connection.execute(
          `UPDATE synq_quiz_challenges
           SET inviter_attempt_id=?, inviter_elapsed_ms=?
           WHERE id=?`,
          [attemptId, input.elapsedMs, challenge.id],
        );
      } else {
        await connection.execute(
          `UPDATE synq_quiz_challenges
           SET invitee_attempt_id=?, invitee_elapsed_ms=?
           WHERE id=?`,
          [attemptId, input.elapsedMs, challenge.id],
        );
      }

      const [updatedRows] = await connection.execute(
        `SELECT inviter_attempt_id, invitee_attempt_id,
                inviter_elapsed_ms, invitee_elapsed_ms
         FROM synq_quiz_challenges WHERE id=? FOR UPDATE`,
        [challenge.id],
      );
      const updated = updatedRows[0];
      let completed = false;
      if (updated.inviter_attempt_id && updated.invitee_attempt_id) {
        await connection.execute(
          `UPDATE synq_quiz_challenges
           SET status='completed', completed_at=NOW() WHERE id=?`,
          [challenge.id],
        );
        completed = true;
      }

      if (completed) {
        const [attemptRows] = await connection.execute(
          `SELECT ia.score AS inviter_score, iea.score AS invitee_score,
                  c.inviter_id, c.invitee_id
           FROM synq_quiz_challenges c
           LEFT JOIN synq_quiz_attempts ia ON ia.id=c.inviter_attempt_id
           LEFT JOIN synq_quiz_attempts iea ON iea.id=c.invitee_attempt_id
           WHERE c.id=?`,
          [challenge.id],
        );
        const result = attemptRows[0];
        let winnerId = null;
        if (result.inviter_score > result.invitee_score) winnerId = result.inviter_id;
        else if (result.invitee_score > result.inviter_score) winnerId = result.invitee_id;
        else if (updated.inviter_elapsed_ms < updated.invitee_elapsed_ms) winnerId = result.inviter_id;
        else if (updated.invitee_elapsed_ms < updated.inviter_elapsed_ms) winnerId = result.invitee_id;

        const recipients = [result.inviter_id, result.invitee_id];
        for (const recipientId of recipients) {
          await connection.execute(
            `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
             VALUES (?, ?, 'quiz_challenge_result', 'Quiz challenge complete', ?)`,
            [
              crypto.randomUUID(),
              recipientId,
              winnerId === null
                ? 'The quiz challenge ended in a tie.'
                : `Quiz challenge complete. ${winnerId === recipientId ? 'You won.' : 'Another student won.'}`,
            ],
          );
        }
      }

      await connection.commit();
      return res.status(201).json({ attemptId, score, correct, elapsedMs: input.elapsedMs, completed });
    } catch (error) {
      await connection.rollback();
      if (error.code === "CHALLENGE_INVALID_OPTION") {
        return res.status(400).json({ error: "Selected option is outside a question's available options" });
      }
      throw error;
    } finally {
      connection.release();
    }
  } catch (error) {
    return next(error);
  }
});

router.get("/:challengeId", async (req, res, next) => {
  try {
    const { challengeId } = z
      .object({ challengeId: z.string().uuid() })
      .parse(req.params);
    const [rows] = await req.app.locals.pool.execute(
      `${challengeSelect}
       WHERE c.id=? AND (c.inviter_id=? OR c.invitee_id=?) LIMIT 1`,
      [challengeId, req.student.id, req.student.id],
    );
    if (!rows.length)
      return res.status(404).json({ error: "Challenge not found" });
    return res.json(rows[0]);
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
