const express = require("express");
const helmet = require("helmet");
const cors = require("cors");
const authRoutes = require("./routes/auth");
const profileRoutes = require("./routes/profile");
const uploadRoutes = require("./routes/uploads");
const quizRoutes = require("./routes/quizzes");
const discussionRoutes = require("./routes/discussions");
const studentRoutes = require("./routes/students");
const connectionRoutes = require("./routes/connections");
const messageRoutes = require("./routes/messages");
const studyGroupRoutes = require("./routes/study-groups");
const challengeRoutes = require("./routes/challenges");
const progressRoutes = require("./routes/progress");
const leaderboardRoutes = require("./routes/leaderboard");
const notificationRoutes = require("./routes/notifications");

const { getTlsDiagnostics } = require('./config/db');

const unavailableDatabaseErrorCodes = new Set([
  "ER_ACCESS_DENIED_ERROR",
  "ER_BAD_DB_ERROR",
  "ER_DBACCESS_DENIED_ERROR",
  "ECONNREFUSED",
  "ECONNRESET",
  "ETIMEDOUT",
  "EHOSTUNREACH",
  "ENOTFOUND",
  "PROTOCOL_CONNECTION_LOST",
  "PROTOCOL_ENQUEUE_AFTER_FATAL_ERROR",
]);

function createAuthLimiter() {
  const attempts = new Map();
  const windowMs = Number(process.env.AUTH_RATE_LIMIT_WINDOW_MS || 15 * 60 * 1000);
  const maxAttempts = Number(process.env.AUTH_RATE_LIMIT_MAX || 20);
  return (req, res, next) => {
    const now = Date.now();
    const key = `${req.ip}:${req.path}`;
    const record = attempts.get(key);
    if (!record || now >= record.resetAt) {
      attempts.set(key, { count: 1, resetAt: now + windowMs });
      return next();
    }
    record.count += 1;
    if (record.count > maxAttempts) {
      return res.status(429).json({ error: 'Too many authentication attempts. Try again later.' });
    }
    return next();
  };
}

function createApp(pool) {
  const app = express();
  app.locals.pool = pool;
  app.use(helmet({ crossOriginResourcePolicy: false }));
  const allowedOrigins = (
    process.env.CORS_ORIGIN || "http://localhost:8080,http://localhost:5191"
  )
    .split(",")
    .map((origin) => origin.trim());
  app.use(
    cors({
      origin(origin, callback) {
        const localOrigin = /^http:\/\/(localhost|127\.0\.0\.1):\d+$/.test(
          origin || "",
        );
        callback(
          null,
          !origin || allowedOrigins.includes(origin) || localOrigin,
        );
      },
    }),
  );
  app.use(express.json({ limit: "1mb" }));
  app.use("/api/auth", createAuthLimiter());

  app.get("/healthz", (_req, res) => {
    res.status(200).json({ status: "ok", backend: "ok" });
  });

  app.get("/api/health", async (_req, res) => {
    if (!pool) {
      return res.status(503).json({
        status: "database unavailable",
        backend: "ok",
        database: { connection: "not_configured", query: "not_run" },
        liveDatabase: false,
      });
    }
    let lastError;
    let connectionEstablished = false;
    for (let attempt = 0; attempt < 2; attempt += 1) {
      let connection;
      try {
        connection = await pool.getConnection();
        connectionEstablished = true;
        await connection.execute("SELECT 1");
        return res.json({
          status: "ok",
          backend: "ok",
          database: { connection: "ok", query: "ok" },
          liveDatabase: true,
        });
      } catch (error) {
        lastError = error;
        if (attempt === 0)
          await new Promise((resolve) => setTimeout(resolve, 500));
      } finally {
        connection?.release();
      }
    }
    if (lastError) {
      const cause = lastError.cause;
      const tlsStack = Array.isArray(lastError.stack)
        ? lastError.stack
        : String(lastError.stack || '').split('\n').slice(0, 4);
      console.error('SYNQ health database check failed', {
        code: lastError.code || null,
        errno: lastError.errno ?? null,
        syscall: lastError.syscall || null,
        fatal: lastError.fatal ?? null,
        causeCode: cause?.code || null,
        causeErrno: cause?.errno ?? null,
        causeSyscall: cause?.syscall || null,
        causeFatal: cause?.fatal ?? null,
        tls: getTlsDiagnostics(),
        stackTop: tlsStack.map((line) =>
          String(line)
            .replace(process.env.DB_PASSWORD || '\u0000', '[REDACTED]')
            .replace(process.env.DB_USER || '\u0000', '[REDACTED]')
            .replace(process.env.JWT_SECRET || '\u0000', '[REDACTED]'),
        ),
      });
    }
    const cause = lastError?.cause;
    return res.status(503).json({
      status: "database unavailable",
      backend: "ok",
      database: {
        connection: connectionEstablished ? "ok" : "failed",
        query: "failed",
      },
      diagnostic: {
        code: lastError?.code || null,
        errno: lastError?.errno ?? null,
        syscall: lastError?.syscall || null,
        causeCode: cause?.code || null,
        tls: getTlsDiagnostics(),
      },
      liveDatabase: false,
    });
  });

  app.use("/api/auth", authRoutes);
  app.use("/api/profile", profileRoutes);
  app.use("/api/study-materials", uploadRoutes);
  app.use("/api/quizzes", quizRoutes);
  app.use("/api/discussions", discussionRoutes);
  app.use("/api/students", studentRoutes);
  app.use("/api/connections", connectionRoutes);
  app.use("/api/messages", messageRoutes);
  app.use("/api/study-groups", studyGroupRoutes);
  app.use("/api/challenges", challengeRoutes);
  app.use("/api/progress", progressRoutes);
  app.use("/api/leaderboard", leaderboardRoutes);
  app.use("/api/notifications", notificationRoutes);
  app.use((req, res) => res.status(404).json({ error: "Not found" }));
  app.use((error, req, res, _next) => {
    if (error?.name === "ZodError") {
      const issues = error.issues || error.errors || [];
      return res.status(400).json({
        error: "Validation failed",
        details: issues.map((item) => ({
          field: item.path.join("."),
          message: item.message,
        })),
      });
    }
    if (error?.code === "ER_DUP_ENTRY")
      return res.status(409).json({ error: "Resource already exists" });
    if (error?.code === "LIMIT_FILE_SIZE")
      return res.status(413).json({ error: "File exceeds 20 MB" });
    if (!req.app.locals.pool)
      return res.status(503).json({ error: "Database is not configured" });
    if (unavailableDatabaseErrorCodes.has(error?.code)) {
      console.error(`SYNQ database request failed: ${error.code}`);
      return res
        .status(503)
        .json({ error: "Database is unavailable or inaccessible" });
    }
    console.error(error);
    return res.status(500).json({ error: "Internal server error" });
  });

  return app;
}

module.exports = { createApp };
