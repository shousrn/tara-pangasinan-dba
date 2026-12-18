<?php
/**
 * PDO Connection Singleton.
 *
 * Provides a single shared $pdo instance for any endpoint that includes this file.
 * The guard `if (!isset($pdo))` ensures the connection is created only once
 * even if multiple files include this script.
 *
 * Connects as the least-privilege account in config/database.php (tara_app),
 * installs the JSON exception handler (includes/db_errors.php) and tells the
 * database which app user is making the request (@app_user_id, read by the
 * audit triggers in sql/08_triggers.sql).
 */

require_once __DIR__ . '/session.php';
require_once __DIR__ . '/response.php';
require_once __DIR__ . '/db_errors.php';

if (!isset($pdo)) {

    $cfg = require __DIR__ . '/../config/database.php';

    $dsn = sprintf(
        'mysql:host=%s;port=%d;dbname=%s;charset=%s',
        $cfg['host'],
        $cfg['port'],
        $cfg['dbname'],
        $cfg['charset']
    );

    $options = [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,  // throw on SQL errors
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,        // return associative arrays
        PDO::ATTR_EMULATE_PREPARES   => false,                   // real prepared statements
    ];

    try {
        $pdo = new PDO($dsn, $cfg['user'], $cfg['password'], $options);
    } catch (PDOException $e) {
        // Log real error server-side; send a safe generic message to the client
        error_log('PDO connection error: ' . $e->getMessage());
        json_error('Database connection failed.', 'db_connection_failed', 500);
    }

    set_exception_handler('handle_uncaught_exception');
    db_set_app_user($pdo);
}

/**
 * Stores the logged-in user's id in the connection variable @app_user_id
 * (NULL for guests). Call again right after login/registration changes it.
 */
function db_set_app_user(PDO $pdo): void
{
    $pdo->prepare('SET @app_user_id = ?')->execute([current_user_id()]);
}
