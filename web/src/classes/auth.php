<?php
// web/src/classes/auth.php
declare(strict_types=1);

// Credential validation and password hashing for the login form.
final class Auth {
    private const MIN_PASSWORD_CHARS = 12;
    // Upper bound on input size, to limit hashing cost. Not a policy limit.
    private const MAX_PASSWORD_BYTES = 1024;

    // Argon2id when the PHP build provides it, PHP's default algorithm otherwise.
    private static function algorithm(): string {
        return defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_DEFAULT;
    }

    public static function normalizeEmail(string $raw): string {
        return mb_strtolower(trim($raw));
    }

    /** @return string[] French error messages, empty when the input is valid. */
    public static function validate(string $email, string $password, bool $isSignup): array {
        $errors = [];

        if (strlen($email) > 254 || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
            $errors[] = 'Adresse e-mail invalide.';
        }

        if (strlen($password) > self::MAX_PASSWORD_BYTES) {
            $errors[] = 'Mot de passe trop long.';
        }

        if ($isSignup) {
            if (mb_strlen($password) < self::MIN_PASSWORD_CHARS) {
                $errors[] = 'Le mot de passe doit contenir au moins 12 caractères.';
            }
        } elseif ($password === '') {
            $errors[] = 'Mot de passe requis.';
        }

        return $errors;
    }

    public static function hash(string $password): string {
        return password_hash($password, self::algorithm());
    }

    // Always runs one password_verify, so response time does not reveal whether an e-mail is registered.
    public static function verify(string $password, ?string $storedHash): bool {
        static $dummyHash = null;

        if ($storedHash === null) {
            $dummyHash ??= password_hash(bin2hex(random_bytes(16)), self::algorithm());
            password_verify($password, $dummyHash);
            return false;
        }

        return password_verify($password, $storedHash);
    }
}
