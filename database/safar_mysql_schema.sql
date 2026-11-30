-- SAFAR MySQL 8 schema & demo seed (used by the Python Flask backend in backend/app.py).
-- Fictional demo data only. No real passwords or phone numbers.
CREATE DATABASE IF NOT EXISTS safar CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE safar;

CREATE TABLE IF NOT EXISTS users (
  id VARCHAR(64) PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  email VARCHAR(150) NOT NULL UNIQUE,
  role ENUM('reporter','owner','driver','admin') NOT NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  password_hash VARCHAR(150) NOT NULL DEFAULT 'demo123',
  verification_status ENUM('pending','verified','rejected') NOT NULL DEFAULT 'verified',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS vehicles (
  id VARCHAR(64) PRIMARY KEY,
  owner_id VARCHAR(64) NOT NULL,
  reg_norm VARCHAR(20) NOT NULL UNIQUE,
  make VARCHAR(80) DEFAULT '',
  colour VARCHAR(40) DEFAULT '',
  nickname VARCHAR(80) DEFAULT '',
  pass_code VARCHAR(40) NOT NULL DEFAULT '',
  pass_active TINYINT(1) NOT NULL DEFAULT 1,
  verification_status ENUM('pending','verified','rejected') NOT NULL DEFAULT 'verified',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS vehicle_documents (
  id VARCHAR(64) PRIMARY KEY,
  owner_id VARCHAR(64) NOT NULL,
  vehicle_id VARCHAR(64) NULL,
  doc_type VARCHAR(60) NOT NULL,
  file_name VARCHAR(180) NOT NULL,
  doc_number VARCHAR(80) DEFAULT '',
  expiry VARCHAR(40) DEFAULT '',
  uploaded_at VARCHAR(40) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS verification_requests (
  id VARCHAR(64) PRIMARY KEY,
  kind VARCHAR(24) NOT NULL,
  user_id VARCHAR(64) NOT NULL,
  vehicle_id VARCHAR(64) NULL,
  title VARCHAR(180) NOT NULL,
  submitted_at VARCHAR(40) NOT NULL,
  status ENUM('pending','verified','rejected') NOT NULL DEFAULT 'pending',
  admin_note VARCHAR(250) DEFAULT ''
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS authorized_drivers (
  id VARCHAR(64) PRIMARY KEY,
  vehicle_id VARCHAR(64) NOT NULL,
  user_id VARCHAR(64) NOT NULL,
  can_view TINYINT(1) NOT NULL DEFAULT 1,
  can_acknowledge TINYINT(1) NOT NULL DEFAULT 0,
  can_resolve TINYINT(1) NOT NULL DEFAULT 0,
  status ENUM('active','revoked') NOT NULL DEFAULT 'active',
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  INDEX (vehicle_id, status)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS reports (
  id VARCHAR(64) PRIMARY KEY,
  ref VARCHAR(32) NOT NULL UNIQUE,
  vehicle_id VARCHAR(64) NOT NULL,
  reporter_id VARCHAR(64) NULL,
  issue VARCHAR(80) NOT NULL,
  description VARCHAR(250) DEFAULT '',
  status ENUM('fresh','acknowledged','actionTaken','resolved','rejected','new','action_taken') NOT NULL DEFAULT 'fresh',
  is_flagged TINYINT(1) NOT NULL DEFAULT 0,
  flag_reason VARCHAR(200) DEFAULT '',
  created_at VARCHAR(40) NOT NULL,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS chat_threads (
  id VARCHAR(64) PRIMARY KEY,
  vehicle_id VARCHAR(64) NOT NULL,
  reporter_id VARCHAR(64) NOT NULL,
  reporter_alias VARCHAR(80) NOT NULL,
  owner_alias VARCHAR(80) NOT NULL,
  report_id VARCHAR(64) NULL,
  updated_at VARCHAR(40) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS chat_messages (
  id VARCHAR(64) PRIMARY KEY,
  thread_id VARCHAR(64) NOT NULL,
  sender_alias VARCHAR(80) NOT NULL,
  text VARCHAR(500) NOT NULL,
  from_reporter TINYINT(1) NOT NULL DEFAULT 1,
  is_system TINYINT(1) NOT NULL DEFAULT 0,
  sent_at VARCHAR(40) NOT NULL,
  INDEX (thread_id, sent_at)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS active_calls (
  id VARCHAR(64) PRIMARY KEY,
  vehicle_id VARCHAR(64) NOT NULL,
  caller_id VARCHAR(64) NOT NULL,
  caller_label VARCHAR(80) NOT NULL,
  callee_id VARCHAR(64) NOT NULL,
  callee_label VARCHAR(80) NOT NULL,
  status VARCHAR(24) NOT NULL,
  started_at VARCHAR(40) NOT NULL,
  connected_at VARCHAR(40) NULL,
  ended_at VARCHAR(40) NULL,
  offer_sdp MEDIUMTEXT,
  answer_sdp MEDIUMTEXT,
  caller_ice_json MEDIUMTEXT,
  callee_ice_json MEDIUMTEXT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS call_logs (
  id VARCHAR(64) PRIMARY KEY,
  vehicle_id VARCHAR(64) NOT NULL,
  caller_alias VARCHAR(80) NOT NULL,
  callee_alias VARCHAR(80) NOT NULL,
  duration_sec INT NOT NULL DEFAULT 0,
  called_at VARCHAR(40) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS notifications (
  id VARCHAR(64) PRIMARY KEY,
  user_id VARCHAR(64) NOT NULL,
  report_id VARCHAR(64) NOT NULL,
  title VARCHAR(200) NOT NULL,
  is_read TINYINT(1) NOT NULL DEFAULT 0,
  created_at VARCHAR(40) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS audit_logs (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  actor_id VARCHAR(64),
  action VARCHAR(40) NOT NULL,
  detail VARCHAR(250),
  created_at VARCHAR(40) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS app_meta (
  meta_key VARCHAR(40) PRIMARY KEY,
  meta_val VARCHAR(100) NOT NULL
) ENGINE=InnoDB;
