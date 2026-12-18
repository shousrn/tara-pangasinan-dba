<?php
/**
 * Promo lookup and booking price rule, shared by promos/validate and
 * bookings/create|update so the three can never disagree.
 */

/** The active, in-date promo row for $code, or null. */
function find_promo(PDO $pdo, string $code): ?array
{
    $stmt = $pdo->prepare('
        SELECT code, discount_type, value, label
        FROM promos
        WHERE code = ?
          AND is_active = 1
          AND (starts_at  IS NULL OR starts_at  <= NOW())
          AND (expires_at IS NULL OR expires_at >= NOW())
    ');
    $stmt->execute([$code]);
    return $stmt->fetch() ?: null;
}

/**
 * The booking price rule (sql/05_seed_demo.sql and tests/verify.sql use the
 * same one):
 *   subtotal = (tour price + sum of add-on prices) × (adults + children)
 *   discount = round(subtotal × value / 100) for percent, min(value, subtotal) for fixed
 *   total    = subtotal − discount        (infants are free)
 */
function booking_price(float $unitPrice, array $addonPrices, int $payingGuests, ?array $promo): array
{
    $subtotal = ($unitPrice + array_sum(array_map('floatval', $addonPrices))) * $payingGuests;
    $discount = 0.0;
    if ($promo) {
        $discount = $promo['discount_type'] === 'percent'
            ? round($subtotal * (float) $promo['value'] / 100)
            : min((float) $promo['value'], $subtotal);
    }
    return [
        'subtotal' => $subtotal,
        'discount' => $discount,
        'total'    => max(0.0, $subtotal - $discount),
    ];
}
