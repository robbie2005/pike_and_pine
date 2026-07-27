# Pike & Pine

AI bookkeeping assistant for accounting firms.

**Stack:** Next.js → FastAPI → Supabase (Postgres + Storage) → Claude API

This repo is in **scaffold phase**: database migrations, backend folder layout, env templates, and local Postgres. Application features are added phase-by-phase.

---

## Repository layout

```
pike_and_pine/
├── backend/                 # FastAPI API + AI pipeline
│   ├── app/
│   │   ├── api/             # HTTP routes (health stub now)
│   │   ├── db/models/       # SQLAlchemy models (mirror SQL schema)
│   │   ├── schemas/         # Pydantic (later)
│   │   └── services/        # parsing, normalization, rules, AI, export
│   ├── alembic/             # Optional ORM migrations (SQL is source of truth)
│   ├── requirements.txt
│   └── .env.example
├── frontend/                # Next.js (scaffold later)
│   └── .env.example
├── supabase/migrations/     # ★ SQL schema source of truth
├── scripts/migrate.sh       # Apply SQL migrations
└── docker-compose.yml       # Local Postgres 16
```

---

## Prerequisites

- Python 3.11+
- Docker Desktop (for local Postgres)
- `psql` client (optional; can apply migrations via Docker)
- Anthropic + Supabase keys when you reach AI / storage phases

---

## Local development setup

### 1. Clone and enter the repo

```bash
cd ~/Source/pike_and_pine
```

### 2. Start Postgres

```bash
docker compose up -d
docker compose ps   # wait until healthy
```

### 3. Configure backend env

```bash
cp backend/.env.example backend/.env
# Defaults already point at local Docker Postgres.
```

### 4. Create a virtualenv and install deps

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 5. Apply database migrations

From **repo root**:

```bash
chmod +x scripts/migrate.sh
./scripts/migrate.sh
```

If `psql` is not installed on the host, apply via Docker:

```bash
docker compose exec -T db psql -U postgres -d pike_and_pine \
  < supabase/migrations/20260727100000_initial_schema.sql
```

### 6. Run the API

```bash
cd backend
source .venv/bin/activate
uvicorn app.main:app --reload --port 8000
```

Check:

- http://localhost:8000/
- http://localhost:8000/api/v1/health
- http://localhost:8000/docs

---

## Database schema (MVP)

| Table | Purpose |
|-------|---------|
| `firms` | Accounting firm |
| `users` | Users belonging to a firm |
| `clients` | Firm clients |
| `statements` | Uploaded CSV/XLSX (PDF later) |
| `raw_transactions` | Immutable ingest rows (`raw_data` jsonb) |
| `transactions` | Processed + categorized rows + AI version stamps |
| `merchant_rules` | Learned merchant → category mappings |
| `ai_feedback` | Predicted vs final category for accuracy metrics |

**Not in MVP:** `categories` table, QBO OAuth, PDF extraction, heavy RLS.

---

## Environment variables

See:

- `backend/.env.example` — API, DB, Supabase, Anthropic, confidence thresholds
- `frontend/.env.example` — API URL + Supabase public keys (for when Next.js is added)

Never commit `.env` files.

---

## Migration policy

1. **Source of truth:** `supabase/migrations/*.sql`
2. Keep SQLAlchemy models in `backend/app/db/models/` in sync with SQL
3. Alembic is optional for later autogenerate; do not drift from SQL migrations

Same SQL files apply to local Docker Postgres **or** a Supabase project (`psql` with the Supabase connection string, or Supabase SQL editor / CLI).

---

## Pipeline (implemented in later phases)

```
CSV/XLSX upload
  → raw_transactions
  → normalize merchant
  → merchant rules
  → batched Claude (+ client industry + rules + categories)
  → confidence → auto_approved | needs_review | manual
  → human review → ai_feedback (+ optional new rule)
  → CSV export
```

QBO OAuth / sync = Phase 8 (post-MVP).

---

## Phases

| Phase | Focus |
|-------|--------|
| 1 | Auth + firm bootstrap *(next feature work)* |
| 2 | Clients |
| 3 | CSV/XLSX upload + raw ingest |
| 4 | Normalize + processed transactions |
| 5 | Rules + batched Claude + confidence + versions |
| 6 | Review dashboard |
| 7 | CSV export + AI accuracy dashboard |
| 8 | QuickBooks OAuth + sync |

---

## Useful commands

```bash
# Reset local DB
docker compose down -v && docker compose up -d
./scripts/migrate.sh

# API with reload
cd backend && source .venv/bin/activate
uvicorn app.main:app --reload --port 8000
```
