const test = require("node:test");
const assert = require("node:assert/strict");
const jwt = require("jsonwebtoken");
const request = require("supertest");
const { createApp } = require("../src/app");

process.env.JWT_SECRET = "test-secret-that-is-long-enough";

function student(id = "student-a") {
  return {
    id,
    full_name: "Student A",
    email: "student-a@example.test",
    username: "student_a",
    program: "Computer Science",
    avatar_url: null,
  };
}

function authPool(overrides = {}) {
  return {
    execute: async (sql, values = []) => {
      if (sql.includes("FROM synq_sessions")) return [[student("student-a")]];
      if (overrides.execute) return overrides.execute(sql, values);
      return [[]];
    },
    getConnection: overrides.getConnection,
  };
}

test("student discovery is authenticated and returns public profile fields only", async () => {
  const unauthenticated = await request(createApp(authPool())).get(
    "/api/students",
  );
  assert.equal(unauthenticated.status, 401);

  const pool = authPool({
    execute: async (sql, values) => {
      if (sql.includes("FROM synq_sessions")) return [[student()]];
      if (sql.includes("COUNT(*) AS total")) {
        return [[{ total: 1 }]];
      }
      if (sql.includes("FROM synq_students s")) {
        return [
          [
            {
              id: "student-b",
              full_name: "Student B",
              username: "student_b",
              course: "Software Engineering",
              university: "Test University",
              year_level: "Year 3",
              subjects: '["Databases","Algorithms"]',
              skills: '["MySQL","Flutter"]',
              interests: '["AI"]',
              avatar_url: null,
              connection_status: "none",
            },
          ],
        ];
      }
      return [[]];
    },
  });
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const response = await request(createApp(pool))
    .get("/api/students?university=Test&skill=MySQL")
    .set("Authorization", `Bearer ${token}`);

  assert.equal(response.status, 200);
  assert.equal(response.body.students.length, 1);
  assert.deepEqual(response.body.students[0].skills, ["MySQL", "Flutter"]);
  assert.equal(response.body.students[0].password, undefined);
  assert.equal(response.body.students[0].email, undefined);
  assert.equal(response.body.students[0].qrIdentifier, undefined);
});

test("connection request creation prevents duplicates and self requests", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);

  const selfResponse = await request(createApp(authPool()))
    .post("/api/connections/requests")
    .set("Authorization", `Bearer ${token}`)
    .send({ studentId: "student-a" });
  assert.equal(selfResponse.status, 400);

  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes("SELECT id FROM synq_students"))
        return [[{ id: "student-a" }, { id: "student-b" }]];
      if (sql.includes("FROM synq_friendships")) return [[]];
      if (sql.includes("FROM synq_friend_requests"))
        return [[{ id: "existing-request" }]];
      return [[]];
    },
  };
  const pool = authPool({ getConnection: async () => connection });
  const duplicate = await request(createApp(pool))
    .post("/api/connections/requests")
    .set("Authorization", `Bearer ${token}`)
    .send({ studentId: "123e4567-e89b-42d3-a456-426614174001" });
  assert.equal(duplicate.status, 409);
});

test("accepting a connection requires recipient authorization and creates state", async () => {
  const token = jwt.sign({ sub: "student-b" }, process.env.JWT_SECRET);
  let updateStatus = null;
  let friendshipInserted = false;
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql, values) => {
      if (sql.includes("FROM synq_friend_requests"))
        return [
          [
            {
              id: "123e4567-e89b-42d3-a456-426614174010",
              requester_id: "student-a",
              recipient_id: "student-b",
            },
          ],
        ];
      if (sql.includes("UPDATE synq_friend_requests SET status=?")) {
        updateStatus = values[0];
      }
      if (sql.includes("INSERT IGNORE INTO synq_friendships"))
        friendshipInserted = true;
      return [[]];
    },
  };
  const pool = authPool({ getConnection: async () => connection });
  const response = await request(createApp(pool))
    .post(
      "/api/connections/requests/123e4567-e89b-42d3-a456-426614174010/respond",
    )
    .set("Authorization", `Bearer ${token}`)
    .send({ status: "accepted" });

  assert.equal(response.status, 200);
  assert.equal(updateStatus, "accepted");
  assert.equal(friendshipInserted, true);
});

test("conversation access and message sending require participants", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const pool = authPool({
    execute: async (sql) => {
      if (sql.includes("FROM synq_sessions")) return [[student()]];
      if (sql.includes("FROM synq_conversations")) return [[]];
      return [[]];
    },
  });

  const response = await request(createApp(pool))
    .get("/api/messages/123e4567-e89b-42d3-a456-426614174020/messages")
    .set("Authorization", `Bearer ${token}`);
  assert.equal(response.status, 404);
});

test("study group creation adds owner membership in a transaction", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  let groupInsert = false;
  let membershipInsert = false;
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes("INSERT INTO synq_study_groups")) groupInsert = true;
      if (sql.includes("INSERT INTO synq_group_memberships"))
        membershipInsert = true;
      return [[]];
    },
  };
  const pool = authPool({ getConnection: async () => connection });
  const response = await request(createApp(pool))
    .post("/api/study-groups")
    .set("Authorization", `Bearer ${token}`)
    .send({
      name: "Flutter Test Group",
      subject: "Flutter",
      description: "Persistence test",
    });

  assert.equal(response.status, 201);
  assert.equal(groupInsert, true);
  assert.equal(membershipInsert, true);
});

test("group message access is denied without membership", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const pool = authPool({
    execute: async (sql) => {
      if (sql.includes("FROM synq_sessions")) return [[student()]];
      if (sql.includes("FROM synq_group_memberships")) return [[]];
      return [[]];
    },
  });
  const response = await request(createApp(pool))
    .get("/api/study-groups/123e4567-e89b-42d3-a456-426614174030/messages")
    .set("Authorization", `Bearer ${token}`);
  assert.equal(response.status, 403);
});

test("quiz challenge creation requires a connection and published quiz", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes("SELECT id FROM synq_students"))
        return [[{ id: "student-a" }, { id: "student-b" }]];
      if (sql.includes("FROM synq_friendships")) return [[]];
      return [[]];
    },
  };
  const pool = authPool({ getConnection: async () => connection });
  const response = await request(createApp(pool))
    .post("/api/challenges")
    .set("Authorization", `Bearer ${token}`)
    .send({
      studentId: "123e4567-e89b-42d3-a456-426614174001",
      quizId: "123e4567-e89b-42d3-a456-426614174002",
    });
  assert.equal(response.status, 403);
});

test("challenge result submission rejects a second participant submission", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes("FROM synq_quiz_challenges")) {
        return [
          [
            {
              id: "123e4567-e89b-42d3-a456-426614174040",
              quiz_id: "123e4567-e89b-42d3-a456-426614174041",
              inviter_id: "student-a",
              invitee_id: "student-b",
              status: "accepted",
              inviter_attempt_id: "existing-attempt",
              invitee_attempt_id: null,
            },
          ],
        ];
      }
      if (sql.includes("FROM synq_quiz_questions")) {
        return [
          [
            {
              id: "123e4567-e89b-42d3-a456-426614174043",
              correct_option: 0,
              options: JSON.stringify(["Correct", "Wrong"]),
            },
          ],
        ];
      }
      return [[]];
    },
  };
  const pool = authPool({ getConnection: async () => connection });
  const response = await request(createApp(pool))
    .post("/api/challenges/123e4567-e89b-42d3-a456-426614174040/submit")
    .set("Authorization", `Bearer ${token}`)
    .send({
      attemptKey: "123e4567-e89b-42d3-a456-426614174042",
      elapsedMs: 15000,
      answers: [
        {
          questionId: "123e4567-e89b-42d3-a456-426614174043",
          selectedOption: 0,
        },
      ],
    });
  assert.equal(response.status, 409, JSON.stringify(response.body));
});

test("material download is denied when no public or authorized share exists", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const pool = authPool({
    execute: async (sql) => {
      if (sql.includes("FROM synq_sessions")) return [[student()]];
      if (sql.includes("FROM synq_study_materials m")) return [[]];
      return [[]];
    },
  });
  const response = await request(createApp(pool))
    .get("/api/study-materials/123e4567-e89b-42d3-a456-426614174050/download")
    .set("Authorization", `Bearer ${token}`);
  assert.equal(response.status, 404);
});

test("challenge attempts are excluded from normal progress and quiz history", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const statements = [];
  const pool = authPool({
    execute: async (sql) => {
      if (sql.includes("FROM synq_sessions")) return [[student()]];
      statements.push(sql);
      if (sql.includes("COUNT(*) AS attempt_count")) {
        return [[{ attempt_count: 2, average_score: "75.0", best_score: 100 }]];
      }
      return [[]];
    },
  });
  const app = createApp(pool);

  const progress = await request(app)
    .get("/api/progress/me")
    .set("Authorization", `Bearer ${token}`);
  const history = await request(app)
    .get("/api/quizzes/attempts/history")
    .set("Authorization", `Bearer ${token}`);

  assert.equal(progress.status, 200);
  assert.equal(history.status, 200);
  const attemptQueries = statements.filter((sql) =>
    sql.includes("FROM synq_quiz_attempts"),
  );
  assert.equal(attemptQueries.length, 4);
  for (const sql of attemptQueries) {
    assert.match(sql, /NOT EXISTS\s*\(/);
    assert.match(
      sql,
      /inviter_attempt_id=a\.id OR c\.invitee_attempt_id=a\.id/,
    );
  }
});

test("connected participants persist messages and notify the recipient", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql, values = []) => {
      statements.push({ sql, values });
      if (sql.includes("FROM synq_conversations")) {
        return [
          [
            {
              id: "123e4567-e89b-42d3-a456-426614174060",
              student_a: "student-a",
              student_b: "student-b",
            },
          ],
        ];
      }
      if (sql.includes("FROM synq_friendships")) return [[{ allowed: 1 }]];
      return [{ affectedRows: 1 }];
    },
  };
  const pool = authPool({
    execute: async (sql) =>
      sql.includes("FROM synq_sessions") ? [[student()]] : [[]],
    getConnection: async () => connection,
  });

  const response = await request(createApp(pool))
    .post("/api/messages/123e4567-e89b-42d3-a456-426614174060/messages")
    .set("Authorization", `Bearer ${token}`)
    .send({ body: "Persistent study note" });

  assert.equal(response.status, 201);
  assert.ok(
    statements.some(
      ({ sql, values }) =>
        sql.includes("INSERT INTO synq_messages") &&
        values.includes("Persistent study note"),
    ),
  );
  assert.ok(
    statements.some(
      ({ sql, values }) =>
        sql.includes("INSERT INTO synq_notifications") &&
        values.includes("student-b"),
    ),
  );
});

test("group members persist group messages and notify other members", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql, values = []) => {
      statements.push({ sql, values });
      if (
        sql.includes("FROM synq_group_memberships") &&
        sql.includes("student_id=?")
      ) {
        return [[{ member_role: "owner" }]];
      }
      if (sql.includes("SELECT student_id FROM synq_group_memberships")) {
        return [[{ student_id: "student-b" }]];
      }
      return [{ affectedRows: 1 }];
    },
  };
  const pool = authPool({
    execute: async (sql) =>
      sql.includes("FROM synq_sessions") ? [[student()]] : [[]],
    getConnection: async () => connection,
  });

  const response = await request(createApp(pool))
    .post("/api/study-groups/123e4567-e89b-42d3-a456-426614174070/messages")
    .set("Authorization", `Bearer ${token}`)
    .send({ body: "Group study plan" });

  assert.equal(response.status, 201);
  assert.ok(
    statements.some(
      ({ sql, values }) =>
        sql.includes("INSERT INTO synq_group_messages") &&
        values.includes("Group study plan"),
    ),
  );
  assert.ok(
    statements.some(
      ({ sql, values }) =>
        sql.includes("INSERT INTO synq_notifications") &&
        values.includes("student-b"),
    ),
  );
});

test("only group members can invite connected students and invitations notify recipients", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  let member = false;
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql, values = []) => {
      statements.push({ sql, values });
      if (sql.includes("FROM synq_group_memberships")) {
        return member ? [[{ allowed: 1 }]] : [[]];
      }
      if (sql.includes("FROM synq_friendships")) return [[{ allowed: 1 }]];
      if (sql.includes("FROM synq_group_invitations")) return [[]];
      if (sql.includes("SELECT name FROM synq_study_groups"))
        return [[{ name: "Algorithms" }]];
      return [{ affectedRows: 1 }];
    },
  };
  const pool = authPool({
    execute: async (sql) =>
      sql.includes("FROM synq_sessions") ? [[student()]] : [[]],
    getConnection: async () => connection,
  });
  const app = createApp(pool);
  const url =
    "/api/study-groups/123e4567-e89b-42d3-a456-426614174071/invitations";
  const body = { studentId: "123e4567-e89b-42d3-a456-426614174072" };

  const denied = await request(app)
    .post(url)
    .set("Authorization", `Bearer ${token}`)
    .send(body);
  assert.equal(denied.status, 403);
  member = true;
  const allowed = await request(app)
    .post(url)
    .set("Authorization", `Bearer ${token}`)
    .send(body);

  assert.equal(allowed.status, 201);
  assert.ok(
    statements.some(({ sql }) =>
      sql.includes("INSERT INTO synq_group_invitations"),
    ),
  );
  assert.ok(
    statements.some(
      ({ sql, values }) =>
        sql.includes("INSERT INTO synq_notifications") &&
        values.includes(body.studentId),
    ),
  );
});

test("only material owners can share with accepted connections", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  let ownsMaterial = false;
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql, values = []) => {
      statements.push({ sql, values });
      if (sql.includes("FROM synq_study_materials")) {
        return ownsMaterial ? [[{ id: "material-1" }]] : [[]];
      }
      if (sql.includes("FROM synq_friendships")) return [[{ allowed: 1 }]];
      return [{ affectedRows: 1 }];
    },
  };
  const pool = authPool({
    execute: async (sql) =>
      sql.includes("FROM synq_sessions") ? [[student()]] : [[]],
    getConnection: async () => connection,
  });
  const app = createApp(pool);
  const url = "/api/study-materials/123e4567-e89b-42d3-a456-426614174080/share";
  const body = {
    visibility: "groups",
    studentIds: ["123e4567-e89b-42d3-a456-426614174081"],
    groupIds: [],
  };

  const denied = await request(app)
    .put(url)
    .set("Authorization", `Bearer ${token}`)
    .send(body);
  assert.equal(denied.status, 404);
  ownsMaterial = true;
  const allowed = await request(app)
    .put(url)
    .set("Authorization", `Bearer ${token}`)
    .send(body);

  assert.equal(allowed.status, 200);
  assert.equal(allowed.body.studentShareCount, 1);
  assert.ok(
    statements.some(({ sql }) =>
      sql.includes("INSERT INTO synq_material_student_shares"),
    ),
  );
  assert.ok(
    statements.some(
      ({ sql, values }) =>
        sql.includes("INSERT INTO synq_notifications") &&
        values.includes(body.studentIds[0]),
    ),
  );
});

test("challenge submission records score and resolves equal scores by elapsed time", async () => {
  const token = jwt.sign({ sub: "student-a" }, process.env.JWT_SECRET);
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql, values = []) => {
      statements.push({ sql, values });
      if (sql.includes("SELECT inviter_attempt_id, invitee_attempt_id")) {
        return [
          [
            {
              inviter_attempt_id: "new-attempt",
              invitee_attempt_id: "existing-attempt",
              inviter_elapsed_ms: 10000,
              invitee_elapsed_ms: 12000,
            },
          ],
        ];
      }
      if (
        sql.includes("FROM synq_quiz_challenges") &&
        sql.includes("FOR UPDATE")
      ) {
        return [
          [
            {
              id: "123e4567-e89b-42d3-a456-426614174090",
              quiz_id: "123e4567-e89b-42d3-a456-426614174091",
              inviter_id: "student-a",
              invitee_id: "student-b",
              status: "accepted",
              inviter_attempt_id: null,
              invitee_attempt_id: "existing-attempt",
            },
          ],
        ];
      }
      if (sql.includes("FROM synq_quiz_questions")) {
        return [
          [
            {
              id: "123e4567-e89b-42d3-a456-426614174092",
              correct_option: 1,
              options: JSON.stringify(["Incorrect", "Correct"]),
            },
          ],
        ];
      }
      if (sql.includes("FROM synq_quiz_attempts WHERE student_id")) return [[]];
      if (sql.includes("SELECT ia.score AS inviter_score")) {
        return [
          [
            {
              inviter_score: 100,
              invitee_score: 100,
              inviter_id: "student-a",
              invitee_id: "student-b",
            },
          ],
        ];
      }
      return [{ affectedRows: 1 }];
    },
  };
  const pool = authPool({
    execute: async (sql) =>
      sql.includes("FROM synq_sessions") ? [[student()]] : [[]],
    getConnection: async () => connection,
  });

  const response = await request(createApp(pool))
    .post("/api/challenges/123e4567-e89b-42d3-a456-426614174090/submit")
    .set("Authorization", `Bearer ${token}`)
    .send({
      attemptKey: "123e4567-e89b-42d3-a456-426614174093",
      elapsedMs: 10000,
      answers: [
        {
          questionId: "123e4567-e89b-42d3-a456-426614174092",
          selectedOption: 1,
        },
      ],
    });

  assert.equal(response.status, 201);
  assert.equal(response.body.score, 100);
  assert.equal(response.body.completed, true);
  assert.ok(
    statements.some(({ sql }) =>
      /UPDATE synq_quiz_challenges\s+SET status='completed'/.test(sql),
    ),
  );
  const notifications = statements.filter(({ sql }) =>
    sql.includes("INSERT INTO synq_notifications"),
  );
  assert.equal(notifications.length, 2);
  assert.ok(
    notifications.some(
      ({ values }) =>
        values[1] === "student-a" && values[2].includes("You won"),
    ),
  );
  assert.ok(
    notifications.some(
      ({ values }) =>
        values[1] === "student-b" && values[2].includes("Another student won"),
    ),
  );
});
