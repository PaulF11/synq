ALTER TABLE synq_quiz_attempts
  ADD COLUMN attempt_key CHAR(36) NULL AFTER student_id,
  ADD UNIQUE KEY uq_synq_attempt_key (student_id, attempt_key);
