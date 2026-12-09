const express = require('express');
const crypto = require('crypto');
const { z } = require('zod');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

async function requireMembership(pool, groupId, studentId) {
  const [rows] = await pool.execute(
    'SELECT member_role FROM synq_group_memberships WHERE group_id=? AND student_id=? LIMIT 1',
    [groupId, studentId],
  );
  return rows[0] ?? null;
}

router.get('/invitations', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT i.id, i.group_id, i.status, i.created_at,
              g.name AS group_name, g.subject, s.id AS inviter_id, s.full_name AS inviter_name
       FROM synq_group_invitations i
       JOIN synq_study_groups g ON g.id=i.group_id
       JOIN synq_students s ON s.id=i.inviter_id
       WHERE i.invitee_id=? AND i.status='pending'
       ORDER BY i.created_at DESC LIMIT 100`,
      [req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post('/invitations/:invitationId/respond', async (req, res, next) => {
  try {
    const params = z.object({ invitationId: z.string().uuid() }).parse(req.params);
    const input = z.object({ status: z.enum(['accepted', 'declined']) }).parse(req.body);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [rows] = await connection.execute(
        `SELECT id, group_id, inviter_id FROM synq_group_invitations
         WHERE id=? AND invitee_id=? AND status='pending' FOR UPDATE`,
        [params.invitationId, req.student.id],
      );
      if (!rows.length) {
        await connection.rollback();
        return res.status(404).json({ error: 'Pending group invitation not found' });
      }
      const invitation = rows[0];
      await connection.execute(
        'UPDATE synq_group_invitations SET status=?, responded_at=NOW() WHERE id=?',
        [input.status, invitation.id],
      );
      if (input.status === 'accepted') {
        await connection.execute(
          `INSERT IGNORE INTO synq_group_memberships (group_id, student_id, member_role)
           VALUES (?, ?, 'member')`,
          [invitation.group_id, req.student.id],
        );
      }
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, 'group_invitation_response', ?, ?)`,
        [
          crypto.randomUUID(),
          invitation.inviter_id,
          input.status === 'accepted' ? 'Group invitation accepted' : 'Group invitation declined',
          `${req.student.full_name} ${input.status} your study group invitation.`,
        ],
      );
      await connection.commit();
      return res.json({ id: invitation.id, status: input.status });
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

router.get('/', async (req, res, next) => {
  try {
    const input = z.object({
      q: z.string().trim().max(100).default(''),
      subject: z.string().trim().max(120).default(''),
      limit: z.coerce.number().int().min(1).max(50).default(30),
      offset: z.coerce.number().int().min(0).max(100000).default(0),
    }).parse(req.query);
    const q = `%${input.q.replace(/[!%_]/g, '!$&')}%`;
    const subject = `%${input.subject.replace(/[!%_]/g, '!$&')}%`;
    const [rows] = await req.app.locals.pool.execute(
      `SELECT g.id, g.owner_id, g.name, g.subject, g.description, g.created_at,
              s.full_name AS owner_name,
              EXISTS(SELECT 1 FROM synq_group_memberships mine
                     WHERE mine.group_id=g.id AND mine.student_id=?) AS is_member,
              (SELECT COUNT(*) FROM synq_group_memberships members WHERE members.group_id=g.id) AS member_count
       FROM synq_study_groups g
       JOIN synq_students s ON s.id=g.owner_id
       WHERE g.name LIKE ? ESCAPE '!' AND g.subject LIKE ? ESCAPE '!'
       ORDER BY g.created_at DESC, g.id LIMIT ? OFFSET ?`,
      [req.student.id, q, subject, input.limit, input.offset],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.post('/', async (req, res, next) => {
  try {
    const input = z.object({
      name: z.string().trim().min(3).max(120),
      subject: z.string().trim().min(2).max(120),
      description: z.string().trim().max(1000).optional(),
    }).parse(req.body);
    const id = crypto.randomUUID();
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      await connection.execute(
        `INSERT INTO synq_study_groups (id, owner_id, name, subject, description)
         VALUES (?, ?, ?, ?, ?)`,
        [id, req.student.id, input.name, input.subject, input.description || null],
      );
      await connection.execute(
        `INSERT INTO synq_group_memberships (group_id, student_id, member_role)
         VALUES (?, ?, 'owner')`,
        [id, req.student.id],
      );
      await connection.commit();
      return res.status(201).json({ id });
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

router.get('/:groupId/members', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    if (!await requireMembership(req.app.locals.pool, groupId, req.student.id)) {
      return res.status(403).json({ error: 'Group membership is required' });
    }
    const [rows] = await req.app.locals.pool.execute(
      `SELECT s.id, s.full_name, s.username, s.program AS course, p.university,
              m.member_role, m.joined_at
       FROM synq_group_memberships m
       JOIN synq_students s ON s.id=m.student_id
       LEFT JOIN synq_student_profiles p ON p.student_id=s.id
       WHERE m.group_id=? ORDER BY m.member_role='owner' DESC, s.full_name`,
      [groupId],
    );
    return res.json(rows);
  } catch (error) {
    return next(error);
  }
});

router.get('/:groupId/messages', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const limit = z.coerce.number().int().min(1).max(100).default(50).parse(req.query.limit);
    if (!await requireMembership(req.app.locals.pool, groupId, req.student.id)) {
      return res.status(403).json({ error: 'Group membership is required' });
    }
    const [rows] = await req.app.locals.pool.execute(
      `SELECT m.id, m.sender_id, s.full_name AS sender_name, m.body, m.created_at
       FROM synq_group_messages m
       JOIN synq_students s ON s.id=m.sender_id
       WHERE m.group_id=? ORDER BY m.created_at DESC, m.id DESC LIMIT ?`,
      [groupId, limit],
    );
    return res.json(rows.reverse());
  } catch (error) {
    return next(error);
  }
});

router.post('/:groupId/messages', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const input = z.object({ body: z.string().trim().min(1).max(2000) }).parse(req.body);
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [memberships] = await connection.execute(
        'SELECT 1 FROM synq_group_memberships WHERE group_id=? AND student_id=? FOR UPDATE',
        [groupId, req.student.id],
      );
      if (!memberships.length) {
        await connection.rollback();
        return res.status(403).json({ error: 'Group membership is required' });
      }
      const id = crypto.randomUUID();
      await connection.execute(
        'INSERT INTO synq_group_messages (id, group_id, sender_id, body) VALUES (?, ?, ?, ?)',
        [id, groupId, req.student.id, input.body],
      );
      const [members] = await connection.execute(
        'SELECT student_id FROM synq_group_memberships WHERE group_id=? AND student_id<>?',
        [groupId, req.student.id],
      );
      for (const member of members) {
        await connection.execute(
          `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
           VALUES (?, ?, 'group_message', 'New study group message', ?)`,
          [crypto.randomUUID(), member.student_id, `${req.student.full_name} posted in your group.`],
        );
      }
      await connection.commit();
      return res.status(201).json({ id });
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

router.post('/:groupId/join', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const [groups] = await req.app.locals.pool.execute(
      'SELECT id FROM synq_study_groups WHERE id=?',
      [groupId],
    );
    if (!groups.length) return res.status(404).json({ error: 'Study group not found' });
    try {
      await req.app.locals.pool.execute(
        `INSERT INTO synq_group_memberships (group_id, student_id, member_role)
         VALUES (?, ?, 'member')`,
        [groupId, req.student.id],
      );
    } catch (error) {
      if (error.code === 'ER_DUP_ENTRY') {
        return res.status(409).json({ error: 'You already belong to this group' });
      }
      throw error;
    }
    return res.status(201).json({ groupId, status: 'joined' });
  } catch (error) {
    return next(error);
  }
});

router.delete('/:groupId/membership', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const [rows] = await req.app.locals.pool.execute(
      'SELECT member_role FROM synq_group_memberships WHERE group_id=? AND student_id=?',
      [groupId, req.student.id],
    );
    if (!rows.length) return res.status(404).json({ error: 'Group membership not found' });
    if (rows[0].member_role === 'owner') {
      return res.status(409).json({ error: 'The group owner must delete the group or transfer ownership first' });
    }
    await req.app.locals.pool.execute(
      'DELETE FROM synq_group_memberships WHERE group_id=? AND student_id=?',
      [groupId, req.student.id],
    );
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

router.delete('/:groupId', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const [result] = await req.app.locals.pool.execute(
      'DELETE FROM synq_study_groups WHERE id=? AND owner_id=?',
      [groupId, req.student.id],
    );
    if (!result.affectedRows) return res.status(404).json({ error: 'Group not found or not owned by student' });
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

router.post('/:groupId/invitations', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const input = z.object({ studentId: z.string().uuid() }).parse(req.body);
    if (input.studentId === req.student.id) return res.status(400).json({ error: 'You cannot invite yourself' });
    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [memberships] = await connection.execute(
        'SELECT 1 FROM synq_group_memberships WHERE group_id=? AND student_id=? FOR UPDATE',
        [groupId, req.student.id],
      );
      if (!memberships.length) {
        await connection.rollback();
        return res.status(403).json({ error: 'Only group members can invite students' });
      }
      const [friends] = await connection.execute(
        `SELECT 1 FROM synq_friendships
         WHERE (student_a=? AND student_b=?) OR (student_a=? AND student_b=?) LIMIT 1`,
        [req.student.id, input.studentId, input.studentId, req.student.id],
      );
      if (!friends.length) {
        await connection.rollback();
        return res.status(403).json({ error: 'Invite connected students only' });
      }
      const [existing] = await connection.execute(
        `SELECT id, status FROM synq_group_invitations
         WHERE group_id=? AND invitee_id=? FOR UPDATE`,
        [groupId, input.studentId],
      );
      let id;
      if (existing.length && existing[0].status === 'pending') {
        await connection.rollback();
        return res.status(409).json({ error: 'A group invitation is already pending' });
      }
      if (existing.length) {
        id = existing[0].id;
        await connection.execute(
          `UPDATE synq_group_invitations
           SET inviter_id=?, status='pending', created_at=NOW(), responded_at=NULL WHERE id=?`,
          [req.student.id, id],
        );
      } else {
        id = crypto.randomUUID();
        await connection.execute(
          `INSERT INTO synq_group_invitations (id, group_id, inviter_id, invitee_id)
           VALUES (?, ?, ?, ?)`,
          [id, groupId, req.student.id, input.studentId],
        );
      }
      const [groupRows] = await connection.execute(
        'SELECT name FROM synq_study_groups WHERE id=?',
        [groupId],
      );
      await connection.execute(
        `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
         VALUES (?, ?, 'group_invitation', 'Study group invitation', ?)`,
        [crypto.randomUUID(), input.studentId, `${req.student.full_name} invited you to ${groupRows[0].name}.`],
      );
      await connection.commit();
      return res.status(201).json({ id, status: 'pending' });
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

router.get('/:groupId', async (req, res, next) => {
  try {
    const { groupId } = z.object({ groupId: z.string().uuid() }).parse(req.params);
    const [rows] = await req.app.locals.pool.execute(
      `SELECT g.id, g.owner_id, g.name, g.subject, g.description, g.created_at,
              s.full_name AS owner_name,
              EXISTS(SELECT 1 FROM synq_group_memberships m
                     WHERE m.group_id=g.id AND m.student_id=?) AS is_member,
              (SELECT COUNT(*) FROM synq_group_memberships m WHERE m.group_id=g.id) AS member_count
       FROM synq_study_groups g JOIN synq_students s ON s.id=g.owner_id WHERE g.id=?`,
      [req.student.id, groupId],
    );
    if (!rows.length) return res.status(404).json({ error: 'Study group not found' });
    return res.json(rows[0]);
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
