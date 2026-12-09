const express = require("express");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const crypto = require("crypto");
const { z } = require("zod");
const { tokenHash } = require("../middleware/auth");

const router = express.Router();

const registerSchema = z.object({
  fullName: z.string().trim().min(2).max(120),
  email: z.string().trim().email().max(255),
  password: z.string().min(8).max(72),
  program: z.string().trim().max(120).optional(),
  username: z
    .union([
      z
        .string()
        .trim()
        .regex(/^[a-zA-Z0-9_.-]{3,60}$/),
      z.literal(""),
    ])
    .optional(),
});

const loginSchema = z.object({
  email: z.string().trim().email().max(255),
  password: z.string().min(1).max(72),
});

router.post("/forgot-password", async (req, res, next) => {
  try {
    const input = z
      .object({ email: z.string().trim().email().max(255) })
      .parse(req.body);
    const [rows] = await req.app.locals.pool.execute(
      "SELECT id FROM synq_students WHERE email = ? LIMIT 1",
      [input.email.toLowerCase()],
    );
    let resetToken = null;
    if (rows.length) {
      resetToken = crypto.randomBytes(32).toString("hex");
      const tokenHashValue = crypto
        .createHash("sha256")
        .update(resetToken)
        .digest("hex");
      await req.app.locals.pool.execute(
        `INSERT INTO synq_password_reset_tokens (id, student_id, token_hash, expires_at)
         VALUES (?, ?, ?, DATE_ADD(NOW(), INTERVAL 30 MINUTE))`,
        [crypto.randomUUID(), rows[0].id, tokenHashValue],
      );
    }
    const response = {
      message:
        "Automated password reset email delivery is not configured. Contact your administrator for help.",
    };
    if (process.env.NODE_ENV !== "production" && resetToken)
      response.resetToken = resetToken;
    return res.json(response);
  } catch (error) {
    return next(error);
  }
});

router.post("/reset-password", async (req, res, next) => {
  try {
    const input = z
      .object({
        token: z.string().min(32).max(128),
        password: z.string().min(8).max(72),
      })
      .parse(req.body);
    const tokenHashValue = crypto
      .createHash("sha256")
      .update(input.token)
      .digest("hex");
    const [rows] = await req.app.locals.pool.execute(
      `SELECT student_id FROM synq_password_reset_tokens
       WHERE token_hash = ? AND used_at IS NULL AND expires_at > NOW()
       LIMIT 1`,
      [tokenHashValue],
    );
    if (!rows.length)
      return res
        .status(400)
        .json({ error: "Reset token is invalid or expired" });
    const passwordHash = await bcrypt.hash(input.password, 12);
    await req.app.locals.pool.execute(
      "UPDATE synq_students SET password_hash = ? WHERE id = ?",
      [passwordHash, rows[0].student_id],
    );
    await req.app.locals.pool.execute(
      "UPDATE synq_password_reset_tokens SET used_at = NOW() WHERE token_hash = ?",
      [tokenHashValue],
    );
    await req.app.locals.pool.execute(
      "UPDATE synq_sessions SET revoked_at = NOW() WHERE student_id = ? AND revoked_at IS NULL",
      [rows[0].student_id],
    );
    return res.json({ message: "Password reset successfully." });
  } catch (error) {
    return next(error);
  }
});

async function createSession(req, student, executor = req.app.locals.pool) {
  const token = jwt.sign({ sub: student.id }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || "7d",
  });
  const sessionId = crypto.randomUUID();
  const expires = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
  await executor.execute(
    "INSERT INTO synq_sessions (id, student_id, token_hash, expires_at) VALUES (?, ?, ?, ?)",
    [sessionId, student.id, tokenHash(token), expires],
  );
  return {
    token,
    student: {
      id: student.id,
      fullName: student.full_name,
      email: student.email,
      username: student.username || null,
      program: student.program,
      avatarUrl: student.avatar_url,
    },
  };
}

async function issueSession(req, res, student, created) {
  const session = await createSession(req, student);
  return res.status(created ? 201 : 200).json(session);
}

router.post("/register", async (req, res, next) => {
  try {
    const input = registerSchema.parse(req.body);
    const [existing] = await req.app.locals.pool.execute(
      "SELECT id FROM synq_students WHERE email = ? LIMIT 1",
      [input.email.toLowerCase()],
    );
    if (existing.length)
      return res.status(409).json({ error: "Email is already registered" });
    if (input.username) {
      const [usernameExisting] = await req.app.locals.pool.execute(
        "SELECT id FROM synq_students WHERE username = ? LIMIT 1",
        [input.username],
      );
      if (usernameExisting.length)
        return res
          .status(409)
          .json({ error: "Username is already registered" });
    }

    const id = crypto.randomUUID();
    const qrIdentifier = crypto.randomBytes(16).toString("hex");
    const passwordHash = await bcrypt.hash(input.password, 12);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      await connection.execute(
        `INSERT INTO synq_students (id, full_name, email, password_hash, role, username, program, qr_identifier)
         VALUES (?, ?, ?, ?, 'STUDENT', ?, ?, ?)`,
        [
          id,
          input.fullName,
          input.email.toLowerCase(),
          passwordHash,
          input.username || null,
          input.program || null,
          qrIdentifier,
        ],
      );
      await connection.execute(
        `INSERT INTO synq_student_profiles (student_id, subjects, skills, interests)
         VALUES (?, JSON_ARRAY(), JSON_ARRAY(), JSON_ARRAY())`,
        [id],
      );
      const [rows] = await connection.execute(
        "SELECT id, full_name, email, username, program, avatar_url FROM synq_students WHERE id = ?",
        [id],
      );
      const session = await createSession(req, rows[0], connection);
      await connection.commit();
      return res.status(201).json(session);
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

router.post("/login", async (req, res, next) => {
  try {
    const input = loginSchema.parse(req.body);
    const [rows] = await req.app.locals.pool.execute(
      `SELECT id, full_name, email, username, password_hash, program, avatar_url
       FROM synq_students WHERE email = ? LIMIT 1`,
      [input.email.toLowerCase()],
    );
    if (!rows.length)
      return res.status(401).json({ error: "Invalid email or password" });
    const valid = await bcrypt.compare(input.password, rows[0].password_hash);
    if (!valid)
      return res.status(401).json({ error: "Invalid email or password" });
    return issueSession(req, res, rows[0], false);
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
