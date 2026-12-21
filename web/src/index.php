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
<html lang="fr">
<?php
    $pageTitle = 'nakamals.nc - La communauté des nakamals';
    require_once __DIR__ . '/includes/head.php';
?>
<body>

<?php
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>

<main class="home">
    <section class="hero">
        <h1>Bienvenue au Nakamal</h1>
        <p class="hero-intro">
            Découvrez les nakamals de Nouvelle-Calédonie,
            leurs histoires, leurs philosophies et leurs événements.
        </p>
        <p>
            Un espace communautaire pour faire vivre et découvrir
            la culture du nakamal.
        </p>
    </section>

    <section class="home-section events">
        <h2>La vie des nakamals</h2>
        <p class="section-intro">
            Retrouvez les prochains événements annoncés
            par les exploitants.
        </p>
        <p class="empty-message">
            Les prochains événements seront bientôt disponibles.
        </p>
    </section>

    <section class="home-section portrait">
        <h2>La parole aux exploitants</h2>
        <p class="section-intro">
            À chaque édition de la newsletter, un exploitant
            nous présente son établissement et sa philosophie.
        </p>
        <p class="empty-message">
            Découvrez prochainement notre premier portrait.
        </p>
    </section>

    <section class="home-section discovery">
        <h2>Un nakamal à découvrir</h2>
        <p>
            Chaque visite est une occasion de découvrir
            un nouvel établissement.
        </p>
        <p class="empty-message">
            Sélection aléatoire d'un établissement à venir.
        </p>
    </section>

    <section class="home-section community">
        <h2>Une communauté participative</h2>
        <p>
            Vous connaissez les nakamals ? Partagez vos expériences,
            donnez votre avis et contribuez à faire vivre cet espace.
        </p>
        <a class="home-link" href="login.php">
            Rejoindre la communauté
        </a>
    </section>
</main>

<footer class="site-footer">
    <p>nakamals.nc — Un projet communautaire.</p>
</footer>

</body>
</html>
