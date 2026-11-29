-- name: GetTicketTierForUpdate :one
SELECT id, event_id, name, price_idr, total_quota, available_quota, max_per_order
FROM ticket_tiers
WHERE id = $1
FOR UPDATE;

-- name: DeductTicketTierQuota :exec
UPDATE ticket_tiers
SET available_quota = available_quota - $2,
    updated_at = NOW()
WHERE id = $1;

-- name: RestoreTicketTierQuota :exec
UPDATE ticket_tiers
SET available_quota = available_quota + $2,
    updated_at = NOW()
WHERE id = $1;

-- name: CreateOrder :one
INSERT INTO orders (user_id, event_id, status, total_amount_idr, expires_at)
VALUES ($1, $2, 'PENDING', $3, $4)
RETURNING *;

-- name: CreateOrderItem :one
INSERT INTO order_items (order_id, ticket_tier_id, quantity, unit_price_idr)
VALUES ($1, $2, $3, $4)
RETURNING *;

-- name: GetOrderByID :one
SELECT id, user_id, event_id, status, total_amount_idr, expires_at, paid_at, created_at, updated_at
FROM orders
WHERE id = $1;

-- name: GetOrderByIDForUpdate :one
SELECT id, user_id, event_id, status, total_amount_idr, expires_at, paid_at, created_at, updated_at
FROM orders
WHERE id = $1
FOR UPDATE;

-- name: ListOrdersByUserID :many
SELECT id, user_id, event_id, status, total_amount_idr, expires_at, paid_at, created_at, updated_at
FROM orders
WHERE user_id = $1
ORDER BY created_at DESC;

-- name: ListOrdersByEventID :many
SELECT id, user_id, event_id, status, total_amount_idr, expires_at, paid_at, created_at, updated_at
FROM orders
WHERE event_id = $1
ORDER BY created_at DESC
LIMIT $2 OFFSET $3;

-- name: ListOrderItemsByOrderID :many
SELECT id, order_id, ticket_tier_id, quantity, unit_price_idr, created_at
FROM order_items
WHERE order_id = $1;

-- name: UpdateOrderStatusPaid :one
UPDATE orders
SET status = 'PAID',
    paid_at = NOW(),
    updated_at = NOW()
WHERE id = $1 AND status = 'PENDING'
RETURNING *;

-- name: UpdateOrderStatusCancelled :one
UPDATE orders
SET status = 'CANCELLED',
    updated_at = NOW()
WHERE id = $1 AND status = 'PENDING'
RETURNING *;

-- name: UpdateOrderStatusExpired :exec
UPDATE orders
SET status = 'EXPIRED',
    updated_at = NOW()
WHERE id = $1 AND status = 'PENDING';

-- name: ListExpiredPendingOrdersForUpdate :many
SELECT id, user_id, event_id, status, total_amount_idr, expires_at
FROM orders
WHERE status = 'PENDING' AND expires_at < NOW()
ORDER BY expires_at ASC
LIMIT $1
FOR UPDATE SKIP LOCKED;
