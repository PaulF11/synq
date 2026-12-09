const express = require("express");
const crypto = require("crypto");
const { z } = require("zod");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

router.get("/qr", (req, res) => {
  res.json({ qrIdentifier: req.student.qr_identifier });
});

router.post("/requests", async (req, res, next) => {
  try {
    const input = z
      .object({ qrIdentifier: z.string().regex(/^[a-f0-9]{32}$/) })
      .parse(req.body);
    const [recipientRows] = await req.app.locals.pool.execute(
      "SELECT id FROM synq_students WHERE qr_identifier=? LIMIT 1",
      [input.qrIdentifier],
    );
    if (!recipientRows.length)
      return res.status(404).json({ error: "No student matches this QR code" });
    const recipientId = recipientRows[0].id;
    if (recipientId === req.student.id)
      return res.status(400).json({ error: "You cannot add yourself" });
    const id = crypto.randomUUID();
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [existingRows] = await connection.execute(
        `SELECT 1 FROM synq_friend_requests
         WHERE status='pending'
           AND ((requester_id=? AND recipient_id=?) OR (requester_id=? AND recipient_id=?))
         UNION ALL
         SELECT 1 FROM synq_friendships
         WHERE (student_a=? AND student_b=?) OR (student_a=? AND student_b=?)
         LIMIT 1`,
        [
          req.student.id,
          recipientId,
          recipientId,
          req.student.id,
          req.student.id < recipientId ? req.student.id : recipientId,
          req.student.id < recipientId ? recipientId : req.student.id,
          req.student.id < recipientId ? req.student.id : recipientId,
          req.student.id < recipientId ? recipientId : req.student.id,
        ],
      );
      if (existingRows.length) {
        await connection.rollback();
        return res
          .status(409)
          .json({ error: "A request or friendship already exists" });
      }
      await connection.execute(
        `INSERT INTO synq_friend_requests (id, requester_id, recipient_id)
         VALUES (?, ?, ?)`,
        [id, req.student.id, recipientId],
      );
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, 'friend_request', 'New friend request', 'A student sent you a QR friend request.')`,
        [crypto.randomUUID(), recipientId],
      );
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

router.get("/requests", async (req, res, next) => {
  try {
    const [incoming] = await req.app.locals.pool.execute(
      `SELECT r.id, r.status, r.created_at, s.id AS student_id, s.full_name
       FROM synq_friend_requests r JOIN synq_students s ON s.id=r.requester_id
       WHERE r.recipient_id=? AND r.status='pending' ORDER BY r.created_at DESC`,
      [req.student.id],
    );
    const [outgoing] = await req.app.locals.pool.execute(
      `SELECT r.id, r.status, r.created_at, s.id AS student_id, s.full_name
       FROM synq_friend_requests r JOIN synq_students s ON s.id=r.recipient_id
       WHERE r.requester_id=? AND r.status='pending' ORDER BY r.created_at DESC`,
      [req.student.id],
    );
    res.json({ incoming, outgoing });
  } catch (error) {
    next(error);
  }
});

router.post("/requests/:id/respond", async (req, res, next) => {
  try {
    const input = z
      .object({ status: z.enum(["accepted", "declined"]) })
      .parse(req.body);
    const [requestRows] = await req.app.locals.pool.execute(
      `SELECT requester_id, recipient_id FROM synq_friend_requests
       WHERE id=? AND recipient_id=? AND status='pending'`,
      [req.params.id, req.student.id],
    );
    if (!requestRows.length)
      return res.status(404).json({ error: "Friend request not found" });
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      await connection.execute(
        "UPDATE synq_friend_requests SET status=? WHERE id=?",
        [input.status, req.params.id],
      );
      if (input.status === "accepted") {
        const requesterId = requestRows[0].requester_id;
        const recipientId = requestRows[0].recipient_id;
        const studentA = requesterId < recipientId ? requesterId : recipientId;
        const studentB = requesterId < recipientId ? recipientId : requesterId;
        await connection.execute(
          "INSERT IGNORE INTO synq_friendships (student_a, student_b) VALUES (?, ?)",
          [studentA, studentB],
        );
        await connection.execute(
          `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
           VALUES (?, ?, 'friend_accepted', 'Friend request accepted', 'Your SYNQ friend request was accepted.')`,
          [crypto.randomUUID(), requesterId],
        );
      }
      await connection.commit();
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
    res.json({ status: input.status });
  } catch (error) {
    next(error);
  }
});

router.get("/", async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT s.id, s.full_name, s.avatar_url
       FROM synq_friendships f
       JOIN synq_students s ON s.id=CASE WHEN f.student_a=? THEN f.student_b ELSE f.student_a END
       WHERE f.student_a=? OR f.student_b=?`,
      [req.student.id, req.student.id, req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.delete("/:studentId", async (req, res, next) => {
  try {
    const studentA =
      req.student.id < req.params.studentId
        ? req.student.id
        : req.params.studentId;
    const studentB =
      req.student.id < req.params.studentId
        ? req.params.studentId
        : req.student.id;
    await req.app.locals.pool.execute(
      "DELETE FROM synq_friendships WHERE student_a=? AND student_b=?",
      [studentA, studentB],
    );
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

module.exports = router;
