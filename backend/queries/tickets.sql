-- name: CreateTicket :one
INSERT INTO tickets (order_id, order_item_id, ticket_tier_id, user_id)
VALUES ($1, $2, $3, $4)
RETURNING *;

-- name: ListTicketsByUserID :many
SELECT
    t.id,
    t.order_id,
    t.order_item_id,
    t.ticket_tier_id,
    t.user_id,
    t.ticket_code,
    t.status,
    t.checked_in_at,
    t.created_at,
    e.title AS event_title,
    e.venue AS event_venue,
    e.event_start_at,
    tt.name AS tier_name
FROM tickets t
JOIN ticket_tiers tt ON t.ticket_tier_id = tt.id
JOIN events e ON tt.event_id = e.id
WHERE t.user_id = $1
ORDER BY t.created_at DESC;

-- name: ListTicketsByOrderID :many
SELECT id, order_id, order_item_id, ticket_tier_id, user_id, ticket_code, status, checked_in_at, created_at
FROM tickets
WHERE order_id = $1;

-- name: GetTicketByCodeForUpdate :one
SELECT id, order_id, order_item_id, ticket_tier_id, user_id, ticket_code, status, checked_in_at, created_at
FROM tickets
WHERE ticket_code = $1
FOR UPDATE;

-- name: CheckInTicket :one
UPDATE tickets
SET status = 'USED',
    checked_in_at = NOW()
WHERE ticket_code = $1 AND status = 'VALID'
RETURNING *;
