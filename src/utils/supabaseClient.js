// src/utils/supabaseClient.js
// Dedicated Supabase project for WMD Logistics Dashboard (efqktcddurpbpkcbnrgx)

export const LOGISTICS_SUPABASE_URL = (
  import.meta.env?.VITE_LOGISTICS_SUPABASE_URL ||
  'https://efqktcddurpbpkcbnrgx.supabase.co'
)
  .trim()
  .replace(/\/+$/, '');

export const LOGISTICS_SUPABASE_ANON_KEY = (
  import.meta.env?.VITE_LOGISTICS_SUPABASE_ANON_KEY ||
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVmcWt0Y2RkdXJwYnBrY2Jucmd4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTg1MDY1NDEsImV4cCI6MjExNDA4MjU0MX0.5USd7PZ0qpJf_gYZh3dnQclXDrfaIpbdVUIEIaUjdj8'
).trim();
