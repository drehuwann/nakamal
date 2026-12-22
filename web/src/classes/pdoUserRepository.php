<?php
// web/src/classes/pdoUserRepository.php
declare(strict_types=1);

require_once __DIR__ . '/userRepository.php';

// PDO-backed accounts. The users table is provisional until db/schema.sql is finalized.
final class PdoUserRepository implements UserRepository {
    // SQLSTATE class for integrity constraint violations, including duplicate keys.
    private const INTEGRITY_VIOLATION = '23000';

    public function __construct(private PDO $pdo) {
    }

    public function findByEmail(string $email): ?array {
        $stmt = $this->pdo->prepare('SELECT id, password_hash FROM users WHERE email = :email LIMIT 1');
        $stmt->execute(['email' => $email]);
        $row = $stmt->fetch(PDO::FETCH_ASSOC);

        return $row === false
            ? null
            : ['id' => (int) $row['id'], 'password_hash' => $row['password_hash']];
    }

    public function create(string $email, string $passwordHash): ?int {
        try {
            // The UNIQUE constraint on email is the source of truth, including under concurrent sign-ups.
            $stmt = $this->pdo->prepare('INSERT INTO users (email, password_hash) VALUES (:email, :hash)');
            $stmt->execute(['email' => $email, 'hash' => $passwordHash]);
        } catch (PDOException $e) {
            if ($e->getCode() === self::INTEGRITY_VIOLATION) {
                return null;
            }
            throw $e;
        }

        return (int) $this->pdo->lastInsertId();
    }
}
