const test = require("node:test");
const assert = require("node:assert/strict");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const request = require("supertest");
const { createApp } = require("../src/app");

process.env.JWT_SECRET = "test-secret-that-is-long-enough";

test("database failures during session lookup are not reported as invalid tokens", async () => {
  const pool = {
    execute: async () => {
      const error = new Error("Database access denied");
      error.code = "ER_DBACCESS_DENIED_ERROR";
      throw error;
    },
  };
  const token = jwt.sign({ sub: "student-id" }, process.env.JWT_SECRET);
  const response = await request(createApp(pool))
    .get("/api/profile/me")
    .set("Authorization", `Bearer ${token}`);

  assert.equal(response.status, 503);
  assert.equal(response.body.error, "Database is unavailable or inaccessible");
});

test("registration atomically creates a hashed student, academic profile, and session", async () => {
  const student = {
    id: "123e4567-e89b-42d3-a456-426614174099",
    full_name: "Registration QA Student",
    email: "registration-qa@example.test",
    username: "registration_qa",
    program: "Computer Science",
    avatar_url: null,
  };
  const statements = [];
  let committed = false;
  let rolledBack = false;
  let released = false;
  const connection = {
    beginTransaction: async () => {},
    commit: async () => {
      committed = true;
    },
    rollback: async () => {
      rolledBack = true;
    },
    release: () => {
      released = true;
    },
    execute: async (sql, values = []) => {
      statements.push({ sql, values });
      if (
        sql.includes(
          "SELECT id, full_name, email, username, program, avatar_url",
        )
      ) {
        return [[student]];
      }
      return [{ affectedRows: 1 }];
    },
  };
  const pool = {
    execute: async () => [[]],
    getConnection: async () => connection,
  };
  const password = "Registration-QA-Password-2026!";

  const response = await request(createApp(pool))
    .post("/api/auth/register")
    .send({
      fullName: student.full_name,
      email: student.email,
      password,
      username: student.username,
      program: student.program,
    });

  assert.equal(response.status, 201);
  assert.equal(committed, true);
  assert.equal(rolledBack, false);
  assert.equal(released, true);
  const studentInsert = statements.find(({ sql }) =>
    sql.includes("INSERT INTO synq_students"),
  );
  const profileInsert = statements.find(({ sql }) =>
    sql.includes("INSERT INTO synq_student_profiles"),
  );
  const sessionInsert = statements.find(({ sql }) =>
    sql.includes("INSERT INTO synq_sessions"),
  );
  assert.ok(studentInsert);
  assert.ok(profileInsert);
  assert.ok(sessionInsert);
  assert.ok(
    statements.indexOf(studentInsert) < statements.indexOf(profileInsert),
  );
  assert.ok(
    statements.indexOf(profileInsert) < statements.indexOf(sessionInsert),
  );
  assert.equal(await bcrypt.compare(password, studentInsert.values[3]), true);
  assert.match(profileInsert.sql, /JSON_ARRAY\(\)/);
  assert.equal(response.body.student.id, student.id);
  assert.equal(response.body.student.email, student.email);
  assert.equal(response.body.student.password, undefined);
  assert.equal(response.body.student.password_hash, undefined);
  assert.equal(response.body.student.qr_identifier, undefined);
});

test("registration rejects a duplicate email before opening a transaction", async () => {
  let connectionRequested = false;
  const pool = {
    execute: async () => [[{ id: "existing-student" }]],
    getConnection: async () => {
      connectionRequested = true;
      throw new Error(
        "Duplicate registration must not open a write transaction",
      );
    },
  };

  const response = await request(createApp(pool))
    .post("/api/auth/register")
    .send({
      fullName: "Duplicate Student",
      email: "existing@example.test",
      password: "Registration-QA-Password-2026!",
    });

  assert.equal(response.status, 409);
  assert.equal(connectionRequested, false);
});
