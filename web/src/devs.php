<?php
// devs.php: developer page that links to the public repository.

declare(strict_types=1);

header('Content-Type: text/html; charset=utf-8');

$pageTitle = 'Développeurs  nakamals.nc';
?>
<!DOCTYPE html>
<html lang="fr">
<?php require_once __DIR__ . '/includes/head.php'; ?>
<body>

<?php
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>

<main class="developers">
    <h1>Développeurs</h1>
    <p>Le code source de nakamals.nc est publié sur GitHub.</p>
    <p>
        <a class="home-link" href="https://github.com/drehuwann/nakamal"
           target="_blank" rel="noopener noreferrer">
            Voir le dépôt GitHub
        </a>
    </p>
</main>

<footer class="site-footer">
    <p>nakamals.nc — Un projet communautaire.</p>
</footer>

</body>
</html>
