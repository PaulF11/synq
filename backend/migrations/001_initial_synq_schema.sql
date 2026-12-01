USE `defaultdb`;

CREATE TABLE IF NOT EXISTS synq_students (
  id CHAR(36) PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(255) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('STUDENT') NOT NULL DEFAULT 'STUDENT',
  username VARCHAR(60) NULL,
  program VARCHAR(120) NULL,
  avatar_url VARCHAR(500) NULL,
  qr_identifier CHAR(32) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_synq_students_email (email),
  UNIQUE KEY uq_synq_students_username (username),
  UNIQUE KEY uq_synq_students_qr (qr_identifier)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_sessions (
  id CHAR(36) PRIMARY KEY,
  student_id CHAR(36) NOT NULL,
  token_hash CHAR(64) NOT NULL,
  expires_at DATETIME NOT NULL,
  revoked_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_synq_sessions_token (token_hash),
  CONSTRAINT fk_synq_sessions_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  INDEX idx_synq_sessions_active (student_id, revoked_at, expires_at)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_password_reset_tokens (
  id CHAR(36) PRIMARY KEY,
  student_id CHAR(36) NOT NULL,
  token_hash CHAR(64) NOT NULL,
  expires_at DATETIME NOT NULL,
  used_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_synq_password_reset_token (token_hash),
  CONSTRAINT fk_synq_password_reset_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_quizzes (
  id CHAR(36) PRIMARY KEY,
  owner_id CHAR(36) NOT NULL,
  title VARCHAR(180) NOT NULL,
  subject VARCHAR(120) NOT NULL,
  difficulty VARCHAR(40) NOT NULL,
  time_limit_minutes INT UNSIGNED NOT NULL,
  published BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_quizzes_owner FOREIGN KEY (owner_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  INDEX idx_synq_quizzes_published (published),
  CONSTRAINT chk_synq_quiz_time CHECK (time_limit_minutes > 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_quiz_questions (
  id CHAR(36) PRIMARY KEY,
  quiz_id CHAR(36) NOT NULL,
  position INT UNSIGNED NOT NULL,
  prompt TEXT NOT NULL,
  question_type VARCHAR(40) NOT NULL DEFAULT 'multiple_choice',
  explanation TEXT NULL,
  options JSON NOT NULL,
  correct_option INT UNSIGNED NULL,
  UNIQUE KEY uq_synq_quiz_position (quiz_id, position),
  CONSTRAINT fk_synq_questions_quiz FOREIGN KEY (quiz_id) REFERENCES synq_quizzes(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_quiz_attempts (
  id CHAR(36) PRIMARY KEY,
  quiz_id CHAR(36) NOT NULL,
  student_id CHAR(36) NOT NULL,
  score TINYINT UNSIGNED NOT NULL,
  completed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_attempt_quiz FOREIGN KEY (quiz_id) REFERENCES synq_quizzes(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_attempt_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  INDEX idx_synq_attempt_student (student_id),
  CONSTRAINT chk_synq_attempt_score CHECK (score <= 100)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_quiz_answers (
  id CHAR(36) PRIMARY KEY,
  attempt_id CHAR(36) NOT NULL,
  question_id CHAR(36) NOT NULL,
  selected_option INT UNSIGNED NOT NULL,
  is_correct BOOLEAN NOT NULL,
  UNIQUE KEY uq_synq_attempt_question (attempt_id, question_id),
  CONSTRAINT fk_synq_answer_attempt FOREIGN KEY (attempt_id) REFERENCES synq_quiz_attempts(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_answer_question FOREIGN KEY (question_id) REFERENCES synq_quiz_questions(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_discussions (
  id CHAR(36) PRIMARY KEY,
  author_id CHAR(36) NOT NULL,
  title VARCHAR(180) NOT NULL,
  subject VARCHAR(120) NOT NULL,
  body TEXT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_discussion_author FOREIGN KEY (author_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  INDEX idx_synq_discussions_subject (subject)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_answers (
  id CHAR(36) PRIMARY KEY,
  discussion_id CHAR(36) NOT NULL,
  author_id CHAR(36) NOT NULL,
  body TEXT NOT NULL,
  accepted BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_answer_discussion FOREIGN KEY (discussion_id) REFERENCES synq_discussions(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_answer_author FOREIGN KEY (author_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_votes (
  answer_id CHAR(36) NOT NULL,
  student_id CHAR(36) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (answer_id, student_id),
  CONSTRAINT fk_synq_vote_answer FOREIGN KEY (answer_id) REFERENCES synq_answers(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_vote_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_study_materials (
  id CHAR(36) PRIMARY KEY,
  uploader_id CHAR(36) NOT NULL,
  title VARCHAR(180) NOT NULL,
  description TEXT NULL,
  subject VARCHAR(120) NOT NULL,
  file_path VARCHAR(500) NOT NULL,
  file_size BIGINT UNSIGNED NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_material_uploader FOREIGN KEY (uploader_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  INDEX idx_synq_material_subject (subject)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_friend_requests (
  id CHAR(36) PRIMARY KEY,
  requester_id CHAR(36) NOT NULL,
  recipient_id CHAR(36) NOT NULL,
  status ENUM('pending','accepted','declined') NOT NULL DEFAULT 'pending',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_synq_friend_request_pair (requester_id, recipient_id),
  CONSTRAINT fk_synq_request_requester FOREIGN KEY (requester_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_request_recipient FOREIGN KEY (recipient_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT chk_synq_not_self_request CHECK (requester_id <> recipient_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_friendships (
  student_a CHAR(36) NOT NULL,
  student_b CHAR(36) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (student_a, student_b),
  CONSTRAINT fk_synq_friend_a FOREIGN KEY (student_a) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_friend_b FOREIGN KEY (student_b) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT chk_synq_ordered_friendship CHECK (student_a < student_b)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_notifications (
  id CHAR(36) PRIMARY KEY,
  recipient_id CHAR(36) NOT NULL,
  type VARCHAR(60) NOT NULL,
  title VARCHAR(180) NOT NULL,
  body TEXT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_notification_recipient FOREIGN KEY (recipient_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  INDEX idx_synq_notifications_recipient (recipient_id, is_read)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_leaderboard (
  student_id CHAR(36) PRIMARY KEY,
  points INT UNSIGNED NOT NULL DEFAULT 0,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_synq_leaderboard_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;
