# Tickserract

> **High-Concurrency Event Ticketing & Flash Sale Engine** — engineered for **zero overselling**, **idempotent payments**, **automatic quota release**, and **real-time live inventory updates**.

![Go](https://img.shields.io/badge/Go-1.26-00ADD8?style=flat&logo=go&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-18-4169E1?style=flat&logo=postgresql&logoColor=white)
![Redis](https://img.shields.io/badge/Redis-7-DC382D?style=flat&logo=redis&logoColor=white)
![Next.js](https://img.shields.io/badge/Next.js-16-000000?style=flat&logo=next.js&logoColor=white)
![TypeScript](https://img.shields.io/badge/TypeScript-5-3178C6?style=flat&logo=typescript&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=flat&logo=docker&logoColor=white)
![Status](https://img.shields.io/badge/Status-In%20Development-yellow?style=flat)

---

## Overview

**Tickserract** is a high-concurrency event ticketing and flash-sale platform designed to handle extreme traffic spikes during limited ticket drops. It focuses on solving the core distributed-systems and transactional challenges of real-world ticketing engines:

- **Zero Overselling:** Layered protection using PostgreSQL ACID transactions (`SELECT ... FOR UPDATE`) combined with database-level constraints (`CHECK (available_quota >= 0)`).
- **Temporary Quota Lock (5 Minutes) & Expiry Worker:** Pending orders immediately reserve inventory for 5 minutes. An independent Go background worker (`cmd/worker`) periodically scans expired `PENDING` orders using `FOR UPDATE SKIP LOCKED` and atomically restores quota back to public stock.
- **Idempotent Payments:** Payment confirmation requires an `Idempotency-Key` header enforced across Redis and PostgreSQL `UNIQUE` constraints to prevent duplicate charges or double ticket issuance on retries.
- **Real-Time Live Quota (SSE):** Inventory updates from bookings and worker releases are broadcast through Redis Pub/Sub and streamed directly to clients via Server-Sent Events (`EventSource`).
- **SQL-First Data Access:** Type-safe Go queries generated directly from raw SQL via `pgx/v5` + `sqlc` without heavy ORM overhead, paired with PostgreSQL 18 native `uuidv7()` primary keys for B-tree index locality and `gen_random_uuid()` (UUIDv4) for unpredictable QR ticket codes.

---

## System Architecture

##### (Still On Progress)

```mermaid
flowchart LR
    subgraph Client["Client (Browser)"]
        UI["Next.js App Router\n(SSR/ISR Catalog + CSR Checkout)"]
        SSE["EventSource Client\n(Live Quota Badge)"]
    end

    subgraph Backend["Backend Services (Go)"]
        API["Go HTTP API\n(Chi v5 + Auth, RateLimit, Idempotency)"]
        Worker["Go Expiry Worker\n(Release PENDING > 5m)"]
    end

    subgraph Data["Data & Messaging"]
        PG[("PostgreSQL 18\n(ACID, SELECT FOR UPDATE, UUIDv7)")]
        Redis[("Redis 7\n(Cache-Aside, Rate Limit, Pub/Sub)")]
    end

    UI -- "REST JSON (JWT + Idempotency-Key)" --> API
    SSE -- "GET /events/{id}/quota-stream (SSE)" --> API
    API -- "pgx/v5 + sqlc" --> PG
    API -- "Cache / Rate Limit / Publish" --> Redis
    Redis -- "Pub/Sub Subscribe" --> API
    Worker -- "FOR UPDATE SKIP LOCKED" --> PG
    Worker -- "Publish Restored Quota" --> Redis
```

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Backend Core** | Go 1.26, Chi v5 (`net/http` compatible + native SSE `http.Flusher`), `log/slog` |
| **Database & SQL** | PostgreSQL 18 (`uuidv7()`, `gen_random_uuid()`), `pgx/v5` (`pgxpool`), `sqlc`, `golang-migrate` |
| **Cache, Locking & Pub/Sub** | Redis 7 (`go-redis/v9`) — Cache-Aside, Sliding Window Rate Limiter, Idempotency, Pub/Sub |
| **Config & Validation** | `caarlos0/env/v11`, `go-playground/validator/v10` |
| **Frontend Web** | Next.js 16 (App Router), React 19, TypeScript, Tailwind CSS v4, Shadcn UI (Radix), TanStack Query, Zustand, Zod, Bun |
| **Load Testing & Infra** | k6, Docker & Docker Compose, GitHub Actions CI |

---

## Repository Structure

```text
tickserract/
├── deploy/
│   └── docker-compose.yml        # Local PostgreSQL 18 & Redis 7 orchestration
├── backend/
│   ├── cmd/
│   │   ├── api/                  # HTTP API server entrypoint & graceful shutdown
│   │   └── worker/               # Background worker for expired order quota release
│   ├── internal/
│   │   ├── config/               # Strict env parsing & validation
│   │   ├── database/             # pgxpool, Redis client & generated sqlc package
│   │   ├── domain/               # Sentinel errors & DTOs
│   │   ├── handler/              # Chi HTTP handlers, SSE handler & middlewares
│   │   └── service/              # Business logic & ACID transaction boundaries
│   ├── migrations/               # PostgreSQL DDL migrations (.up.sql / .down.sql)
│   ├── queries/                  # Raw SQL queries for sqlc codegen
│   └── sqlc.yaml                 # sqlc configuration (pgx/v5)
├── frontend/
│   └── src/
│       ├── app/                  # App Router ((public), (auth), (dashboard))
│       ├── components/           # Shadcn UI primitives, Providers & feature widgets
│       ├── hooks/                # Custom hooks (SSE stream, booking mutations)
│       ├── lib/                  # API client, Zod schemas & utilities
│       └── store/                # Zustand auth store
└── loadtest/                     # k6 flash-sale race condition & idempotency scripts
```

---

## Getting Started (Local Development)

### Prerequisites
- [Go 1.26+](https://go.dev/dl/)
- [Bun](https://bun.sh/) (or Node.js 20+)
- [Docker & Docker Compose](https://www.docker.com/)
- [`golang-migrate`](https://github.com/golang-migrate/migrate) & [`sqlc`](https://sqlc.dev/)

### 1. Start PostgreSQL 18 & Redis 7
Create `deploy/.env` with `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, and `REDIS_PASSWORD`, then run:

```bash
docker compose -f deploy/docker-compose.yml up -d
```
> By default, PostgreSQL is exposed on `localhost:5442` and Redis on `localhost:6379`.

### 2. Run Database Migrations & Generate `sqlc`
```bash
cd backend
migrate -path migrations -database "postgres://<user>:<password>@localhost:5442/<db>?sslmode=disable" up
sqlc generate
```

### 3. Run the Backend API
Configure `backend/.env`, then start the Go server:
```bash
cd backend
go run ./cmd/api
```
Verify health check at `http://localhost:8080/healthz`.

### 4. Run the Frontend Web App
```bash
cd frontend
cp .env.example .env.local
bun install
bun run dev
```
Open `http://localhost:3000` in your browser.

---

## License

MIT License.
