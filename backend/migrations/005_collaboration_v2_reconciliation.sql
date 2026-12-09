USE `defaultdb`;

CREATE TABLE IF NOT EXISTS synq_student_profiles (
  student_id CHAR(36) NOT NULL PRIMARY KEY,
  university VARCHAR(180) NULL,
  year_level VARCHAR(60) NULL,
  subjects JSON NULL,
  skills JSON NULL,
  interests JSON NULL,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_synq_profile_university_year (university, year_level),
  CONSTRAINT fk_synq_student_profile_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_conversations (
  id CHAR(36) NOT NULL PRIMARY KEY,
  student_a CHAR(36) NOT NULL,
  student_b CHAR(36) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_synq_conversation_pair (student_a, student_b),
  INDEX fk_synq_conversation_student_b (student_b),
  CONSTRAINT fk_synq_conversation_student_a FOREIGN KEY (student_a) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_conversation_student_b FOREIGN KEY (student_b) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT chk_synq_conversation_order CHECK (student_a < student_b)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_messages (
  id CHAR(36) NOT NULL PRIMARY KEY,
  conversation_id CHAR(36) NOT NULL,
  sender_id CHAR(36) NOT NULL,
  body VARCHAR(5000) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_synq_messages_conversation_created (conversation_id, created_at, id),
  INDEX fk_synq_message_sender (sender_id),
  CONSTRAINT fk_synq_message_conversation FOREIGN KEY (conversation_id) REFERENCES synq_conversations(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_message_sender FOREIGN KEY (sender_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_study_groups (
  id CHAR(36) NOT NULL PRIMARY KEY,
  owner_id CHAR(36) NOT NULL,
  name VARCHAR(120) NOT NULL,
  subject VARCHAR(120) NOT NULL,
  description VARCHAR(1000) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_synq_groups_subject_created (subject, created_at),
  INDEX fk_synq_group_owner (owner_id),
  CONSTRAINT fk_synq_group_owner FOREIGN KEY (owner_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_group_memberships (
  group_id CHAR(36) NOT NULL,
  student_id CHAR(36) NOT NULL,
  member_role ENUM('owner','member') NOT NULL DEFAULT 'member',
  joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (group_id, student_id),
  INDEX idx_synq_group_members_student (student_id, joined_at),
  CONSTRAINT fk_synq_group_membership_group FOREIGN KEY (group_id) REFERENCES synq_study_groups(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_group_membership_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_quiz_challenges (
  id CHAR(36) NOT NULL PRIMARY KEY,
  quiz_id CHAR(36) NOT NULL,
  inviter_id CHAR(36) NOT NULL,
  invitee_id CHAR(36) NOT NULL,
  status ENUM('pending','accepted','declined','completed') NOT NULL DEFAULT 'pending',
  inviter_attempt_id CHAR(36) NULL,
  invitee_attempt_id CHAR(36) NULL,
  inviter_elapsed_ms INT UNSIGNED NULL,
  invitee_elapsed_ms INT UNSIGNED NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  accepted_at TIMESTAMP NULL DEFAULT NULL,
  completed_at TIMESTAMP NULL DEFAULT NULL,
  UNIQUE KEY uq_synq_challenge_inviter_attempt (inviter_attempt_id),
  UNIQUE KEY uq_synq_challenge_invitee_attempt (invitee_attempt_id),
  INDEX idx_synq_challenges_inviter (inviter_id, status, created_at),
  INDEX idx_synq_challenges_invitee (invitee_id, status, created_at),
  INDEX fk_synq_challenge_quiz (quiz_id),
  CONSTRAINT fk_synq_challenge_invitee FOREIGN KEY (invitee_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_challenge_invitee_attempt FOREIGN KEY (invitee_attempt_id) REFERENCES synq_quiz_attempts(id) ON DELETE SET NULL,
  CONSTRAINT fk_synq_challenge_inviter FOREIGN KEY (inviter_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_challenge_inviter_attempt FOREIGN KEY (inviter_attempt_id) REFERENCES synq_quiz_attempts(id) ON DELETE SET NULL,
  CONSTRAINT fk_synq_challenge_quiz FOREIGN KEY (quiz_id) REFERENCES synq_quizzes(id) ON DELETE CASCADE,
  CONSTRAINT chk_synq_challenge_not_self CHECK (inviter_id <> invitee_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_material_policies (
  material_id CHAR(36) NOT NULL PRIMARY KEY,
  visibility ENUM('public','groups') NOT NULL DEFAULT 'public',
  updated_by CHAR(36) NOT NULL,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX fk_synq_material_policy_updater (updated_by),
  CONSTRAINT fk_synq_material_policy_material FOREIGN KEY (material_id) REFERENCES synq_study_materials(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_material_policy_updater FOREIGN KEY (updated_by) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_group_materials (
  group_id CHAR(36) NOT NULL,
  material_id CHAR(36) NOT NULL,
  shared_by CHAR(36) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (group_id, material_id),
  INDEX idx_synq_group_materials_material (material_id),
  INDEX fk_synq_group_material_sharer (shared_by),
  CONSTRAINT fk_synq_group_material_group FOREIGN KEY (group_id) REFERENCES synq_study_groups(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_group_material_material FOREIGN KEY (material_id) REFERENCES synq_study_materials(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_group_material_sharer FOREIGN KEY (shared_by) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_group_messages (
  id CHAR(36) NOT NULL PRIMARY KEY,
  group_id CHAR(36) NOT NULL,
  sender_id CHAR(36) NOT NULL,
  body VARCHAR(2000) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_synq_group_messages_created (group_id, created_at, id),
  CONSTRAINT fk_synq_group_message_group FOREIGN KEY (group_id) REFERENCES synq_study_groups(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_group_message_sender FOREIGN KEY (sender_id) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_material_student_shares (
  material_id CHAR(36) NOT NULL,
  student_id CHAR(36) NOT NULL,
  shared_by CHAR(36) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (material_id, student_id),
  INDEX idx_synq_material_student_shares_student (student_id, created_at),
  CONSTRAINT fk_synq_material_student_share_material FOREIGN KEY (material_id) REFERENCES synq_study_materials(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_material_student_share_student FOREIGN KEY (student_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_material_student_share_sharer FOREIGN KEY (shared_by) REFERENCES synq_students(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS synq_group_invitations (
  id CHAR(36) NOT NULL PRIMARY KEY,
  group_id CHAR(36) NOT NULL,
  inviter_id CHAR(36) NOT NULL,
  invitee_id CHAR(36) NOT NULL,
  status ENUM('pending','accepted','declined') NOT NULL DEFAULT 'pending',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  responded_at TIMESTAMP NULL DEFAULT NULL,
  UNIQUE KEY uq_synq_group_invitation_pair (group_id, invitee_id),
  INDEX idx_synq_group_invitations_invitee (invitee_id, status, created_at),
  CONSTRAINT fk_synq_group_invitation_group FOREIGN KEY (group_id) REFERENCES synq_study_groups(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_group_invitation_inviter FOREIGN KEY (inviter_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT fk_synq_group_invitation_invitee FOREIGN KEY (invitee_id) REFERENCES synq_students(id) ON DELETE CASCADE,
  CONSTRAINT chk_synq_group_invitation_not_self CHECK (inviter_id <> invitee_id)
) ENGINE=InnoDB;
