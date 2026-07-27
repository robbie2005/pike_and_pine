-- Pike & Pine MVP initial schema
-- Source of truth for Postgres (Supabase or local Docker).
-- Apply with: psql $DATABASE_URL -f supabase/migrations/20260727100000_initial_schema.sql
-- Or via Supabase CLI: supabase db push

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ---------------------------------------------------------------------------
-- Firms
-- ---------------------------------------------------------------------------
CREATE TABLE firms (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Users (app profile; id may match auth provider subject later)
-- ---------------------------------------------------------------------------
CREATE TABLE users (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    firm_id     UUID REFERENCES firms(id) ON DELETE SET NULL,
    email       TEXT NOT NULL UNIQUE,
    role        TEXT NOT NULL DEFAULT 'owner'
                CHECK (role IN ('owner', 'accountant')),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_users_firm_id ON users(firm_id);

-- ---------------------------------------------------------------------------
-- Clients
-- ---------------------------------------------------------------------------
CREATE TABLE clients (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    firm_id     UUID NOT NULL REFERENCES firms(id) ON DELETE CASCADE,
    name        TEXT NOT NULL,
    industry    TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_clients_firm_id ON clients(firm_id);

-- ---------------------------------------------------------------------------
-- Statements (uploaded bank files)
-- ---------------------------------------------------------------------------
CREATE TABLE statements (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    client_id         UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
    filename          TEXT NOT NULL,
    storage_path      TEXT NOT NULL,
    file_type         TEXT NOT NULL
                      CHECK (file_type IN ('csv', 'xlsx', 'pdf')),
    status            TEXT NOT NULL DEFAULT 'uploaded'
                      CHECK (status IN (
                          'uploaded',
                          'extracting',
                          'extracted',
                          'categorizing',
                          'ready',
                          'failed'
                      )),
    error_message     TEXT,
    -- Processing provenance (set when pipeline runs)
    ai_model_version  TEXT,
    prompt_version    TEXT,
    processed_at      TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_statements_client_id ON statements(client_id);
CREATE INDEX idx_statements_status ON statements(status);

-- ---------------------------------------------------------------------------
-- Raw transactions (immutable ingest layer for AI debugging / reprocessing)
-- ---------------------------------------------------------------------------
CREATE TABLE raw_transactions (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    statement_id  UUID NOT NULL REFERENCES statements(id) ON DELETE CASCADE,
    raw_data      JSONB NOT NULL,
    row_index     INTEGER,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_raw_transactions_statement_id ON raw_transactions(statement_id);

-- ---------------------------------------------------------------------------
-- Processed transactions
-- ---------------------------------------------------------------------------
CREATE TABLE transactions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    statement_id         UUID NOT NULL REFERENCES statements(id) ON DELETE CASCADE,
    raw_transaction_id   UUID REFERENCES raw_transactions(id) ON DELETE SET NULL,
    date                 DATE NOT NULL,
    merchant             TEXT,              -- normalized merchant name
    merchant_raw         TEXT,              -- pre-normalization
    description          TEXT,              -- cleaned description
    raw_description      TEXT,              -- original description text
    amount               NUMERIC(12, 2) NOT NULL,
    category             TEXT,              -- fixed list string (no categories table)
    confidence           NUMERIC(4, 3),     -- 0.000 – 1.000
    ai_reason            TEXT,
    review_status        TEXT NOT NULL DEFAULT 'needs_review'
                         CHECK (review_status IN (
                             'auto_approved',
                             'needs_review',
                             'manual',
                             'approved',
                             'rejected'
                         )),
    approved             BOOLEAN NOT NULL DEFAULT false,
    source               TEXT NOT NULL DEFAULT 'ai'
                         CHECK (source IN ('ai', 'rule', 'manual')),
    -- Version tracking for accuracy analysis across prompt/model changes
    ai_model_version     TEXT,
    prompt_version       TEXT,
    pipeline_version     TEXT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_transactions_statement_id ON transactions(statement_id);
CREATE INDEX idx_transactions_review_status ON transactions(review_status);
CREATE INDEX idx_transactions_approved ON transactions(approved);
CREATE INDEX idx_transactions_merchant ON transactions(merchant);

-- ---------------------------------------------------------------------------
-- Merchant rules (learning from accountant corrections)
-- ---------------------------------------------------------------------------
CREATE TABLE merchant_rules (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    firm_id            UUID NOT NULL REFERENCES firms(id) ON DELETE CASCADE,
    client_id          UUID REFERENCES clients(id) ON DELETE CASCADE, -- NULL = firm-wide
    merchant_pattern   TEXT NOT NULL,
    category           TEXT NOT NULL,
    created_by         UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    -- One rule per pattern scope (firm-wide or per-client)
    UNIQUE NULLS NOT DISTINCT (firm_id, client_id, merchant_pattern)
);

CREATE INDEX idx_merchant_rules_firm_id ON merchant_rules(firm_id);
CREATE INDEX idx_merchant_rules_pattern ON merchant_rules(firm_id, merchant_pattern);

-- ---------------------------------------------------------------------------
-- AI feedback (accuracy moat: predicted vs final after human review)
-- ---------------------------------------------------------------------------
CREATE TABLE ai_feedback (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    transaction_id        UUID NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
    predicted_category    TEXT,
    final_category        TEXT NOT NULL,
    correct               BOOLEAN NOT NULL,
    confidence            NUMERIC(4, 3),
    ai_model_version      TEXT,
    prompt_version        TEXT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_ai_feedback_transaction_id ON ai_feedback(transaction_id);
CREATE INDEX idx_ai_feedback_correct ON ai_feedback(correct);
CREATE INDEX idx_ai_feedback_versions ON ai_feedback(prompt_version, ai_model_version);

-- ---------------------------------------------------------------------------
-- updated_at trigger for transactions
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER transactions_set_updated_at
    BEFORE UPDATE ON transactions
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();
