CREATE TABLE users (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  login           VARCHAR(50)  NOT NULL UNIQUE,
  password_hash   VARCHAR(255) NOT NULL,
  email           VARCHAR(255) NOT NULL UNIQUE,
  operator_status ENUM('none','pending','approved') NOT NULL DEFAULT 'none',
  is_admin        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE nakamals (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(150) NOT NULL,
  address       VARCHAR(255) NOT NULL,
  latitude      DECIMAL(9,6) NOT NULL,
  longitude     DECIMAL(9,6) NOT NULL,
  opening_hours VARCHAR(255),
  website       VARCHAR(255),
  manager_id    INT UNSIGNED NOT NULL,   -- private: never selected in public pages
  created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (manager_id) REFERENCES users(id) ON DELETE RESTRICT
);

CREATE TABLE ratings (
  user_id     INT UNSIGNED NOT NULL,
  nakamal_id  INT UNSIGNED NOT NULL,
  score       TINYINT NOT NULL CHECK (score BETWEEN 1 AND 5),
  PRIMARY KEY (user_id, nakamal_id),
  FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE,
  FOREIGN KEY (nakamal_id) REFERENCES nakamals(id) ON DELETE CASCADE
);

CREATE TABLE comments (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nakamal_id  INT UNSIGNED NOT NULL,
  user_id     INT UNSIGNED NOT NULL,
  body        TEXT NOT NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (nakamal_id) REFERENCES nakamals(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE
);

CREATE TABLE votes (
  user_id    INT UNSIGNED NOT NULL,
  comment_id INT UNSIGNED NOT NULL,
  value      TINYINT NOT NULL CHECK (value IN (-1, 1)),
  PRIMARY KEY (user_id, comment_id),
  FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE,
  FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE CASCADE
);

-- Score of a comment: number of '+' votes minus number of '-' votes
CREATE VIEW comment_scores AS
SELECT c.id, c.nakamal_id, c.user_id, c.body, c.created_at,
       COALESCE(SUM(v.value), 0) AS score
FROM comments c
LEFT JOIN votes v ON v.comment_id = c.id
GROUP BY c.id, c.nakamal_id, c.user_id, c.body, c.created_at;

-- Operators (managers of at least one nakamal) cannot comment or vote
DELIMITER //
CREATE TRIGGER trg_operator_no_comment BEFORE INSERT ON comments FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM nakamals WHERE manager_id = NEW.user_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operators cannot comment';
  END IF;
END//
CREATE TRIGGER trg_operator_no_vote BEFORE INSERT ON votes FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM nakamals WHERE manager_id = NEW.user_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operators cannot vote';
  END IF;
END//
DELIMITER ;
