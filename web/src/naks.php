<!DOCTYPE html>
<html lang="en">
<?php
    $pageTitle = 'Liste des nakamals';
    require_once __DIR__ . '/includes/head.php';
?>
<body>
<?php
    $status="page nakamals";
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>
    <h1><?= $pageTitle ?></h1>

    <!-- Escape output before printing it, to prevent cross-site scripting. -->
    <p>Version de test : <?= htmlspecialchars($status, ENT_QUOTES, 'UTF-8') ?></p>
</body>
</html>
