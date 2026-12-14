-- ============================================================
-- LuchStroy Group CRM — начальная схема
-- Применяется автоматически при первом старте PostgreSQL
-- ============================================================

CREATE EXTENSION IF NOT EXISTS citext;

-- ---------- Роли и пользователи ----------
CREATE TYPE user_role AS ENUM (
  'admin','director','sales_manager','design_engineer',
  'foreman','service_engineer','dispatcher','accountant'
);

CREATE TABLE users (
  id            BIGSERIAL PRIMARY KEY,
  email         CITEXT UNIQUE NOT NULL,
  phone         VARCHAR(20),
  full_name     VARCHAR(200) NOT NULL,
  role          user_role NOT NULL DEFAULT 'sales_manager',
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  telegram_id   BIGINT UNIQUE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- Контрагенты и контакты ----------
CREATE TYPE org_type AS ENUM ('developer','general_contractor','owner','tenant','government');

CREATE TABLE organizations (
  id            BIGSERIAL PRIMARY KEY,
  inn           VARCHAR(12) UNIQUE NOT NULL,
  kpp           VARCHAR(9),
  ogrn          VARCHAR(15),
  name          VARCHAR(500) NOT NULL,
  short_name    VARCHAR(200),
  org_type      org_type NOT NULL DEFAULT 'owner',
  address_legal TEXT,
  reliability   SMALLINT CHECK (reliability BETWEEN 1 AND 5),
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE contacts (
  id              BIGSERIAL PRIMARY KEY,
  organization_id BIGINT NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  full_name       VARCHAR(200) NOT NULL,
  position        VARCHAR(200),
  phone           VARCHAR(20),
  email           CITEXT,
  is_primary      BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- Объекты ----------
CREATE TYPE site_purpose AS ENUM ('office','warehouse','production','retail','residential','mixed');
CREATE TYPE fire_category AS ENUM ('A','B','C','D','E','not_classified');

CREATE TABLE sites (
  id                  BIGSERIAL PRIMARY KEY,
  organization_id     BIGINT NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
  name                VARCHAR(300) NOT NULL,
  address             TEXT NOT NULL,
  cadastral_number    VARCHAR(50),
  area_sqm            NUMERIC(12,2),
  purpose             site_purpose,
  fire_category       fire_category NOT NULL DEFAULT 'not_classified',
  has_existing_project BOOLEAN NOT NULL DEFAULT FALSE,
  notes               TEXT,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- Воронки и этапы ----------
CREATE TYPE pipeline_kind AS ENUM ('DESIGN','INSTALL','SERVICE');

CREATE TABLE pipelines (
  id         BIGSERIAL PRIMARY KEY,
  kind       pipeline_kind UNIQUE NOT NULL,
  name       VARCHAR(100) NOT NULL,
  is_active  BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE stages (
  id           BIGSERIAL PRIMARY KEY,
  pipeline_id  BIGINT NOT NULL REFERENCES pipelines(id) ON DELETE CASCADE,
  code         VARCHAR(50) NOT NULL,
  name         VARCHAR(150) NOT NULL,
  sort_order   SMALLINT NOT NULL,
  is_final     BOOLEAN NOT NULL DEFAULT FALSE,
  is_success   BOOLEAN NOT NULL DEFAULT FALSE,
  sla_hours    INTEGER,
  UNIQUE (pipeline_id, code)
);

CREATE TABLE stage_transitions (
  pipeline_id   BIGINT NOT NULL REFERENCES pipelines(id) ON DELETE CASCADE,
  from_stage_id BIGINT NOT NULL REFERENCES stages(id) ON DELETE CASCADE,
  to_stage_id   BIGINT NOT NULL REFERENCES stages(id) ON DELETE CASCADE,
  PRIMARY KEY (pipeline_id, from_stage_id, to_stage_id)
);

-- ---------- Сделки ----------
CREATE TABLE deals (
  id             BIGSERIAL PRIMARY KEY,
  site_id        BIGINT NOT NULL REFERENCES sites(id) ON DELETE RESTRICT,
  pipeline_id    BIGINT NOT NULL REFERENCES pipelines(id) ON DELETE RESTRICT,
  stage_id       BIGINT NOT NULL REFERENCES stages(id) ON DELETE RESTRICT,
  parent_deal_id BIGINT REFERENCES deals(id) ON DELETE SET NULL,
  title          VARCHAR(300) NOT NULL,
  amount         NUMERIC(14,2),
  margin_pct     NUMERIC(5,2),
  probability    SMALLINT CHECK (probability BETWEEN 0 AND 100),
  source         VARCHAR(100),
  owner_id       BIGINT REFERENCES users(id) ON DELETE SET NULL,
  sla_deadline   TIMESTAMPTZ,
  closed_at      TIMESTAMPTZ,
  lost_reason    TEXT,
  custom_fields  JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE deal_stage_history (
  id            BIGSERIAL PRIMARY KEY,
  deal_id       BIGINT NOT NULL REFERENCES deals(id) ON DELETE CASCADE,
  from_stage_id BIGINT REFERENCES stages(id),
  to_stage_id   BIGINT NOT NULL REFERENCES stages(id),
  changed_by    BIGINT REFERENCES users(id),
  changed_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  comment       TEXT
);

-- ---------- Материалы и сметы ----------
CREATE TABLE materials (
  id         BIGSERIAL PRIMARY KEY,
  sku        VARCHAR(50) UNIQUE,
  name       VARCHAR(500) NOT NULL,
  unit       VARCHAR(20) NOT NULL,
  category   VARCHAR(100),
  is_zip     BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TYPE estimate_status AS ENUM ('draft','review','approved','rejected');

CREATE TABLE estimates (
  id             BIGSERIAL PRIMARY KEY,
  deal_id        BIGINT NOT NULL REFERENCES deals(id) ON DELETE CASCADE,
  version        INTEGER NOT NULL DEFAULT 1,
  status         estimate_status NOT NULL DEFAULT 'draft',
  total_material NUMERIC(14,2) NOT NULL DEFAULT 0,
  total_labor    NUMERIC(14,2) NOT NULL DEFAULT 0,
  total          NUMERIC(14,2) GENERATED ALWAYS AS (total_material + total_labor) STORED,
  created_by     BIGINT REFERENCES users(id),
  approved_by    BIGINT REFERENCES users(id),
  approved_at    TIMESTAMPTZ,
  notes          TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (deal_id, version)
);

CREATE TABLE estimate_items (
  id          BIGSERIAL PRIMARY KEY,
  estimate_id BIGINT NOT NULL REFERENCES estimates(id) ON DELETE CASCADE,
  material_id BIGINT REFERENCES materials(id) ON DELETE SET NULL,
  name        VARCHAR(500) NOT NULL,
  unit        VARCHAR(20) NOT NULL,
  quantity    NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit_price  NUMERIC(12,2) NOT NULL CHECK (unit_price >= 0),
  kind        VARCHAR(20) NOT NULL CHECK (kind IN ('material','labor')),
  sort_order  SMALLINT NOT NULL DEFAULT 0
);

-- ---------- Договоры и документы ----------
CREATE TYPE contract_kind AS ENUM ('design','install','service','mixed');
CREATE TYPE contract_status AS ENUM ('draft','signed','active','closed','terminated');

CREATE TABLE contracts (
  id            BIGSERIAL PRIMARY KEY,
  deal_id       BIGINT NOT NULL REFERENCES deals(id) ON DELETE RESTRICT,
  number        VARCHAR(50) UNIQUE NOT NULL,
  kind          contract_kind NOT NULL,
  status        contract_status NOT NULL DEFAULT 'draft',
  amount        NUMERIC(14,2) NOT NULL,
  signed_at     DATE,
  starts_at     DATE,
  ends_at       DATE,
  payment_terms JSONB,
  scan_url      TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE documents (
  id          BIGSERIAL PRIMARY KEY,
  contract_id BIGINT REFERENCES contracts(id) ON DELETE CASCADE,
  deal_id     BIGINT REFERENCES deals(id) ON DELETE CASCADE,
  doc_type    VARCHAR(50) NOT NULL,
  number      VARCHAR(50),
  file_url    TEXT NOT NULL,
  signed_at   DATE,
  edo_status  VARCHAR(30),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (contract_id IS NOT NULL OR deal_id IS NOT NULL)
);

-- ---------- Сервисные заявки (ТО) ----------
CREATE TYPE ticket_kind AS ENUM ('planned','emergency','warranty');
CREATE TYPE ticket_status AS ENUM ('new','dispatched','on_site','diagnostics','approval','in_progress','closed','cancelled');
CREATE TYPE ticket_priority AS ENUM ('low','normal','high','critical');

CREATE TABLE tickets (
  id           BIGSERIAL PRIMARY KEY,
  site_id      BIGINT NOT NULL REFERENCES sites(id) ON DELETE RESTRICT,
  contract_id  BIGINT REFERENCES contracts(id) ON DELETE SET NULL,
  kind         ticket_kind NOT NULL,
  status       ticket_status NOT NULL DEFAULT 'new',
  priority     ticket_priority NOT NULL DEFAULT 'normal',
  description  TEXT,
  assignee_id  BIGINT REFERENCES users(id) ON DELETE SET NULL,
  sla_deadline TIMESTAMPTZ,
  closed_at    TIMESTAMPTZ,
  resolution   TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE ticket_events (
  id         BIGSERIAL PRIMARY KEY,
  ticket_id  BIGINT NOT NULL REFERENCES tickets(id) ON DELETE CASCADE,
  event_type VARCHAR(50) NOT NULL,
  payload    JSONB,
  created_by BIGINT REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE service_schedule (
  id             BIGSERIAL PRIMARY KEY,
  contract_id    BIGINT NOT NULL REFERENCES contracts(id) ON DELETE CASCADE,
  site_id        BIGINT NOT NULL REFERENCES sites(id) ON DELETE CASCADE,
  periodicity    VARCHAR(20) NOT NULL CHECK (periodicity IN ('monthly','quarterly','semiannual','annual')),
  next_due_date  DATE NOT NULL,
  last_done_date DATE,
  is_active      BOOLEAN NOT NULL DEFAULT TRUE
);

-- ---------- Тендеры ----------
CREATE TABLE tenders (
  id            BIGSERIAL PRIMARY KEY,
  deal_id       BIGINT NOT NULL REFERENCES deals(id) ON DELETE CASCADE,
  platform      VARCHAR(100),
  nmck          NUMERIC(14,2),
  bid_security  NUMERIC(14,2),
  submission_dl TIMESTAMPTZ NOT NULL,
  result        VARCHAR(30),
  checklist     JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- Склад ----------
CREATE TABLE warehouses (
  id      BIGSERIAL PRIMARY KEY,
  name    VARCHAR(200) NOT NULL,
  address TEXT
);

CREATE TABLE stock_movements (
  id           BIGSERIAL PRIMARY KEY,
  material_id  BIGINT NOT NULL REFERENCES materials(id) ON DELETE RESTRICT,
  warehouse_id BIGINT NOT NULL REFERENCES warehouses(id) ON DELETE RESTRICT,
  quantity     NUMERIC(12,3) NOT NULL,
  ticket_id    BIGINT REFERENCES tickets(id) ON DELETE SET NULL,
  deal_id      BIGINT REFERENCES deals(id) ON DELETE SET NULL,
  comment      TEXT,
  created_by   BIGINT REFERENCES users(id),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- Аудит и уведомления ----------
CREATE TABLE audit_log (
  id          BIGSERIAL PRIMARY KEY,
  user_id     BIGINT REFERENCES users(id) ON DELETE SET NULL,
  entity_type VARCHAR(50) NOT NULL,
  entity_id   BIGINT NOT NULL,
  action      VARCHAR(20) NOT NULL,
  diff        JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE notifications (
  id         BIGSERIAL PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  kind       VARCHAR(50) NOT NULL,
  payload    JSONB NOT NULL,
  is_read    BOOLEAN NOT NULL DEFAULT FALSE,
  channel    VARCHAR(20) NOT NULL DEFAULT 'inapp',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- Индексы ----------
CREATE INDEX idx_sites_org          ON sites(organization_id);
CREATE INDEX idx_deals_site         ON deals(site_id);
CREATE INDEX idx_deals_pipeline     ON deals(pipeline_id, stage_id);
CREATE INDEX idx_deals_owner        ON deals(owner_id);
CREATE INDEX idx_deals_sla          ON deals(sla_deadline) WHERE closed_at IS NULL;
CREATE INDEX idx_tickets_site       ON tickets(site_id);
CREATE INDEX idx_tickets_status     ON tickets(status) WHERE status <> 'closed';
CREATE INDEX idx_tickets_assignee   ON tickets(assignee_id);
CREATE INDEX idx_tickets_sla        ON tickets(sla_deadline) WHERE closed_at IS NULL;
CREATE INDEX idx_audit_entity       ON audit_log(entity_type, entity_id, created_at);
CREATE INDEX idx_stock_mat          ON stock_movements(material_id, warehouse_id);
CREATE INDEX idx_schedule_due       ON service_schedule(next_due_date) WHERE is_active;
CREATE INDEX idx_deals_custom       ON deals USING GIN (custom_fields);

-- ---------- Последовательности для номеров ----------
CREATE SEQUENCE seq_contract_number START 1;
CREATE SEQUENCE seq_ticket_number   START 1;

-- ---------- Триггер updated_at ----------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_deals_updated   BEFORE UPDATE ON deals   FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_sites_updated   BEFORE UPDATE ON sites   FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_tickets_updated BEFORE UPDATE ON tickets FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_users_updated   BEFORE UPDATE ON users   FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------- История переходов сделки ----------
CREATE OR REPLACE FUNCTION log_deal_stage_change() RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.stage_id IS DISTINCT FROM OLD.stage_id THEN
    INSERT INTO deal_stage_history(deal_id, from_stage_id, to_stage_id)
    VALUES (NEW.id, OLD.stage_id, NEW.stage_id);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_deal_stage_change AFTER UPDATE ON deals
  FOR EACH ROW EXECUTE FUNCTION log_deal_stage_change();

-- ---------- Аналитические представления ----------
CREATE MATERIALIZED VIEW mv_pipeline_funnel AS
SELECT
  p.kind        AS pipeline,
  st.code       AS stage,
  st.name       AS stage_name,
  st.sort_order AS sort_order,
  COUNT(DISTINCT d.id)            AS deals_count,
  COALESCE(SUM(d.amount), 0)      AS total_amount
FROM deals d
JOIN pipelines p ON p.id = d.pipeline_id
JOIN stages    st ON st.id = d.stage_id
GROUP BY p.kind, st.code, st.name, st.sort_order;

CREATE UNIQUE INDEX ON mv_pipeline_funnel(pipeline, stage);

CREATE MATERIALIZED VIEW mv_site_ltv AS
SELECT
  s.id                                       AS site_id,
  s.name                                     AS site_name,
  COALESCE(SUM(CASE WHEN p.kind IN ('DESIGN','INSTALL') THEN c.amount END), 0) AS project_revenue,
  COALESCE(SUM(CASE WHEN p.kind = 'SERVICE' THEN c.amount END), 0)             AS service_revenue
FROM sites s
LEFT JOIN deals    d ON d.site_id = s.id
LEFT JOIN contracts c ON c.deal_id = d.id AND c.status IN ('signed','active','closed')
LEFT JOIN pipelines p ON p.id = d.pipeline_id
GROUP BY s.id, s.name;

CREATE UNIQUE INDEX ON mv_site_ltv(site_id);