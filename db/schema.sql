-- ============================================================
-- Nakamals.nc
-- Database schema
-- MariaDB / MySQL
-- ============================================================

-- ============================================================
-- USERS
-- ============================================================

CREATE TABLE users (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    login           VARCHAR(50) NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    email           VARCHAR(255) NOT NULL UNIQUE,

    operator_status ENUM('none', 'pending', 'approved')
                    NOT NULL DEFAULT 'none',

    is_admin        BOOLEAN NOT NULL DEFAULT FALSE,

    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- NAKAMALS
-- One primary owner per establishment.
-- ============================================================

CREATE TABLE nakamals (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name                VARCHAR(150) NOT NULL,
    address             VARCHAR(255) NOT NULL,
    latitude            DECIMAL(9,6) NOT NULL,
    longitude           DECIMAL(9,6) NOT NULL,
    opening_hours       VARCHAR(255),
    website             VARCHAR(255),

    owner_user_id       INT UNSIGNED NOT NULL,

    operational_status  ENUM(
                            'active',
                            'unconfirmed',
                            'closed'
                        ) NOT NULL DEFAULT 'unconfirmed',

    last_confirmed_at   DATETIME NULL,

    created_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                        ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_nakamals_owner
        FOREIGN KEY (owner_user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    INDEX idx_nakamals_owner (owner_user_id),
    INDEX idx_nakamals_status (operational_status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- NAKAMAL MANAGERS
-- Additional users authorized to manage an establishment.
-- The primary owner is stored in nakamals.owner_user_id.
-- ============================================================

CREATE TABLE nakamal_managers (
    nakamal_id  INT UNSIGNED NOT NULL,
    user_id     INT UNSIGNED NOT NULL,

    role        ENUM('manager', 'editor')
                NOT NULL DEFAULT 'manager',

    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (nakamal_id, user_id),

    CONSTRAINT fk_nm_nakamal
        FOREIGN KEY (nakamal_id)
        REFERENCES nakamals(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_nm_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    INDEX idx_nm_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- RATINGS
-- ============================================================

CREATE TABLE ratings (
    user_id     INT UNSIGNED NOT NULL,
    nakamal_id  INT UNSIGNED NOT NULL,
    score       TINYINT NOT NULL CHECK (score BETWEEN 1 AND 5),

    PRIMARY KEY (user_id, nakamal_id),

    FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    FOREIGN KEY (nakamal_id)
        REFERENCES nakamals(id)
        ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- COMMENTS
-- ============================================================

CREATE TABLE comments (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nakamal_id  INT UNSIGNED NOT NULL,
    user_id     INT UNSIGNED NOT NULL,
    body        TEXT NOT NULL,

    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (nakamal_id)
        REFERENCES nakamals(id)
        ON DELETE CASCADE,

    FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    INDEX idx_comments_nakamal (nakamal_id),
    INDEX idx_comments_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- VOTES
-- ============================================================

CREATE TABLE votes (
    user_id     INT UNSIGNED NOT NULL,
    comment_id  INT UNSIGNED NOT NULL,
    value       TINYINT NOT NULL CHECK (value IN (-1, 1)),

    PRIMARY KEY (user_id, comment_id),

    FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    FOREIGN KEY (comment_id)
        REFERENCES comments(id)
        ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- COMMENT SCORES
-- ============================================================

CREATE VIEW comment_scores AS
SELECT
    c.id,
    c.nakamal_id,
    c.user_id,
    c.body,
    c.created_at,
    COALESCE(SUM(v.value), 0) AS score
FROM comments c
LEFT JOIN votes v ON v.comment_id = c.id
GROUP BY
    c.id,
    c.nakamal_id,
    c.user_id,
    c.body,
    c.created_at;


-- ============================================================
-- NEWSLETTERS
-- One newsletter is associated with one establishment.
-- The author must be its owner or an authorized manager.
-- ============================================================

CREATE TABLE newsletters (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nakamal_id      INT UNSIGNED NOT NULL,
    author_user_id  INT UNSIGNED NOT NULL,

    title           VARCHAR(200) NOT NULL,
    body            TEXT NOT NULL,

    status          ENUM('draft', 'submitted', 'published')
                    NOT NULL DEFAULT 'draft',

    published_at    DATETIME NULL,

    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                    ON UPDATE CURRENT_TIMESTAMP,

    FOREIGN KEY (nakamal_id)
        REFERENCES nakamals(id)
        ON DELETE CASCADE,

    FOREIGN KEY (author_user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    INDEX idx_newsletters_nakamal (nakamal_id),
    INDEX idx_newsletters_status (status),
    INDEX idx_newsletters_published (published_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- NAKAMAL CONFIRMATIONS
-- History of periodic opening confirmations.
-- ============================================================

CREATE TABLE nakamal_confirmations (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nakamal_id      INT UNSIGNED NOT NULL,
    confirmed_by    INT UNSIGNED NOT NULL,

    confirmed_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (nakamal_id)
        REFERENCES nakamals(id)
        ON DELETE CASCADE,

    FOREIGN KEY (confirmed_by)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    INDEX idx_confirmations_nakamal (nakamal_id),
    INDEX idx_confirmations_date (confirmed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- CONTRIBUTIONS
-- Financial participation in the operation of the guide.
-- Contributions are associated with an establishment.
-- ============================================================

CREATE TABLE contributions (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nakamal_id      INT UNSIGNED NOT NULL,

    amount          DECIMAL(10,2) NOT NULL,
    currency        CHAR(3) NOT NULL DEFAULT 'XPF',

    period_start    DATE NOT NULL,
    period_end      DATE NOT NULL,

    status          ENUM('pending', 'paid', 'waived')
                    NOT NULL DEFAULT 'pending',

    paid_at         DATETIME NULL,
    notes           VARCHAR(500) NULL,

    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (nakamal_id)
        REFERENCES nakamals(id)
        ON DELETE RESTRICT,

    INDEX idx_contributions_nakamal (nakamal_id),
    INDEX idx_contributions_status (status),

    CHECK (amount >= 0),
    CHECK (period_end >= period_start)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================
-- BUSINESS RULES AND DATABASE SECURITY
-- ============================================================

DELIMITER //

-- ------------------------------------------------------------
-- USERS
-- An operator cannot lose approved status while managing
-- or owning an establishment.
-- ------------------------------------------------------------

CREATE TRIGGER trg_user_operator_status
BEFORE UPDATE ON users
FOR EACH ROW
BEGIN
    IF NEW.operator_status <> 'approved'
       AND OLD.operator_status = 'approved'
       AND (
           EXISTS (
               SELECT 1
               FROM nakamals
               WHERE owner_user_id = OLD.id
           )
           OR EXISTS (
               SELECT 1
               FROM nakamal_managers
               WHERE user_id = OLD.id
           )
       )
    THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Cannot revoke operator status while managing a nakamal';
    END IF;
END//


-- ------------------------------------------------------------
-- NAKAMALS
-- The primary owner must always be approved.
-- ------------------------------------------------------------

CREATE TRIGGER trg_nakamal_owner_insert
BEFORE INSERT ON nakamals
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM users
        WHERE id = NEW.owner_user_id
          AND operator_status = 'approved'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Owner must be an approved operator';
    END IF;
END//

CREATE TRIGGER trg_nakamal_owner_update
BEFORE UPDATE ON nakamals
FOR EACH ROW
BEGIN
    IF NEW.owner_user_id <> OLD.owner_user_id THEN

        IF NOT EXISTS (
            SELECT 1
            FROM users
            WHERE id = NEW.owner_user_id
              AND operator_status = 'approved'
        )
        THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'New owner must be an approved operator';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM nakamal_managers
            WHERE nakamal_id = NEW.id
              AND user_id = NEW.owner_user_id
        )
        THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'New owner cannot already be a manager';
        END IF;

    END IF;
END//

-- ------------------------------------------------------------
-- NAKAMAL MANAGERS
-- All associated users must be approved operators.
-- The primary owner cannot also be a manager.
-- ------------------------------------------------------------

CREATE TRIGGER trg_manager_insert
BEFORE INSERT ON nakamal_managers
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM users
        WHERE id = NEW.user_id
          AND operator_status = 'approved'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Manager must be approved';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM nakamals
        WHERE id = NEW.nakamal_id
          AND owner_user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Owner cannot also be a manager';
    END IF;
END//


CREATE TRIGGER trg_manager_update
BEFORE UPDATE ON nakamal_managers
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM users
        WHERE id = NEW.user_id
          AND operator_status = 'approved'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Manager must be approved';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM nakamals
        WHERE id = NEW.nakamal_id
          AND owner_user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Owner cannot also be a manager';
    END IF;
END//


-- ------------------------------------------------------------
-- RATINGS
-- Operators cannot rate establishments.
-- ------------------------------------------------------------

CREATE TRIGGER trg_rating_insert
BEFORE INSERT ON ratings
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM nakamals n
        LEFT JOIN nakamal_managers nm
            ON nm.nakamal_id = n.id
        WHERE n.owner_user_id = NEW.user_id
           OR nm.user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operators cannot rate establishments';
    END IF;
END//


CREATE TRIGGER trg_rating_update
BEFORE UPDATE ON ratings
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM nakamals n
        LEFT JOIN nakamal_managers nm
            ON nm.nakamal_id = n.id
        WHERE n.owner_user_id = NEW.user_id
           OR nm.user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operators cannot rate establishments';
    END IF;
END//


-- ------------------------------------------------------------
-- COMMENTS
-- Operators cannot comment.
-- ------------------------------------------------------------

CREATE TRIGGER trg_comment_insert
BEFORE INSERT ON comments
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM nakamals n
        LEFT JOIN nakamal_managers nm
            ON nm.nakamal_id = n.id
        WHERE n.owner_user_id = NEW.user_id
           OR nm.user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operators cannot comment';
    END IF;
END//


CREATE TRIGGER trg_comment_update
BEFORE UPDATE ON comments
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM nakamals n
        LEFT JOIN nakamal_managers nm
            ON nm.nakamal_id = n.id
        WHERE n.owner_user_id = NEW.user_id
           OR nm.user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operators cannot comment';
    END IF;
END//


-- ------------------------------------------------------------
-- VOTES
-- Operators cannot vote.
-- ------------------------------------------------------------

CREATE TRIGGER trg_vote_insert
BEFORE INSERT ON votes
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM nakamals n
        LEFT JOIN nakamal_managers nm
            ON nm.nakamal_id = n.id
        WHERE n.owner_user_id = NEW.user_id
           OR nm.user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operators cannot vote';
    END IF;
END//


CREATE TRIGGER trg_vote_update
BEFORE UPDATE ON votes
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM nakamals n
        LEFT JOIN nakamal_managers nm
            ON nm.nakamal_id = n.id
        WHERE n.owner_user_id = NEW.user_id
           OR nm.user_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operators cannot vote';
    END IF;
END//


-- ------------------------------------------------------------
-- NEWSLETTERS
-- The author must be approved and authorized.
-- ------------------------------------------------------------

CREATE TRIGGER trg_newsletter_insert
BEFORE INSERT ON newsletters
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM users u
        JOIN nakamals n
          ON n.id = NEW.nakamal_id
        LEFT JOIN nakamal_managers nm
          ON nm.nakamal_id = n.id
         AND nm.user_id = u.id
        WHERE u.id = NEW.author_user_id
          AND u.operator_status = 'approved'
          AND (
              n.owner_user_id = u.id
              OR nm.user_id IS NOT NULL
          )
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Newsletter author is not authorized';
    END IF;
END//


CREATE TRIGGER trg_newsletter_update
BEFORE UPDATE ON newsletters
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM users u
        JOIN nakamals n
          ON n.id = NEW.nakamal_id
        LEFT JOIN nakamal_managers nm
          ON nm.nakamal_id = n.id
         AND nm.user_id = u.id
        WHERE u.id = NEW.author_user_id
          AND u.operator_status = 'approved'
          AND (
              n.owner_user_id = u.id
              OR nm.user_id IS NOT NULL
          )
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Newsletter author is not authorized';
    END IF;
END//


DELIMITER ;
