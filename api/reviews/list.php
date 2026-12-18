<?php
/**
 * GET /api/reviews/list.php?spot_id=hundred-islands&limit=10&offset=0&rating=5
 *
 * Public reviews for a spot, newest first, paginated, from v_public_reviews
 * (reviewer shown as first name + last initial; no e-mail ever leaves the DB).
 * Each review: id, rating, body, photo_url, created_at, user_name,
 * date_label ("May 2026"), is_owner.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/validation.php';

$slug   = clean_str($_GET['spot_id'] ?? '', 80);
$limit  = clean_int($_GET['limit']  ?? 10, 1, 50);
$offset = clean_int($_GET['offset'] ?? 0, 0, 10000);
$rating = isset($_GET['rating']) ? clean_int($_GET['rating'], 1, 5) : 0;

if (!valid_slug($slug)) {
    json_error('Invalid spot_id.', 400);
}

$exists = $pdo->prepare('SELECT 1 FROM tourist_spots WHERE slug = ? AND is_active = 1');
$exists->execute([$slug]);
if (!$exists->fetchColumn()) {
    json_error('Spot not found.', 404);
}

$where  = 'spot_slug = ?' . ($rating > 0 ? ' AND rating = ?' : '');
$params = $rating > 0 ? [$slug, $rating] : [$slug];

$count = $pdo->prepare("SELECT COUNT(*) FROM v_public_reviews WHERE $where");
$count->execute($params);
$total = (int) $count->fetchColumn();

$stmt = $pdo->prepare("
    SELECT review_id AS id, user_id, rating, body, photo_url, created_at,
           reviewer_name AS user_name
    FROM v_public_reviews
    WHERE $where
    ORDER BY created_at DESC, review_id DESC
    LIMIT ? OFFSET ?
");
$i = 1;
foreach ($params as $p) {
    $stmt->bindValue($i++, $p, is_int($p) ? PDO::PARAM_INT : PDO::PARAM_STR);
}
$stmt->bindValue($i++, $limit,  PDO::PARAM_INT);
$stmt->bindValue($i,   $offset, PDO::PARAM_INT);
$stmt->execute();
$reviews = $stmt->fetchAll();

$me = current_user_id() ?? 0;
foreach ($reviews as &$r) {
    $r['id']         = (int) $r['id'];
    $r['rating']     = (int) $r['rating'];
    $r['is_owner']   = ((int) $r['user_id'] === $me);
    $r['date_label'] = date('F Y', strtotime($r['created_at']));
    unset($r['user_id']); // don't leak user IDs to the client
}
unset($r);

json_success([
    'reviews'  => $reviews,
    'total'    => $total,
    'has_more' => ($offset + $limit) < $total,
]);
