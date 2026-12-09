const express = require("express");
const crypto = require("crypto");
const { z } = require("zod");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

router.get("/", async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT q.*, s.full_name AS owner_name,
              (SELECT COUNT(*) FROM synq_quiz_questions qq WHERE qq.quiz_id=q.id) AS question_count
       FROM synq_quizzes q
       JOIN synq_students s ON s.id=q.owner_id
       WHERE q.published=1 OR q.owner_id=?
       ORDER BY q.created_at DESC`,
      [req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.get("/attempts/history", async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT a.id, a.score, a.completed_at, a.quiz_id, q.title, q.subject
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
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.get("/attempts/:attemptId", async (req, res, next) => {
  try {
    const [attemptRows] = await req.app.locals.pool.execute(
      `SELECT a.id, a.score, a.completed_at, a.quiz_id, q.title, q.subject,
              NULL AS description, q.time_limit_minutes
       FROM synq_quiz_attempts a
       JOIN synq_quizzes q ON q.id=a.quiz_id
       WHERE a.id=? AND a.student_id=?`,
      [req.params.attemptId, req.student.id],
    );
    if (!attemptRows.length)
      return res.status(404).json({ error: "Quiz attempt not found" });
    const [answerRows] = await req.app.locals.pool.execute(
      `SELECT qq.id AS question_id, qq.position, qq.prompt, qq.options,
              qq.correct_option, qq.explanation, qa.selected_option, qa.is_correct
       FROM synq_quiz_answers qa
       JOIN synq_quiz_questions qq ON qq.id=qa.question_id
       WHERE qa.attempt_id=? ORDER BY qq.position`,
      [req.params.attemptId],
    );
    const reviews = answerRows.map((row) => ({
      questionId: row.question_id,
      position: row.position,
      prompt: row.prompt,
      options: Array.isArray(row.options)
        ? row.options
        : JSON.parse(row.options),
      selectedOption: row.selected_option,
      correctOption: row.correct_option,
      isCorrect: row.is_correct === true || row.is_correct === 1,
      explanation: row.explanation,
    }));
    res.json({ attempt: attemptRows[0], answers: reviews });
  } catch (error) {
    next(error);
  }
});

router.post("/", async (req, res, next) => {
  try {
    const input = z
      .object({
        title: z.string().trim().min(2).max(180),
        subject: z.string().trim().min(2).max(120),
        difficulty: z.enum(["Beginner", "Intermediate", "Advanced"]),
        timeLimitMinutes: z.number().int().positive().max(180),
        published: z.boolean().default(false),
        questions: z
          .array(
            z.object({
              prompt: z.string().trim().min(1).max(2000),
              explanation: z.string().trim().max(2000).optional(),
              options: z.array(z.string().trim().min(1).max(500)).min(2).max(8),
              correctOption: z.number().int().min(0),
            }),
          )
          .min(1)
          .max(100),
      })
      .parse(req.body);

    if (
      input.questions.some(
        (question) => question.correctOption >= question.options.length,
      )
    ) {
      return res
        .status(400)
        .json({ error: "A correct option must exist in each question" });
    }
    const quizId = crypto.randomUUID();
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      await connection.execute(
        `INSERT INTO synq_quizzes (id, owner_id, title, subject, difficulty, time_limit_minutes, published)
         VALUES (?, ?, ?, ?, ?, ?, ?)`,
        [
          quizId,
          req.student.id,
          input.title,
          input.subject,
          input.difficulty,
          input.timeLimitMinutes,
          input.published,
        ],
      );
      for (let index = 0; index < input.questions.length; index += 1) {
        const question = input.questions[index];
        await connection.execute(
          `INSERT INTO synq_quiz_questions
           (id, quiz_id, position, prompt, explanation, options, correct_option)
           VALUES (?, ?, ?, ?, ?, ?, ?)`,
          [
            crypto.randomUUID(),
            quizId,
            index + 1,
            question.prompt,
            question.explanation || null,
            JSON.stringify(question.options),
            question.correctOption,
          ],
        );
      }
      await connection.commit();
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
    res.status(201).json({ id: quizId });
  } catch (error) {
    next(error);
  }
});

router.put("/:id", async (req, res, next) => {
  try {
    const questionSchema = z.object({
      prompt: z.string().trim().min(1).max(2000),
      explanation: z.string().trim().max(2000).optional(),
      options: z.array(z.string().trim().min(1).max(500)).min(2).max(8),
      correctOption: z.number().int().min(0),
    });
    const input = z
      .object({
        title: z.string().trim().min(2).max(180).optional(),
        subject: z.string().trim().min(2).max(120).optional(),
        difficulty: z.enum(["Beginner", "Intermediate", "Advanced"]).optional(),
        timeLimitMinutes: z.number().int().positive().max(180).optional(),
        published: z.boolean().optional(),
        questions: z.array(questionSchema).min(1).max(100).optional(),
      })
      .refine((value) => Object.keys(value).length > 0)
      .parse(req.body);

    if (
      input.questions?.some(
        (question) => question.correctOption >= question.options.length,
      )
    ) {
      return res
        .status(400)
        .json({ error: "A correct option must exist in each question" });
    }

    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [ownedRows] = await connection.execute(
        "SELECT id FROM synq_quizzes WHERE id=? AND owner_id=? FOR UPDATE",
        [req.params.id, req.student.id],
      );
      if (!ownedRows.length) {
        await connection.rollback();
        return res
          .status(404)
          .json({ error: "Quiz not found or not owned by student" });
      }
      if (input.questions) {
        const [attemptRows] = await connection.execute(
          "SELECT 1 FROM synq_quiz_attempts WHERE quiz_id=? LIMIT 1",
          [req.params.id],
        );
        if (attemptRows.length) {
          await connection.rollback();
          return res
            .status(409)
            .json({
              error: "Questions cannot be changed after a quiz has attempts",
            });
        }
      }

      await connection.execute(
        `UPDATE synq_quizzes
         SET title=COALESCE(?, title),
             subject=COALESCE(?, subject),
             difficulty=COALESCE(?, difficulty),
             time_limit_minutes=COALESCE(?, time_limit_minutes),
             published=COALESCE(?, published)
         WHERE id=? AND owner_id=?`,
        [
          input.title ?? null,
          input.subject ?? null,
          input.difficulty ?? null,
          input.timeLimitMinutes ?? null,
          input.published ?? null,
          req.params.id,
          req.student.id,
        ],
      );
      if (input.questions) {
        await connection.execute(
          "DELETE FROM synq_quiz_questions WHERE quiz_id=?",
          [req.params.id],
        );
        for (let index = 0; index < input.questions.length; index += 1) {
          const question = input.questions[index];
          await connection.execute(
            `INSERT INTO synq_quiz_questions
             (id, quiz_id, position, prompt, explanation, options, correct_option)
             VALUES (?, ?, ?, ?, ?, ?, ?)`,
            [
              crypto.randomUUID(),
              req.params.id,
              index + 1,
              question.prompt,
              question.explanation || null,
              JSON.stringify(question.options),
              question.correctOption,
            ],
          );
        }
      }
      await connection.commit();
      res.json({ id: req.params.id });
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

router.get("/:id", async (req, res, next) => {
  try {
    const [quizRows] = await req.app.locals.pool.execute(
      "SELECT * FROM synq_quizzes WHERE id=? AND (published=1 OR owner_id=?)",
      [req.params.id, req.student.id],
    );
    if (!quizRows.length)
      return res.status(404).json({ error: "Quiz not found" });
    const [questionRows] = await req.app.locals.pool.execute(
      `SELECT id, position, prompt, explanation, options
       FROM synq_quiz_questions WHERE quiz_id=? ORDER BY position`,
      [req.params.id],
    );
    const includeAnswers = quizRows[0].owner_id === req.student.id;
    const publicQuestions = questionRows.map((question) => ({
      id: question.id,
      position: question.position,
      prompt: question.prompt,
      explanation: includeAnswers ? question.explanation : undefined,
      options: Array.isArray(question.options)
        ? question.options
        : JSON.parse(question.options),
    }));
    res.json({ ...quizRows[0], questions: publicQuestions });
  } catch (error) {
    next(error);
  }
});

router.post("/:id/attempts", async (req, res, next) => {
  try {
    const input = z
      .object({
        attemptKey: z.string().uuid(),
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
    const [quizRows] = await req.app.locals.pool.execute(
      "SELECT id FROM synq_quizzes WHERE id=? AND (published=1 OR owner_id=?)",
      [req.params.id, req.student.id],
    );
    if (!quizRows.length)
      return res.status(404).json({ error: "Quiz not found" });
    const [questionRows] = await req.app.locals.pool.execute(
      "SELECT id, prompt, explanation, correct_option, options FROM synq_quiz_questions WHERE quiz_id=?",
      [req.params.id],
    );
    if (!questionRows.length)
      return res.status(400).json({ error: "Quiz has no questions" });
    const submittedIds = new Set(
      input.answers.map((answer) => answer.questionId),
    );
    if (
      submittedIds.size !== input.answers.length ||
      submittedIds.size !== questionRows.length ||
      questionRows.some((question) => !submittedIds.has(question.id))
    ) {
      return res
        .status(400)
        .json({ error: "Submit exactly one answer for every quiz question" });
    }
    if (
      input.answers.some((answer) => {
        const question = questionRows.find(
          (row) => row.id === answer.questionId,
        );
        const options = Array.isArray(question?.options)
          ? question.options
          : JSON.parse(question?.options || "[]");
        return !question || answer.selectedOption >= options.length;
      })
    ) {
      return res
        .status(400)
        .json({
          error: "Selected option is outside a question’s available options",
        });
    }
    const correctById = new Map(
      questionRows.map((row) => [row.id, row.correct_option]),
    );
    let correct = 0;
    const answerRows = input.answers.map((answer) => {
      const isCorrect =
        correctById.has(answer.questionId) &&
        correctById.get(answer.questionId) === answer.selectedOption;
      if (isCorrect) correct += 1;
      return { ...answer, isCorrect };
    });
    const score = Math.round((correct / questionRows.length) * 100);
    const attemptId = crypto.randomUUID();
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      let attemptKeyColumnAvailable = true;
      try {
        const [duplicateRows] = await connection.execute(
          "SELECT id FROM synq_quiz_attempts WHERE student_id=? AND attempt_key=? LIMIT 1 FOR UPDATE",
          [req.student.id, input.attemptKey],
        );
        if (duplicateRows.length) {
          await connection.rollback();
          return res
            .status(409)
            .json({ error: "This quiz attempt has already been submitted" });
        }
      } catch (error) {
        if (error.code !== "ER_BAD_FIELD_ERROR") throw error;
        attemptKeyColumnAvailable = false;
      }
      if (attemptKeyColumnAvailable) {
        await connection.execute(
          "INSERT INTO synq_quiz_attempts (id, quiz_id, student_id, attempt_key, score) VALUES (?, ?, ?, ?, ?)",
          [attemptId, req.params.id, req.student.id, input.attemptKey, score],
        );
      } else {
        await connection.execute(
          "INSERT INTO synq_quiz_attempts (id, quiz_id, student_id, score) VALUES (?, ?, ?, ?)",
          [attemptId, req.params.id, req.student.id, score],
        );
      }
      for (const answer of answerRows) {
        if (!correctById.has(answer.questionId)) continue;
        await connection.execute(
          `INSERT INTO synq_quiz_answers (id, attempt_id, question_id, selected_option, is_correct)
           VALUES (?, ?, ?, ?, ?)`,
          [
            crypto.randomUUID(),
            attemptId,
            answer.questionId,
            answer.selectedOption,
            answer.isCorrect,
          ],
        );
      }
      await connection.execute(
        `INSERT INTO synq_leaderboard (student_id, points)
         VALUES (?, ?)
         ON DUPLICATE KEY UPDATE points=points+VALUES(points)`,
        [req.student.id, Math.max(1, Math.round(score / 10))],
      );
      await connection.commit();
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
    const reviews = answerRows.map((answer) => {
      const question = questionRows.find((row) => row.id === answer.questionId);
      const options = Array.isArray(question.options)
        ? question.options
        : JSON.parse(question.options);
      return {
        questionId: answer.questionId,
        selectedOption: answer.selectedOption,
        isCorrect: answer.isCorrect,
        correctOption: question.correct_option,
        options,
        explanation: question.explanation,
        prompt: question.prompt,
      };
    });
    res.status(201).json({
      attemptId,
      score,
      correct,
      total: questionRows.length,
      answers: reviews,
    });
  } catch (error) {
    next(error);
  }
});

module.exports = router;
