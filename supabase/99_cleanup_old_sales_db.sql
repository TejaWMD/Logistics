-- =============================================================================
-- Cleanup Script: Remove All Logistics Tables & Data from OLD Sales Database
-- Run this ONCE in the OLD Sales Supabase SQL Editor:
--   Project: mjichzlfjhmmjuxwizaj (https://mjichzlfjhmmjuxwizaj.supabase.co)
--
-- Safely removes ONLY the 3 logistics tables, their indexes, RLS policies,
-- triggers, and identity sequences. Leaves public.set_updated_at() and all
-- Sales / Listing / Order Tracking tables completely untouched.
-- =============================================================================

BEGIN;

DROP TABLE IF EXISTS public.logistics_line_items CASCADE;
DROP TABLE IF EXISTS public.logistics_invoices CASCADE;
DROP TABLE IF EXISTS public.logistics_quotations CASCADE;

COMMIT;
