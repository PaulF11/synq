const express = require('express');
const multer = require('multer');
const fs = require('node:fs/promises');
const path = require('path');
const crypto = require('crypto');
const fsSync = require('node:fs');
const { z } = require('zod');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

const uploadsDirectory = path.resolve(__dirname, '../../uploads');
fsSync.mkdirSync(uploadsDirectory, { recursive: true });
const supportedMimeTypes = new Map([
  ['.pdf', 'application/pdf'],
  ['.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'],
  ['.pptx', 'application/vnd.openxmlformats-officedocument.presentationml.presentation'],
  ['.png', 'image/png'],
  ['.jpg', 'image/jpeg'],
  ['.jpeg', 'image/jpeg'],
]);
const storage = multer.diskStorage({
  destination: uploadsDirectory,
  filename: (_req, file, callback) => {
    callback(null, `${crypto.randomUUID()}${path.extname(file.originalname).toLowerCase()}`);
  },
});

const upload = multer({
  storage,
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
      `SELECT m.id, m.uploader_id, m.title, m.description, m.subject, m.file_size, m.created_at,
              s.full_name AS uploader_name
       FROM synq_study_materials m
       JOIN synq_students s ON s.id=m.uploader_id
       WHERE (?='' OR m.subject=?)
       ORDER BY m.created_at DESC`,
      [subject, subject],
    );
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.get('/:id/download', async (req, res, next) => {
  try {
    const [rows] = await req.app.locals.pool.execute(
      'SELECT title, file_path FROM synq_study_materials WHERE id=?',
      [req.params.id],
    );
    if (!rows.length) return res.status(404).json({ error: 'Material not found' });
    const filename = rows[0].file_path;
    if (path.basename(filename) !== filename) {
      return res.status(500).json({ error: 'Stored material path is invalid' });
    }
    return res.download(path.join(uploadsDirectory, filename), rows[0].title, (error) => {
      if (!error) return;
      if (res.headersSent) return next(error);
      if (error.code === 'ENOENT') return res.status(404).json({ error: 'Material file not found' });
      return next(error);
    });
  } catch (error) {
    return next(error);
  }
});

router.post('/', upload.single('file'), async (req, res, next) => {
  try {
    if (!req.file) return res.status(400).json({ error: 'A supported file is required' });
    const input = z.object({
      title: z.string().trim().min(2).max(180),
      description: z.string().trim().max(2000).optional(),
      subject: z.string().trim().min(2).max(120),
    }).parse(req.body);
    const id = crypto.randomUUID();
    await req.app.locals.pool.execute(
      `INSERT INTO synq_study_materials (id, uploader_id, title, description, subject, file_path, file_size)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [id, req.student.id, input.title, input.description || null, input.subject, req.file.filename, req.file.size],
    );
    res.status(201).json({
      id,
      title: input.title,
      description: input.description || null,
      subject: input.subject,
      fileName: req.file.filename,
      fileSize: req.file.size,
    });

  } catch (error) {
    if (req.file) {
      try {
        await fs.unlink(path.join(uploadsDirectory, req.file.filename));
      } catch (cleanupError) {
        if (cleanupError.code !== 'ENOENT') {
          console.error('Failed to remove an unrecorded study-material file.');
        }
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
    try {
      await fs.unlink(path.join(uploadsDirectory, rows[0].file_path));
    } catch (error) {
      if (error.code !== 'ENOENT') return next(error);
    }
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
