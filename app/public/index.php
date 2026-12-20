<?php

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../config/db.php';

?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>nginx, mariadb, php81</title>
    <link rel="stylesheet" href="test.css">
</head>
<body>
Running
<p>
    Database (<?= htmlspecialchars($db['db_driver']) ?>):
    <?= $connection !== null ? 'connected' : 'not connected: ' . htmlspecialchars($connectionError) ?>
</p>
</body>
</html>