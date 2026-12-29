-- =============================================================================
-- WMD Logistics Dashboard — Seed Data: PNS Maju Enterprise (OCT 2026)
-- Scope: Johor, Negeri Sembilan & Melaka (plus Separate Returns & Exclusions)
-- Idempotent: deletes & reinserts PNS_MAJU / 2026-10 cleanly.
-- =============================================================================

BEGIN;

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

COMMIT;
