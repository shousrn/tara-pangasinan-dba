<?php
/**
 * Database error → clean JSON.
 *
 * The database enforces its own rules (UNIQUE, FK, CHECK, triggers, stored
 * procedures). When one of them rejects a statement, the API answers with a
 * proper HTTP status and a readable message, never the raw SQL error.
 *
 *   1062            duplicate key                → 409
 *   1451            parent row still referenced  → 409
 *   1452            referenced row missing       → 422
 *   4025 / 3819     CHECK violated (MariaDB/MySQL) → 422
 *   1644            trigger SIGNAL               → 422 + trigger's message
 *   1205 / 1213     lock wait timeout / deadlock → 409 (retryable)
 *   50400–50599     procedure SIGNAL             → errno − 50000 + message
 *                   (sql/07_routines.sql: 50404, 50409, 50422)
 *   anything else   logged server-side           → 500 generic
 */

require_once __DIR__ . '/response.php';

/**
 * Returns [httpStatus, errorCode, message] for a known DB rule violation, or null.
 */
function db_error_info(PDOException $e): ?array
{
    $errno = (int) ($e->errorInfo[1] ?? 0);
    $text  = (string) ($e->errorInfo[2] ?? '');

    if ($errno >= 50400 && $errno <= 50599) {
        $status = $errno - 50000;
        $codes  = [404 => 'not_found', 409 => 'conflict', 422 => 'invalid_request'];
        return [$status, $codes[$status] ?? 'rule_violation', $text];
    }

    switch ($errno) {
        case 1062: return [409, 'duplicate',            'That record already exists.'];
        case 1451: return [409, 'in_use',               'This record is still used by other data.'];
        case 1452: return [422, 'invalid_reference',    'A referenced record does not exist.'];
        case 4025:
        case 3819: return [422, 'constraint_violation', 'A value is outside the allowed range.'];
        case 1644: return [422, 'rule_violation',       $text];
        case 1205:                                       // lock wait timeout
        case 1213: return [409, 'busy',                 'Another request was changing the same data. Please try again.'];
    }
    return null;
}

/**
 * Sends the JSON error for a DB exception and exits.
 */
function json_db_error(PDOException $e): void
{
    $info = db_error_info($e);
    if ($info === null) {
        error_log('Database error: ' . $e->getMessage());
        json_error('Something went wrong. Please try again.', 'server_error', 500);
    }
    [$status, $code, $message] = $info;
    json_error($message, $code, $status);
}

/**
 * Last line of defence for any exception an endpoint did not catch:
 * roll back an open transaction, log the details, answer with clean JSON.
 */
function handle_uncaught_exception(Throwable $e): void
{
    global $pdo;
    if ($pdo instanceof PDO && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    if ($e instanceof PDOException) {
        json_db_error($e);
    }
    error_log('Uncaught ' . get_class($e) . ': ' . $e->getMessage() . ' in ' . $e->getFile() . ':' . $e->getLine());
    json_error('Something went wrong. Please try again.', 'server_error', 500);
}
