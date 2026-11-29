CREATE TYPE user_role AS ENUM ('BUYER', 'ADMIN');
CREATE TYPE event_status AS ENUM ('DRAFT', 'PUBLISHED', 'SOLD_OUT', 'CANCELLED', 'COMPLETED');
CREATE TYPE order_status AS ENUM ('PENDING', 'PAID', 'EXPIRED', 'CANCELLED');
CREATE TYPE payment_status AS ENUM ('INITIATED', 'SUCCESS', 'FAILED', 'REFUNDED');
CREATE TYPE ticket_status AS ENUM ('VALID', 'USED', 'REVOKED');

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    email VARCHAR(255) NOT NULL,
    password_hash TEXT NOT NULL,
    full_name VARCHAR(150) NOT NULL,
    role user_role NOT NULL DEFAULT 'BUYER',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT chk_users_email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

-- EVENTS
CREATE TABLE events (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    organizer_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    slug VARCHAR(200) NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    venue VARCHAR(255) NOT NULL,
    event_start_at TIMESTAMPTZ NOT NULL,
    event_end_at TIMESTAMPTZ NOT NULL,
    sale_start_at TIMESTAMPTZ NOT NULL,
    sale_end_at TIMESTAMPTZ NOT NULL,
    status event_status NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_events_slug UNIQUE (slug),
    CONSTRAINT chk_events_time_order CHECK (event_end_at > event_start_at),
    CONSTRAINT chk_events_sale_window CHECK (sale_end_at > sale_start_at AND sale_end_at <= event_end_at)
);
CREATE INDEX idx_events_status_sale_start ON events (status, sale_start_at);

-- TICKET TIERS
CREATE TABLE ticket_tiers (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    event_id UUID NOT NULL REFERENCES events(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    price_idr BIGINT NOT NULL,
    total_quota INT NOT NULL,
    available_quota INT NOT NULL,
    max_per_order INT NOT NULL DEFAULT 4,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_ticket_tiers_event_name UNIQUE (event_id, name),
    CONSTRAINT chk_ticket_tiers_price CHECK (price_idr >= 0),
    CONSTRAINT chk_ticket_tiers_total_quota CHECK (total_quota > 0),
    CONSTRAINT chk_ticket_tiers_available_quota CHECK (available_quota >= 0 AND available_quota <= total_quota),
    CONSTRAINT chk_ticket_tiers_max_per_order CHECK (max_per_order > 0 AND max_per_order <= total_quota)
);
CREATE INDEX idx_ticket_tiers_event_id ON ticket_tiers (event_id);

-- ORDERS
CREATE TABLE orders (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    event_id UUID NOT NULL REFERENCES events(id) ON DELETE RESTRICT,
    status order_status NOT NULL DEFAULT 'PENDING',
    total_amount_idr BIGINT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    paid_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_orders_total_amount CHECK (total_amount_idr >= 0),
    CONSTRAINT chk_orders_expiry CHECK (expires_at > created_at),
    CONSTRAINT chk_orders_paid_consistency CHECK (
        (status = 'PAID' AND paid_at IS NOT NULL) OR
        (status <> 'PAID' AND paid_at IS NULL)
    )
);
CREATE INDEX idx_orders_pending_expires_at ON orders (expires_at) WHERE status = 'PENDING';
CREATE INDEX idx_orders_user_id ON orders (user_id, created_at DESC);

-- ORDER ITEMS
CREATE TABLE order_items (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    ticket_tier_id UUID NOT NULL REFERENCES ticket_tiers(id) ON DELETE RESTRICT,
    quantity INT NOT NULL,
    unit_price_idr BIGINT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_order_items_order_tier UNIQUE (order_id, ticket_tier_id),
    CONSTRAINT chk_order_items_quantity CHECK (quantity > 0),
    CONSTRAINT chk_order_items_unit_price CHECK (unit_price_idr >= 0)
);

-- PAYMENTS
CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
    idempotency_key VARCHAR(128) NOT NULL,
    provider_ref VARCHAR(255),
    amount_idr BIGINT NOT NULL,
    status payment_status NOT NULL DEFAULT 'INITIATED',
    raw_webhook_payload JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_payments_order_id UNIQUE (order_id),
    CONSTRAINT uq_payments_idempotency_key UNIQUE (idempotency_key),
    CONSTRAINT uq_payments_provider_ref UNIQUE (provider_ref),
    CONSTRAINT chk_payments_amount CHECK (amount_idr >= 0)
);

-- TICKETS
CREATE TABLE tickets (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
    order_item_id UUID NOT NULL REFERENCES order_items(id) ON DELETE RESTRICT,
    ticket_tier_id UUID NOT NULL REFERENCES ticket_tiers(id) ON DELETE RESTRICT,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    ticket_code UUID NOT NULL DEFAULT gen_random_uuid(),
    status ticket_status NOT NULL DEFAULT 'VALID',
    checked_in_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_tickets_ticket_code UNIQUE (ticket_code),
    CONSTRAINT chk_tickets_checkin_consistency CHECK (
        (status = 'USED' AND checked_in_at IS NOT NULL) OR
        (status <> 'USED' AND checked_in_at IS NULL)
    )
);
CREATE INDEX idx_tickets_user_id ON tickets (user_id, created_at DESC);
CREATE INDEX idx_tickets_order_id ON tickets (order_id);