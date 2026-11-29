-- name: CreatePayment :one
INSERT INTO payments (
    order_id, idempotency_key, provider_ref, amount_idr, status, raw_webhook_payload
)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING *;

-- name: GetPaymentByOrderID :one
SELECT id, order_id, idempotency_key, provider_ref, amount_idr, status, raw_webhook_payload, created_at, updated_at
FROM payments
WHERE order_id = $1;

-- name: GetPaymentByIdempotencyKey :one
SELECT id, order_id, idempotency_key, provider_ref, amount_idr, status, raw_webhook_payload, created_at, updated_at
FROM payments
WHERE idempotency_key = $1;

-- name: UpdatePaymentStatus :one
UPDATE payments
SET status = $2,
    provider_ref = COALESCE($3, provider_ref),
    raw_webhook_payload = COALESCE($4, raw_webhook_payload),
    updated_at = NOW()
WHERE id = $1
RETURNING *;
