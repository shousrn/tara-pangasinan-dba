<?php
/**
 * POST /api/auth/login.php
 *
 * Authenticates an existing user and creates a PHP session.
 *
 * Request body (JSON):
 *   { "email": "carlo@example.com", "password": "secret123" }
 *
 * Success response:
 *   { "success": true, "data": { "user": { id, email, first_name, last_name } }, "message": "Welcome back!" }
 *
 * Error codes: missing_fields | invalid_credentials | rate_limited (429)
 *
 * Security note: "invalid_credentials" is intentionally vague — it does NOT
 * reveal whether the email exists (prevents user enumeration attacks).
 */

require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$body = read_json_body();
require_fields($body, ['email', 'password']);

$email    = strtolower(clean_str($body['email'], 255));
$password = (string) $body['password'];

// Basic email sanity check (same vague error to avoid enumeration)
if (!valid_email($email)) {
    json_error('Invalid email or password.', 'invalid_credentials', 401);
}

$ip = $_SERVER['REMOTE_ADDR'] ?? '0.0.0.0';

// Throttle: 5 failed attempts for one email within 15 minutes locks it out
// for the rest of that window (index idx_login_attempts_email).
$recent = $pdo->prepare('
    SELECT COUNT(*) FROM login_attempts
    WHERE email = ? AND succeeded = 0
      AND attempted_at >= NOW() - INTERVAL 15 MINUTE
');
$recent->execute([$email]);
if ((int) $recent->fetchColumn() >= 5) {
    json_error('Too many failed attempts. Please try again in 15 minutes.', 'rate_limited', 429);
}

// Fetch the user row (deactivated accounts cannot log in)
$stmt = $pdo->prepare('
    SELECT user_id, email, password_hash, first_name, last_name
    FROM users
    WHERE email = ? AND is_active = 1
    LIMIT 1
');
$stmt->execute([$email]);
$user = $stmt->fetch();

$ok = $user && password_verify($password, $user['password_hash']);

$pdo->prepare('INSERT INTO login_attempts (email, ip_address, succeeded, attempted_at) VALUES (?, ?, ?, NOW())')
    ->execute([$email, $ip, $ok ? 1 : 0]);

// Intentionally vague: same error whether email not found or password wrong
if (!$ok) {
    json_error('Invalid email or password.', 'invalid_credentials', 401);
}

// Establish session
$_SESSION['user_id'] = (int) $user['user_id'];
session_regenerate_id(true);  // rotate session ID on privilege escalation
db_set_app_user($pdo);        // the audit trigger below now records this user

$pdo->prepare('UPDATE users SET last_login_at = NOW() WHERE user_id = ?')
    ->execute([$user['user_id']]);

json_success([
    'user' => [
        'id'         => (int) $user['user_id'],
        'email'      => $user['email'],
        'first_name' => $user['first_name'],
        'last_name'  => $user['last_name'],
    ]
], 'Welcome back!');
