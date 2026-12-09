const express = require("express");
const crypto = require("crypto");
const { z } = require("zod");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

function orderedPair(first, second) {
  return first < second ? [first, second] : [second, first];
}

router.get("/", async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT s.id, s.full_name, s.username, s.program AS course, s.avatar_url,
              p.university, p.year_level, p.subjects, p.skills, p.interests,
              c.id AS conversation_id
       FROM synq_friendships f
       JOIN synq_students s ON s.id=CASE WHEN f.student_a=? THEN f.student_b ELSE f.student_a END
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       LEFT JOIN synq_conversations c
         ON c.student_a=LEAST(?, s.id) AND c.student_b=GREATEST(?, s.id)
       WHERE f.student_a=? OR f.student_b=?
       ORDER BY s.full_name, s.id`,
      [
        req.student.id,
        req.student.id,
        req.student.id,
        req.student.id,
        req.student.id,
      ],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.get("/requests", async (req, res, next) => {
  try {
    const [incoming] = await req.app.locals.pool.execute(
      `SELECT r.id, r.status, r.created_at, s.id AS student_id, s.full_name,
              s.username, s.program AS course, p.university, p.year_level, p.skills, p.interests
       FROM synq_friend_requests r
       JOIN synq_students s ON s.id=r.requester_id
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       WHERE r.recipient_id=? AND r.status='pending'
       ORDER BY r.created_at DESC LIMIT 100`,
      [req.student.id],
    );
    const [outgoing] = await req.app.locals.pool.execute(
      `SELECT r.id, r.status, r.created_at, s.id AS student_id, s.full_name,
              s.username, s.program AS course, p.university, p.year_level, p.skills, p.interests
       FROM synq_friend_requests r
       JOIN synq_students s ON s.id=r.recipient_id
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       WHERE r.requester_id=? AND r.status='pending'
       ORDER BY r.created_at DESC LIMIT 100`,
      [req.student.id],
    );
    res.json({ incoming, outgoing });
  } catch (error) {
    next(error);
  }
});

router.post("/requests", async (req, res, next) => {
  try {
    const input = z.object({ studentId: z.string().uuid() }).parse(req.body);
    if (input.studentId === req.student.id) {
      return res
        .status(400)
        .json({ error: "You cannot connect with yourself" });
    }

    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [first, second] = orderedPair(req.student.id, input.studentId);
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
      if (friendships.length) {
        await connection.rollback();
        return res.status(409).json({ error: "You are already connected" });
      }
      const [pending] = await connection.execute(
        `SELECT id FROM synq_friend_requests
         WHERE status='pending'
           AND ((requester_id=? AND recipient_id=?) OR (requester_id=? AND recipient_id=?))
         LIMIT 1 FOR UPDATE`,
        [req.student.id, input.studentId, input.studentId, req.student.id],
      );
      if (pending.length) {
        await connection.rollback();
        return res
          .status(409)
          .json({ error: "A connection request is already pending" });
      }
      const [previous] = await connection.execute(
        `SELECT id FROM synq_friend_requests
         WHERE requester_id=? AND recipient_id=? AND status='declined'
         ORDER BY created_at DESC LIMIT 1 FOR UPDATE`,
        [req.student.id, input.studentId],
      );
      let requestId;
      if (previous.length) {
        requestId = previous[0].id;
        await connection.execute(
          `UPDATE synq_friend_requests SET status='pending', created_at=NOW()
           WHERE id=? AND requester_id=? AND recipient_id=?`,
          [requestId, req.student.id, input.studentId],
        );
      } else {
        requestId = crypto.randomUUID();
        await connection.execute(
          `INSERT INTO synq_friend_requests (id, requester_id, recipient_id, status)
           VALUES (?, ?, ?, 'pending')`,
          [requestId, req.student.id, input.studentId],
        );
      }
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, 'connection_request', 'Connection request', ?)`,
        [
          crypto.randomUUID(),
          input.studentId,
          `${req.student.full_name} wants to connect.`,
        ],
      );
      await connection.commit();
      return res.status(201).json({ id: requestId, status: "pending" });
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

router.post("/requests/:requestId/respond", async (req, res, next) => {
  try {
    const params = z.object({ requestId: z.string().uuid() }).parse(req.params);
    const input = z
      .object({ status: z.enum(["accepted", "declined"]) })
      .parse(req.body);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [requests] = await connection.execute(
        `SELECT id, requester_id, recipient_id FROM synq_friend_requests
         WHERE id=? AND recipient_id=? AND status='pending' FOR UPDATE`,
        [params.requestId, req.student.id],
      );
      if (!requests.length) {
        await connection.rollback();
        return res
          .status(404)
          .json({ error: "Pending connection request not found" });
      }
      const request = requests[0];
      await connection.execute(
        "UPDATE synq_friend_requests SET status=? WHERE id=? AND recipient_id=?",
        [input.status, params.requestId, req.student.id],
      );
      if (input.status === "accepted") {
        const [studentA, studentB] = orderedPair(
          request.requester_id,
          request.recipient_id,
        );
        await connection.execute(
          `UPDATE synq_friend_requests SET status='declined'
           WHERE requester_id=? AND recipient_id=? AND status='pending'`,
          [request.recipient_id, request.requester_id],
        );
        await connection.execute(
          "INSERT IGNORE INTO synq_friendships (student_a, student_b) VALUES (?, ?)",
          [studentA, studentB],
        );
      }
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, ?, ?, ?)`,
        [
          crypto.randomUUID(),
          request.requester_id,
          input.status === "accepted"
            ? "connection_accepted"
            : "connection_declined",
          input.status === "accepted"
            ? "Connection accepted"
            : "Connection request declined",
          `${req.student.full_name} ${input.status === "accepted" ? "accepted" : "declined"} your connection request.`,
        ],
      );
      await connection.commit();
      return res.json({ id: params.requestId, status: input.status });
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

router.delete("/requests/:requestId", async (req, res, next) => {
  try {
    const { requestId } = z
      .object({ requestId: z.string().uuid() })
      .parse(req.params);
    const [result] = await req.app.locals.pool.execute(
      `DELETE FROM synq_friend_requests
       WHERE id=? AND requester_id=? AND status='pending'`,
      [requestId, req.student.id],
    );
    if (!result.affectedRows)
      return res.status(404).json({ error: "Outgoing request not found" });
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

router.delete("/:studentId", async (req, res, next) => {
  try {
    const { studentId } = z
      .object({ studentId: z.string().uuid() })
      .parse(req.params);
    if (studentId === req.student.id)
      return res.status(400).json({ error: "Invalid connection" });
    const [studentA, studentB] = orderedPair(req.student.id, studentId);
    const [result] = await req.app.locals.pool.execute(
      "DELETE FROM synq_friendships WHERE student_a=? AND student_b=?",
      [studentA, studentB],
    );
    if (!result.affectedRows)
      return res.status(404).json({ error: "Connection not found" });
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
