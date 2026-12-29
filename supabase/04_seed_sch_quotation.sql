-- =============================================================================
-- WMD Logistics Dashboard — Seed Quotation: SCH Logistics Sdn. Bhd. (23 Dec 2026)
-- Idempotent: replaces any existing SCH Logistics (23 Dec 2026) row cleanly.
-- =============================================================================

BEGIN;

DELETE FROM public.logistics_quotations
WHERE quote_name = 'SCH Logistics (23 Dec 2026)'
  AND transporter_name = 'SCH Logistics Sdn. Bhd.';

INSERT INTO public.logistics_quotations (
  quote_name,
  transporter_name,
  pricing_model,
  rates,
  notes,
  is_active,
  created_by
) VALUES (
  'SCH Logistics (23 Dec 2026)',
  'SCH Logistics Sdn. Bhd.',
  'hybrid',
  '{
    "minPallets": 100,
    "palletMonthlyRate": 40,
    "tolerancePallets": 50,
    "extraPalletDailyRate": 1.2,
    "linehaul40Rate": 1300,
    "inbound40Rate": 600,
    "inbound20Rate": 300,
    "loadsPerMonth": 2,
    "pickingPerCtn": 0.2,
    "tier1MaxCtn": 99,
    "tier1Rate": 3.0,
    "tier2MaxCtn": 199,
    "tier2Rate": 2.5,
    "tier3Rate": 2.0,
    "tierBasis": "outlet_drop",
    "includeReturns": false,
    "returnRatePerCtn": 3.0,
    "quoteDate": "2026-12-23",
    "dieselBasePrice": 2.15,
    "paymentTermsDays": 30,
    "probationMonths": 3,
    "claimWindowDays": 7
  }'::jsonb,
  'Melaka 3PL Hub (Taman Teknologi Cheng). Min 100 pallets @ RM 40/plt (RM 4,000/mo), Penang->Melaka 40ft RM 1,300, Inbound break-bulk RM 600/40ft, Picking & POD RM 0.20/ctn, Delivery NS/Melaka/JB: <100 ctn RM 3.00, 101-199 ctn RM 2.50, 200+ ctn RM 2.00. 3-month probation with auto-renewal; rates pegged to RM 2.15/L diesel.',
  true,
  'system'
);

COMMIT;
