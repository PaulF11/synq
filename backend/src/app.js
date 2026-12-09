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
    if (lastError?.code)
      console.error(`SYNQ health database check failed: ${lastError.code}`);
    return res.status(503).json({
      status: "database unavailable",
      backend: "ok",
      database: {
        connection: connectionEstablished ? "ok" : "failed",
        query: "failed",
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
