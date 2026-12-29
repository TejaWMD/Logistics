-- =============================================================================
-- WMD Logistics Dashboard — Seed Data: PNS Maju Enterprise (NOV 2026)
-- Scope: Johor, Negeri Sembilan & Melaka (plus Separate Return #1144 & Exclusions)
-- Idempotent: deletes & reinserts PNS_MAJU / 2026-11 cleanly.
-- =============================================================================

BEGIN;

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
