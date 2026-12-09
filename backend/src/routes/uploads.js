const express = require('express');
const multer = require('multer');
const path = require('path');
const crypto = require('crypto');
const fsSync = require('node:fs');
const { z } = require('zod');
const { requireAuth } = require('../middleware/auth');
const { createMaterialStorage } = require('../services/material-storage');

const router = express.Router();
router.use(requireAuth);

const uploadsDirectory = path.resolve(__dirname, '../../uploads');
fsSync.mkdirSync(uploadsDirectory, { recursive: true });
const materialStorage = createMaterialStorage({ uploadsDirectory, directory: uploadsDirectory });
const supportedMimeTypes = new Map([
  ['.pdf', 'application/pdf'],
  ['.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'],
  ['.pptx', 'application/vnd.openxmlformats-officedocument.presentationml.presentation'],
  ['.png', 'image/png'],
  ['.jpg', 'image/jpeg'],
  ['.jpeg', 'image/jpeg'],
]);
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 20 * 1024 * 1024 },
  fileFilter: (_req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();
    callback(null, supportedMimeTypes.get(extension) === file.mimetype);
  },
});

router.get('/', async (req, res, next) => {
  try {
    const subject = typeof req.query.subject === 'string' ? req.query.subject : '';
    const [rows] = await req.app.locals.pool.execute(
      `SELECT m.id, m.uploader_id, m.title, m.description, m.subject, m.file_size,
              LOWER(SUBSTRING_INDEX(m.file_path, '.', -1)) AS file_extension, m.created_at,
              COALESCE(p.visibility, 'public') AS visibility,
              (m.uploader_id=?) AS is_owner,
              s.full_name AS uploader_name
       FROM synq_study_materials m
       JOIN synq_students s ON s.id=m.uploader_id
       LEFT JOIN synq_material_policies p ON p.material_id=m.id
       WHERE (?='' OR m.subject=?)
         AND (m.uploader_id=? OR COALESCE(p.visibility, 'public')='public'
           OR EXISTS (SELECT 1 FROM synq_material_student_shares ss
                      WHERE ss.material_id=m.id AND ss.student_id=?)
           OR EXISTS (SELECT 1 FROM synq_group_materials gm
                      JOIN synq_group_memberships gmem ON gmem.group_id=gm.group_id
                      WHERE gm.material_id=m.id AND gmem.student_id=?))
       ORDER BY m.created_at DESC`,
      [req.student.id, subject, subject, req.student.id, req.student.id, req.student.id],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.put('/:id/share', async (req, res, next) => {
  try {
    const input = z.object({
      visibility: z.enum(['public', 'groups']).default('groups'),
      studentIds: z.array(z.string().uuid()).max(100).default([]),
      groupIds: z.array(z.string().uuid()).max(100).default([]),
    }).parse(req.body);
    if (new Set(input.studentIds).size !== input.studentIds.length ||
        new Set(input.groupIds).size !== input.groupIds.length) {
      return res.status(400).json({ error: 'Duplicate share targets are not allowed' });
    }
    if (input.studentIds.includes(req.student.id)) {
      return res.status(400).json({ error: 'You cannot share a material with yourself' });
    }

    const connection = await req.app.locals.pool.getConnection();
    try {
      await connection.beginTransaction();
      const [materials] = await connection.execute(
        'SELECT id FROM synq_study_materials WHERE id=? AND uploader_id=? FOR UPDATE',
        [req.params.id, req.student.id],
      );
      if (!materials.length) {
        await connection.rollback();
        return res.status(404).json({ error: 'Material not found or not owned by student' });
      }

      for (const studentId of input.studentIds) {
        const studentA = req.student.id < studentId ? req.student.id : studentId;
        const studentB = req.student.id < studentId ? studentId : req.student.id;
        const [friendships] = await connection.execute(
          'SELECT 1 FROM synq_friendships WHERE student_a=? AND student_b=? LIMIT 1',
          [studentA, studentB],
        );
        if (!friendships.length) {
          await connection.rollback();
          return res.status(403).json({ error: 'Materials can only be shared with connections' });
        }
      }
      for (const groupId of input.groupIds) {
        const [memberships] = await connection.execute(
          'SELECT 1 FROM synq_group_memberships WHERE group_id=? AND student_id=? LIMIT 1',
          [groupId, req.student.id],
        );
        if (!memberships.length) {
          await connection.rollback();
          return res.status(403).json({ error: 'Join a study group before sharing materials with it' });
        }
      }

      await connection.execute(
        `INSERT INTO synq_material_policies (material_id, visibility, updated_by)
         VALUES (?, ?, ?)
         ON DUPLICATE KEY UPDATE visibility=VALUES(visibility), updated_by=VALUES(updated_by)`,
        [req.params.id, input.visibility, req.student.id],
      );
      await connection.execute(
        'DELETE FROM synq_material_student_shares WHERE material_id=?',
        [req.params.id],
      );
      await connection.execute(
        'DELETE FROM synq_group_materials WHERE material_id=?',
        [req.params.id],
      );
      for (const studentId of input.studentIds) {
        await connection.execute(
          `INSERT INTO synq_material_student_shares (material_id, student_id, shared_by)
           VALUES (?, ?, ?)`,
          [req.params.id, studentId, req.student.id],
        );
        await connection.execute(
          `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
           VALUES (?, ?, 'material_shared', 'Study material shared', ?)`,
          [crypto.randomUUID(), studentId, `${req.student.full_name} shared a study material with you.`],
        );
      }
      for (const groupId of input.groupIds) {
        await connection.execute(
          `INSERT INTO synq_group_materials (group_id, material_id, shared_by)
           VALUES (?, ?, ?)`,
          [groupId, req.params.id, req.student.id],
        );
        const [members] = await connection.execute(
          'SELECT student_id FROM synq_group_memberships WHERE group_id=? AND student_id<>?',
          [groupId, req.student.id],
        );
        for (const member of members) {
          await connection.execute(
            `INSERT INTO synq_notifications (id, recipient_id, type, title, body)
             VALUES (?, ?, 'material_shared', 'Study group material shared', ?)`,
            [crypto.randomUUID(), member.student_id, `${req.student.full_name} shared a material with your group.`],
          );
        }
      }
      await connection.commit();
      return res.json({
        id: req.params.id,
        visibility: input.visibility,
        studentShareCount: input.studentIds.length,
        groupShareCount: input.groupIds.length,
      });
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

router.get('/:id/download', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT m.title, m.file_path
       FROM synq_study_materials m
       LEFT JOIN synq_material_policies p ON p.material_id=m.id
       WHERE m.id=?
         AND (m.uploader_id=? OR COALESCE(p.visibility, 'public')='public'
           OR EXISTS (SELECT 1 FROM synq_material_student_shares ss
                      WHERE ss.material_id=m.id AND ss.student_id=?)
           OR EXISTS (SELECT 1 FROM synq_group_materials gm
                      JOIN synq_group_memberships gmem ON gmem.group_id=gm.group_id
                      WHERE gm.material_id=m.id AND gmem.student_id=?))`,
      [req.params.id, req.student.id, req.student.id, req.student.id],
    );
    if (!rows.length) return res.status(404).json({ error: 'Material not found' });
    const filename = rows[0].file_path;
    if (path.basename(filename) !== filename) {
      return res.status(500).json({ error: 'Stored material path is invalid' });
    }
    try {
      const fileBuffer = await materialStorage.get(filename);
      res.setHeader('Content-Type', 'application/octet-stream');
      res.setHeader('Content-Disposition', `attachment; filename="${path.basename(filename)}"`);
      return res.send(fileBuffer);
    } catch (error) {
      if (error.code === 'ENOENT' || error.name === 'NoSuchKey') {
        return res.status(404).json({ error: 'Material file not found' });
      }
      throw error;
    }
  } catch (error) {
    return next(error);
  }
});

router.post('/', upload.single('file'), async (req, res, next) => {
  let storedFilename = null;
  try {
    if (!req.file) return res.status(400).json({ error: 'A supported file is required' });
    const input = z.object({
      title: z.string().trim().min(2).max(180),
      description: z.string().trim().max(2000).optional(),
      subject: z.string().trim().min(2).max(120),
    }).parse(req.body);
    const id = crypto.randomUUID();
    const filename = `${crypto.randomUUID()}${path.extname(req.file.originalname).toLowerCase()}`;
    storedFilename = filename;
    await materialStorage.put(filename, req.file.buffer);
    await req.app.locals.pool.execute(
      `INSERT INTO synq_study_materials (id, uploader_id, title, description, subject, file_path, file_size)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [id, req.student.id, input.title, input.description || null, input.subject, filename, req.file.size],
    );
    res.status(201).json({
      id,
      title: input.title,
      description: input.description || null,
      subject: input.subject,
      fileName: filename,
      fileSize: req.file.size,
    });

  } catch (error) {
    if (storedFilename) {
      try {
        await materialStorage.delete(storedFilename);
      } catch (cleanupError) {
        console.error('Failed to remove an unrecorded study-material file:', cleanupError.code || cleanupError.name);
      }
    }
    next(error);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      'SELECT file_path FROM synq_study_materials WHERE id=? AND uploader_id=?',
      [req.params.id, req.student.id],
    );
    if (!rows.length) {
      return res.status(404).json({ error: 'Material not found or not owned by student' });
    }
    if (path.basename(rows[0].file_path) !== rows[0].file_path) {
      return res.status(500).json({ error: 'Stored material path is invalid' });
    }
    const [result] = await req.app.locals.pool.execute(
      'DELETE FROM synq_study_materials WHERE id=? AND uploader_id=?',
      [req.params.id, req.student.id],
    );
    if (!result.affectedRows) {
      return res.status(404).json({ error: 'Material not found or not owned by student' });
    }
    await materialStorage.delete(rows[0].file_path);
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
