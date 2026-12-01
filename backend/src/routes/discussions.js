const express = require('express');
const crypto = require('crypto');
const { z } = require('zod');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT d.*, s.full_name AS author_name,
              (SELECT COUNT(*) FROM synq_answers a WHERE a.discussion_id=d.id) AS answer_count
       FROM synq_discussions d
       JOIN synq_students s ON s.id=d.author_id
       WHERE (?='' OR d.subject=?)
       ORDER BY d.created_at DESC`,
      [req.query.subject || '', req.query.subject || ''],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post('/', async (req, res, next) => {
  try {
    const input = z.object({
      title: z.string().trim().min(2).max(180),
      subject: z.string().trim().min(2).max(120),
      body: z.string().trim().min(1).max(5000),
    }).parse(req.body);
    const id = crypto.randomUUID();
    await req.app.locals.pool.execute(
      'INSERT INTO synq_discussions (id, author_id, title, subject, body) VALUES (?, ?, ?, ?, ?)',
      [id, req.student.id, input.title, input.subject, input.body],
    );
    res.status(201).json({ id });
  } catch (error) {
    next(error);
  }
});

router.put('/:id', async (req, res, next) => {
  try {
    const input = z.object({
      title: z.string().trim().min(2).max(180).optional(),
      subject: z.string().trim().min(2).max(120).optional(),
      body: z.string().trim().min(1).max(5000).optional(),
    }).parse(req.body);
    const [result] = await req.app.locals.pool.execute(
      `UPDATE synq_discussions
       SET title=COALESCE(?, title), subject=COALESCE(?, subject), body=COALESCE(?, body)
       WHERE id=? AND author_id=?`,
      [input.title || null, input.subject || null, input.body || null, req.params.id, req.student.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Discussion not found or not owned by student' });
    res.json({ id: req.params.id });
  } catch (error) {
    next(error);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const [result] = await req.app.locals.pool.execute(
      'DELETE FROM synq_discussions WHERE id=? AND author_id=?',
      [req.params.id, req.student.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Discussion not found or not owned by student' });
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

router.get('/:id/answers', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT a.*, s.full_name AS author_name,
              (SELECT COUNT(*) FROM synq_votes v WHERE v.answer_id=a.id) AS vote_count,
              EXISTS(SELECT 1 FROM synq_votes v WHERE v.answer_id=a.id AND v.student_id=?) AS has_voted
       FROM synq_answers a
       JOIN synq_students s ON s.id=a.author_id
       WHERE a.discussion_id=? ORDER BY a.created_at`,
      [req.student.id, req.params.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post('/:id/answers', async (req, res, next) => {
  try {
    const input = z.object({ body: z.string().trim().min(1).max(5000) }).parse(req.body);
    const id = crypto.randomUUID();
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [discussionRows] = await connection.execute(
        'SELECT author_id, title FROM synq_discussions WHERE id=? FOR UPDATE',
        [req.params.id],
      );
      if (!discussionRows.length) {
        await connection.rollback();
        return res.status(404).json({ error: 'Discussion not found' });
      }
      await connection.execute(
        'INSERT INTO synq_answers (id, discussion_id, author_id, body) VALUES (?, ?, ?, ?)',
        [id, req.params.id, req.student.id, input.body],
      );
      if (discussionRows[0].author_id !== req.student.id) {
        await connection.execute(
          `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
           VALUES (?, ?, 'discussion_answer', 'New answer', ?)`,
          [crypto.randomUUID(), discussionRows[0].author_id, `A student answered "${discussionRows[0].title}".`],
        );
      }
      await connection.commit();
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
    res.status(201).json({ id });
  } catch (error) {
    next(error);
  }
});

router.put('/answers/:answerId', async (req, res, next) => {
  try {
    const input = z.object({ body: z.string().trim().min(1).max(5000) }).parse(req.body);
    const [result] = await req.app.locals.pool.execute(
      'UPDATE synq_answers SET body=? WHERE id=? AND author_id=?',
      [input.body, req.params.answerId, req.student.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Answer not found or not owned by student' });
    res.json({ id: req.params.answerId });
  } catch (error) {
    next(error);
  }
});

router.delete('/answers/:answerId', async (req, res, next) => {
  try {
    const [result] = await req.app.locals.pool.execute(
      'DELETE FROM synq_answers WHERE id=? AND author_id=?',
      [req.params.answerId, req.student.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Answer not found or not owned by student' });
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

router.post('/answers/:answerId/accept', async (req, res, next) => {
  try {
    const [answerRows] = await req.app.locals.pool.execute(
      `SELECT a.id, a.discussion_id, d.author_id
       FROM synq_answers a JOIN synq_discussions d ON d.id=a.discussion_id
       WHERE a.id=?`,
      [req.params.answerId],
    );
    if (!answerRows.length) return res.status(404).json({ error: 'Answer not found' });
    if (answerRows[0].author_id !== req.student.id) {
      return res.status(403).json({ error: 'Only the discussion owner can accept an answer' });
    }
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      await connection.execute(
        'UPDATE synq_answers SET accepted=0 WHERE discussion_id=?',
        [answerRows[0].discussion_id],
      );
      await connection.execute(
        'UPDATE synq_answers SET accepted=1 WHERE id=?',
        [req.params.answerId],
      );
      await connection.commit();
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

router.post('/answers/:answerId/vote', async (req, res, next) => {
  try {
    await req.app.locals.pool.execute(
      'INSERT IGNORE INTO synq_votes (answer_id, student_id) VALUES (?, ?)',
      [req.params.answerId, req.student.id],
    );
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

router.delete('/answers/:answerId/vote', async (req, res, next) => {
  try {
    await req.app.locals.pool.execute(
      'DELETE FROM synq_votes WHERE answer_id=? AND student_id=?',
      [req.params.answerId, req.student.id],
    );
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

module.exports = router;
