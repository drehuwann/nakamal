<?php
// index.php: minimal entry point for the nakamal web application.
// This application uses no JavaScript.

declare(strict_types=1);

// Send the response as UTF-8 HTML.
header('Content-Type: text/html; charset=utf-8');

// Read database settings from environment variables set in compose.yaml.
// Credentials are never hard-coded in this file.
$host = getenv('DB_HOST') ?: 'db';
$name = getenv('DB_NAME') ?: 'nakamal';
$user = getenv('DB_USER') ?: '';
$pass = getenv('DB_PASSWORD') ?: '';

// Build the PDO data source name for MariaDB over TCP, using utf8mb4 for full Unicode support.
$dsn = "mysql:host={$host};dbname={$name};charset=utf8mb4";

try {
    // Open the connection, throwing exceptions on errors and returning rows as associative arrays.
    $pdo = new PDO($dsn, $user, $pass, [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);

    // Run a trivial query to confirm the database responds.
    // The version is deliberately not shown, since it would disclose server details to visitors.
    $pdo->query('SELECT 1');
    $status = 'Database connected';
} catch (PDOException $e) {
    // Log the real error on the server only, and show visitors a generic message.
    error_log('DB connection failed: ' . $e->getMessage());
    $status = 'Database unavailable';
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="theme-color" content="#ffffff">
    <title>nakamals.nc</title>
    <link rel="stylesheet" href="/styles.css">
</head>
<body>
<?php
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>
    <h1>Nakamal</h1>

    <!-- Escape output before printing it, to prevent cross-site scripting. -->
    <p>Version de test : <?= htmlspecialchars($status, ENT_QUOTES, 'UTF-8') ?></p>
</body>
</html>
