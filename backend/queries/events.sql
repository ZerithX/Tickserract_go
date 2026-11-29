-- name: GetPublishedEvents :many
SELECT id, organizer_id, slug, title, description, venue, event_start_at, event_end_at, sale_start_at, sale_end_at, status
FROM events
WHERE status IN ('PUBLISHED', 'SOLD_OUT')
ORDER BY sale_start_at ASC;

-- name: GetEventBySlug :one
SELECT id, organizer_id, slug, title, description, venue, event_start_at, event_end_at, sale_start_at, sale_end_at, status
FROM events
WHERE slug = $1;

-- name: GetEventByID :one
SELECT id, organizer_id, slug, title, description, venue, event_start_at, event_end_at, sale_start_at, sale_end_at, status, created_at, updated_at
FROM events
WHERE id = $1;

-- name: CreateEvent :one
INSERT INTO events (
    organizer_id, slug, title, description, venue,
    event_start_at, event_end_at, sale_start_at, sale_end_at, status
)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
RETURNING *;

-- name: UpdateEventStatus :one
UPDATE events
SET status = $2,
    updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: ListTiersByEventID :many
SELECT id, event_id, name, price_idr, total_quota, available_quota, max_per_order, created_at, updated_at
FROM ticket_tiers
WHERE event_id = $1
ORDER BY price_idr ASC;

-- name: CreateTicketTier :one
INSERT INTO ticket_tiers (
    event_id, name, price_idr, total_quota, available_quota, max_per_order
)
VALUES ($1, $2, $3, $4, $4, $5)
RETURNING *;

-- name: GetTicketTierByID :one
SELECT id, event_id, name, price_idr, total_quota, available_quota, max_per_order, created_at, updated_at
FROM ticket_tiers
WHERE id = $1;

-- name: GetEventStats :one
SELECT
    e.id AS event_id,
    COALESCE(SUM(tt.total_quota), 0)::BIGINT AS total_quota,
    COALESCE(SUM(tt.available_quota), 0)::BIGINT AS available_quota,
    (SELECT COUNT(*) FROM tickets t JOIN ticket_tiers tt2 ON t.ticket_tier_id = tt2.id WHERE tt2.event_id = e.id AND t.status <> 'REVOKED')::BIGINT AS tickets_sold,
    (SELECT COUNT(*) FROM orders o WHERE o.event_id = e.id AND o.status = 'PENDING')::BIGINT AS pending_orders,
    (SELECT COALESCE(SUM(o.total_amount_idr), 0) FROM orders o WHERE o.event_id = e.id AND o.status = 'PAID')::BIGINT AS total_revenue_idr
FROM events e
LEFT JOIN ticket_tiers tt ON tt.event_id = e.id
WHERE e.id = $1
GROUP BY e.id;
