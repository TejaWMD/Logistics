# WMD Logistics Dashboard

Standalone logistics analytics and transporter quotation comparison web app for **Johor, Negeri Sembilan & Melaka** (automatically excluding **99 Speedmart** and **Eco Shop / Eco Chop**).

## Supabase Setup

This project connects to Supabase project `efqktcddurpbpkcbnrgx` (`https://efqktcddurpbpkcbnrgx.supabase.co`).

### 1. Initialize the New Logistics Database (`efqktcddurpbpkcbnrgx`)
Open the Supabase SQL Editor for `efqktcddurpbpkcbnrgx` and run:
- `supabase/00_all_in_one_setup.sql` (creates schema, indexes, RLS policies, and loads both **October 2026** and **November 2026** verified PNS Maju data)

*(Or run `01_logistics_schema.sql`, `02_seed_oct2026.sql`, and `03_seed_nov2026.sql` individually in order.)*

### 2. Clean Up the Old Sales Database (`mjichzlfjhmmjuxwizaj`)
Open the Supabase SQL Editor for the old Sales Dashboard project (`mjichzlfjhmmjuxwizaj`) and run:
- `supabase/99_cleanup_old_sales_db.sql`

This drops `logistics_line_items`, `logistics_invoices`, and `logistics_quotations` cleanly without touching any Sales, Listing, or Order Tracking tables.

## Local Development

```bash
npm install
npm run dev
```

## Production Build

```bash
npm run build
```
