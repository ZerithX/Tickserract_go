# Tickserract — Repository Guidelines

High-concurrency event ticketing and flash-sale engine built with Go, PostgreSQL 18, Redis 7, and Next.js 16.
Architecture overview: `README.md`.

## Tech Stack & Commands

### Backend (`backend/`, Go 1.26, module `tickserract.ZerithX`)
- **Stack:** Chi v5 (`net/http`), `pgx/v5` (`pgxpool`), `sqlc`, `golang-migrate`, `go-redis/v9`, `log/slog`, `caarlos0/env/v11`.
- **Run tests:**
  ```bash
  cd backend && go test ./... -count=1
  ```
  Use `-race` when testing concurrent booking or worker logic.
- **Database migrations:**
  ```bash
  cd backend && migrate -path migrations -database "postgres://<user>:<password>@localhost:5442/<db>?sslmode=disable" up
  ```
- **Regenerate SQLC code** after modifying `backend/queries/*.sql`:
  ```bash
  cd backend && sqlc generate
  ```
  Never hand-edit generated files in `backend/internal/database/sqlc/`.

### Frontend (`frontend/`, Next.js 16, React 19, TypeScript, Bun)
- **Lint & build:** `cd frontend && bun run lint` / `bun run build`.
- Also follow `frontend/AGENTS.md` for Next.js 16 API conventions.

### Local Infrastructure (`deploy/docker-compose.yml`)
- PostgreSQL 18 on port `5442` and Redis 7 on port `6379`.
- Keep unit tests runnable without external Docker dependencies; use integration tests or live checks only when local Postgres/Redis are running.

## Architecture & Correctness Invariants
- **Zero overselling:** Enforce stock integrity with PostgreSQL row-level locking (`SELECT ... FOR UPDATE`) and database `CHECK (available_quota >= 0)` constraints.
- **Idempotent payments:** Require and enforce `Idempotency-Key` uniqueness across Redis and PostgreSQL `UNIQUE` constraints.
- **Temporary quota locks:** Pending orders expire after 5 minutes; `cmd/worker` releases expired locks atomically via `FOR UPDATE SKIP LOCKED`.
- **Decoupled auth boundary:** Keep HTTP authentication middleware behind a `TokenVerifier` interface so local JWT verification can be swapped for an OIDC/JWKS provider without changing domain or handler logic.

## Repository Rules
- Keep changes minimal, scoped, and covered by tests at public boundaries/interfaces.
- Validate untrusted input at API/config boundaries; never log secrets, tokens, or password hashes.
- Never commit `.env` files, credentials, or local-only docs (`docs/` is gitignored).
- Do not commit, force-push, or merge directly to `main` without explicit approval; use feature branches (`feat/<name>`, `fix/<name>`).
