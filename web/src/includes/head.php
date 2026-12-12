<?php
// web/src/includes/head.php
declare(strict_types=1);

$pageTitle = $pageTitle ?? 'Nakamals.nc';
?>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="theme-color" content="#ffffff">
    <title><?= htmlspecialchars($pageTitle, ENT_QUOTES, 'UTF-8') ?></title>
    <link rel="stylesheet" href="/styles.css">
</head>
