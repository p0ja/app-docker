<?php

declare(strict_types=1);

$config = new Config();
$db = $config->getConfig()['dbParams'];

$dsn = match ($db['db_driver']) {
    'mysql' => sprintf('mysql:host=%s;dbname=%s;charset=utf8mb4', $db['db_host'], $db['db_name']),
    'pgsql' => sprintf('pgsql:host=%s;dbname=%s', $db['db_host'], $db['db_name']),
    default => throw new RuntimeException('Unsupported DB_DRIVER: ' . $db['db_driver']),
};

$connection = null;
$connectionError = null;

try {
    $connection = new PDO($dsn, $db['db_user'], $db['db_pass'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_TIMEOUT => 3,
    ]);
} catch (PDOException $e) {
    $connectionError = $e->getMessage();
}
