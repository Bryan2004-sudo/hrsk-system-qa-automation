-- QA security schema; no original or real records.
ALTER TABLE students MODIFY password VARCHAR(255) NULL;
ALTER TABLE users ADD COLUMN google_sub VARCHAR(255) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE;
CREATE TABLE auth_sessions (token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,user_id INT NOT NULL,expires_at DATETIME NOT NULL,INDEX(expires_at),FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE auth_attempts (bucket_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,time_bucket BIGINT NOT NULL,attempts INT NOT NULL,PRIMARY KEY(bucket_key,time_bucket)) ENGINE=InnoDB;
CREATE TABLE google_challenges (nonce_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,expires_at DATETIME NOT NULL,INDEX(expires_at)) ENGINE=InnoDB;
