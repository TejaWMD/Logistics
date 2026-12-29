-- =============================================================================
-- WMD Logistics Dashboard — All-in-One Setup (Schema + Oct 2026 + Nov 2026)
-- Target Project: efqktcddurpbpkcbnrgx (https://efqktcddurpbpkcbnrgx.supabase.co)
-- Safe to re-run (idempotent).
-- =============================================================================

BEGIN;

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

-- =============================================================================
-- WMD Logistics Dashboard — Seed Data: PNS Maju Enterprise (OCT 2026)
-- Scope: Johor, Negeri Sembilan & Melaka (plus Separate Returns & Exclusions)
-- Idempotent: deletes & reinserts PNS_MAJU / 2026-10 cleanly.
-- =============================================================================


DELETE FROM public.logistics_invoices WHERE transporter_code = 'PNS_MAJU' AND billing_month = '2026-10';

-- Invoice #1026 (2026-10-03) — WMD TO KL TO NEGERI SEMBILAN TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1026', '2026-10-03',
    'WMD TO KL TO NEGERI SEMBILAN TO MELAKA TO JOHOR', '{"Johor","Kuala Lumpur","Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    2200.0, 405, 5.4321, 14,
    true, true, '2026-10-05', '2026-10-05', '2026-10-08', 3,
    'JB', 'GNPM KGE 2ND', 'KGE7378', 'V.Munis', 5,
    false, 'Exact 405 CTN & RM 53,567.22 match across 2-page GDN (5 PLT) and WMD Table (14 loc, scanned upside down). WMD Table footer prints ''SUPPORT URGENT SHIPMENT'' (justification note for 2nd lorry at RM 5.43/ctn). P1 invoice date is 03/10/2026 while GDN & WMD loading date is 05/10/2026. State breakdown: 246 ctn Johor + 50 ctn Negeri Sembilan + 109 ctn Kuala Lumpur (0 ctn Melaka despite route label).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 1, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 48, '26092819', 9202.32, false, false, false, NULL::text, 260.74, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 2, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 33, '26092806', 2869.14, false, false, false, NULL::text, 179.26, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 3, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 5, '26092974', 974.4, false, false, false, NULL::text, 27.16, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 4, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 15, '26092977', 1753.2, false, false, false, NULL::text, 81.48, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 5, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 8, '26093340', 490.08, false, false, false, NULL::text, 43.46, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 6, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 18, '26093136', 3303.04, false, false, false, NULL::text, 97.78, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 7, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 32, '26093135', 4899.4, false, false, false, NULL::text, 173.83, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 8, 'ECONSAVE 10030 TPK', 'ECONSAVE', 'KULAI', 'Johor', 9, '10030-6126045368', 1224.64, false, false, false, NULL::text, 48.89, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 9, 'ECONSAVE 10027 SN', 'ECONSAVE', 'SENAI', 'Johor', 27, '10027-6126046510', 2331.8, false, false, false, NULL::text, 146.67, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 10, 'ECONSAVE 10116 TP/AP', 'ECONSAVE', 'KANGKAR PULAI', 'Johor', 2, '10116-6126041532', 360.8, false, false, false, NULL::text, 10.86, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 11, 'ECONSAVE 10086 TRT', 'ECONSAVE', 'TERATAI', 'Johor', 15, '10086-6126046157', 1845.8, false, false, false, NULL::text, 81.48, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 12, 'TF NUSA BESTARI', 'TF VALUE-MART', 'NUSA BESTARI', 'Johor', 17, '16632', NULL::numeric, true, false, false, NULL::text, 92.35, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 13, 'MASLEE KEMPAS', 'MASLEE', 'KEMPAS', 'Johor', 4, '26091064', 501.36, false, false, false, NULL::text, 21.73, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 14, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 35, '26093099', 4598.4, false, false, false, NULL::text, 190.12, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 15, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 66, '26093556', 10077.92, false, false, false, NULL::text, 358.52, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 16, 'ECONSAVE 10063 PJ', 'ECONSAVE', 'MASAI', 'Johor', 9, '10063-6126047704', 1074.92, false, false, false, NULL::text, 48.89, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 17, 'ECONSAVE 10032 DJ', 'ECONSAVE', 'KOTA TINGGI', 'Johor', 20, '10032-6126046030', 2203.24, false, false, false, NULL::text, 108.64, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 18, 'TARGET PONTIAN', 'TARGET', 'PONTIAN', 'Johor', 8, '26093195', 1096.52, false, false, false, NULL::text, 43.46, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 19, 'TARGET BENUT', 'TARGET', 'BENUT', 'Johor', 26, '26092051', 3676.68, false, false, false, NULL::text, 141.23, 5.4321 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1026', 20, 'ECONSAVE 10046 SR', 'ECONSAVE', 'SIMPANG RENGGAM', 'Johor', 8, '10046-6126046409', 1083.56, false, false, false, NULL::text, 43.46, 5.4321 FROM ins;

-- Invoice #1028 (2026-10-07) — WMD TO KL TO NEGERI SEMBILAN TO MELAKA
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1028', '2026-10-07',
    'WMD TO KL TO NEGERI SEMBILAN TO MELAKA', '{"Johor","Kuala Lumpur","Melaka","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 403, 4.4665, 23,
    true, true, '2026-10-07', '2026-10-07', '2026-10-13', 6,
    'KL', 'GNPM JYE 1ST', 'JYE7378', 'Thanga', 5,
    false, 'Exact 403 CTN & RM 56,755.48 match across 3-page GDN (5 PLT; GDN p3 sender acknowledgement blank) and WMD Table (23 loc, scanned upside down). Route says WMD TO KL TO NEGERI SEMBILAN TO MELAKA (WMD tag ''KL'', RM 1800), yet actually delivered 117 ctn Johor (Kluang, Yong Peng, Labis, Bkt Gambir, Muar) + 59 ctn Melaka + 145 ctn Selangor + 82 ctn Kuala Lumpur (0 ctn Negeri Sembilan). Goods value pasted in PO column on row 9 (CS BROTHERS: 5130.32) and row 22 (HOCK MEI: 4588.96). Small red-ink mark ''6/'' above last digits of GDN row 2 PO 10043-6126049709. Row 13 TFP MERDEKA 118 has blank area (Kuala Lumpur).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 1, 'TARGET KLUANG', 'TARGET', 'KLUANG', 'Johor', 11, '26091680', 1781.12, false, false, false, NULL::text, 49.13, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 2, 'ECONSAVE 10043 KLU', 'ECONSAVE', 'KLUANG', 'Johor', 11, '10043-6126049709', 1249.44, false, false, false, NULL::text, 49.13, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 3, 'TARGET YONG PENG', 'TARGET', 'YONG PENG', 'Johor', 19, '26092905', 2896.06, false, false, false, NULL::text, 84.86, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 4, 'STAR GROCER', 'STAR', 'RAWANG', 'Selangor', 3, '26090784', 351.52, false, false, false, NULL::text, 13.4, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 5, 'ECONSAVE 10047 DD', 'ECONSAVE', 'DAMANSARA DAMAI', 'Selangor', 33, '10047-6126043184', 6006.36, false, false, false, NULL::text, 147.39, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 6, 'ST ROSYAM TMN EHSAN', 'ST ROSYAM', 'TMN EHSAN', 'Kuala Lumpur', 17, '26100019', 2515.56, false, false, false, NULL::text, 75.93, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 7, 'ST ROSYAM TMN EHSAN', 'ST ROSYAM', 'TMN EHSAN', 'Kuala Lumpur', 6, '26093836', 608.68, false, false, false, NULL::text, 26.8, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 8, 'ECONSAVE 10010 BL', 'ECONSAVE', 'BELAKONG', 'Selangor', 23, '10010-6126047017', 4388.76, false, false, false, NULL::text, 102.73, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 9, 'CS BROTHERS', 'CS BROTHERS', 'DAMAI PERDANA', 'Kuala Lumpur', 28, '5130.32', 5130.32, false, false, false, NULL::text, 125.06, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 10, 'TF', 'TF VALUE-MART', 'CONNAUGHT', 'Kuala Lumpur', 13, '16661', NULL::numeric, true, false, false, NULL::text, 58.06, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 11, 'KEWINGSTON', 'KENSINGTON', 'CHERAS', 'Kuala Lumpur', 7, '26100338', 1182.0, false, false, false, NULL::text, 31.27, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 12, 'NSK AMPANG', 'NSK', 'AMPANG', 'Selangor', 28, '633810', 4131.3, false, false, false, NULL::text, 125.06, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 13, 'TFP MERDEKA 118', 'TFP', '', 'Kuala Lumpur', 5, '2610-05232', 1180.8, false, false, false, NULL::text, 22.33, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 14, 'KEWINGSTON SAMA SQUARE', 'KENSINGTON', 'SAMA SQUARE', 'Kuala Lumpur', 4, '26080550', 910.32, false, false, false, NULL::text, 17.87, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 15, 'KEWINGSTON SAMA SQUARE', 'KENSINGTON', 'SAMA SQUARE', 'Kuala Lumpur', 2, '26090843', 191.88, false, false, false, NULL::text, 8.93, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 16, 'TF BAJET LABIS', 'TF VALUE-MART', 'BAJET LABIS', 'Johor', 2, '16648', NULL::numeric, true, false, false, NULL::text, 8.93, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 17, 'ECONSAVE 10055 GB', 'ECONSAVE', 'GAMBIR', 'Johor', 10, '10055-6126043578', 1654.24, false, false, false, NULL::text, 44.67, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 18, 'ECONSAVE 10078 BKR', 'ECONSAVE', 'MUAR', 'Johor', 25, '10078-6126047019', 4009.68, false, false, false, NULL::text, 111.66, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 19, 'ECONSAVE 10078 BKR', 'ECONSAVE', 'MUAR', 'Johor', 27, '10078-6126045467', 4308.0, false, false, false, NULL::text, 120.6, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 20, 'TF MUAR', 'TF VALUE-MART', 'MUAR', 'Johor', 8, '16650', NULL::numeric, true, false, false, NULL::text, 35.73, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 21, 'ECONSAVE 10016 MU', 'ECONSAVE', 'MUAR', 'Johor', 4, '10016-6126044746', 747.36, false, false, false, NULL::text, 17.87, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 22, 'HOCK MEI', 'HOCK', 'TMN MEDAN', 'Selangor', 58, '4588.96', 4588.96, false, false, false, NULL::text, 259.06, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 23, 'BIG 10 BUKIT BARU', 'BIG 10', 'BUKIT BARU', 'Melaka', 17, '2044712', 2210.48, false, false, false, NULL::text, 75.93, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 24, 'ECONSAVE 10006 ML', 'ECONSAVE', 'BALAI PANJANG', 'Melaka', 4, '10006-6126040745', 751.2, false, false, false, NULL::text, 17.87, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 25, 'NSK TEKNOLOGI', 'NSK', 'MELAKA', 'Melaka', 14, '1609365', 2471.88, false, false, false, NULL::text, 62.53, 4.4665 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1028', 26, 'ECONSAVE 10035 SU', 'ECONSAVE', 'SG UDANG', 'Melaka', 24, '10035-6126045400', 3489.56, false, false, false, NULL::text, 107.2, 4.4665 FROM ins;

-- Invoice #1029 (2026-10-10) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1029', '2026-10-10',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Kuala Lumpur","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 369, 4.878, 11,
    true, false, '2026-10-10', NULL, NULL, NULL,
    NULL, 'GNPM KGE 1ST KL', 'KGE7378', 'V.Munis', NULL,
    false, 'INCOMPLETE SCAN (-67 CTN vs P1 369 CTN): Only GDN Page 1 (rows 1-11 = 302 CTN across 10 unique outlets) is present; GDN Page 2 (row 12+, remaining 67 CTN, totals & pallets) and WMD Logistics Table are missing from the PDF, so goods_value, loading_date, delivery_date, wmd_region_tag, and total_pallets are unavailable. Visible rows: 57 ctn Negeri Sembilan (TFP Myra Nilai 1, Zemart Mantin 56) + 214 ctn Selangor + 31 ctn Kuala Lumpur. Row 6 area printed as ''JNL REKO'' (typo for JLN REKO). Faint bleed-through on page_023.jpg is recycled paper from #1028 GDN p2.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 1, 'ECONSAVE 10010 BL', 'ECONSAVE', 'BALAKONG', 'Selangor', 6, '10010-6126047211', NULL::numeric, false, false, false, NULL::text, 29.27, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 2, 'ECONSAVE 10112 SC', 'ECONSAVE', 'SOUTH CITY', 'Selangor', 8, '10112-6126043143', NULL::numeric, false, false, false, NULL::text, 39.02, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 3, 'ECONSAVE 10112 SC', 'ECONSAVE', 'SOUTH CITY', 'Selangor', 4, '10112-6126042975', NULL::numeric, false, false, false, NULL::text, 19.51, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 4, 'HNJ FOOD SUPPLY', 'HNJ', 'BANGSAR', 'Kuala Lumpur', 31, '04267', NULL::numeric, false, false, false, NULL::text, 151.22, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 5, 'BILLION', 'BILLION', 'BANGI', 'Selangor', 14, '149499', NULL::numeric, false, false, false, NULL::text, 68.29, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 6, 'ECONSAVE 10042 BG', 'ECONSAVE', 'JNL REKO', 'Selangor', 16, '10042-6126047612', NULL::numeric, false, false, false, NULL::text, 78.05, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 7, 'ECONSAVE 10084 RC', 'ECONSAVE', 'RINCHING', 'Selangor', 6, '10084-6126044342', NULL::numeric, false, false, false, NULL::text, 29.27, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 8, 'TFP MYRA NILAI', 'TFP', 'MYRA NILAI', 'Negeri Sembilan', 1, '2610-22433', NULL::numeric, false, false, false, NULL::text, 4.88, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 9, 'ZEMART MANTIN', 'ZEMART', 'MANTIN', 'Negeri Sembilan', 56, '52368', NULL::numeric, false, false, false, NULL::text, 273.17, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 10, 'ST ROSYAM SEMENYIH', 'ST ROSYAM', 'SEMENYIH', 'Selangor', 56, '26100301', NULL::numeric, false, false, false, NULL::text, 273.17, 4.878 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1029', 11, 'ST ROSYAM SHAH ALAM', 'ST ROSYAM', 'SHAH ALAM', 'Selangor', 104, '26100707', NULL::numeric, false, false, false, NULL::text, 507.32, 4.878 FROM ins;

-- Invoice #1034 (2026-10-12) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1034', '2026-10-12',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    1800.0, 485, 3.7113, 7,
    true, true, '2026-10-12', '2026-10-12', '2026-10-15', 3,
    'KL', 'GNPM PPA MELAKA', 'PPA5702', 'Mirzan', 8,
    false, 'Exact 485 ctn match (7 loc, RM 1800, RM 3.71/ctn). 100% Negeri Sembilan: 355 ctn 99 Chembong (excluded) + 130 ctn NS outlets.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 1, '99 CHEMBONG', '99 SPEEDMART', 'CHEMBONG', 'Negeri Sembilan', 355, '01282563', 22855.2, false, false, true, '99 Speedmart', 1317.53, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 2, 'B FAMILY REMBAU', 'FAMILY STORE', 'REMBAU', 'Negeri Sembilan', 72, '59455', 7248.96, false, false, false, NULL::text, 267.22, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 3, 'ECONSAVE 10095 LKT', 'ECONSAVE', 'PORT DICKSON', 'Negeri Sembilan', 17, '10095-6126042438', 2518.16, false, false, false, NULL::text, 63.09, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 4, 'ECONSAVE 10095 LKT', 'ECONSAVE', 'PORT DICKSON', 'Negeri Sembilan', 4, '10095-6126042624', 603.84, false, false, false, NULL::text, 14.85, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 5, 'ECONSAVE 10105 PDI', 'ECONSAVE', 'PORT DICKSON', 'Negeri Sembilan', 15, '10105-6126041200', 2006.92, false, false, false, NULL::text, 55.67, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 6, 'ECONSAVE 10105 PDI', 'ECONSAVE', 'PORT DICKSON', 'Negeri Sembilan', 3, '10105-6126041931', 452.88, false, false, false, NULL::text, 11.13, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 7, 'TF PORT DICKSON', 'TF VALUE-MART', 'PORT DICKSON', 'Negeri Sembilan', 9, 'DO-16713', NULL::numeric, true, false, false, NULL::text, 33.4, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 8, 'TF PORT DICKSON', 'TF VALUE-MART', 'PORT DICKSON', 'Negeri Sembilan', 2, 'DO-16711', NULL::numeric, true, false, false, NULL::text, 7.42, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 9, 'ECONSAVE 10033 FH', 'ECONSAVE', 'FOREST HEIGHTS', 'Negeri Sembilan', 4, '10033-6126043785', 603.84, false, false, false, NULL::text, 14.85, 3.7113 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1034', 10, 'ECONSAVE 10121 APG', 'ECONSAVE', 'AMPANGAN', 'Negeri Sembilan', 4, '10121-6126029512', 603.84, false, false, false, NULL::text, 14.85, 3.7113 FROM ins;

-- Invoice #1038 (2026-10-13) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1038', '2026-10-13',
    'WMD TO MELAKA TO JOHOR', '{"Johor","Selangor"}'::text[], 'outbound', false, NULL,
    2200.0, 1342, 1.6393, 7,
    true, true, '2026-10-14', '2026-10-14', '2026-10-16', 2,
    'JB', 'GNPM', 'KGE7378', 'V.Munis', 12,
    false, 'Exact 1342 ctn match (7 loc, RM 2200, RM 1.64/ctn). Mixed lorry containing 1,233 ctn Eco Shop Jementah (excluded) + 89 ctn Johor outlets + 20 ctn DC Tasco Shah Alam.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 1, 'BIG 10 TANGKAK', 'BIG 10', 'TANGKAK', 'Johor', 19, '3028280', 2535.96, false, false, false, NULL::text, 31.15, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 2, 'TF TANGKAK', 'TF VALUE-MART', 'TANGKAK', 'Johor', 9, '16781 & 16783', NULL::numeric, true, false, false, NULL::text, 14.75, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 3, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 39, '26100234', 6139.76, false, false, false, NULL::text, 63.93, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 4, 'ECONSAVE 10057 SEGAMAT', 'ECONSAVE', 'SEGAMAT', 'Johor', 3, '6126044178', 452.88, false, false, false, NULL::text, 4.92, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 5, 'BIG 10 SEGAMAT', 'BIG 10', 'SEGAMAT', 'Johor', 19, '1059874', 3058.44, false, false, false, NULL::text, 31.15, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 6, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 39, '48978', 2527.2, false, false, true, 'Eco Shop', 63.93, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 7, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 1194, '49627', 72216.0, false, false, true, 'Eco Shop', 1957.38, 1.6393 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1038', 8, 'DC TASCO SHAH ALAM', 'DC TASCO', 'SHAH ALAM', 'Selangor', 20, '1005527', 2880.96, false, false, false, NULL::text, 32.79, 1.6393 FROM ins;

-- Invoice #1039 (2026-10-13) — WMD TO JOHOR TO 99 SPEEDMART
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1039', '2026-10-13',
    'WMD TO JOHOR TO 99 SPEEDMART', '{"Johor","Melaka"}'::text[], 'outbound', true, '99 Speedmart',
    2200.0, 535, 4.1121, 2,
    true, true, '2026-10-13', '2026-10-13', '2026-10-16', 3,
    'JB', 'GNPM 40FT JB 2ND', 'KAH9968', 'Yazid', 5,
    false, 'EXCLUDED: 100% 99 Speedmart (280 ctn 99 Merlimau Melaka + 255 ctn 99 Yong Peng Johor). Cost audit: Page 1 summary lists RM 2,000 vs RM 2,200 on Invoice & WMD Table.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1039', 1, '99 MERLIMAU', '99 SPEEDMART', 'MERLIMAU', 'Melaka', 280, '01282567', 18746.4, false, false, true, '99 Speedmart', 1151.4, 4.1121 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1039', 2, '99 YONG PENG', '99 SPEEDMART', 'YONG PENG', 'Johor', 255, '01282559', 23150.4, false, false, true, '99 Speedmart', 1048.6, 4.1121 FROM ins;

-- Invoice #1042 (2026-10-13) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1042', '2026-10-13',
    'WMD TO MELAKA TO JOHOR', '{"Johor","Negeri Sembilan","Pahang"}'::text[], 'outbound', false, NULL,
    2200.0, 481, 4.5738, 17,
    true, true, '2026-10-19', '2026-10-19', '2026-10-23', 4,
    'JB', 'GNPM VBL JB', 'VBL7369', 'Kalaiarasu', 8,
    true, 'Exact CTN match: 24 printed rows (473 CTN, RM 66,377.52) + 2 handwritten urgent additions (+8 CTN: Econsave Masai 3 CTN PO 10063-6126048708, ST Rosyam Tampoi 5 CTN SAMPLE) = 481 CTN (matches P1 481 CTN; Cost RM 2200, WMD Cost/CTN revised 4.65 -> 4.57). CROSSED-OUT ROW: GDN p3 (page_068.jpg) row 27 ''ST ROSYAM | TAMPOI | 31 CTN+ | 101949'' struck through in green pen as duplicate of row 14 (ST Rosyam Tampoi 31 CTN PO 26100949, annotated ''101949'' in red pen on page_067.jpg); WMD green note correspondingly crossed out ''39'' -> ''8 CTN''. WMD Table (page_069.jpg) scanned 180° upside down. Date mismatch: P1 dated 13/10/2026 while GDN & WMD dated 19/10/2026. Route mismatch: P1 says ''WMD TO MELAKA TO JOHOR'', actual active items are 466 CTN Johor + 8 CTN Pahang (Econsave 10073 TRI Triang) + 7 CTN Negeri Sembilan (Econsave 10024 BH Bahau), 0 CTN Melaka.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 1, 'ECONSAVE 10030 TPK', 'ECONSAVE', 'KULAI', 'Johor', 6, '10030-6126047367', 744.28, false, false, false, NULL::text, 27.44, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 2, 'ECONSAVE 10116 TP/AP', 'ECONSAVE', 'KANGKAR PULAI', 'Johor', 14, '10116-6126047552', 712.6, false, false, false, NULL::text, 64.03, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 3, 'ECONSAVE 10086 TRT', 'ECONSAVE', 'TERATAI', 'Johor', 8, '10086-6126048433', 865.64, false, false, false, NULL::text, 36.59, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 4, 'MASLEE PULAI UTAMA', 'MASLEE', 'PULAI UTAMA', 'Johor', 5, '26100264', 825.96, false, false, false, NULL::text, 22.87, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 5, 'ECONSAVE 10073 TRI', 'ECONSAVE', 'TRIANG', 'Pahang', 1, '10073-6126043340', 150.96, false, false, false, NULL::text, 4.57, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 6, 'ECONSAVE 10073 TRI', 'ECONSAVE', 'TRIANG', 'Pahang', 7, '10073-6126042527', 906.64, false, false, false, NULL::text, 32.02, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 7, 'ECONSAVE 10024 BH', 'ECONSAVE', 'BAHAU', 'Negeri Sembilan', 1, '10024-6126043459', 150.96, false, false, false, NULL::text, 4.57, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 8, 'ECONSAVE 10024 BH', 'ECONSAVE', 'BAHAU', 'Negeri Sembilan', 6, '10024-6126043166', 741.6, false, false, false, NULL::text, 27.44, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 9, 'TFP HORIZON MALL', 'TFP', 'HORIZON MALL', 'Johor', 11, '2610-35667', 2586.24, false, false, false, NULL::text, 50.31, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 10, 'MASLEE TAMAN DAYA', 'MASLEE', 'TAMAN DAYA', 'Johor', 6, '26100452', 796.32, false, false, false, NULL::text, 27.44, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 11, 'ECONSAVE 10031 DC', 'ECONSAVE', 'DESA CEMERLANG', 'Johor', 2, '10031-6126046911', 301.92, false, false, false, NULL::text, 9.15, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 12, 'NSK ULU TIRAM', 'NSK', 'ULU TIRAM', 'Johor', 32, '1614969', 3824.56, false, false, false, NULL::text, 146.36, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 13, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 72, '26101616', 5909.48, false, false, false, NULL::text, 329.31, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 14, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 31, '26100949', 4639.0, false, false, false, NULL::text, 141.79, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 15, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 158, '26101617', 30033.6, false, false, false, NULL::text, 722.66, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 16, 'ECONSAVE 10076 PGR', 'ECONSAVE', 'SG RENGIT', 'Johor', 1, '10076-6126041285', 150.96, false, false, false, NULL::text, 4.57, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 17, 'MASLEE DESARU', 'MASLEE', 'DESARU', 'Johor', 3, '26100270', 530.64, false, false, false, NULL::text, 13.72, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 18, 'ECONSAVE 10032 DJ', 'ECONSAVE', 'KOTA TINGGI', 'Johor', 9, '10032-6126046930', 1358.64, false, false, false, NULL::text, 41.16, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 19, 'ECONSAVE 10032 DJ', 'ECONSAVE', 'KOTA TINGGI', 'Johor', 11, '10032-6126048262', 1649.68, false, false, false, NULL::text, 50.31, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 20, 'ECONSAVE 10048 JEB', 'ECONSAVE', 'JERAM BATU', 'Johor', 2, '10048-6126045353', 301.92, false, false, false, NULL::text, 9.15, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 21, 'TARGET PONTIAN', 'TARGET', 'PONTIAN', 'Johor', 40, '26093013', 1077.36, false, false, false, NULL::text, 182.95, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 22, 'TARGET PONTIAN', 'TARGET', 'PONTIAN', 'Johor', 13, '26101134', 1860.0, false, false, false, NULL::text, 59.46, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 23, 'TARGET PONTIAN', 'TARGET', 'PONTIAN', 'Johor', 33, '26101046', 6107.6, false, false, false, NULL::text, 150.94, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 24, 'ECONSAVE 10025 PT', 'ECONSAVE', 'PONTIAN', 'Johor', 1, '10025-612644945', 150.96, false, false, false, NULL::text, 4.57, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 25, 'ECONSAVE 10063 PJ', 'ECONSAVE', 'MASAI', 'Johor', 3, '10063-6126048708', NULL::numeric, false, true, false, NULL::text, 13.72, 4.5738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1042', 26, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 5, 'SAMPLE', NULL::numeric, false, true, false, NULL::text, 22.87, 4.5738 FROM ins;

-- Invoice #1045 (2026-10-19) — WMD TO 99 SENAI TO JB OUTLET
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1045', '2026-10-19',
    'WMD TO 99 SENAI TO JB OUTLET', '{"Johor"}'::text[], 'outbound', false, NULL,
    2200.0, 560, 3.9286, 11,
    true, true, '2026-10-13', '2026-10-13', '2026-10-16', 3,
    'JB', 'GNPM 40FT JB 1ST', 'KAH9968', 'Yazid', 5,
    false, 'Exact match: 14 active items sum to 560 CTN (matches P1 560 CTN, GDN 560 CTN, WMD 560 CTN) and RM 53,446.72 (matches WMD Total Value 53446.72; Cost RM 2200, Cost/CTN 3.93). WMD Table (page_079.jpg) scanned 180° upside down. Date mismatch: P1 dated 19/10/2026 while GDN & WMD dated 13/10/2026 (same loading date & 40FT truck KAH9968/Yazid as Inv 1040). Mixed Johor lorry: 235 CTN 99 Senai (99 Speedmart) + 325 CTN Johor outlets (100% Johor).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 1, '99 SENAI', '99 SPEEDMART', 'SENAI', 'Johor', 235, '01282589', 15115.2, false, false, true, '99 Speedmart', 923.21, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 2, 'TARGET PARIT RAJA', 'TARGET', 'PARIT RAJA', 'Johor', 14, '26100685', 2356.0, false, false, false, NULL::text, 55.0, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 3, 'TARGET PARIT RAJA', 'TARGET', 'PARIT RAJA', 'Johor', 9, '26100186', 918.52, false, false, false, NULL::text, 35.36, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 4, 'ECONSAVE 10046 SR', 'ECONSAVE', 'SIMPANG RENGGAM', 'Johor', 4, '10046-6126047385', 603.84, false, false, false, NULL::text, 15.71, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 5, 'ECONSAVE 10030 TPK', 'ECONSAVE', 'KULAI', 'Johor', 7, '10030-6126046226', 1056.72, false, false, false, NULL::text, 27.5, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 6, 'ECONSAVE 10116 TP/AP', 'ECONSAVE', 'KANGKAR PULAI', 'Johor', 2, '10116-6126046265', 301.92, false, false, false, NULL::text, 7.86, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 7, 'ECONSAVE 10086 TRT', 'ECONSAVE', 'TERATAI', 'Johor', 6, '10086-6126047157', 905.76, false, false, false, NULL::text, 23.57, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 8, 'TFP PARADIGM', 'TFP', 'PARADIGM', 'Johor', 3, '22435', 708.48, false, false, false, NULL::text, 11.79, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 9, 'HWA THAI TAMPOI', 'HWA THAI', 'TAMPOI', 'Johor', 25, '26100155', 4430.16, false, false, false, NULL::text, 98.21, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 10, 'MASLEE TAMPOI', 'MASLEE', 'TAMPOI', 'Johor', 22, '26100053', 3274.32, false, false, false, NULL::text, 86.43, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 11, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 135, '26100484', 8689.2, false, false, false, NULL::text, 530.36, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 12, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 72, '26100612', 13231.4, false, false, false, NULL::text, 282.86, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 13, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 25, '26100610', 1619.04, false, false, false, NULL::text, 98.21, 3.9286 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1045', 14, 'TFP SOUTHKEY', 'TFP', 'SOUTHKEY', 'Johor', 1, '22437', 236.16, false, false, false, NULL::text, 3.93, 3.9286 FROM ins;

-- Invoice #1046 (2026-10-19) — WMD TO KL TO PAHANG
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1046', '2026-10-19',
    'WMD TO KL TO PAHANG', '{"Johor","Negeri Sembilan","Pahang"}'::text[], 'outbound', false, NULL,
    2100.0, 432, 4.8611, 17,
    true, true, '2026-10-19', '2026-10-19', '2026-10-23', 4,
    'PAHANG', 'GNPM JYE2ND', 'JYE7378', 'G.Thanga', NULL,
    false, 'Cross-route hit on Pahang lorry (432 ctn, RM 2100): carried 40 ctn Negeri Sembilan (Kuala Pilah 22, Titi 18) + 66 ctn Johor (Econsave 10012 KM Pasir Gudang 4+62) + 326 ctn Pahang. GDN page 2 missing from scan (pallets unrecorded).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 1, 'TF KUALA LIPIS', 'TF VALUE-MART', 'KUALA LIPIS', 'Pahang', 33, '16843', NULL::numeric, true, false, false, NULL::text, 160.42, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 2, 'TF RAUB', 'TF VALUE-MART', 'RAUB', 'Pahang', 48, '16845', NULL::numeric, true, false, false, NULL::text, 233.33, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 3, 'TF BENTONG 2', 'TF VALUE-MART', 'BENTONG', 'Pahang', 48, '16847', NULL::numeric, true, false, false, NULL::text, 233.33, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 4, 'ECONSAVE 10087 JRT', 'ECONSAVE', 'JERANTUT', 'Pahang', 2, '10087-6126042176', 301.92, false, false, false, NULL::text, 9.72, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 5, 'ECONSAVE 10087 JRT', 'ECONSAVE', 'JERANTUT', 'Pahang', 22, '10087-6126043304', 2568.72, false, false, false, NULL::text, 106.94, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 6, 'TF JERANTUT', 'TF VALUE-MART', 'JERANTUT', 'Pahang', 25, '16843', NULL::numeric, true, false, false, NULL::text, 121.53, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 7, 'PASARAYA BS JERANTUT', 'PASARAYA BS', 'JERANTUT', 'Pahang', 10, '26090867', 875.28, false, false, false, NULL::text, 48.61, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 8, 'ECONSAVE 10083 JK', 'ECONSAVE', 'JENGKA', 'Pahang', 24, '10083-6126043377', 3762.24, false, false, false, NULL::text, 116.67, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 9, 'TF MENTAKAB 1', 'TF VALUE-MART', 'MENTAKAB 1', 'Pahang', 24, '16831', NULL::numeric, true, false, false, NULL::text, 116.67, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 10, 'TF MENTAKAB 2', 'TF VALUE-MART', 'MENTAKAB 2', 'Pahang', 13, '16829', NULL::numeric, true, false, false, NULL::text, 63.19, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 11, 'TF JENGKA', 'TF VALUE-MART', 'JENGKA', 'Pahang', 12, '16835', NULL::numeric, true, false, false, NULL::text, 58.33, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 12, 'PASARAYA BS TEMERLOH', 'PASARAYA BS', 'TEMERLOH', 'Pahang', 4, '26091041', 452.76, false, false, false, NULL::text, 19.44, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 13, 'TF TEMERLOH', 'TF VALUE-MART', 'TEMERLOH', 'Pahang', 30, '16827', NULL::numeric, true, false, false, NULL::text, 145.83, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 14, 'TF BERA', 'TF VALUE-MART', 'BERA', 'Pahang', 26, '16825', NULL::numeric, true, false, false, NULL::text, 126.39, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 15, 'ECONSAVE 10012 KM', 'ECONSAVE', 'PASIR GUDANG', 'Johor', 4, '10012-6126047962', 603.84, false, false, false, NULL::text, 19.44, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 16, 'ECONSAVE 10012 KM', 'ECONSAVE', 'PASIR GUDANG', 'Johor', 62, '10012-6126048913', 6348.0, false, false, false, NULL::text, 301.39, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 17, 'PASARAYA BS TRIANG', 'PASARAYA BS', 'TRIANG', 'Pahang', 5, '26091141', 496.04, false, false, false, NULL::text, 24.31, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 18, 'ECONSAVE 10036 KH', 'ECONSAVE', 'KUALA PILAH', 'Negeri Sembilan', 22, '10036-616042139', 2247.6, false, false, false, NULL::text, 106.94, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 19, 'ECONSAVE 10096 TT', 'ECONSAVE', 'TITI', 'Negeri Sembilan', 6, '10096-6126038100', 793.4, false, false, false, NULL::text, 29.17, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 20, 'ECONSAVE 10096 TT', 'ECONSAVE', 'TITI', 'Negeri Sembilan', 3, '10096-6126036989', 452.88, false, false, false, NULL::text, 14.58, 4.8611 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1046', 21, 'ECONSAVE 10096 TT', 'ECONSAVE', 'TITI', 'Negeri Sembilan', 9, '10096-6126036363', 1203.44, false, false, false, NULL::text, 43.75, 4.8611 FROM ins;

-- Invoice #1047 (2026-10-21) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1047', '2026-10-21',
    'WMD TO MELAKA TO JOHOR', '{"Johor","Melaka"}'::text[], 'outbound', false, NULL,
    2200.0, 1040, 2.1154, 5,
    true, true, '2026-10-21', '2026-10-21', '2026-10-23', 2,
    'JB', 'GNPM - KGE JB', 'KGE7378', 'V.Munis', NULL,
    false, 'Exact match: 9 active items sum to 1,040 CTN (matches P1 1040 CTN, GDN 1040 CTN, WMD 1040 CTN) and RM 57,285.60 (matches WMD Total Value 57285.6; Cost RM 2200, Cost/CTN 2.12). WMD Table (page_085.jpg) scanned 180° upside down. GDN TOTAL PLT left blank (row 6 PSE Melaka remarks ''1 PLT OF HONEY'', value blank). Mixed lorry containing 976 CTN ECO SHOP Jementah (Johor) + 21 CTN Econsave 10135 PGH Muar (Johor) + 43 CTN Melaka outlets (Econsave Durian Tunggal 4, Balai Panjang 4, Sg Udang 17, PSE Melaka 18). GDN lists 6 distinct outlets while WMD/P1 count 5 locations (excluding PSE Melaka).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 1, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 763, '50018', 37046.4, false, false, true, 'Eco Shop', 1614.04, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 2, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 213, '49628', 13802.4, false, false, true, 'Eco Shop', 450.58, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 3, 'ECONSAVE 10050 BB', 'ECONSAVE', 'DURIAN TUNGGAL', 'Melaka', 4, '10050-6126045780', 603.84, false, false, false, NULL::text, 8.46, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 4, 'ECONSAVE 10006 ML', 'ECONSAVE', 'BALAI PANJANG', 'Melaka', 4, '10006-6126041622', 603.84, false, false, false, NULL::text, 8.46, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 5, 'ECONSAVE 10135 PGH', 'ECONSAVE', 'MUAR', 'Johor', 7, '10135-6126001321', 1459.08, false, false, false, NULL::text, 14.81, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 6, 'ECONSAVE 10135 PGH', 'ECONSAVE', 'MUAR', 'Johor', 14, '10135-6126001228', 1406.0, false, false, false, NULL::text, 29.62, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 7, 'ECONSAVE 10035 SU', 'ECONSAVE', 'SG UDANG', 'Melaka', 13, '10035-6126046783', 1760.2, false, false, false, NULL::text, 27.5, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 8, 'ECONSAVE 10035 SU', 'ECONSAVE', 'SG UDANG', 'Melaka', 4, '10035-6126046267', 603.84, false, false, false, NULL::text, 8.46, 2.1154 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1047', 9, 'PSE MELAKA', 'PSE MELAKA', 'MELAKA', 'Melaka', 18, '1 PLT OF HONEY', NULL::numeric, false, false, false, NULL::text, 38.08, 2.1154 FROM ins;

-- Invoice #1048 (2026-10-22) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1048', '2026-10-22',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Johor","Kuala Lumpur","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 703, 2.5605, 14,
    true, true, '2026-10-22', '2026-10-21', '2026-10-26', 5,
    'KL', 'GNPM - PJV', 'PJV708', 'Palani', NULL,
    true, 'Exact 703 ctn match across 21 line items (14 locations) and printed Total Value RM 90,245.18 (WMD rate RM 2.56/ctn; WMD page_089.jpg scanned upside down). GDN date printed 21/10/2026 was revised by hand in blue pen to 22/10/2026 on both GDN pages (page_087.jpg, page_088.jpg), while WMD Table Loading Date remains 21/10/2026. TOTAL PLT left blank on GDN page 2. MYDIN SHAH ALAM 2nd PO (4512927883, 54 ctn) has a blank VALUE cell on WMD Table (null). Carried 25 ctn to Kluang, Johor (Econsave 10043 KLU 11 ctn + Big 10 Kluang 14 ctn) + 87 ctn to Senawang, Negeri Sembilan + 547 ctn Selangor + 44 ctn Kuala Lumpur despite KL-NS route label.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 1, 'ST ROSYAM KLANG', 'ST ROSYAM', 'KLANG', 'Selangor', 127, '26101399', 19421.68, false, false, false, NULL::text, 325.18, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 2, 'ST ROSYAM SHAH ALAM', 'ST ROSYAM', 'SHAH ALAM', 'Selangor', 48, '26101498', 4212.72, false, false, false, NULL::text, 122.9, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 3, 'ST ROSYAM SHAH ALAM', 'ST ROSYAM', 'SHAH ALAM', 'Selangor', 75, '26102027', 12612.92, false, false, false, NULL::text, 192.03, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 4, 'ST ROSYAM SHAH ALAM', 'ST ROSYAM', 'SHAH ALAM', 'Selangor', 30, '26101961', 2056.8, false, false, false, NULL::text, 76.81, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 5, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 48, '4512925568', 9216.0, false, false, false, NULL::text, 122.9, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 6, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 54, '4512927883', NULL::numeric, false, false, false, NULL::text, 138.26, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 7, 'CS BROTHERS', 'CS BROTHERS', 'KAJANG', 'Selangor', 25, '34061', 4175.44, false, false, false, NULL::text, 64.01, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 8, 'CS BROTHERS', 'CS BROTHERS', 'KAJANG', 'Selangor', 26, '34062', 1322.44, false, false, false, NULL::text, 66.57, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 9, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 87, '26101561', 13070.16, false, false, false, NULL::text, 222.76, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 10, 'NSK SELAYANG', 'NSK', 'SELAYANG', 'Selangor', 26, '1614967', 3499.92, false, false, false, NULL::text, 66.57, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 11, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 10, '26101858', 1948.8, false, false, false, NULL::text, 25.6, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 12, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 10, '26101067', 627.84, false, false, false, NULL::text, 25.6, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 13, 'SRI TERNAK SELAYANG', 'SRI TERNAK', 'SELAYANG', 'Selangor', 26, '26092646', 2452.8, false, false, false, NULL::text, 66.57, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 14, 'SRI TERNAK SELAYANG', 'SRI TERNAK', 'SELAYANG', 'Selangor', 13, '26101997', 747.84, false, false, false, NULL::text, 33.29, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 15, 'ECONSAVE 10043 KLU', 'ECONSAVE', 'KLUANG', 'Johor', 8, '10043-6126052279', 1047.04, false, false, false, NULL::text, 20.48, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 16, 'ECONSAVE 10043 KLU', 'ECONSAVE', 'KLUANG', 'Johor', 3, '10043-6126050899', 452.88, false, false, false, NULL::text, 7.68, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 17, 'BIG 10 KLUANG', 'BIG 10', 'KLUANG', 'Johor', 14, '7015083', 2112.64, false, false, false, NULL::text, 35.85, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 18, 'NSK KUCHAI LAMA', 'NSK', 'KUCHAI LAMA', 'Kuala Lumpur', 24, '1614968', 3857.42, false, false, false, NULL::text, 61.45, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 19, 'NSK CHERAS', 'NSK', 'CHERAS', 'Selangor', 7, '1617413', 803.24, false, false, false, NULL::text, 17.92, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 20, 'ECONSAVE 10008 SB', 'ECONSAVE', 'SG BULOH', 'Selangor', 27, '10008-6126045631', 4724.76, false, false, false, NULL::text, 69.13, 2.5605 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1048', 21, 'PELITA HIJRAH', 'PELITA', 'HIJRAH', 'Selangor', 15, '1000471', 1881.84, false, false, false, NULL::text, 38.41, 2.5605 FROM ins;

-- Invoice #1052 (2026-10-26) — WMD TO KL TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1052', '2026-10-26',
    'WMD TO KL TO MELAKA TO JOHOR', '{"Johor","Melaka","Kuala Lumpur"}'::text[], 'outbound', false, NULL,
    1800.0, 472, 3.8136, 7,
    false, false, NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL, NULL,
    false, 'INVOICE ONLY: Both GDN and WMD Logistics Table are missing from the PDF. Page 1 summary lists RM 1,800 / 472 ctn / 7 locations (WMD TO KL TO MELAKA TO JOHOR) — cannot allocate cartons by state/outlet without source GDN or WMD Table.'
  ) RETURNING id
)
SELECT id FROM ins;

-- Invoice #1053 (2026-10-26) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1053', '2026-10-26',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    1800.0, 509, 3.5363, 4,
    true, true, '2026-10-26', '2026-10-26', '2026-10-30', 4,
    'KL', 'GNPM - WXM 7207', 'WXM7615', 'Shaarwin', 8,
    true, 'Exact 509 ctn match across 4 line items (4 locations) and printed Total Value RM 40,278.88 (WMD rate RM 3.54/ctn). 100% Negeri Sembilan (410 ctn 99 CHEMBONG [99 Speedmart] + 99 ctn across Senawang, Seremban, Nilai). Handwritten revision on GDN header: ''GNPM -PSE'' revised to ''WXM 7207'', while driver Shaarwin wrote ''WXM 7615'' in VEHICLE NO.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1053', 1, '99 CHEMBONG', '99 SPEEDMART', 'CHEMBONG', 'Negeri Sembilan', 410, '01288230', 28803.0, false, false, true, '99 Speedmart', 1449.9, 3.5363 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1053', 2, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 87, '26101783', 10144.28, false, false, false, NULL::text, 307.66, 3.5363 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1053', 3, 'BIG 10 SEREMBAN', 'BIG 10', 'SEREMBAN', 'Negeri Sembilan', 11, '5035515', 1095.44, false, false, false, NULL::text, 38.9, 3.5363 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1053', 4, 'TFP MYRA NILAI', 'TFP', 'MYRA NILAI', 'Negeri Sembilan', 1, '66428', 236.16, false, false, false, NULL::text, 3.54, 3.5363 FROM ins;

-- Invoice #1055 (2026-10-26) — WMD TO KL TO NEGERI SEMBILAN TO MELAKA
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1055', '2026-10-26',
    'WMD TO KL TO NEGERI SEMBILAN TO MELAKA', '{"Kuala Lumpur","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 434, 4.1475, 10,
    true, true, '2026-10-26', '2026-10-26', '2026-10-30', 4,
    'KL', 'GNPM -PJV', 'PJV708', 'Palani', 8,
    false, 'Exact 434 ctn match across 10 line items (10 locations) and printed Total Value RM 33,448.32 (WMD rate RM 4.15/ctn). 0 ctn Melaka despite KL-NS-Melaka route label: 6 ctn Negeri Sembilan (ZEMART MANTIN) + 424 ctn Selangor (incl. 405 ctn 99 Balakong/Semenyih) + 4 ctn Kuala Lumpur.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 1, '99 BALAKONG', '99 SPEEDMART', 'BALAKONG', 'Selangor', 270, '01288228', 19527.6, false, false, true, '99 Speedmart', 1119.82, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 2, '99 SEMENYIH', '99 SPEEDMART', 'SEMENYIH', 'Selangor', 135, '01288240', 9471.0, false, false, true, '99 Speedmart', 559.91, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 3, 'ZEMART MANTIN', 'ZEMART', 'MANTIN', 'Negeri Sembilan', 6, '52611', 715.52, false, false, false, NULL::text, 24.88, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 4, 'TFP OTK PUCHONG', 'TFP', 'PUCHONG', 'Selangor', 4, '66410', 338.04, false, false, false, NULL::text, 16.59, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 5, 'TFP IOI MALL PUCHONG', 'TFP', 'PUCHONG', 'Selangor', 1, '66423', 236.16, false, false, false, NULL::text, 4.15, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 6, 'TFP SUNWAY SQUARE', 'TFP', 'SUNWAY SQUARE', 'Selangor', 1, '66435', 255.6, false, false, false, NULL::text, 4.15, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 7, 'TFP ECOCHERAS', 'TFP', 'CHERAS', 'Kuala Lumpur', 1, '66416', 236.16, false, false, false, NULL::text, 4.15, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 8, 'TFP MELAWATI', 'TFP', 'GOMBAK', 'Selangor', 3, '66427', 648.96, false, false, false, NULL::text, 12.44, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 9, 'TFP MYTOWN', 'TFP', 'MY TOWN', 'Kuala Lumpur', 3, '66429', 698.16, false, false, false, NULL::text, 12.44, 4.1475 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1055', 10, 'ECONSAVE', 'ECONSAVE', 'KUNDANG', 'Selangor', 10, '10120-6126044690', 1321.12, false, false, false, NULL::text, 41.47, 4.1475 FROM ins;

-- Invoice #1059 (2026-10-27) — WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1059', '2026-10-27',
    'WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR', '{"Johor","Melaka"}'::text[], 'outbound', false, NULL,
    2200.0, 724, 3.0387, 3,
    true, false, '2026-10-27', NULL, NULL, NULL,
    NULL, 'GNPM -40ft KGE', 'VAB1770', 'Muruga', 7,
    false, 'GDN only (no WMD Table attached, so goods values and loading/delivery dates unavailable). Exact 724 ctn match with Page 1 (380 + 335 + 9 = 724; 7 plt). Mixed lorry: 715 ctn 99 Speedmart (99 Merlimau 380 Melaka, 99 Senai 335 Johor) + 9 ctn Target Kluang Perdana (Johor); 0 Negeri Sembilan outlets despite P1 route label. Row 3 AREA visually clipped at cell border as TAMAN KLUANG P... (Taman Kluang Perdana). Handwritten vehicle plate prefix cramped/ambiguous (reads VAB1770/VAQ1770 on #1060 and cramped KAR1770/VAB1770 on #1059; digits clearly 1770); same driver Muruga/Murugan (016-4144482) signed at 1:51 pm on both #1059 and #1060 (7 plt + 7 plt).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1059', 1, '99 MERLIMAU', '99 SPEEDMART', 'MERLIMAU', 'Melaka', 380, '01288237', NULL::numeric, false, false, true, '99 Speedmart', 1154.7, 3.0387 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1059', 2, '99 SENAI', '99 SPEEDMART', 'SENAI', 'Johor', 335, '1288235', NULL::numeric, false, false, true, '99 Speedmart', 1017.96, 3.0387 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1059', 3, 'TARGET KLUANG PERDANA', 'TARGET', 'TAMAN KLUANG PERDANA', 'Johor', 9, '26101446', NULL::numeric, false, false, false, NULL::text, 27.35, 3.0387 FROM ins;

-- Invoice #1060 (2026-10-27) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1060', '2026-10-27',
    'WMD TO MELAKA TO JOHOR', '{"Johor"}'::text[], 'outbound', false, NULL,
    2200.0, 502, 4.3825, 5,
    true, false, '2026-10-27', NULL, NULL, NULL,
    NULL, 'GNPM -40ft PJV', 'VAB1770', 'Muruga', 7,
    false, 'GDN only (no WMD Table attached, so goods values and loading/delivery dates unavailable). Exact 502 ctn match with Page 1 (405 + 68 + 2 + 26 + 1 = 502; 7 plt). Mixed lorry: 405 ctn 99 Yong Peng (99 Speedmart) + 97 ctn Johor outlets; 0 Melaka outlets despite P1 route label. Row 5 TFP - SOUTH KEY has AREA written as SOUTH CITY on GDN (Mid Valley Southkey, Johor Bahru -> Johor). Handwritten vehicle plate prefix slightly ambiguous (reads VAB1770/VAQ1770; digits clearly 1770); same driver Muruga/Murugan (016-4144482) signed at 1:51 pm on both #1059 and #1060.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1060', 1, '99 YONG PENG', '99 SPEEDMART', 'YONG PENG', 'Johor', 405, '01288232', NULL::numeric, false, false, true, '99 Speedmart', 1774.9, 4.3825 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1060', 2, 'TOKO WARISAN', 'TOKO WARISAN', 'JB', 'Johor', 68, 'PO-00907', NULL::numeric, false, false, false, NULL::text, 298.01, 4.3825 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1060', 3, 'TFP PARADIGM', 'TFP', 'PARADIGM', 'Johor', 2, '66430', NULL::numeric, false, false, false, NULL::text, 8.76, 4.3825 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1060', 4, 'TARGET PARIT RAJA', 'TARGET', 'PARIT RAJA', 'Johor', 26, '26101726', NULL::numeric, false, false, false, NULL::text, 113.94, 4.3825 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1060', 5, 'TFP SOUTHKEY', 'TFP', 'SOUTHKEY', 'Johor', 1, '66433', NULL::numeric, false, false, false, NULL::text, 4.38, 4.3825 FROM ins;

-- Invoice #1061 (2026-10-28) — WMD TO MELAKA TO JOHOR ECOSHOP
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1061', '2026-10-28',
    'WMD TO MELAKA TO JOHOR ECOSHOP', '{"Johor","Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    2200.0, 1389, 1.5839, 4,
    true, true, '2026-10-28', '2026-10-28', '2026-10-29', 1,
    'KL', 'KGE - JB', 'KGE7378', 'V.Munis', 12,
    false, 'Exact 1389 ctn match between active line items (1258+88+38+4+1=1389), WMD Table (1389 ctn, RM 82,689.96, RM 1.58/ctn), and Page 1 (1389 ctn). GDN TOTAL FORMULA ERROR: GDN printed Total=1347 ctn (omitted rows 3-4 FS Family 38 + B Family 4 = 42 ctn; 1258+88+1=1347). WMD region tag printed as KL despite Johor/Negeri Sembilan destinations (1346 ctn Eco Shop Jementah + 1 ctn Econsave Bakri Muar + 42 ctn Rembau NS; 0 Melaka despite P1 route label). GDN Loading By had kamal crossed out to Dal; GNPM handwritten on acknowledgement; driver contact 017-9893644, 06:10 pm.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1061', 1, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 1258, '50726', 74226.0, false, false, true, 'Eco Shop', 1992.51, 1.5839 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1061', 2, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 88, '50019', 5702.4, false, false, true, 'Eco Shop', 139.38, 1.5839 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1061', 3, 'FS FAMILY REMBAU', 'FAMILY STORE', 'REMBAU', 'Negeri Sembilan', 38, '812027', 2458.68, false, false, false, NULL::text, 60.19, 1.5839 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1061', 4, 'B FAMILY REMBAU', 'FAMILY STORE', 'REMBAU', 'Negeri Sembilan', 4, '52611', 66.72, false, false, false, NULL::text, 6.34, 1.5839 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1061', 5, 'ECONSAVE 10078 BKR', 'ECONSAVE', 'MUAR', 'Johor', 1, '66412', 236.16, false, false, false, NULL::text, 1.58, 1.5839 FROM ins;

-- Invoice #1062 (2026-10-27) — KAPALY TO WMD RETURN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1062', '2026-10-27',
    'KAPALY TO WMD RETURN', '{}'::text[], 'return', false, NULL,
    300.0, 0, 0.0, 1,
    false, false, NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL, 3,
    true, 'Return invoice: Kapaly Distributor to West Malayan Group, RM 300.00 flat (handwritten "Return 3 plt.", 0 cartons on Page 1). Kept separate from outbound delivery averages.'
  ) RETURNING id
)
SELECT id FROM ins;

-- Invoice #1088 (2026-10-31) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1088', '2026-10-31',
    'WMD TO MELAKA TO JOHOR', '{"Johor"}'::text[], 'outbound', false, NULL,
    2200.0, 417, 5.2758, 17,
    true, true, '2026-10-31', '2026-10-31', '2026-11-05', 5,
    'JB', 'GNPM -KGE JB', 'KGE7378', 'V.Munis', 5,
    false, 'Exact 417 ctn / 17 loc match (RM 2200, RM 5.28/ctn). 100% Johor outlets (0 Melaka despite route label; Page 1 date typo 31.10.2029 normalized to 2026-10-31).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 1, 'ECONSAVE 10076 PGR', 'ECONSAVE', 'SG RENGIT', 'Johor', 1, '10076-6126041285', 150.96, false, false, false, NULL::text, 5.28, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 2, 'ECONSAVE 10032 DJ', 'ECONSAVE', 'KOTA TINGGI', 'Johor', 12, '10032-6126050629', 1902.48, false, false, false, NULL::text, 63.31, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 3, 'ECONSAVE 10031 DC', 'ECONSAVE', 'DESA CEMERLANG', 'Johor', 8, '10031-6126050727', 1309.84, false, false, false, NULL::text, 42.21, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 4, 'ECONSAVE 10037 TD', 'ECONSAVE', 'TAMAN DAYA', 'Johor', 22, '10037-6126051522', 2739.72, false, false, false, NULL::text, 116.07, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 5, 'ECONSAVE 10086 TRT', 'ECONSAVE', 'TERATAI', 'Johor', 9, '10086-6126050953', 1518.28, false, false, false, NULL::text, 47.48, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 6, 'ECONSAVE 10027 SN', 'ECONSAVE', 'SENAI', 'Johor', 21, '10027-6126051219', 1889.84, false, false, false, NULL::text, 110.79, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 7, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 94, '26103507', 5589.6, false, false, false, NULL::text, 495.92, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 8, 'TARGET KULAI', 'TARGET', 'KULAI', 'Johor', 10, '26102061', 1221.6, false, false, false, NULL::text, 52.76, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 9, 'TARGET KULAI', 'TARGET', 'KULAI', 'Johor', 43, '26102059', 6626.36, false, false, false, NULL::text, 226.86, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 10, 'ECONSAVE 10030 TPK', 'ECONSAVE', 'KULAI', 'Johor', 19, '10030-6126049373', 3153.52, false, false, false, NULL::text, 100.24, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 11, 'ECONSAVE 10046 SR', 'ECONSAVE', 'SIMPANG RENGGAM', 'Johor', 5, '10046-6126050959', 823.28, false, false, false, NULL::text, 26.38, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 12, 'EXCOWELL SIMPANG RENGGAM', 'EXCOWELL', 'SIMPANG RENGGAM', 'Johor', 15, '26100818', 1311.08, false, false, false, NULL::text, 79.14, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 13, 'BIG 10 KLUANG', 'BIG 10', 'KLUANG', 'Johor', 5, '7015510', 875.8, false, false, false, NULL::text, 26.38, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 14, 'ECONSAVE 10043 KLU', 'ECONSAVE', 'KLUANG', 'Johor', 17, '10043-6126054822', 3155.8, false, false, false, NULL::text, 89.69, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 15, 'TARGET TMN KLUANG', 'TARGET', 'KLUANG', 'Johor', 31, '26102010', 4928.16, false, false, false, NULL::text, 163.55, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 16, 'TARGET TMN KLUANG', 'TARGET', 'KLUANG', 'Johor', 7, '26102016', 1409.32, false, false, false, NULL::text, 36.93, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 17, 'TARGET SRI KLUANG', 'TARGET', 'KLUANG', 'Johor', 12, '26102142', 2159.88, false, false, false, NULL::text, 63.31, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 18, 'TARGET SRI KLUANG', 'TARGET', 'KLUANG', 'Johor', 25, '26102136', 3913.84, false, false, false, NULL::text, 131.89, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 19, 'BIG 10 AYER HITAM', 'BIG 10', 'AYER HITAM', 'Johor', 21, '8007016', 3300.0, false, false, false, NULL::text, 110.79, 5.2758 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-10', '1088', 20, 'TARGET PARIT RAJA', 'TARGET', 'PARIT RAJA', 'Johor', 40, '26102991', 6277.88, false, false, false, NULL::text, 211.03, 5.2758 FROM ins;

-- Invoice #1089 (2026-10-31) — RETURN OVERALL 261 CARTONS
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-10', '1089', '2026-10-31',
    'RETURN OVERALL 261 CARTONS', '{}'::text[], 'return', false, NULL,
    783.0, 261, 3.0, 0,
    false, false, NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL, NULL,
    false, 'Return invoice: Return Overall 261 Cartons @ RM 3.00/ctn = RM 783.00 (Page 1 date typo 31.10.2030 normalized to 2026-10-31). Kept separate from outbound delivery averages.'
  ) RETURNING id
)
SELECT id FROM ins;

-- =============================================================================
-- WMD Logistics Dashboard — Seed Data: PNS Maju Enterprise (NOV 2026)
-- Scope: Johor, Negeri Sembilan & Melaka (plus Separate Return #1144 & Exclusions)
-- Idempotent: deletes & reinserts PNS_MAJU / 2026-11 cleanly.
-- =============================================================================


DELETE FROM public.logistics_invoices WHERE transporter_code = 'PNS_MAJU' AND billing_month = '2026-11';

-- Invoice #1099 (2026-11-02) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1099', '2026-11-02',
    'WMD TO MELAKA TO JOHOR', '{"Johor","Melaka"}'::text[], 'outbound', false, NULL,
    2200.0, 645, 3.4109, 7,
    true, true, '2026-11-03', '2026-11-03', '2026-11-05', 2,
    'JB', 'GNPM -VBL JB', 'VBL7369', 'Kalaiarasu', 8,
    false, 'Mixed lorry containing 555 ctn Eco Shop Jementah (excluded) alongside 90 ctn Melaka & Johor outlets. Exact 645 ctn match.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 1, 'ECONSAVE 10035 SU', 'ECONSAVE', 'SG UDANG', 'Melaka', 7, '10035-6126050494', 1220.52, false, false, false, NULL::text, 23.88, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 2, 'ECONSAVE 10035 SU', 'ECONSAVE', 'SG UDANG', 'Melaka', 7, '10035-6126050019', 1200.2, false, false, false, NULL::text, 23.88, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 3, 'NSK MELAKA', 'NSK', 'MELAKA', 'Melaka', 21, '1625945', 3065.84, false, false, false, NULL::text, 71.63, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 4, 'ECONSAVE 10139 SRI', 'ECONSAVE', 'KESANG', 'Johor', 12, '10139-6126003009', 858.8, false, false, false, NULL::text, 40.93, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 5, 'ECONSAVE 10016 MU', 'ECONSAVE', 'MUAR', 'Johor', 7, '10016-616049773', 1075.08, false, false, false, NULL::text, 23.88, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 6, 'ECONSAVE 10078 BKR', 'ECONSAVE', 'MUAR', 'Johor', 2, '10078-6126051564', 331.0, false, false, false, NULL::text, 6.82, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 7, 'ECONSAVE 10078 BKR', 'ECONSAVE', 'MUAR', 'Johor', 1, '10078-6126051080', 105.84, false, false, false, NULL::text, 3.41, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 8, 'ECONSAVE 10078 BKR', 'ECONSAVE', 'MUAR', 'Johor', 15, '10078-6126051283', 883.68, false, false, false, NULL::text, 51.16, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 9, 'ECOSHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 382, '51366', 22723.8, false, false, true, 'Eco Shop', 1302.95, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 10, 'ECOSHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 173, '50727', 11210.4, false, false, true, 'Eco Shop', 590.08, 3.4109 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1099', 11, 'TF TANGKAK', 'TF VALUE-MART', 'TANGKAK', 'Johor', 18, 'DO-17018', NULL::numeric, true, false, false, NULL::text, 61.4, 3.4109 FROM ins;

-- Invoice #1100 (2026-11-04) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1100', '2026-11-04',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Negeri Sembilan","Selangor","Unknown"}'::text[], 'outbound', false, NULL,
    1800.0, 469, 3.838, 8,
    true, true, '2026-11-03', '2026-11-03', '2026-11-06', 3,
    'KL', 'GNPM - PJV', 'PJV708', 'Palani', 8,
    true, 'Handwritten urgent add-ons (+66 ctn: ST Rosyam Klang 20, Wonderfood 21, Zemart Bandar Enstek 25) revising 403 -> 469 ctn (RM 4.47 -> RM 3.84/ctn). Contains 25 ctn Negeri Sembilan.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 1, 'NSK RAWANG', 'NSK', 'RAWANG', 'Selangor', 46, '1625944', 6724.32, false, false, false, NULL::text, 176.55, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 2, 'ST ROSYAM KLANG', 'ST ROSYAM', 'KLANG', 'Selangor', 5, '26103813', 448.2, false, false, false, NULL::text, 19.19, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 3, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 204, '4512960613', 34951.2, false, false, false, NULL::text, 782.94, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 4, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 6, '4512963196', 371.76, false, false, false, NULL::text, 23.03, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 5, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 24, '4512963104', 1046.4, false, false, false, NULL::text, 92.11, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 6, 'GT MART', 'GT MART', 'KAPAR', 'Selangor', 16, '26101245', 640.44, false, false, false, NULL::text, 61.41, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 7, 'SRI TERNAK SRI KEMBANGAN', 'SRI TERNAK', 'SRI KEMBANGAN', 'Selangor', 16, '26103231', 1637.02, false, false, false, NULL::text, 61.41, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 8, 'SRI TERNAK SRI KEMBANGAN', 'SRI TERNAK', 'SRI KEMBANGAN', 'Selangor', 44, '26103232', 5649.0, false, false, false, NULL::text, 168.87, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 9, 'SRI TERNAK SRI KEMBANGAN', 'SRI TERNAK', 'SRI KEMBANGAN', 'Selangor', 42, '26103230', 3585.6, false, false, false, NULL::text, 161.19, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 10, 'ST ROSYAM KLANG', 'ST ROSYAM', 'KLANG', 'Selangor', 20, NULL::text, NULL::numeric, false, true, false, NULL::text, 76.76, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 11, 'WONDERFOOD', 'WONDERFOOD', 'SENDING HQ FOR DELIVERY', 'Unknown', 21, NULL::text, NULL::numeric, false, true, false, NULL::text, 80.6, 3.838 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1100', 12, 'ZEMART BANDAR ENSTEK', 'ZEMART', 'BANDAR ENSTEK', 'Negeri Sembilan', 25, NULL::text, NULL::numeric, false, true, false, NULL::text, 95.95, 3.838 FROM ins;

-- Invoice #1101 (2026-11-04) — WMD TO JOHOR ST ROSYAM TAMPOI
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1101', '2026-11-04',
    'WMD TO JOHOR ST ROSYAM TAMPOI', '{"Johor"}'::text[], 'outbound', false, NULL,
    750.0, 154, 4.8701, 1,
    true, true, '2026-11-04', '2026-11-03', '2026-11-04', 1,
    'JB', 'GNPM - PRM', 'PRM5450', 'Reuben', NULL,
    true, 'Special urgent lorry arranged for ST Rosyam Tampoi (154 ctn, RM 750, approved by Mr. Mani). Exact 154 ctn match.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1101', 1, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 154, '10078', 27945.24, false, true, false, NULL::text, 750.0, 4.8701 FROM ins;

-- Invoice #1107 (2026-11-10) — WMD TO NEGERI SEMBILAN TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1107', '2026-11-10',
    'WMD TO NEGERI SEMBILAN TO JOHOR', '{"Johor"}'::text[], 'outbound', false, NULL,
    2200.0, 503, 4.3738, 2,
    true, true, '2026-11-10', '2026-11-09', '2026-11-12', 3,
    'JB', 'GNPM - JYE 2ND 40FT', 'KAH9968', 'Yazid', 7,
    true, 'Mixed lorry containing 500 ctn 99 Senai (99 Speedmart, excluded) + 3 ctn Econsave Senai. Both outlets in Johor despite NS-Johor route label.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1107', 1, '99 SENAI', '99 SPEEDMART', 'SENAI', 'Johor', 500, '01293910', 32022.6, false, false, true, '99 Speedmart', 2186.88, 4.3738 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1107', 2, 'ECONSAVE SENAI', 'ECONSAVE', 'SENAI', 'Johor', 3, '6051651', 501.64, false, false, false, NULL::text, 13.12, 4.3738 FROM ins;

-- Invoice #1108 (2026-11-10) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1108', '2026-11-10',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 425, 4.2353, 5,
    true, true, '2026-11-09', '2026-11-09', '2026-11-12', 3,
    'KL', 'GNPM - JYE 2ND KL', 'JYE7378', 'Palani', 7,
    false, 'Shared KL-NS lorry: 72 ctn ST Rosyam Senawang (NS) + Selangor outlets (incl. 245 ctn 99 Cyberjaya excluded). WMD value column shifted by 1 row on rows 4-5.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1108', 1, '99 CYBERJAYA', '99 SPEEDMART', 'CYBERJAYA', 'Selangor', 245, '01293916', 8953.2, false, false, true, '99 Speedmart', 1037.65, 4.2353 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1108', 2, 'ECONSAVE RINCHING', 'ECONSAVE', 'RINCHING', 'Selangor', 15, '6048316', 2508.2, false, false, false, NULL::text, 63.53, 4.2353 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1108', 3, 'ECONSAVE RINCHING', 'ECONSAVE', 'RINCHING', 'Selangor', 15, '6048999', 1712.84, false, false, false, NULL::text, 63.53, 4.2353 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1108', 4, 'ST ROSYAM SEMENYIH', 'ST ROSYAM', 'SEMENYIH', 'Selangor', 78, '26102690', NULL::numeric, false, false, false, NULL::text, 330.35, 4.2353 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1108', 5, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 72, '26110336', 9186.32, false, false, false, NULL::text, 304.94, 4.2353 FROM ins;

-- Invoice #1109 (2026-11-10) — WMD TO KL TO PERAK
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1109', '2026-11-10',
    'WMD TO KL TO PERAK', '{"Kuala Lumpur","Negeri Sembilan","Perak","Selangor"}'::text[], 'outbound', false, NULL,
    1700.0, 548, 3.1022, 20,
    true, true, '2026-11-10', '2026-11-09', '2026-11-12', 3,
    'KL', 'GNPM - KGE 1ST 40FT', 'KAH9968', 'Yazid', 7,
    true, 'Carried 215 ctn (39.2%) to Zemart Senawang (Negeri Sembilan) despite KL-Perak route label. TFP Gamuda Walk (3 ctn) crossed out (no stock), revising 551 -> 548 ctn.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 1, 'TF SUNGAI BESAR', 'TF VALUE-MART', 'SUNGAI BESAR', 'Selangor', 44, 'DO-01447', NULL::numeric, true, false, false, NULL::text, 136.5, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 2, '99 HUTAN MELINTANG', '99 SPEEDMART', 'HUTAN MELINTANG', 'Perak', 175, '01293911', 21386.0, false, false, true, '99 Speedmart', 542.88, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 3, 'ECONSAVE BANTING', 'ECONSAVE', 'BANTING', 'Selangor', 10, '6126049787', 1740.32, false, false, false, NULL::text, 31.02, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 4, 'ECONSAVE JENJAROM', 'ECONSAVE', 'JENJAROM', 'Selangor', 8, '6126049684', 1212.64, false, false, false, NULL::text, 24.82, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 5, 'ECONSAVE SEKSYEN 36', 'ECONSAVE', 'SEKSYEN 36', 'Selangor', 3, '6126052845', 483.48, false, false, false, NULL::text, 9.31, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 6, 'ECONSAVE SEKSYEN 32', 'ECONSAVE', 'SEKSYEN 32', 'Selangor', 11, '6126049819', 1843.8, false, false, false, NULL::text, 34.12, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 7, 'ECONSAVE SEKSYEN 27', 'ECONSAVE', 'SEKSYEN 27', 'Selangor', 3, '6126042110', 501.64, false, false, false, NULL::text, 9.31, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 8, 'TF USJ', 'TF VALUE-MART', 'USJ', 'Selangor', 19, 'DO-01425', NULL::numeric, true, false, false, NULL::text, 58.94, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 9, 'OTK PUCHONG', 'OTK', 'PUCHONG', 'Selangor', 3, '14503', 186.3, false, false, false, NULL::text, 9.31, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 10, 'TFP SUNWAY SQUARE', 'TFP', 'SUNWAY SQUARE', 'Selangor', 3, '14527', 698.16, false, false, false, NULL::text, 9.31, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 11, 'ZEMART SENAWANG', 'ZEMART', 'SENAWANG', 'Negeri Sembilan', 215, '37832 / 37831', NULL::numeric, false, false, false, NULL::text, 666.97, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 12, 'ECONSAVE KLANG PARADE', 'ECONSAVE', 'KLANG PARADE', 'Selangor', 3, '6126049620', 501.64, false, false, false, NULL::text, 9.31, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 13, 'ECONSAVE SUNGAI KERAMAT', 'ECONSAVE', 'SUNGAI KERAMAT', 'Selangor', 1, '6126054735', 188.8, false, false, false, NULL::text, 3.1, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 14, 'ECONSAVE PERMAI SETIA ALAM', 'ECONSAVE', 'PERMAI SETIA ALAM', 'Selangor', 4, '6126033806', 625.68, false, false, false, NULL::text, 12.41, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 15, 'TFP FORUM MALL', 'TFP', 'FORUM MALL', 'Selangor', 1, '14509', 206.4, false, false, false, NULL::text, 3.1, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 16, 'ST ROSYAM TMN EHSAN', 'ST ROSYAM', 'TMN EHSAN', 'Kuala Lumpur', 20, '6103793', 1700.38, false, false, false, NULL::text, 62.04, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 17, 'ECONSAVE JERAM', 'ECONSAVE', 'JERAM', 'Selangor', 6, '6042929', 938.52, false, false, false, NULL::text, 18.61, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 18, 'ECONSAVE KUALA SELANGOR', 'ECONSAVE', 'KUALA SELANGOR', 'Selangor', 12, '6048528', 1370.84, false, false, false, NULL::text, 37.23, 3.1022 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1109', 19, 'ECONSAVE KUALA SELANGOR', 'ECONSAVE', 'KUALA SELANGOR', 'Selangor', 7, '6048987', 1228.4, false, false, false, NULL::text, 21.72, 3.1022 FROM ins;

-- Invoice #1111 (2026-11-10) — WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1111', '2026-11-10',
    'WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR', '{"Johor","Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    2200.0, 465, 4.7312, 9,
    true, true, '2026-11-10', '2026-11-09', '2026-11-12', 3,
    'JB', 'GNPM - JB OUTLET', 'KAH9968', 'Yazid', 8,
    true, 'Mixed lorry containing 370 ctn 99 CB Chembong (99 Speedmart, excluded) + 95 ctn Johor outlets. TFP Big Mall Medini (2 ctn) had PO 14499 pasted as goods value — set to NULL to keep Freight % accurate.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 1, 'ECONSAVE DAIMAN JAYA', 'ECONSAVE', 'DAIMAN JAYA', 'Johor', 10, '6051119', 1455.08, false, false, false, NULL::text, 47.31, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 2, 'ECONSAVE PASIR GUDANG', 'ECONSAVE', 'PASIR GUDANG', 'Johor', 10, '6052251', 1786.92, false, false, false, NULL::text, 47.31, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 3, 'TARGET PASIR GUDANG', 'TARGET', 'PASIR GUDANG', 'Johor', 31, '101999/101997', 4939.52, false, false, false, NULL::text, 146.67, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 4, 'TFP SOUTHKEY', 'TFP', 'SOUTHKEY', 'Johor', 5, '14525', 934.32, false, false, false, NULL::text, 23.66, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 5, 'ECONSAVE TAMAN DAYA', 'ECONSAVE', 'TAMAN DAYA', 'Johor', 2, '6052020', 359.0, false, false, false, NULL::text, 9.46, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 6, 'HWA THAI TAMPOI', 'HWA THAI', 'TAMPOI', 'Johor', 33, '101534', 6909.48, false, false, false, NULL::text, 156.13, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 7, 'TFP PARADIGM', 'TFP', 'PARADIGM', 'Johor', 2, '51151', 1001.44, false, false, false, NULL::text, 9.46, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 8, 'TFP BIG MALL MEDINI', 'TFP', 'BIG MALL MEDINI', 'Johor', 2, '14499', NULL::numeric, false, false, false, NULL::text, 9.46, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1111', 9, '99 CB CHEMBONG', '99 SPEEDMART', 'CHEMBONG', 'Negeri Sembilan', 370, '01293905', 26379.6, false, false, true, '99 Speedmart', 1750.54, 4.7312 FROM ins;

-- Invoice #1112 (2026-11-10) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1112', '2026-11-10',
    'WMD TO MELAKA TO JOHOR', '{"Johor","Selangor"}'::text[], 'outbound', false, NULL,
    2200.0, 440, 5.0, 10,
    true, false, '2026-11-10', NULL, NULL, NULL,
    NULL, 'GNPM - JYE 1ST 40FT', 'KAH9968', 'Yazid', 7,
    false, 'WMD Table missing from PDF (GDN only, so goods values unavailable). Mixed lorry: 180 ctn 99 Yong Peng & 125 ctn 99 Shah Alam (excluded) + 135 ctn Johor outlets.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 1, '99 YONG PENG', '99 SPEEDMART', 'YONG PENG', 'Johor', 180, '01293907', NULL::numeric, false, false, true, '99 Speedmart', 900.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 2, 'ECONSAVE YONG PENG', 'ECONSAVE', 'YONG PENG', 'Johor', 3, '6049711', NULL::numeric, false, false, false, NULL::text, 15.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 3, '99 SHAH ALAM', '99 SPEEDMART', 'SHAH ALAM', 'Selangor', 125, '01293913', NULL::numeric, false, false, true, '99 Speedmart', 625.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 4, 'ECONSAVE KULAI', 'ECONSAVE', 'KULAI', 'Johor', 13, '6049747', NULL::numeric, false, false, false, NULL::text, 65.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 5, 'ECONSAVE TERATAI', 'ECONSAVE', 'TERATAI', 'Johor', 11, '6051461', NULL::numeric, false, false, false, NULL::text, 55.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 6, 'ECONSAVE KANGKAR PULAI', 'ECONSAVE', 'KANGKAR PULAI', 'Johor', 6, '6050286', NULL::numeric, false, false, false, NULL::text, 30.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 7, 'TF PULAI UTAMA', 'TF VALUE-MART', 'PULAI UTAMA', 'Johor', 26, 'DO-01440', NULL::numeric, true, false, false, NULL::text, 130.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 8, 'TF NUSA BESTARI', 'TF VALUE-MART', 'NUSA BESTARI', 'Johor', 35, 'DO-', NULL::numeric, true, false, false, NULL::text, 175.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 9, 'ECONSAVE PERMAS JAYA', 'ECONSAVE', 'PERMAS JAYA', 'Johor', 33, '6053129/6053051', NULL::numeric, false, false, false, NULL::text, 165.0, 5.0 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1112', 10, 'ECONSAVE DESA CEMERLANG', 'ECONSAVE', 'DESA CEMERLANG', 'Johor', 8, '6051151', NULL::numeric, false, false, false, NULL::text, 40.0, 5.0 FROM ins;

-- Invoice #1113 (2026-11-10) — WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1113', '2026-11-10',
    'WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR', '{"Johor","Melaka","Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    2200.0, 465, 4.7312, 12,
    true, true, '2026-11-10', '2026-11-09', '2026-11-12', 3,
    'JB', 'GNPM - JYE PPA JB', 'PPA5702', 'Mirzan', 8,
    false, 'Mixed lorry containing 285 ctn 99 Merlimau (99 Speedmart, excluded) + 41 ctn Negeri Sembilan + 139 ctn Johor. Exact 465 ctn match.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 1, '99 MERLIMAU', '99 SPEEDMART', 'MERLIMAU', 'Melaka', 285, '01293912', 19757.4, false, false, true, '99 Speedmart', 1348.39, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 2, 'ECONSAVE PORT DICKSON', 'ECONSAVE', 'PORT DICKSON', 'Negeri Sembilan', 9, '6045740', 1448.04, false, false, false, NULL::text, 42.58, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 3, 'ECONSAVE AMPANGAN', 'ECONSAVE', 'AMPANGAN', 'Negeri Sembilan', 3, '6033443', 501.64, false, false, false, NULL::text, 14.19, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 4, 'ECONSAVE LUKUT', 'ECONSAVE', 'LUKUT', 'Negeri Sembilan', 5, '6046467', 861.08, false, false, false, NULL::text, 23.66, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 5, 'TF SRI SENDAYAN', 'TF VALUE-MART', 'SRI SENDAYAN', 'Negeri Sembilan', 23, 'DO-01444', NULL::numeric, true, false, false, NULL::text, 108.82, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 6, 'TFP MYRA NILAI', 'TFP', 'MYRA NILAI', 'Negeri Sembilan', 1, '14519', 206.4, false, false, false, NULL::text, 4.73, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 7, 'HWA THAI ULU TIRAM', 'HWA THAI', 'ULU TIRAM', 'Johor', 46, '100330', 7229.28, false, false, false, NULL::text, 217.63, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 8, 'ECONSAVE PONTIAN', 'ECONSAVE', 'PONTIAN', 'Johor', 28, '49320', 3089.64, false, false, false, NULL::text, 132.47, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 9, 'TARGET PONTIAN', 'TARGET', 'PONTIAN', 'Johor', 37, '103142/103138', 5585.0, false, false, false, NULL::text, 175.05, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 10, 'ECONSAVE PONTIAN', 'ECONSAVE', 'PONTIAN', 'Johor', 6, '6049323', 932.88, false, false, false, NULL::text, 28.39, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 11, 'ECONSAVE PONTIAN', 'ECONSAVE', 'PONTIAN', 'Johor', 16, '6049540', 1496.52, false, false, false, NULL::text, 75.7, 4.7312 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1113', 12, 'ECONSAVE PONTIAN', 'ECONSAVE', 'PONTIAN', 'Johor', 6, '6048930', 834.04, false, false, false, NULL::text, 28.39, 4.7312 FROM ins;

-- Invoice #1114 (2026-11-11) — WMD TO JOHOR ECO CHOP
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1114', '2026-11-11',
    'WMD TO JOHOR ECO CHOP', '{"Johor"}'::text[], 'outbound', true, 'Eco Shop',
    2950.0, 1990, 1.4824, 1,
    true, true, '2026-11-11', '2026-11-11', NULL, NULL,
    'JB', 'GNPM', NULL, NULL, NULL,
    false, 'Excluded full-lorry Eco Shop Johor delivery (spelled ''ECO CHOP'' on Page 1).'
  ) RETURNING id
)
SELECT id FROM ins;

-- Invoice #1116 (2026-11-14) — WMD TO NEGERI SEMBILAN TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1116', '2026-11-14',
    'WMD TO NEGERI SEMBILAN TO JOHOR', '{"Johor","Kuala Lumpur","Selangor"}'::text[], 'outbound', false, NULL,
    2200.0, 633, 3.4755, 11,
    true, true, '2026-11-14', '2026-11-14', '2026-11-19', 5,
    'KL', 'GNPM JYE 2ND JB', 'JYE7378', 'G.Thanga', 7,
    true, 'CTN FORMULA AUDIT: WMD Excel SUM omitted top 5 rows (93 ctn), printing 540 ctn (RM 4.07/ctn) on Page 1 while actual 17 active rows sum to 633 ctn (true RM 3.48/ctn) and printed Total Value RM 99,957.20 includes all 17 rows. 317 ctn Johor + 316 ctn KL/Selangor.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 1, 'TARGET BATU PAHAT', 'TARGET', 'BATU PAHAT', 'Johor', 17, '26102152', 2895.6, false, false, false, NULL::text, 59.08, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 2, 'TARGET PARIT RAJA', 'TARGET', 'PARIT RAJA', 'Johor', 26, '26101726', 3800.08, false, false, false, NULL::text, 90.36, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 3, 'TARGET PARIT RAJA', 'TARGET', 'PARIT RAJA', 'Johor', 10, '26102679', 1840.68, false, false, false, NULL::text, 34.76, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 4, 'TARGET TAMAN PERDAGANGAN', 'TARGET', 'TAMAN PERDAGANGAN', 'Johor', 22, '26102984', 4014.72, false, false, false, NULL::text, 76.46, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 5, 'ECONSAVE 10043 KLU', 'ECONSAVE', 'KLUANG', 'Johor', 18, '6126055359', 2778.08, false, false, false, NULL::text, 62.56, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 6, 'ECONSAVE 10046 SR', 'ECONSAVE', 'SIMPANG RENGGAM', 'Johor', 17, '6126051463', 2651.8, false, false, false, NULL::text, 59.08, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 7, 'ECONSAVE 10037 TD', 'ECONSAVE', 'TAMAN DAYA', 'Johor', 5, '6126053064', 711.0, false, false, false, NULL::text, 17.38, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 8, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 40, '26110972', 4402.8, false, false, false, NULL::text, 139.02, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 9, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 10, '26111208', 1948.8, false, false, false, NULL::text, 34.76, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 10, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 38, '26111246', 2905.96, false, false, false, NULL::text, 132.07, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 11, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 136, '26111244', 27037.64, false, false, false, NULL::text, 472.67, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 12, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 110, '26111184', 16457.28, false, false, false, NULL::text, 382.31, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 13, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 30, '26111186', 5613.6, false, false, false, NULL::text, 104.27, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 14, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 45, '26111185', 8420.4, false, false, false, NULL::text, 156.4, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 15, 'CS BROTHERS', 'CS BROTHERS', 'BANGI', 'Selangor', 77, 'SO-01538', 10300.56, false, false, false, NULL::text, 267.61, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 16, 'ECONSAVE 10133 KJ', 'ECONSAVE', 'KAJANG', 'Selangor', 5, '616024825', 832.64, false, false, false, NULL::text, 17.38, 3.4755 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1116', 17, 'ST ROSYAM JAKEL SQUARE', 'ST ROSYAM', 'JAKEL SQUARE', 'Kuala Lumpur', 27, '26110355', 3345.56, false, false, false, NULL::text, 93.84, 3.4755 FROM ins;

-- Invoice #1121 (2026-11-18) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1121', '2026-11-18',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Kuala Lumpur","Negeri Sembilan"}'::text[], 'outbound', false, NULL,
    1800.0, 433, 4.157, 4,
    true, true, '2026-11-18', '2026-11-18', '2026-11-25', 7,
    'KL', 'GNPM- PSE', 'PSE9487', 'Barathan', 6,
    false, '81.5% Negeri Sembilan (353 ctn across Port Dickson, Forest Heights, Senawang) + 80 ctn KL. Exact 433 ctn match.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1121', 1, 'TF PORT DICKSON', 'TF VALUE-MART', 'PORT DICKSON', 'Negeri Sembilan', 280, '17157', NULL::numeric, true, false, false, NULL::text, 1163.97, 4.157 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1121', 2, 'ECONSAVE 10033 FH', 'ECONSAVE', 'FOREST HEIGHTS', 'Negeri Sembilan', 3, '6126047687', 501.64, false, false, false, NULL::text, 12.47, 4.157 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1121', 3, 'NSK QUIL CITY', 'NSK', 'QUIL CITY', 'Kuala Lumpur', 80, '649687', 15235.92, false, false, false, NULL::text, 332.56, 4.157 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1121', 4, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 16, '26111416', 1335.52, false, false, false, NULL::text, 66.51, 4.157 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1121', 5, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 54, '26111685', 7001.4, false, false, false, NULL::text, 224.48, 4.157 FROM ins;

-- Invoice #1124 (2026-11-23) — WMD TO NEGERI SEMBILAN TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1124', '2026-11-23',
    'WMD TO NEGERI SEMBILAN TO JOHOR', '{"Johor","Melaka","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    2200.0, 362, 6.0773, 7,
    true, true, '2026-11-23', '2026-11-23', '2026-11-25', 2,
    'JB', 'GNPM PMF', 'PMF9487', 'Shaarwin', 8,
    false, 'Mixed lorry containing 290 ctn 99 Merlimau (99 Speedmart, excluded) + 47 ctn Johor/NS/Melaka + 25 ctn Selangor. Duplicate PO check: Econsave 10139 SRI Kesang (6 ctn, PO 6126004835) also appears on #1130.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 1, 'CLC SG PELEK', 'CLC', 'SG PELEK', 'Selangor', 25, '2359', 1203.0, false, false, false, NULL::text, 151.93, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 2, 'ECONSAVE 10141 JSC', 'ECONSAVE', 'JASIN', 'Melaka', 2, '6126011875', 242.44, false, false, false, NULL::text, 12.15, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 3, 'ECONSAVE 10139 SRI', 'ECONSAVE', 'KESANG', 'Johor', 6, '6126004835', 762.16, false, false, false, NULL::text, 36.46, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 4, 'BIG 10 RAHANG', 'BIG 10', 'RAHANG', 'Negeri Sembilan', 11, '1768.8', 1768.8, false, false, false, NULL::text, 66.85, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 5, '99 MERLIMAU', '99 SPEEDMART', 'MERLIMAU', 'Melaka', 290, 'POA-01304486', 18895.2, false, false, true, '99 Speedmart', 1762.43, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 6, 'BIG 10 PARIT YAANI', 'BIG 10', 'PARIT YAANI', 'Johor', 11, '1768.8', 1768.8, false, false, false, NULL::text, 66.85, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 7, 'TARGET BUKIT BAKRI', 'TARGET', 'BUKIT BAKRI', 'Johor', 16, '26101341', 1787.84, false, false, false, NULL::text, 97.24, 6.0773 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1124', 8, 'TARGET BUKIT BAKRI', 'TARGET', 'BUKIT BAKRI', 'Johor', 1, '26110508', 122.16, false, false, false, NULL::text, 6.08, 6.0773 FROM ins;

-- Invoice #1127 (2026-11-23) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1127', '2026-11-23',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Kuala Lumpur","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 487, 3.6961, 7,
    true, true, '2026-11-25', '2026-11-25', '2026-11-30', 5,
    'KL', 'GNPM - PJV', 'KGE7378', 'V.Munis', 8,
    false, 'Shared KL-NS lorry: 50 ctn ST Rosyam Senawang (NS) + 437 ctn KL/Selangor. Exact 487 ctn match.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 1, 'ST ROSYAM KLANG', 'ST ROSYAM', 'KLANG', 'Selangor', 43, '26111763', 4919.04, false, false, false, NULL::text, 158.93, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 2, 'ST ROSYAM SUBANG JAYA', 'ST ROSYAM', 'SUBANG JAYA', 'Selangor', 58, '26111758', 7137.64, false, false, false, NULL::text, 214.37, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 3, 'ST ROSYAM SUBANG JAYA', 'ST ROSYAM', 'SUBANG JAYA', 'Selangor', 13, '26111756', 1247.04, false, false, false, NULL::text, 48.05, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 4, 'GT KAPAR', 'GT MART', 'KAPAR', 'Selangor', 19, '26110750', 2209.2, false, false, false, NULL::text, 70.23, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 5, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 40, '26111886', 4531.2, false, false, false, NULL::text, 147.84, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 6, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 10, '26111918', 2066.4, false, false, false, NULL::text, 36.96, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 7, 'DC TASCO SHAH ALAM', 'DC TASCO', 'SHAH ALAM', 'Selangor', 13, '1019179', 2318.4, false, false, false, NULL::text, 48.05, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 8, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 208, '4513014318', 25036.8, false, false, false, NULL::text, 768.79, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 9, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 53, '4513016310', 1330.8, false, false, false, NULL::text, 195.89, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 10, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 10, '26112292', 4132.8, false, false, false, NULL::text, 36.96, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1127', 11, 'ST ROSYAM SETIAWANGSA', 'ST ROSYAM', 'SETIAWANGSA', 'Kuala Lumpur', 20, '26112356', 1286.16, false, false, false, NULL::text, 73.92, 3.6961 FROM ins;

-- Invoice #1128 (2026-11-23) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1128', '2026-11-23',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Kuala Lumpur","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 487, 3.6961, 4,
    true, true, '2026-11-23', '2026-11-23', '2026-11-26', 3,
    'KL', 'GNPM JYE 1 ST', 'JYE7378', 'G.Thanga', 8,
    false, 'SWAPPED PDF ATTACHMENT FIXED: GDN & WMD Table were scanned under #1131 (p49-50). Only NS outlet is 99 Chembong (465 ctn, 99 Speedmart — excluded).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1128', 1, 'ECONSAVE 10047 DD', 'ECONSAVE', 'DAMANSARA DAMAI', 'Selangor', 3, '6126049815', 216.0, false, false, false, NULL::text, 11.09, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1128', 2, 'TFP COALFIELDS', 'TFP', 'PJ', 'Selangor', 3, '261103431', 708.48, false, false, false, NULL::text, 11.09, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1128', 3, 'AJ BEST', 'AJ', 'KUCHAI LAMA', 'Kuala Lumpur', 16, '0416', 5760.0, false, false, false, NULL::text, 59.14, 3.6961 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1128', 4, '99 CHEMBONG', '99 SPEEDMART', 'CHEMBONG', 'Negeri Sembilan', 465, 'POA-01304476', 26964.0, false, false, true, '99 Speedmart', 1718.69, 3.6961 FROM ins;

-- Invoice #1129 (2026-11-24) — WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1129', '2026-11-24',
    'WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR', '{"Johor"}'::text[], 'outbound', false, NULL,
    2200.0, 369, 5.9621, 12,
    true, true, '2026-11-24', '2026-11-23', '2026-11-25', 2,
    'JB', 'GNPM PSE 2/ JB', 'BRH9968', 'Vasu', 7,
    false, 'Mixed lorry containing 160 ctn 99 Yong Peng (99 Speedmart, excluded) + 209 ctn Johor outlets. Exact 369 ctn match.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 1, 'TARGET SIMPANG RENGGAM', 'TARGET', 'SIMPANG RENGGAM', 'Johor', 15, '26110841', 1106.4, false, false, false, NULL::text, 89.43, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 2, 'EXCOWELL SIMPANG RENGGAM', 'EXCOWELL', 'SIMPANG RENGGAM', 'Johor', 6, '26110910', 878.6, false, false, false, NULL::text, 35.77, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 3, 'ECONSAVE 10046 SR', 'ECONSAVE', 'SIMPANG RENGGAM', 'Johor', 10, '6126053243', 812.52, false, false, false, NULL::text, 59.62, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 4, 'ECONSAVE 10046 SR', 'ECONSAVE', 'SIMPANG RENGGAM', 'Johor', 35, '6126054169', 4521.92, false, false, false, NULL::text, 208.67, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 5, 'ECONSAVE 10016 MU', 'ECONSAVE', 'MUAR', 'Johor', 15, '6126051516', 1944.48, false, false, false, NULL::text, 89.43, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 6, 'TF MUAR', 'TF VALUE-MART', 'MUAR', 'Johor', 10, 'SO-01717', NULL::numeric, true, false, false, NULL::text, 59.62, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 7, 'BIG 10 GAMBIR', 'BIG 10', 'GAMBIR', 'Johor', 5, '884.4', 884.4, false, false, false, NULL::text, 29.81, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 8, 'ECONSAVE 10055 GB', 'ECONSAVE', 'GAMBIR', 'Johor', 12, '6126050161', 1631.16, false, false, false, NULL::text, 71.54, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 9, 'ECONSAVE 10055 GB', 'ECONSAVE', 'GAMBIR', 'Johor', 5, '6126048497', 780.4, false, false, false, NULL::text, 29.81, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 10, 'BIG 10 AYER HITAM', 'BIG 10', 'AYER HITAM', 'Johor', 11, '1768.8', 1768.8, false, false, false, NULL::text, 65.58, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 11, 'BIG 10 KLUANG', 'BIG 10', 'KLUANG', 'Johor', 16, '2653.2', 2653.2, false, false, false, NULL::text, 95.39, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 12, 'TARGET AYER HITAM', 'TARGET', 'AYER HITAM', 'Johor', 12, '26101876', 2123.6, false, false, false, NULL::text, 71.54, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 13, '99 YONG PENG', '99 SPEEDMART', 'YONG PENG', 'Johor', 160, 'POA-01304479', 10016.4, false, false, true, '99 Speedmart', 953.93, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 14, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 2, '26111434', 207.32, false, false, false, NULL::text, 11.92, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 15, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 4, '26111449', 830.64, false, false, false, NULL::text, 23.85, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 16, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 43, '26111444', 6447.04, false, false, false, NULL::text, 256.37, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 17, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 4, '26111431', 459.24, false, false, false, NULL::text, 23.85, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 18, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 1, '26111586', 448.56, false, false, false, NULL::text, 5.96, 5.9621 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1129', 19, 'TARGET SEGAMAT', 'TARGET', 'SEGAMAT', 'Johor', 3, '26111436', 447.36, false, false, false, NULL::text, 17.89, 5.9621 FROM ins;

-- Invoice #1130 (2026-11-24) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1130', '2026-11-24',
    'WMD TO MELAKA TO JOHOR', '{"Johor"}'::text[], 'outbound', false, NULL,
    2200.0, 377, 5.8355, 12,
    true, true, '2026-11-24', '2026-11-23', '2026-11-25', 2,
    'JB', 'GNPM PSE 1/ JB', 'BRH9968', 'Vasu', 7,
    true, 'Mixed lorry containing 175 ctn 99 Senai (99 Speedmart, excluded) + 202 ctn Johor outlets. GDN total corrected 369 -> 377 ctn. Duplicate PO check: Econsave 10139 SRI Kesang (6 ctn) also on #1124.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 1, 'ECONSAVE 10027 SN', 'ECONSAVE', 'SENAI', 'Johor', 20, '6126053489', 2175.96, false, false, false, NULL::text, 116.71, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 2, 'ECONSAVE 10032 DJ', 'ECONSAVE', 'KOTA TINGGI', 'Johor', 14, '6126052902', 1602.36, false, false, false, NULL::text, 81.7, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 3, 'ECONSAVE 10076 PGR', 'ECONSAVE', 'SG RENGIT', 'Johor', 11, '6126046276', 1083.64, false, false, false, NULL::text, 64.19, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 4, 'ECONSAVE 10012 KM', 'ECONSAVE', 'PASIR GUDANG', 'Johor', 5, '6126053995', 762.96, false, false, false, NULL::text, 29.18, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 5, 'TFP SOUTHKEY', 'TFP', 'SOUTHKEY', 'Johor', 2, '261157442', 491.76, false, false, false, NULL::text, 11.67, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 6, 'ECONSAVE 10116 TP/AP', 'ECONSAVE', 'KANGKAR PULAI', 'Johor', 9, '6126052053', 1254.52, false, false, false, NULL::text, 52.52, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 7, '99 SENAI', '99 SPEEDMART', 'SENAI', 'Johor', 175, 'POA-01304482', 11967.6, false, false, true, '99 Speedmart', 1021.22, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 8, 'ST ROSYAM TAMPOI', 'ST ROSYAM', 'TAMPOI', 'Johor', 95, '26111627', 22120.2, false, false, false, NULL::text, 554.38, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 9, 'BIG 10 SEGAMAT', 'BIG 10', 'SEGAMAT', 'Johor', 16, '2653.2', 2653.2, false, false, false, NULL::text, 93.37, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 10, 'TF BAJET LABIS', 'TF VALUE-MART', 'BAJET LABIS', 'Johor', 3, 'SO-01710', NULL::numeric, true, false, false, NULL::text, 17.51, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 11, 'TARGET YONG PENG', 'TARGET', 'YONG PENG', 'Johor', 19, '26110561', 3261.64, false, false, false, NULL::text, 110.88, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 12, 'TARGET YONG PENG', 'TARGET', 'YONG PENG', 'Johor', 2, '26111628', 285.12, false, false, false, NULL::text, 11.67, 5.8355 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1130', 13, 'ECONSAVE 10139 SRI', 'ECONSAVE', 'KESANG', 'Johor', 6, '6126004835', 762.16, false, false, false, NULL::text, 35.01, 5.8355 FROM ins;

-- Invoice #1131 (2026-11-24) — WMD TO PAHANG TO KL
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1131', '2026-11-24',
    'WMD TO PAHANG TO KL', '{"Negeri Sembilan","Pahang"}'::text[], 'outbound', false, NULL,
    2100.0, 440, 4.7727, 19,
    true, true, '2026-11-24', '2026-11-23', '2026-11-25', 2,
    'PAHANG', 'GNPM JYE 2ND PHNG 40FT', 'KAH9968', 'Vasu', 6,
    false, 'SWAPPED PDF ATTACHMENT FIXED: GDN p2 & WMD Table were scanned under #1128 (p58-59). Contains 28 ctn Negeri Sembilan (Econsave Bahau 4, Kuala Pilah 10, Titi 14) + 412 ctn Pahang.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 1, 'ECONSAVE 10087 JRT', 'ECONSAVE', 'JERANTUT', 'Pahang', 22, '6126047557', 2339.24, false, false, false, NULL::text, 105.0, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 2, 'ECONSAVE 10087 JRT', 'ECONSAVE', 'JERANTUT', 'Pahang', 5, '6126045956', 645.24, false, false, false, NULL::text, 23.86, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 3, 'TF JERANTUT', 'TF VALUE-MART', 'JERANTUT', 'Pahang', 22, '01703', NULL::numeric, true, false, false, NULL::text, 105.0, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 4, 'PANTAI SELAMAT', 'PANTAI SELAMAT', 'GAMBANG', 'Pahang', 79, '31265', 17010.96, false, false, false, NULL::text, 377.05, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 5, 'PASARAYA BS JERANTUT', 'PASARAYA BS', 'JERANTUT', 'Pahang', 5, '26110440', 629.88, false, false, false, NULL::text, 23.86, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 6, 'ECONSAVE 10083 JK', 'ECONSAVE', 'JENGKA', 'Pahang', 8, '6126046032', 860.64, false, false, false, NULL::text, 38.18, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 7, 'ECONSAVE 10083 JK', 'ECONSAVE', 'JENGKA', 'Pahang', 13, '6126045624', 1690.44, false, false, false, NULL::text, 62.05, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 8, 'TF JENKA', 'TF VALUE-MART', 'JENGKA', 'Pahang', 23, 'DO-01642', NULL::numeric, true, false, false, NULL::text, 109.77, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 9, 'TF MENTAKAB 1', 'TF VALUE-MART', 'MENTAKAB 1', 'Pahang', 29, 'DO-01644', NULL::numeric, true, false, false, NULL::text, 138.41, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 10, 'TF MENTAKAB 2', 'TF VALUE-MART', 'MENTAKAB 2', 'Pahang', 8, 'DO-01646', NULL::numeric, true, false, false, NULL::text, 38.18, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 11, 'TF TEMERLOH', 'TF VALUE-MART', 'TEMERLOH', 'Pahang', 30, 'DO-01648', NULL::numeric, true, false, false, NULL::text, 143.18, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 12, 'TF BERA', 'TF VALUE-MART', 'BERA', 'Pahang', 16, 'DO-01650', NULL::numeric, true, false, false, NULL::text, 76.36, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 13, 'PASARAYA BS TEMERLOH', 'PASARAYA BS', 'TEMERLOH', 'Pahang', 6, '26110453', 819.24, false, false, false, NULL::text, 28.64, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 14, 'ECONSAVE 10073 TRI', 'ECONSAVE', 'TRIANG', 'Pahang', 9, '6126048923', 1056.92, false, false, false, NULL::text, 42.95, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 15, 'ECONSAVE 10073 TRI', 'ECONSAVE', 'TRIANG', 'Pahang', 12, '6126047111', 1645.28, false, false, false, NULL::text, 57.27, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 16, 'ECONSAVE 10024 BH', 'ECONSAVE', 'BAHAU', 'Negeri Sembilan', 4, '6126047353', 526.84, false, false, false, NULL::text, 19.09, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 17, 'ECONSAVE 10036 KH', 'ECONSAVE', 'KUALA PILAH', 'Negeri Sembilan', 3, '6126046720', 501.64, false, false, false, NULL::text, 14.32, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 18, 'ECONSAVE 10036 KH', 'ECONSAVE', 'KUALA PILAH', 'Negeri Sembilan', 7, '6126046703', 1195.32, false, false, false, NULL::text, 33.41, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 19, 'ECONSAVE 10096 TT', 'ECONSAVE', 'TITI', 'Negeri Sembilan', 9, '6126040121', 852.52, false, false, false, NULL::text, 42.95, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 20, 'ECONSAVE 10096 TT', 'ECONSAVE', 'TITI', 'Negeri Sembilan', 5, '6126040064', 715.64, false, false, false, NULL::text, 23.86, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 21, 'TF BENTONG 1', 'TF VALUE-MART', 'BENTONG 1', 'Pahang', 22, 'DO-01632', NULL::numeric, true, false, false, NULL::text, 105.0, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 22, 'TF BENTONG 2', 'TF VALUE-MART', 'BENTONG 2', 'Pahang', 30, 'DO-01634', NULL::numeric, true, false, false, NULL::text, 143.18, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 23, 'TF RAUB', 'TF VALUE-MART', 'RAUB', 'Pahang', 31, 'DO-01637', NULL::numeric, true, false, false, NULL::text, 147.95, 4.7727 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1131', 24, 'TF KUALA LIPIS', 'TF VALUE-MART', 'KUALA LIPIS', 'Pahang', 42, 'DO-01639', NULL::numeric, true, false, false, NULL::text, 200.45, 4.7727 FROM ins;

-- Invoice #1136 (2026-11-25) — WMD TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1136', '2026-11-25',
    'WMD TO MELAKA TO JOHOR', '{"Johor"}'::text[], 'outbound', true, 'Eco Shop',
    2200.0, 569, 3.8664, 1,
    true, true, '2026-11-25', '2026-11-25', '2026-11-26', 1,
    'JB', 'GNPM - KGE', 'KGE7378', 'V.Munis', 12,
    true, 'EXCLUDED: Route listed as ''WMD TO MELAKA TO JOHOR'', but GDN & WMD Table confirm 100% ECO SHOP JEMENTAH (428 + 141 = 569 ctn).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1136', 1, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 428, 'WJIPOL00053198', 21057.6, false, false, true, 'Eco Shop', 1654.83, 3.8664 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1136', 2, 'ECO SHOP JEMENTAH', 'ECO SHOP', 'JEMENTAH', 'Johor', 141, 'WJIPOL00052461', 9136.8, false, false, true, 'Eco Shop', 545.17, 3.8664 FROM ins;

-- Invoice #1138 (2026-11-25) — WMD TO ECO SHOP JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1138', '2026-11-25',
    'WMD TO ECO SHOP JOHOR', '{"Johor"}'::text[], 'outbound', true, 'Eco Shop',
    2950.0, 1995, 1.4787, 1,
    true, true, '2026-11-25', '2026-11-25', NULL, NULL,
    'JB', 'GNPM', NULL, NULL, NULL,
    false, 'Excluded full-lorry Eco Shop Johor delivery.'
  ) RETURNING id
)
SELECT id FROM ins;

-- Invoice #1140 (2026-11-28) — WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1140', '2026-11-28',
    'WMD TO NEGERI SEMBILAN TO MELAKA TO JOHOR', '{"Kuala Lumpur","Negeri Sembilan","Selangor"}'::text[], 'outbound', false, NULL,
    2200.0, 421, 5.2257, 12,
    true, true, '2026-11-28', '2026-11-28', '2026-12-01', 3,
    'KL & JB', 'GNPM JYE 2ND KL & JB', 'JYE7378', 'G.Thanga', 7,
    true, 'CTN revised 431 -> 421 ctn (ST Semenyih reduced 67 -> 57 ctn). 231 ctn Negeri Sembilan + 190 ctn KL/Selangor (0 Melaka/Johor despite route label).'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 1, 'ST ROSYAM SHAH ALAM', 'ST ROSYAM', 'SHAH ALAM', 'Selangor', 82, '12064/2102', 9569.68, false, false, false, NULL::text, 428.5, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 2, 'TFP LEISURE MALL', 'TFP', 'LEISURE MALL', 'Kuala Lumpur', 7, '46463/71820', 1557.0, false, false, false, NULL::text, 36.58, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 3, 'ST ROSYAM SENAWANG', 'ST ROSYAM', 'SENAWANG', 'Negeri Sembilan', 36, '12359', 3079.8, false, false, false, NULL::text, 188.12, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 4, 'ZEMART SENAWANG', 'ZEMART', 'SENAWANG', 'Negeri Sembilan', 94, '362/363', 12172.64, false, false, false, NULL::text, 491.21, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 5, 'ECONSAVE FOREST HEIGHTS', 'ECONSAVE', 'FOREST HEIGHTS', 'Negeri Sembilan', 10, '50862', 1163.48, false, false, false, NULL::text, 52.26, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 6, 'BIG 10 RAHANG', 'BIG 10', 'RAHANG', 'Negeri Sembilan', 0, 'RESENDING', NULL::numeric, false, false, false, NULL::text, 0.0, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 7, 'ST SEMENYIH', 'ST ROSYAM', 'SEMENYIH', 'Selangor', 57, '1994/1494', 14108.28, false, false, false, NULL::text, 297.86, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 8, 'B FAMILY REMBAU', 'B FAMILY', 'REMBAU', 'Negeri Sembilan', 52, '6024/600273', 6425.52, false, false, false, NULL::text, 271.73, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 9, 'BIG 10 TAMPIN', 'BIG 10', 'TAMPIN', 'Negeri Sembilan', 12, 'DO-01782', 1768.8, false, false, false, NULL::text, 62.71, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 10, 'ECONSAVE TAMPIN', 'ECONSAVE', 'TAMPIN', 'Negeri Sembilan', 27, '682/120/681', 3244.68, false, false, false, NULL::text, 141.09, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 11, 'NSK PARAGON', 'NSK', 'PARAGON', 'Selangor', 25, '11387', 3851.72, false, false, false, NULL::text, 130.64, 5.2257 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1140', 12, 'NSK CHERAS', 'NSK', 'CHERAS', 'Selangor', 19, '7189', 2950.08, false, false, false, NULL::text, 99.29, 5.2257 FROM ins;

-- Invoice #1143 (2026-11-30) — WMD TO KL TO NEGERI SEMBILAN
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1143', '2026-11-30',
    'WMD TO KL TO NEGERI SEMBILAN', '{"Johor","Selangor"}'::text[], 'outbound', false, NULL,
    1800.0, 604, 2.9801, 8,
    true, true, '2026-12-02', '2026-12-02', '2026-12-05', 3,
    'KL', 'GNPM VBL', 'VBL7369', 'Kalaiarasu', 8,
    true, 'Handwritten urgent add-ons (+222 ctn) revised 382 -> 604 ctn (RM 4.71 -> RM 2.98/ctn). Carried 82 ctn Target Batu Pahat (Johor) + 522 ctn Selangor.'
  ) RETURNING id
)
INSERT INTO public.logistics_line_items (
  invoice_id, transporter_code, billing_month, invoice_no, seq,
  outlet_name, customer_chain, area, state, ctn, po_no, goods_value,
  is_consignment, is_urgent, is_excluded, exclusion_reason, allocated_cost, cost_per_ctn
)
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 1, 'ECONSAVE 10002 KP', 'ECONSAVE', 'KAPAR', 'Selangor', 2, '6126043003', 176.6, false, false, false, NULL::text, 5.96, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 2, 'NINSO KAPAR', 'NINSO', 'KAPAR', 'Selangor', 210, '26110782', 14106.0, false, false, false, NULL::text, 625.83, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 3, 'DC TASCO SHAH ALAM', 'DC TASCO', 'SHAH ALAM', 'Selangor', 25, '1021716', 4157.76, false, false, false, NULL::text, 74.5, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 4, 'MYDIN SHAH ALAM', 'MYDIN', 'SHAH ALAM', 'Selangor', 41, '4513035106', 2198.4, false, false, false, NULL::text, 122.19, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 5, 'SRI TERNAK BATU CAVES', 'SRI TERNAK', 'BATU CAVES', 'Selangor', 22, '26113873', 2182.56, false, false, false, NULL::text, 65.56, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 6, 'TARGET BATU PAHAT', 'TARGET', 'BATU PAHAT', 'Johor', 8, '26090402', 1719.36, false, false, false, NULL::text, 23.84, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 7, 'TARGET BATU PAHAT', 'TARGET', 'BATU PAHAT', 'Johor', 74, '26090401', 12621.28, false, false, false, NULL::text, 220.53, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 8, 'ST ROSYAM SEMENYIH', 'ST ROSYAM', 'SEMENYIH', 'Selangor', 60, NULL::text, NULL::numeric, false, true, false, NULL::text, 178.81, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 9, 'ST ROSYAM KLANG', 'ST ROSYAM', 'KLANG', 'Selangor', 140, NULL::text, NULL::numeric, false, true, false, NULL::text, 417.22, 2.9801 FROM ins UNION ALL
  SELECT id, 'PNS_MAJU', '2026-11', '1143', 10, 'SRI TERNAK SELAYANG', 'SRI TERNAK', 'SELAYANG', 'Selangor', 22, NULL::text, NULL::numeric, false, true, false, NULL::text, 65.56, 2.9801 FROM ins;

-- Invoice #1144 (2026-11-30) — RETURN OVERALL 319 CARTONS
WITH ins AS (
  INSERT INTO public.logistics_invoices (
    transporter_code, transporter_name, billing_month, invoice_no, invoice_date,
    route_details, states_covered, record_type, is_excluded, exclusion_reason,
    invoice_amount, total_ctn, cost_per_ctn, location_count,
    has_gdn, has_wmd_table, gdn_date, loading_date, delivery_date, transit_days,
    wmd_region_tag, supplier_code, vehicle_no, driver_name, total_pallets,
    handwritten_revision, audit_notes
  ) VALUES (
    'PNS_MAJU', 'PNS Maju Enterprise (GNPM)', '2026-11', '1144', '2026-11-30',
    'RETURN OVERALL 319 CARTONS', '{"Johor","Negeri Sembilan","Melaka"}'::text[], 'return', false, NULL,
    957.0, 319, 3.0, 0,
    false, false, NULL, NULL, NULL, NULL,
    'RETURN', 'GNPM', NULL, NULL, NULL,
    false, 'Monthly return invoice billed at flat RM 3.00/ctn across 319 returned cartons (no GDN/table breakdown).'
  ) RETURNING id
)
SELECT id FROM ins;

COMMIT;
