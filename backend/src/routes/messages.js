const express = require("express");
const crypto = require("crypto");
const { z } = require("zod");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

function orderedPair(first, second) {
  return first < second ? [first, second] : [second, first];
}

async function getAccessibleConversation(pool, conversationId, studentId) {
  const [rows] = await pool.execute(
    `SELECT id, student_a, student_b
     FROM synq_conversations
     WHERE id=? AND (student_a=? OR student_b=?) LIMIT 1`,
    [conversationId, studentId, studentId],
  );
  if (!rows.length) return null;
  const conversation = rows[0];
  const [friendships] = await pool.execute(
    "SELECT 1 FROM synq_friendships WHERE student_a=? AND student_b=? LIMIT 1",
    [conversation.student_a, conversation.student_b],
  );
  if (!friendships.length) return null;
  return conversation;
}

router.get("/", async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT c.id, c.updated_at,
              s.id AS student_id, s.full_name, s.avatar_url,
              (SELECT m.body FROM synq_messages m
               WHERE m.conversation_id=c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message,
              (SELECT m.created_at FROM synq_messages m
               WHERE m.conversation_id=c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message_at
       FROM synq_conversations c
       JOIN synq_students s ON s.id=CASE WHEN c.student_a=? THEN c.student_b ELSE c.student_a END
       JOIN synq_friendships f ON f.student_a=c.student_a AND f.student_b=c.student_b
       WHERE c.student_a=? OR c.student_b=?
       ORDER BY c.updated_at DESC LIMIT 100`,
      [req.student.id, req.student.id, req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post("/", async (req, res, next) => {
  try {
    const input = z.object({ studentId: z.string().uuid() }).parse(req.body);
    if (input.studentId === req.student.id) {
      return res.status(400).json({ error: "You cannot message yourself" });
    }
    const [studentA, studentB] = orderedPair(req.student.id, input.studentId);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [friendships] = await connection.execute(
        "SELECT 1 FROM synq_friendships WHERE student_a=? AND student_b=? FOR UPDATE",
        [studentA, studentB],
      );
      if (!friendships.length) {
        await connection.rollback();
        return res
          .status(403)
          .json({ error: "Connect before starting a conversation" });
      }
      const conversationId = crypto.randomUUID();
      await connection.execute(
        `INSERT INTO synq_conversations (id, student_a, student_b)
         VALUES (?, ?, ?)
         ON DUPLICATE KEY UPDATE updated_at=updated_at`,
        [conversationId, studentA, studentB],
      );
      const [rows] = await connection.execute(
        "SELECT id FROM synq_conversations WHERE student_a=? AND student_b=? LIMIT 1",
        [studentA, studentB],
      );
      await connection.commit();
      return res.status(200).json({ id: rows[0].id });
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

router.get("/:conversationId/messages", async (req, res, next) => {
  try {
    const params = z
      .object({ conversationId: z.string().uuid() })
      .parse(req.params);
    const query = z
      .object({
        limit: z.coerce.number().int().min(1).max(100).default(50),
        before: z.string().datetime().optional(),
      })
      .parse(req.query);
    const conversation = await getAccessibleConversation(
      req.app.locals.pool,
      params.conversationId,
      req.student.id,
    );
    if (!conversation)
      return res.status(404).json({ error: "Conversation not found" });
    const [rows] = await req.app.locals.pool.execute(
      `SELECT id, sender_id, body, created_at
       FROM synq_messages
       WHERE conversation_id=? AND (? IS NULL OR created_at < ?)
       ORDER BY created_at DESC, id DESC LIMIT ?`,
      [
        params.conversationId,
        query.before ?? null,
        query.before ?? null,
        query.limit,
      ],
    );
    return res.json(rows.reverse());
  } catch (error) {
    return next(error);
  }
});

router.post("/:conversationId/messages", async (req, res, next) => {
  try {
    const params = z
      .object({ conversationId: z.string().uuid() })
      .parse(req.params);
    const input = z
      .object({ body: z.string().trim().min(1).max(5000) })
      .parse(req.body);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [rows] = await connection.execute(
        `SELECT id, student_a, student_b FROM synq_conversations
         WHERE id=? AND (student_a=? OR student_b=?) FOR UPDATE`,
        [params.conversationId, req.student.id, req.student.id],
      );
      if (!rows.length) {
        await connection.rollback();
        return res.status(404).json({ error: "Conversation not found" });
      }
      const conversation = rows[0];
      const [friendships] = await connection.execute(
        "SELECT 1 FROM synq_friendships WHERE student_a=? AND student_b=? FOR UPDATE",
        [conversation.student_a, conversation.student_b],
      );
      if (!friendships.length) {
        await connection.rollback();
        return res
          .status(403)
          .json({ error: "An active connection is required to send messages" });
      }
      const recipientId =
        conversation.student_a === req.student.id
          ? conversation.student_b
          : conversation.student_a;
      const messageId = crypto.randomUUID();
      await connection.execute(
        "INSERT INTO synq_messages (id, conversation_id, sender_id, body) VALUES (?, ?, ?, ?)",
        [messageId, conversation.id, req.student.id, input.body],
      );
      await connection.execute(
        "UPDATE synq_conversations SET updated_at=NOW() WHERE id=?",
        [conversation.id],
      );
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, 'message', 'New message', ?)`,
        [
          crypto.randomUUID(),
          recipientId,
          `${req.student.full_name} sent you a message.`,
        ],
      );
      await connection.commit();
      return res.status(201).json({ id: messageId });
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

module.exports = router;
