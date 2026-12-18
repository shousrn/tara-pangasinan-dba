<?php

require_once __DIR__ . '/response.php';

// CSRF defence in depth (the SameSite=Lax cookie below is the first layer):
// browsers send an Origin header with POST requests; reject one that comes
// from another site. Requests without Origin (curl, same-origin in old
// browsers) fall through to the normal checks.
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'POST' && !empty($_SERVER['HTTP_ORIGIN'])) {
    $origin = parse_url($_SERVER['HTTP_ORIGIN']);
    $originHost = ($origin['host'] ?? '') . (isset($origin['port']) ? ':' . $origin['port'] : '');
    if (strcasecmp($originHost, $_SERVER['HTTP_HOST'] ?? '') !== 0) {
        json_error('Cross-site request blocked.', 'bad_origin', 403);
    }
}

// Start a secure session if not already active
if (session_status() === PHP_SESSION_NONE) {
    ini_set('session.use_strict_mode', '1');  // ignore session IDs the server never issued (fixation)
    session_set_cookie_params([
        'lifetime' => 604800, // 7 days
        'path'     => '/',
        'secure'   => false,  // Set to true in production
        'httponly' => true,
        'samesite' => 'Lax',
    ]);
    session_start();
}

function current_user_id(): ?int
{
    return isset($_SESSION['user_id']) ? (int) $_SESSION['user_id'] : null;
}

function is_logged_in(): bool
{
    return current_user_id() !== null;
}
