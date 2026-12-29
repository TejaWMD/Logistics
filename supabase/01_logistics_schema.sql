-- =============================================================================
-- WMD Logistics Dashboard — Database Schema
-- Project: efqktcddurpbpkcbnrgx (https://efqktcddurpbpkcbnrgx.supabase.co)
-- Safe to run multiple times (idempotent).
-- =============================================================================

-- Ensure shared updated_at trigger function exists (immutable search_path)
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- 1. Transport Invoices (one row per lorry trip or return invoice)
CREATE TABLE IF NOT EXISTS public.logistics_invoices (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transporter_code TEXT NOT NULL DEFAULT 'PNS_MAJU',
  transporter_name TEXT NOT NULL DEFAULT 'PNS Maju Enterprise (GNPM)',
  billing_month TEXT NOT NULL, -- YYYY-MM e.g. '2026-11'
  invoice_no TEXT NOT NULL,
  invoice_date DATE NOT NULL,
  route_details TEXT NOT NULL,
  states_covered TEXT[] NOT NULL DEFAULT '{}',
  record_type TEXT NOT NULL DEFAULT 'outbound'
    CHECK (record_type IN ('outbound', 'return')),
  is_excluded BOOLEAN NOT NULL DEFAULT false,
  exclusion_reason TEXT,
  invoice_amount NUMERIC(12, 2) NOT NULL DEFAULT 0,
  total_ctn INTEGER NOT NULL DEFAULT 0,
  cost_per_ctn NUMERIC(10, 4) NOT NULL DEFAULT 0,
  location_count INTEGER NOT NULL DEFAULT 0,
  has_gdn BOOLEAN NOT NULL DEFAULT true,
  has_wmd_table BOOLEAN NOT NULL DEFAULT true,
  gdn_date DATE,
  loading_date DATE,
  delivery_date DATE,
  transit_days INTEGER,
  wmd_region_tag TEXT,
  supplier_code TEXT,
  vehicle_no TEXT,
  driver_name TEXT,
  total_pallets INTEGER,
  handwritten_revision BOOLEAN NOT NULL DEFAULT false,
  audit_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT logistics_invoices_unique_key UNIQUE (transporter_code, billing_month, invoice_no)
);

CREATE INDEX IF NOT EXISTS idx_logistics_invoices_month_transporter
  ON public.logistics_invoices (billing_month, transporter_code);
CREATE INDEX IF NOT EXISTS idx_logistics_invoices_date
  ON public.logistics_invoices (invoice_date DESC);
CREATE INDEX IF NOT EXISTS idx_logistics_invoices_record_type
  ON public.logistics_invoices (record_type, is_excluded);
CREATE INDEX IF NOT EXISTS idx_logistics_invoices_states_gin
  ON public.logistics_invoices USING GIN (states_covered);

-- 2. Invoice Outlet / PO Line Items (from GDN + WMD Logistics Table)
CREATE TABLE IF NOT EXISTS public.logistics_line_items (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  invoice_id BIGINT NOT NULL REFERENCES public.logistics_invoices(id) ON DELETE CASCADE,
  transporter_code TEXT NOT NULL DEFAULT 'PNS_MAJU',
  billing_month TEXT NOT NULL,
  invoice_no TEXT NOT NULL,
  seq INTEGER NOT NULL DEFAULT 0,
  outlet_name TEXT NOT NULL,
  customer_chain TEXT NOT NULL,
  area TEXT NOT NULL DEFAULT '',
  state TEXT NOT NULL DEFAULT 'Unknown',
  ctn INTEGER NOT NULL DEFAULT 0,
  po_no TEXT,
  goods_value NUMERIC(14, 2),
  is_consignment BOOLEAN NOT NULL DEFAULT false,
  is_urgent BOOLEAN NOT NULL DEFAULT false,
  is_excluded BOOLEAN NOT NULL DEFAULT false,
  exclusion_reason TEXT,
  allocated_cost NUMERIC(12, 2) NOT NULL DEFAULT 0,
  cost_per_ctn NUMERIC(10, 4) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT logistics_line_items_inv_seq_key UNIQUE (invoice_id, seq)
);

CREATE INDEX IF NOT EXISTS idx_logistics_items_invoice_seq
  ON public.logistics_line_items (invoice_id, seq);
CREATE INDEX IF NOT EXISTS idx_logistics_items_month_state
  ON public.logistics_line_items (billing_month, state, is_excluded);
CREATE INDEX IF NOT EXISTS idx_logistics_items_chain
  ON public.logistics_line_items (customer_chain);
CREATE INDEX IF NOT EXISTS idx_logistics_items_outlet
  ON public.logistics_line_items (outlet_name);

-- 3. Saved Competitor / Comparison Quotations (Admin-managed for benchmarking)
CREATE TABLE IF NOT EXISTS public.logistics_quotations (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  quote_name TEXT NOT NULL,
  transporter_name TEXT NOT NULL,
  pricing_model TEXT NOT NULL DEFAULT 'per_ctn'
    CHECK (pricing_model IN ('per_trip', 'per_ctn', 'per_pallet', 'hybrid')),
  rates JSONB NOT NULL DEFAULT '{}'::jsonb,
  notes TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_by TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_logistics_quotations_active
  ON public.logistics_quotations (is_active, updated_at DESC);

-- 4. Updated-at triggers
DROP TRIGGER IF EXISTS trg_logistics_invoices_updated_at ON public.logistics_invoices;
CREATE TRIGGER trg_logistics_invoices_updated_at
  BEFORE UPDATE ON public.logistics_invoices
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_logistics_quotations_updated_at ON public.logistics_quotations;
CREATE TRIGGER trg_logistics_quotations_updated_at
  BEFORE UPDATE ON public.logistics_quotations
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 5. Row Level Security & Least-Privilege Grants
ALTER TABLE public.logistics_invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.logistics_line_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.logistics_quotations ENABLE ROW LEVEL SECURITY;

GRANT USAGE ON SCHEMA public TO service_role;
GRANT ALL PRIVILEGES ON TABLE public.logistics_invoices TO service_role;
GRANT ALL PRIVILEGES ON TABLE public.logistics_line_items TO service_role;
GRANT ALL PRIVILEGES ON TABLE public.logistics_quotations TO service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO service_role;

-- Invoices & line items: read-only from frontend; written by service_role / migrations
REVOKE ALL ON public.logistics_invoices FROM anon, authenticated;
GRANT SELECT ON public.logistics_invoices TO anon, authenticated;

REVOKE ALL ON public.logistics_line_items FROM anon, authenticated;
GRANT SELECT ON public.logistics_line_items TO anon, authenticated;

-- Quotations: admin dashboard can save/update/delete comparison quotations
REVOKE ALL ON public.logistics_quotations FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.logistics_quotations TO anon, authenticated;
GRANT USAGE, SELECT ON SEQUENCE public.logistics_quotations_id_seq TO anon, authenticated;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'logistics_invoices' AND policyname = 'logistics_invoices_select'
  ) THEN
    CREATE POLICY logistics_invoices_select
      ON public.logistics_invoices FOR SELECT TO anon, authenticated USING (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'logistics_line_items' AND policyname = 'logistics_line_items_select'
  ) THEN
    CREATE POLICY logistics_line_items_select
      ON public.logistics_line_items FOR SELECT TO anon, authenticated USING (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'logistics_quotations' AND policyname = 'logistics_quotations_all'
  ) THEN
    CREATE POLICY logistics_quotations_all
      ON public.logistics_quotations FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
  END IF;
END $$;
