<?php
// web/src/classes/userRepository.php
declare(strict_types=1);

// Storage contract for accounts. Keeps login.php independent of the database layer.
interface UserRepository {
    /** @return array{id: int, password_hash: string}|null */
    public function findByEmail(string $email): ?array;

    /** @return int|null the new user id, or null if the e-mail is already taken */
    public function create(string $email, string $passwordHash): ?int;
}
