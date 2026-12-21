<?php
// operator.php: operator space placeholder.
// Access control for approved operators is not implemented yet.

declare(strict_types=1);

header('Content-Type: text/html; charset=utf-8');

$pageTitle = 'Espace exploitant - nakamals.nc';
?>
<!DOCTYPE html>
<html lang="fr">
<?php require_once __DIR__ . '/includes/head.php'; ?>
<body>

<?php
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>

<main class="operator">
    <h1>Espace exploitant</h1>
    <p>
        Cet espace est réservé aux exploitants de nakamals approuvés.
        Il permettra de gérer la fiche de votre établissement,
        d'annoncer vos événements et d'éditer votre espace dédié dans la newsletter.
    </p>
    <p><a class="home-link" href="login.php">Se connecter</a></p>
</main>

<footer class="site-footer">
    <p>nakamals.nc — Un projet communautaire.</p>
</footer>

</body>
</html>
