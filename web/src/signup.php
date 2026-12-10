<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <title>Nakamal</title>
    <link rel="stylesheet" href="/styles.css">
</head>
<body>
<?php
    $status="page inscription";
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>
    <h1>Nakamal</h1>

    <!-- Escape output before printing it, to prevent cross-site scripting. -->
    <p>Version de test : <?= htmlspecialchars($status, ENT_QUOTES, 'UTF-8') ?></p>
</body>
</html>
