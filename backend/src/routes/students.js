const express = require("express");
const { z } = require("zod");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();
router.use(requireAuth);

function jsonList(value) {
  if (Array.isArray(value)) return value;
  if (typeof value !== "string") return [];
  try {
    const parsed = JSON.parse(value);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function escapeLike(value) {
  return `%${value.replace(/[!%_]/g, "!$&")}%`;
}

function profileSelect() {
  return `s.id, s.full_name, s.username, s.program AS course, s.avatar_url,
          p.university, p.year_level, p.subjects, p.skills, p.interests,
          CASE
            WHEN EXISTS (
              SELECT 1 FROM synq_friendships f
              WHERE (f.student_a=? AND f.student_b=s.id)
                 OR (f.student_b=? AND f.student_a=s.id)
            ) THEN 'connected'
            WHEN EXISTS (
              SELECT 1 FROM synq_friend_requests r
              WHERE r.requester_id=? AND r.recipient_id=s.id AND r.status='pending'
            ) THEN 'outgoing_pending'
            WHEN EXISTS (
              SELECT 1 FROM synq_friend_requests r
              WHERE r.requester_id=s.id AND r.recipient_id=? AND r.status='pending'
            ) THEN 'incoming_pending'
            ELSE 'none'
          END AS connection_status`;
}

function profileParams(studentId) {
  return [studentId, studentId, studentId, studentId];
}

function toPublicProfile(row) {
  return {
    id: row.id,
    fullName: row.full_name,
    username: row.username,
    course: row.course,
    university: row.university,
    yearLevel: row.year_level,
    subjects: jsonList(row.subjects),
    skills: jsonList(row.skills),
    interests: jsonList(row.interests),
    avatarUrl: row.avatar_url,
    connectionStatus: row.connection_status,
  };
}

router.get("/", async (req, res, next) => {
  try {
    const input = z
      .object({
        q: z.string().trim().max(100).default(""),
        university: z.string().trim().max(180).default(""),
        course: z.string().trim().max(120).default(""),
        yearLevel: z.string().trim().max(60).default(""),
        subject: z.string().trim().max(80).default(""),
        skill: z.string().trim().max(80).default(""),
        interest: z.string().trim().max(80).default(""),
        limit: z.coerce.number().int().min(1).max(50).default(20),
        offset: z.coerce.number().int().min(0).max(100000).default(0),
      })
      .parse(req.query);

    const clauses = ["s.id <> ?"];
    const values = [req.student.id];
    const addLike = (expression, value) => {
      clauses.push(`${expression} LIKE ? ESCAPE '!'`);
      values.push(escapeLike(value));
    };

    if (input.q) {
      clauses.push(`(
        LOWER(s.full_name) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(COALESCE(s.username,'')) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(COALESCE(s.program,'')) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(COALESCE(p.university,'')) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(COALESCE(p.year_level,'')) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(CAST(COALESCE(p.subjects, JSON_ARRAY()) AS CHAR)) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(CAST(COALESCE(p.skills, JSON_ARRAY()) AS CHAR)) LIKE LOWER(?) ESCAPE '!'
        OR LOWER(CAST(COALESCE(p.interests, JSON_ARRAY()) AS CHAR)) LIKE LOWER(?) ESCAPE '!'
      )`);
      values.push(...Array(8).fill(escapeLike(input.q)));
    }
    if (input.university)
      addLike("LOWER(COALESCE(p.university,''))", input.university);
    if (input.course) addLike("LOWER(COALESCE(s.program,''))", input.course);
    if (input.yearLevel)
      addLike("LOWER(COALESCE(p.year_level,''))", input.yearLevel);
    if (input.subject) {
      addLike(
        "LOWER(CAST(COALESCE(p.subjects, JSON_ARRAY()) AS CHAR))",
        input.subject,
      );
    }
    if (input.skill) {
      addLike(
        "LOWER(CAST(COALESCE(p.skills, JSON_ARRAY()) AS CHAR))",
        input.skill,
      );
    }
    if (input.interest) {
      addLike(
        "LOWER(CAST(COALESCE(p.interests, JSON_ARRAY()) AS CHAR))",
        input.interest,
      );
    }

    const where = clauses.join(" AND ");
    const [countRows] = await req.app.locals.pool.execute(
      `SELECT COUNT(*) AS total
       FROM synq_students s
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       WHERE ${where}`,
      values,
    );
    const [rows] = await req.app.locals.pool.execute(
      `SELECT ${profileSelect()}
       FROM synq_students s
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       WHERE ${where}
       ORDER BY s.full_name, s.id
       LIMIT ? OFFSET ?`,
      [...profileParams(req.student.id), ...values, input.limit, input.offset],
    );
    const total = Number(countRows[0]?.total ?? 0);
    res.json({
      students: rows.map(toPublicProfile),
      page: {
        limit: input.limit,
        offset: input.offset,
        total,
        hasMore: input.offset + rows.length < total,
      },
    });
  } catch (error) {
    next(error);
  }
});

router.get("/:studentId", async (req, res, next) => {
  try {
    const { studentId } = z
      .object({
        studentId: z.string().uuid(),
      })
      .parse(req.params);
    if (studentId === req.student.id) {
      return res.status(400).json({ error: "Use your own profile endpoint" });
    }
    const [rows] = await req.app.locals.pool.execute(
      `SELECT ${profileSelect()}
       FROM synq_students s
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       WHERE s.id=?`,
      [...profileParams(req.student.id), studentId],
    );
    if (!rows.length)
      return res.status(404).json({ error: "Student not found" });
    return res.json(toPublicProfile(rows[0]));
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
