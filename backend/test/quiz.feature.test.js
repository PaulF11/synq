const test = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const { createApp } = require('../src/app');
const { starterQuizzes } = require('../src/seed_quizzes');

process.env.JWT_SECRET = 'test-secret-that-is-long-enough';

test('starter quiz catalog contains ten complete IT quizzes', () => {
  assert.equal(starterQuizzes.length, 10);
  const keys = new Set(starterQuizzes.map((quiz) => quiz.seedKey));
  assert.equal(keys.size, 10);
  for (const quiz of starterQuizzes) {
    assert.ok(quiz.title);
    assert.ok(quiz.description);
    assert.equal(quiz.questions.length, 5);
    for (const [prompt, options, correctOption, explanation] of quiz.questions) {
      assert.ok(prompt);
      assert.equal(options.length, 4);
      assert.ok(correctOption >= 0 && correctOption < 4);
      assert.ok(explanation);
    }
  }
});

test('quiz listing returns database rows without inserting starter quizzes', async () => {
  const statements = [];
  const pool = {
    execute: async (sql) => {
      statements.push(sql);
      if (sql.includes('FROM synq_sessions')) {
        return [[{
          id: 'student-a',
          full_name: 'Student A',
          email: 'student-a@example.test',
          username: null,
          program: null,
          avatar_url: null,
          qr_identifier: 'a'.repeat(32),
        }]];
      }
      return [[]];
    },
  };
  const token = jwt.sign({ sub: 'student-a' }, process.env.JWT_SECRET);
  const response = await request(createApp(pool))
    .get('/api/quizzes')
    .set('Authorization', `Bearer ${token}`);

  assert.equal(response.status, 200);
  assert.deepEqual(response.body, []);
  assert.equal(statements.some((sql) => sql.includes('INSERT INTO synq_quizzes')), false);
});

test('duplicate quiz attempt keys are rejected', async () => {
  const statements = [];
  const connection = {
    beginTransaction: async () => {},
    rollback: async () => {},
    commit: async () => {},
    release: () => {},
    execute: async (sql) => {
      statements.push(sql);
      if (sql.includes('SELECT id FROM synq_quiz_attempts WHERE student_id=?')) {
        return [[{ id: 'existing-attempt' }]];
      }
      return [[]];
    },
  };
  const pool = {
    execute: async (sql) => {
      if (sql.includes('FROM synq_sessions')) {
        return [[{ id: 'student-a', full_name: 'Student A', email: 'student-a@example.test', username: null, program: null, avatar_url: null, qr_identifier: 'a'.repeat(32) }]];
      }
      if (sql.includes('SELECT id FROM synq_quizzes')) {
        return [[{ id: 'quiz-a' }]];
      }
      if (sql.includes('FROM synq_quiz_questions')) {
        return [[{
          id: '123e4567-e89b-42d3-a456-426614174001',
          prompt: 'Question',
          explanation: 'Explanation',
          correct_option: 0,
          options: JSON.stringify(['Correct', 'Wrong']),
        }]];
      }
      return [[]];
    },
    getConnection: async () => connection,
  };
  const token = jwt.sign({ sub: 'student-a' }, process.env.JWT_SECRET);
  const response = await request(createApp(pool))
    .post('/api/quizzes/quiz-a/attempts')
    .set('Authorization', `Bearer ${token}`)
    .send({
      attemptKey: '123e4567-e89b-42d3-a456-426614174000',
      answers: [{ questionId: '123e4567-e89b-42d3-a456-426614174001', selectedOption: 0 }],
    });

  assert.equal(response.status, 409);
  assert.equal(response.body.error, 'This quiz attempt has already been submitted');
  assert.equal(statements.some((sql) => sql.includes('INSERT INTO synq_quiz_attempts')), false);
});

test('quiz attempt history requires authentication', async () => {
  const response = await request(createApp({ execute: async () => [[]] }))
    .get('/api/quizzes/attempts/history');
  assert.equal(response.status, 401);
});

test('quiz attempt history is scoped to the authenticated student', async () => {
  let historyStudentId = null;
  const pool = {
    execute: async (sql, values) => {
      if (sql.includes('FROM synq_sessions')) {
        return [[{
          id: 'student-a',
          full_name: 'Student A',
          email: 'student-a@example.test',
          username: null,
          program: null,
          avatar_url: null,
          qr_identifier: 'a'.repeat(32),
        }]];
      }
      if (sql.includes('FROM synq_quiz_attempts')) {
        historyStudentId = values[0];
        return [[
          { id: 'attempt-a', quiz_id: 'quiz-a', score: 80,
            completed_at: '2026-12-01T00:00:00.000Z',
            title: 'SQL Fundamentals', subject: 'Databases' },
        ]];
      }
      return [[]];
    },
  };
  const token = jwt.sign({ sub: 'student-a' }, process.env.JWT_SECRET);
  const response = await request(createApp(pool))
    .get('/api/quizzes/attempts/history')
    .set('Authorization', `Bearer ${token}`);

  assert.equal(response.status, 200);
  assert.equal(historyStudentId, 'student-a');
  assert.equal(response.body.length, 1);
  assert.equal(response.body[0].score, 80);
});
