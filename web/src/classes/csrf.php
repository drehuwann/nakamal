<?php
// web/src/classes/csrf.php
declare(strict_types=1);

// Per-session CSRF token. Compared with hash_equals to avoid timing leaks.
final class Csrf {
    private const SESSION_KEY = 'csrf_token';

    public static function token(): string {
        if (empty($_SESSION[self::SESSION_KEY])) {
            $_SESSION[self::SESSION_KEY] = bin2hex(random_bytes(32));
        }
        return $_SESSION[self::SESSION_KEY];
    }

    public static function isValid(mixed $submitted): bool {
        $expected = $_SESSION[self::SESSION_KEY] ?? '';
        return $expected !== '' && is_string($submitted) && hash_equals($expected, $submitted);
    }

    // Discard the token after a successful sign-in so it cannot be replayed.
    public static function rotate(): void {
        unset($_SESSION[self::SESSION_KEY]);
    }
}
