<?php
/**
 * POST /api/promos/validate.php
 * Body: { "code": "TARA10" }
 *
 * Returns the discount type + value if the code is valid and still active.
 * If invalid or expired → 404 with a friendly message.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/promos.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$payload = read_json_body();
require_fields($payload, ['code']);

// Normalize: uppercase, trim, alphanumeric only
$code = strtoupper(trim($payload['code']));
if (!preg_match('/^[A-Z0-9]{3,20}$/', $code)) {
    json_error('Invalid promo code format.', 400);
}

$promo = find_promo($pdo, $code);

if (!$promo) {
    json_error('Promo code not found or expired.', 404);
}

json_success([
    'code'           => $promo['code'],
    'discount_type'  => $promo['discount_type'],   // 'percent' or 'fixed'
    'discount_value' => (int) $promo['value'],
    'label'          => $promo['label'],
]);
