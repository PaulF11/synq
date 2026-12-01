const express = require('express');
const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const fs = require('node:fs');
const fsPromises = require('node:fs/promises');
const path = require('path');
const multer = require('multer');
const { z } = require('zod');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

const avatarsDirectory = path.resolve(__dirname, '../../uploads/avatars');
fs.mkdirSync(avatarsDirectory, { recursive: true });

const avatarUpload = multer({
  storage: multer.diskStorage({
    destination: avatarsDirectory,
    filename: (_req, file, callback) => {
      const extension = path.extname(file.originalname).toLowerCase();
      callback(null, `${crypto.randomUUID()}${extension}`);
    },
  }),
  limits: { fileSize: 2 * 1024 * 1024 },
  fileFilter: (_req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();
    const supported = new Set(['.png', '.jpg', '.jpeg', '.webp', '.gif']);
    callback(null, supported.has(extension) &&
      ['image/png', 'image/jpeg', 'image/webp', 'image/gif'].includes(file.mimetype));
  },
});

router.get('/avatar/:filename', (req, res) => {
  if (path.basename(req.params.filename) !== req.params.filename) {
    return res.status(400).json({ error: 'Invalid avatar file' });
  }
  return res.sendFile(path.join(avatarsDirectory, req.params.filename), (error) => {
    if (error?.code === 'ENOENT') return res.status(404).json({ error: 'Avatar not found' });
    if (error) return res.status(500).json({ error: 'Could not load avatar' });
  });
});

router.use(requireAuth);

router.get('/me', (req, res) => {
  res.json({
    id: req.student.id,
    fullName: req.student.full_name,
    email: req.student.email,
    username: req.student.username,
    program: req.student.program,
    avatarUrl: req.student.avatar_url,
    qrIdentifier: req.student.qr_identifier,
  });
});

router.post('/avatar', avatarUpload.single('file'), async (req, res, next) => {
  if (!req.file) {
    return res.status(400).json({ error: 'A supported image is required' });
  }
  const avatarUrl = `/api/profile/avatar/${req.file.filename}`;
  try {
    const [previousRows] = await req.app.locals.pool.execute(
      'SELECT avatar_url FROM synq_students WHERE id=?',
      [req.student.id],
    );
    await req.app.locals.pool.execute(
      'UPDATE synq_students SET avatar_url=? WHERE id=?',
      [avatarUrl, req.student.id],
    );
    const previousUrl = previousRows[0]?.avatar_url;
    if (typeof previousUrl === 'string' &&
        previousUrl.startsWith('/api/profile/avatar/')) {
      const previousFilename = path.basename(previousUrl);
      if (previousFilename !== previousUrl) {
        await fsPromises.unlink(path.join(avatarsDirectory, previousFilename)).catch((error) => {
          if (error.code !== 'ENOENT') throw error;
        });
      }
    }
    return res.json({ avatarUrl });
  } catch (error) {
    await fsPromises.unlink(req.file.path).catch(() => {});
    return next(error);
  }
});

router.delete('/avatar', async (req, res, next) => {
  try {
    const [previousRows] = await req.app.locals.pool.execute(
      'SELECT avatar_url FROM synq_students WHERE id=?',
      [req.student.id],
    );
    await req.app.locals.pool.execute(
      'UPDATE synq_students SET avatar_url=NULL WHERE id=?',
      [req.student.id],
    );
    const previousUrl = previousRows[0]?.avatar_url;
    if (typeof previousUrl === 'string' &&
        previousUrl.startsWith('/api/profile/avatar/')) {
      const previousFilename = path.basename(previousUrl);
      await fsPromises.unlink(path.join(avatarsDirectory, previousFilename)).catch((error) => {
        if (error.code !== 'ENOENT') throw error;
      });
    }
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

router.put('/me', async (req, res, next) => {
  try {
    const input = z.object({
      fullName: z.string().trim().min(2).max(120).optional(),
      username: z.string().trim().regex(/^[a-zA-Z0-9_.-]{3,60}$/).nullable().optional(),
      program: z.string().trim().max(120).nullable().optional(),
      avatarUrl: z.string().trim().max(500).nullable().optional(),
    }).parse(req.body);

    await req.app.locals.pool.execute(
      `UPDATE synq_students
       SET full_name = COALESCE(?, full_name),
           username = CASE WHEN ? THEN ? ELSE username END,
           program = CASE WHEN ? THEN ? ELSE program END,
           avatar_url = CASE WHEN ? THEN ? ELSE avatar_url END
       WHERE id = ?`,
      [
        input.fullName || null,
        input.username !== undefined,
        input.username ?? null,
        input.program !== undefined,
        input.program ?? null,
        input.avatarUrl !== undefined,
        input.avatarUrl ?? null,
        req.student.id,
      ],
    );
    const [rows] = await req.app.locals.pool.execute(
      'SELECT id, full_name, email, username, program, avatar_url, qr_identifier FROM synq_students WHERE id = ?',
      [req.student.id],
    );
    const student = rows[0];
    res.json({
      id: student.id,
      fullName: student.full_name,
      email: student.email,
      username: student.username,
      program: student.program,
      avatarUrl: student.avatar_url,
      qrIdentifier: student.qr_identifier,
    });
  } catch (error) {
    next(error);
  }
});

router.post('/password', async (req, res, next) => {
  try {
    const input = z.object({
      currentPassword: z.string().min(1).max(72),
      newPassword: z.string().min(8).max(72),
    }).refine((value) => value.currentPassword !== value.newPassword, {
      message: 'Choose a password different from your current password',
      path: ['newPassword'],
    }).parse(req.body);

    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [rows] = await connection.execute(
        'SELECT password_hash FROM synq_students WHERE id = ? FOR UPDATE',
        [req.student.id],
      );
      if (!rows.length) {
        await connection.rollback();
        return res.status(404).json({ error: 'Student account not found' });
      }
      if (!await bcrypt.compare(input.currentPassword, rows[0].password_hash)) {
        await connection.rollback();
        return res.status(400).json({ error: 'Current password is incorrect' });
      }

      const passwordHash = await bcrypt.hash(input.newPassword, 12);
      await connection.execute(
        'UPDATE synq_students SET password_hash = ? WHERE id = ?',
        [passwordHash, req.student.id],
      );
      const currentTokenHash = crypto.createHash('sha256').update(req.token).digest('hex');
      await connection.execute(
        `UPDATE synq_sessions
         SET revoked_at = NOW()
         WHERE student_id = ? AND token_hash <> ? AND revoked_at IS NULL`,
        [req.student.id, currentTokenHash],
      );
      await connection.commit();
      return res.status(204).send();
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

router.post('/logout', async (req, res, next) => {
  try {
    const tokenHash = crypto.createHash('sha256').update(req.token).digest('hex');
    await req.app.locals.pool.execute(
      'UPDATE synq_sessions SET revoked_at = NOW() WHERE token_hash = ?',
      [tokenHash],
    );
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

module.exports = router;
