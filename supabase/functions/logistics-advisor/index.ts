import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const TARGET_STATES = ["Johor", "Negeri Sembilan", "Melaka"];

function isExcludedName(text = "") {
  const s = String(text || "").toLowerCase().replace(/\s+/g, " ").trim();
  if (!s) return false;
  return (
    /^99\b/.test(s) ||
    s.includes("99 speedmart") ||
    s.includes("99 speed mart") ||
    s.includes("speedmart") ||
    s.includes("ecoshop") ||
    s.includes("eco shop") ||
    s.includes("eco chop") ||
    s.includes("ecochop")
  );
}

function round2(n: number) {
  return Math.round((Number(n) || 0) * 100) / 100;
}

interface InvoiceRow {
  id: number;
  transporter_code: string;
  transporter_name: string;
  billing_month: string;
  invoice_no: string;
  invoice_date: string;
  route_details: string;
  states_covered: string[] | null;
  record_type: string;
  is_excluded: boolean;
  exclusion_reason: string | null;
  invoice_amount: number;
  total_ctn: number;
  cost_per_ctn: number;
  location_count: number;
  has_gdn: boolean;
  has_wmd_table: boolean;
  transit_days: number | null;
  vehicle_no: string | null;
  driver_name: string | null;
  total_pallets: number | null;
  handwritten_revision: boolean;
  audit_notes: string | null;
}

interface LineItemRow {
  id: number;
  invoice_id: number;
  billing_month: string;
  invoice_no: string;
  outlet_name: string;
  customer_chain: string;
  area: string;
  state: string;
  ctn: number;
  goods_value: number | null;
  is_consignment: boolean;
  is_urgent: boolean;
  is_excluded: boolean;
  allocated_cost: number;
}

interface QuotationRow {
  id: number;
  quote_name: string;
  transporter_name: string;
  pricing_model: string;
  rates: Record<string, unknown>;
  notes: string | null;
  is_active: boolean;
  updated_at: string;
}

async function fetchAllRows<T>(
  supabase: ReturnType<typeof createClient>,
  table: string,
  selectCols: string,
  orderCol: string
): Promise<T[]> {
  const PAGE = 1000;
  let offset = 0;
  const rows: T[] = [];
  while (true) {
    const { data, error } = await supabase
      .from(table)
      .select(selectCols)
      .order(orderCol, { ascending: true })
      .range(offset, offset + PAGE - 1);
    if (error) throw new Error(`DB read failed (${table}): ${error.message}`);
    if (!data || data.length === 0) break;
    rows.push(...(data as T[]));
    if (data.length < PAGE) break;
    offset += PAGE;
  }
  return rows;
}

function buildKnowledgeBase(
  invoices: InvoiceRow[],
  items: LineItemRow[],
  quotations: QuotationRow[],
  activeContext?: Record<string, unknown>
) {
  const itemsByInvoice = new Map<number, LineItemRow[]>();
  for (const it of items) {
    const list = itemsByInvoice.get(it.invoice_id) || [];
    list.push(it);
    itemsByInvoice.set(it.invoice_id, list);
  }

  const outboundAll = invoices.filter((i) => i.record_type === "outbound");
  const returnAll = invoices.filter((i) => i.record_type === "return");
  const months = Array.from(new Set(outboundAll.map((i) => i.billing_month))).sort();
  const monthCount = Math.max(1, months.length);

  // Fleet & overall GNPM operational workload (all outbound trips)
  const fleetMap = new Map<
    string,
    { vehicle: string; drivers: Set<string>; trips: number; ctn: number; stopsSum: number; transitSum: number; transitCount: number; maxTransit: number }
  >();
  for (const inv of outboundAll) {
    const v = (inv.vehicle_no || "UNRECORDED").trim().toUpperCase();
    if (!fleetMap.has(v)) {
      fleetMap.set(v, { vehicle: v, drivers: new Set(), trips: 0, ctn: 0, stopsSum: 0, transitSum: 0, transitCount: 0, maxTransit: 0 });
    }
    const f = fleetMap.get(v)!;
    f.trips += 1;
    f.ctn += Number(inv.total_ctn) || 0;
    f.stopsSum += Number(inv.location_count) || 0;
    if (inv.driver_name) f.drivers.add(inv.driver_name);
    if (inv.transit_days != null && Number(inv.transit_days) >= 0) {
      f.transitSum += Number(inv.transit_days);
      f.transitCount += 1;
      f.maxTransit = Math.max(f.maxTransit, Number(inv.transit_days));
    }
  }
  const topFleet = Array.from(fleetMap.values())
    .sort((a, b) => b.trips - a.trips)
    .slice(0, 8)
    .map((f) => ({
      vehicle: f.vehicle,
      drivers: Array.from(f.drivers),
      trips: f.trips,
      total_ctn: f.ctn,
      avg_stops: round2(f.stopsSum / f.trips),
      avg_transit_days: f.transitCount ? round2(f.transitSum / f.transitCount) : null,
      max_transit_days: f.transitCount ? f.maxTransit : null,
    }));

  // Southern active scope (Johor, Negeri Sembilan, Melaka; excl. 99 Speedmart & Eco Shop)
  const southMonthly = new Map<string, { month: string; trips: number; ctn: number; cost: number; drops: number; urgent_ctn: number; goods_val: number }>();
  const southState = new Map<string, { state: string; ctn: number; cost: number; trips: Set<number>; outlets: Set<string> }>();
  const southChain = new Map<string, { chain: string; ctn: number; cost: number; outlets: Set<string>; drops: Set<string> }>();
  const southOutlet = new Map<string, { outlet: string; area: string; state: string; chain: string; ctn: number; cost: number; trips: number; max_transit: number }>();
  const dropMap = new Map<string, { month: string; state: string; ctn: number; cost: number }>();

  let southTripsCount = 0;
  let pureSouthActiveTrips = 0;
  let piggyback99EcoTrips = 0;
  let sharedOtherStateTrips = 0;
  let southTransitSum = 0;
  let southTransitCount = 0;
  let southTransit4Plus = 0;
  let southTransit5Plus = 0;
  let southMaxTransit = 0;
  let southStopsSum = 0;
  let southMaxStops = 0;
  let southStops10Plus = 0;
  let southRevisions = 0;
  let southMissingDocs = 0;
  let totalPalletsRecorded = 0;
  let totalPalletCtn = 0;
  const auditHighlights: string[] = [];
  const routeRateMap = new Map<string, { route: string; trips: number; rates: Set<number>; avg_ctn: number; full_ctn: number }>();

  for (const inv of outboundAll) {
    if (inv.is_excluded) continue;
    const rawItems = itemsByInvoice.get(inv.id) || [];
    if (rawItems.length === 0) {
      if (!inv.has_gdn && !inv.has_wmd_table) {
        auditHighlights.push(`Inv #${inv.invoice_no} (${inv.invoice_date}): Missing both GDN & WMD table (RM ${inv.invoice_amount}, ${inv.total_ctn} ctn, route: ${inv.route_details}).`);
      }
      continue;
    }

    const activeItems = rawItems.filter((it) => !it.is_excluded && !isExcludedName(it.outlet_name) && !isExcludedName(it.customer_chain));
    const exclItems = rawItems.filter((it) => it.is_excluded || isExcludedName(it.outlet_name) || isExcludedName(it.customer_chain));
    const southItems = activeItems.filter((it) => TARGET_STATES.includes(it.state));
    if (southItems.length === 0) continue;

    const otherActiveItems = activeItems.filter((it) => !TARGET_STATES.includes(it.state));
    southTripsCount += 1;
    if (exclItems.length === 0 && otherActiveItems.length === 0) pureSouthActiveTrips += 1;
    if (exclItems.length > 0) piggyback99EcoTrips += 1;
    if (otherActiveItems.length > 0) sharedOtherStateTrips += 1;

    if (inv.transit_days != null && Number(inv.transit_days) >= 0) {
      const td = Number(inv.transit_days);
      southTransitSum += td;
      southTransitCount += 1;
      if (td >= 4) southTransit4Plus += 1;
      if (td >= 5) southTransit5Plus += 1;
      southMaxTransit = Math.max(southMaxTransit, td);
    }

    const stops = Number(inv.location_count) || rawItems.length;
    southStopsSum += stops;
    southMaxStops = Math.max(southMaxStops, stops);
    if (stops >= 10) southStops10Plus += 1;
    if (inv.handwritten_revision) southRevisions += 1;
    if (!inv.has_gdn || !inv.has_wmd_table) southMissingDocs += 1;

    if (Number(inv.total_pallets) > 0) {
      totalPalletsRecorded += Number(inv.total_pallets);
      totalPalletCtn += Number(inv.total_ctn) || 0;
    }

    // Route rates
    const rk = inv.route_details;
    if (!routeRateMap.has(rk)) {
      routeRateMap.set(rk, { route: rk, trips: 0, rates: new Set(), avg_ctn: 0, full_ctn: 0 });
    }
    const rr = routeRateMap.get(rk)!;
    rr.trips += 1;
    rr.rates.add(Number(inv.invoice_amount) || 0);
    rr.full_ctn += Number(inv.total_ctn) || 0;

    if (
      (inv.transit_days != null && Number(inv.transit_days) >= 5) ||
      (inv.audit_notes && /urgent|resend|missing|incomplete|duplicate|crossed|omitted/i.test(inv.audit_notes))
    ) {
      auditHighlights.push(
        `Inv #${inv.invoice_no} (${inv.invoice_date}, ${inv.vehicle_no || "N/A"}, ${inv.transit_days ?? "?"}d transit, ${stops} stops, RM ${inv.invoice_amount}): ${String(inv.audit_notes || "").slice(0, 180)}`
      );
    }

    if (!southMonthly.has(inv.billing_month)) {
      southMonthly.set(inv.billing_month, { month: inv.billing_month, trips: 0, ctn: 0, cost: 0, drops: 0, urgent_ctn: 0, goods_val: 0 });
    }
    const mb = southMonthly.get(inv.billing_month)!;
    mb.trips += 1;

    const invCostPerCtn = Number(inv.total_ctn) > 0 ? Number(inv.invoice_amount) / Number(inv.total_ctn) : Number(inv.cost_per_ctn) || 0;

    for (const it of southItems) {
      const ctn = Number(it.ctn) || 0;
      const cost = Number(it.allocated_cost) > 0 ? Number(it.allocated_cost) : ctn * invCostPerCtn;

      mb.ctn += ctn;
      mb.cost += cost;
      if (it.is_urgent) mb.urgent_ctn += ctn;
      if (!it.is_consignment && Number(it.goods_value) > 0) mb.goods_val += Number(it.goods_value);

      if (!southState.has(it.state)) {
        southState.set(it.state, { state: it.state, ctn: 0, cost: 0, trips: new Set(), outlets: new Set() });
      }
      const sb = southState.get(it.state)!;
      sb.ctn += ctn;
      sb.cost += cost;
      sb.trips.add(inv.id);
      sb.outlets.add(`${it.outlet_name}||${it.area}`);

      const ck = it.customer_chain || "OTHER";
      if (!southChain.has(ck)) {
        southChain.set(ck, { chain: ck, ctn: 0, cost: 0, outlets: new Set(), drops: new Set() });
      }
      const cb = southChain.get(ck)!;
      cb.ctn += ctn;
      cb.cost += cost;
      cb.outlets.add(`${it.outlet_name}||${it.area}`);
      cb.drops.add(`${inv.id}||${it.outlet_name}||${it.area}`);

      const ok = `${it.outlet_name}||${it.area}||${it.state}`;
      if (!southOutlet.has(ok)) {
        southOutlet.set(ok, { outlet: it.outlet_name, area: it.area, state: it.state, chain: ck, ctn: 0, cost: 0, trips: 0, max_transit: 0 });
      }
      const ob = southOutlet.get(ok)!;
      ob.ctn += ctn;
      ob.cost += cost;
      ob.trips += 1;
      if (inv.transit_days != null) ob.max_transit = Math.max(ob.max_transit, Number(inv.transit_days));

      const dk = `${inv.id}||${it.outlet_name}||${it.area}`;
      if (!dropMap.has(dk)) {
        dropMap.set(dk, { month: inv.billing_month, state: it.state, ctn: 0, cost: 0 });
      }
      const db = dropMap.get(dk)!;
      db.ctn += ctn;
      db.cost += cost;
    }
  }

  // Drop tier stats (matching SCH tiers)
  const tierStats = {
    small_under_100: { drops: 0, ctn: 0 },
    medium_100_to_199: { drops: 0, ctn: 0 },
    large_200_plus: { drops: 0, ctn: 0 },
  };
  for (const d of dropMap.values()) {
    const mb = southMonthly.get(d.month);
    if (mb) mb.drops += 1;
    if (d.ctn <= 99) {
      tierStats.small_under_100.drops += 1;
      tierStats.small_under_100.ctn += d.ctn;
    } else if (d.ctn <= 199) {
      tierStats.medium_100_to_199.drops += 1;
      tierStats.medium_100_to_199.ctn += d.ctn;
    } else {
      tierStats.large_200_plus.drops += 1;
      tierStats.large_200_plus.ctn += d.ctn;
    }
  }

  const totalSouthCtn = Array.from(southMonthly.values()).reduce((s, m) => s + m.ctn, 0);
  const totalSouthCost = Array.from(southMonthly.values()).reduce((s, m) => s + m.cost, 0);
  const avgMonthlyCtn = totalSouthCtn / monthCount;
  const avgMonthlyGnpmCost = totalSouthCost / monthCount;
  const avgCtnPerPallet = totalPalletsRecorded > 0 ? totalPalletCtn / totalPalletsRecorded : 72;
  const estPalletsPerMonth = avgMonthlyCtn / avgCtnPerPallet;

  // Returns summary
  const totalReturnCost = returnAll.reduce((s, r) => s + (Number(r.invoice_amount) || 0), 0);
  const totalReturnCtn = returnAll.reduce((s, r) => s + (Number(r.total_ctn) || 0), 0);

  // SCH Baseline Simulation from active hybrid quotation
  const schQuote = quotations.find((q) => q.pricing_model === "hybrid") || quotations[0] || null;
  let schBaselineSummary = null;
  if (schQuote && schQuote.pricing_model === "hybrid") {
    const r = schQuote.rates as Record<string, number>;
    const minPallets = Number(r.minPallets ?? 100);
    const palletRate = Number(r.palletMonthlyRate ?? 40);
    const loadsPerMonth = Number(r.loadsPerMonth ?? 2);
    const linehaul40 = Number(r.linehaul40Rate ?? 1300);
    const inbound40 = Number(r.inbound40Rate ?? 600);
    const picking = Number(r.pickingPerCtn ?? 0.2);
    const t1 = Number(r.tier1Rate ?? 3.0);
    const t2 = Number(r.tier2Rate ?? 2.5);
    const t3 = Number(r.tier3Rate ?? 2.0);

    const totalDelivery =
      tierStats.small_under_100.ctn * t1 +
      tierStats.medium_100_to_199.ctn * t2 +
      tierStats.large_200_plus.ctn * t3;
    const monthlyStorage = minPallets * palletRate;
    const monthlyLinehaul = loadsPerMonth * linehaul40;
    const monthlyInbound = loadsPerMonth * inbound40;
    const monthlyPicking = (totalSouthCtn * picking) / monthCount;
    const monthlyDelivery = totalDelivery / monthCount;
    const monthlySchTotal = monthlyStorage + monthlyLinehaul + monthlyInbound + monthlyPicking + monthlyDelivery;
    const monthlyDiff = monthlySchTotal - avgMonthlyGnpmCost;

    schBaselineSummary = {
      quote_name: schQuote.quote_name,
      monthly_storage_rm: round2(monthlyStorage),
      monthly_linehaul_rm: round2(monthlyLinehaul),
      monthly_inbound_rm: round2(monthlyInbound),
      monthly_picking_rm: round2(monthlyPicking),
      monthly_delivery_rm: round2(monthlyDelivery),
      monthly_total_rm: round2(monthlySchTotal),
      cost_per_ctn_rm: round2(avgMonthlyCtn > 0 ? monthlySchTotal / avgMonthlyCtn : 0),
      blended_delivery_rate_rm: round2(totalSouthCtn > 0 ? totalDelivery / totalSouthCtn : 0),
      monthly_diff_vs_gnpm_rm: round2(monthlyDiff),
      diff_pct_vs_gnpm: round2(avgMonthlyGnpmCost > 0 ? (monthlyDiff / avgMonthlyGnpmCost) * 100 : 0),
      annual_diff_rm: round2(monthlyDiff * 12),
    };
  }

  return {
    scope: "West Malayan Group (WMD) — Southern Region (Johor, Negeri Sembilan, Melaka), excluding 99 Speedmart & Eco Shop",
    uploaded_data_coverage: {
      months_available: months,
      total_outbound_invoices_in_db: outboundAll.length,
      total_return_invoices_in_db: returnAll.length,
      saved_quotations_count: quotations.length,
    },
    gnpm_actuals_southern_active: {
      months_count: monthCount,
      total_ctn: totalSouthCtn,
      avg_monthly_ctn: round2(avgMonthlyCtn),
      total_cost_rm: round2(totalSouthCost),
      avg_monthly_cost_rm: round2(avgMonthlyGnpmCost),
      avg_cost_per_ctn_rm: round2(totalSouthCtn > 0 ? totalSouthCost / totalSouthCtn : 0),
      avg_ctn_per_pallet: round2(avgCtnPerPallet),
      est_pallets_per_month: round2(estPalletsPerMonth),
      monthly_breakdown: Array.from(southMonthly.values())
        .sort((a, b) => a.month.localeCompare(b.month))
        .map((m) => ({
          month: m.month,
          trips: m.trips,
          drops: m.drops,
          ctn: m.ctn,
          cost_rm: round2(m.cost),
          cost_per_ctn_rm: round2(m.ctn > 0 ? m.cost / m.ctn : 0),
          urgent_ctn: m.urgent_ctn,
          goods_value_rm: round2(m.goods_val),
        })),
      by_state: Array.from(southState.values())
        .sort((a, b) => b.cost - a.cost)
        .map((s) => ({
          state: s.state,
          total_ctn_2mo: s.ctn,
          avg_monthly_ctn: round2(s.ctn / monthCount),
          avg_monthly_cost_rm: round2(s.cost / monthCount),
          avg_cost_per_ctn_rm: round2(s.ctn > 0 ? s.cost / s.ctn : 0),
          unique_outlets: s.outlets.size,
          trips_2mo: s.trips.size,
        })),
      drop_size_tiers: {
        total_drops_2mo: dropMap.size,
        small_under_100: {
          ...tierStats.small_under_100,
          drop_share_pct: round2(dropMap.size ? (tierStats.small_under_100.drops / dropMap.size) * 100 : 0),
          ctn_share_pct: round2(totalSouthCtn ? (tierStats.small_under_100.ctn / totalSouthCtn) * 100 : 0),
        },
        medium_100_to_199: {
          ...tierStats.medium_100_to_199,
          drop_share_pct: round2(dropMap.size ? (tierStats.medium_100_to_199.drops / dropMap.size) * 100 : 0),
          ctn_share_pct: round2(totalSouthCtn ? (tierStats.medium_100_to_199.ctn / totalSouthCtn) * 100 : 0),
        },
        large_200_plus: {
          ...tierStats.large_200_plus,
          drop_share_pct: round2(dropMap.size ? (tierStats.large_200_plus.drops / dropMap.size) * 100 : 0),
          ctn_share_pct: round2(totalSouthCtn ? (tierStats.large_200_plus.ctn / totalSouthCtn) * 100 : 0),
        },
      },
      top_chains: Array.from(southChain.values())
        .sort((a, b) => b.ctn - a.ctn)
        .slice(0, 10)
        .map((c) => ({
          chain: c.chain,
          total_ctn_2mo: c.ctn,
          total_cost_2mo_rm: round2(c.cost),
          unique_outlets: c.outlets.size,
          avg_ctn_per_drop: round2(c.drops.size ? c.ctn / c.drops.size : 0),
        })),
      top_outlets: Array.from(southOutlet.values())
        .sort((a, b) => b.cost - a.cost)
        .slice(0, 15)
        .map((o) => ({
          outlet: o.outlet,
          area: o.area,
          state: o.state,
          chain: o.chain,
          total_ctn_2mo: o.ctn,
          total_cost_2mo_rm: round2(o.cost),
          max_transit_days: o.max_transit || null,
        })),
      returns_separate: {
        return_invoices_count: returnAll.length,
        total_return_cost_rm: round2(totalReturnCost),
        avg_monthly_return_cost_rm: round2(totalReturnCost / monthCount),
        total_return_ctn: totalReturnCtn,
        standard_return_rate_rm_per_ctn: 3.0,
      },
    },
    gnpm_operational_and_fulfilment_metrics: {
      total_south_touching_trips_2mo: southTripsCount,
      pure_south_active_trips_2mo: pureSouthActiveTrips,
      trips_piggybacking_99_or_eco: piggyback99EcoTrips,
      trips_shared_with_kl_sel_phg: sharedOtherStateTrips,
      avg_transit_days: southTransitCount ? round2(southTransitSum / southTransitCount) : null,
      trips_4plus_days_transit: southTransit4Plus,
      trips_5plus_days_transit: southTransit5Plus,
      max_transit_days: southMaxTransit,
      avg_stops_per_trip: southTripsCount ? round2(southStopsSum / southTripsCount) : 0,
      max_stops_per_trip: southMaxStops,
      trips_10plus_stops: southStops10Plus,
      handwritten_revision_trips: southRevisions,
      missing_doc_trips: southMissingDocs,
      top_lorries_all_routes: topFleet,
      observed_route_rates: Array.from(routeRateMap.values()).map((r) => ({
        route: r.route,
        trips: r.trips,
        lorry_rates_rm: Array.from(r.rates).sort((a, b) => a - b),
        avg_full_lorry_ctn: round2(r.full_ctn / r.trips),
      })),
      notable_audit_and_delay_events: auditHighlights.slice(0, 12),
    },
    uploaded_quotations: quotations.map((q) => ({
      id: q.id,
      quote_name: q.quote_name,
      transporter_name: q.transporter_name,
      pricing_model: q.pricing_model,
      rates: q.rates,
      notes: q.notes,
      updated_at: q.updated_at,
    })),
    sch_baseline_comparison: schBaselineSummary,
    current_dashboard_view: activeContext || null,
  };
}

const SYSTEM_PROMPT = `You are the WMD Logistics Decision Advisor for West Malayan Group (Johor, Negeri Sembilan & Melaka region).

GROUNDING RULES (STRICT):
1. Use ONLY the uploaded quotation and invoice knowledge base provided in the JSON below as your factual source.
2. Never invent rates, clauses, or competitor quotations that are not in the uploaded data. If the user asks about something not present in the uploaded documents (e.g., an unquoted third transporter or missing return fee), clearly say it is not in the uploaded documents and explain how to factor it in.
3. Always reason holistically across BOTH:
   - Costing (monthly RM, RM/carton, fixed vs variable costs, drop-size tiers, returns, diesel risk)
   - Operations & Strategy (fulfilment rate, delivery lead time 1–2 days vs 3–7 days, warehouse buffer stock for higher production, multi-stop lorry congestion, single-partner dependency, piggybacking fragility).
4. When doing what-if calculations (e.g. 1.5x / 2x / 3x production growth, 70/30 or 50/50 split between GNPM and SCH, or counter-offer rates), show clean, verifiable RM math step-by-step.

STYLE RULES:
- Use plain, easy-to-understand executive English — no unnecessary filler, no corporate jargon.
- Keep answers well-structured and scannable: short headline recommendation first, crisp bullets or a small comparison table, and a clear next step.
- Format currency in RM (e.g. RM 4,135/mo, RM 4.39/ctn).`;

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
    });
  }

  try {
    const geminiApiKey = Deno.env.get("GEMINI_API_KEY")?.trim();
    if (!geminiApiKey) {
      return new Response(
        JSON.stringify({
          error: "GEMINI_API_KEY is not configured yet in Supabase Edge Function Secrets.",
          code: "MISSING_API_KEY",
        }),
        {
          status: 503,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        }
      );
    }

    const body = await req.json().catch(() => null);
    const rawMessages = Array.isArray(body?.messages) ? body.messages : [];
    const activeContext = body?.context && typeof body.context === "object" ? body.context : undefined;

    const sanitizedMessages = rawMessages
      .filter((m: unknown): m is { role: string; text: string } => {
        if (!m || typeof m !== "object") return false;
        const rec = m as Record<string, unknown>;
        return typeof rec.text === "string" && rec.text.trim().length > 0;
      })
      .slice(-20)
      .map((m) => ({
        role: m.role === "assistant" || m.role === "model" ? "model" : "user",
        parts: [{ text: m.text.trim().slice(0, 4000) }],
      }));

    if (sanitizedMessages.length === 0 || sanitizedMessages[sanitizedMessages.length - 1].role !== "user") {
      return new Response(JSON.stringify({ error: "Please provide a question." }), {
        status: 400,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_ANON_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseKey);

    const [invoices, items, quotations] = await Promise.all([
      fetchAllRows<InvoiceRow>(
        supabase,
        "logistics_invoices",
        "id,transporter_code,transporter_name,billing_month,invoice_no,invoice_date,route_details,states_covered,record_type,is_excluded,exclusion_reason,invoice_amount,total_ctn,cost_per_ctn,location_count,has_gdn,has_wmd_table,transit_days,vehicle_no,driver_name,total_pallets,handwritten_revision,audit_notes",
        "id"
      ),
      fetchAllRows<LineItemRow>(
        supabase,
        "logistics_line_items",
        "id,invoice_id,billing_month,invoice_no,outlet_name,customer_chain,area,state,ctn,goods_value,is_consignment,is_urgent,is_excluded,allocated_cost",
        "id"
      ),
      fetchAllRows<QuotationRow>(
        supabase,
        "logistics_quotations",
        "id,quote_name,transporter_name,pricing_model,rates,notes,is_active,updated_at",
        "id"
      ),
    ]);

    const kb = buildKnowledgeBase(invoices, items, quotations, activeContext);
    const fullSystemInstruction = `${SYSTEM_PROMPT}\n\nUPLOADED KNOWLEDGE BASE (LIVE FROM SUPABASE):\n${JSON.stringify(kb)}`;

    const MODEL_CANDIDATES: Array<{ id: string; generationConfig: Record<string, unknown>; timeoutMs: number }> = [
      {
        id: "gemini-3.8-flash",
        generationConfig: { temperature: 0.25, maxOutputTokens: 4096 },
        timeoutMs: 22000,
      },
      {
        id: "gemini-3.5-flash-lite",
        generationConfig: { temperature: 0.25, maxOutputTokens: 4096 },
        timeoutMs: 18000,
      },
    ];

    let usedModel = MODEL_CANDIDATES[0].id;
    let geminiJson: Record<string, unknown> = {};
    let lastError = "Gemini API request failed";
    let succeeded = false;

    for (const candidate of MODEL_CANDIDATES) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), candidate.timeoutMs);
      try {
        const geminiRes = await fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${candidate.id}:generateContent`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              "x-goog-api-key": geminiApiKey,
            },
            body: JSON.stringify({
              system_instruction: {
                parts: [{ text: fullSystemInstruction }],
              },
              contents: sanitizedMessages,
              generationConfig: candidate.generationConfig,
            }),
            signal: controller.signal,
          }
        );

        const parsed = await geminiRes.json().catch(() => ({}));
        if (geminiRes.ok) {
          usedModel = candidate.id;
          geminiJson = parsed;
          succeeded = true;
          break;
        }

        lastError = parsed?.error?.message || `Gemini API returned ${geminiRes.status}`;
        if (![400, 404, 429, 500, 502, 503, 504].includes(geminiRes.status)) {
          break;
        }
      } catch (e) {
        lastError = e instanceof Error && e.name === "AbortError"
          ? `${candidate.id} timed out`
          : (e instanceof Error ? e.message : "Network error");
      } finally {
        clearTimeout(timer);
      }
    }

    if (!succeeded) {
      return new Response(JSON.stringify({ error: lastError }), {
        status: 502,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      });
    }

    const candidates = Array.isArray(geminiJson?.candidates) ? geminiJson.candidates : [];
    const parts = (candidates[0] as Record<string, Record<string, unknown>>)?.content?.parts;
    const replyText = (Array.isArray(parts) ? parts : [])
      .filter((p: Record<string, unknown>) => typeof p.text === "string" && !p.thought)
      .map((p: Record<string, unknown>) => p.text)
      .join("")
      .trim();

    if (!replyText) {
      return new Response(JSON.stringify({ error: "Gemini returned an empty response. Please try again." }), {
        status: 502,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      });
    }

    return new Response(
      JSON.stringify({
        reply: replyText,
        model: usedModel,
        kbSummary: {
          months: kb.uploaded_data_coverage.months_available,
          quotations: kb.uploaded_data_coverage.saved_quotations_count,
          invoices: kb.uploaded_data_coverage.total_outbound_invoices_in_db,
        },
      }),
      {
        status: 200,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      }
    );
  } catch (err) {
    const message = err instanceof Error ? err.message : "Unexpected server error";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
    });
  }
});
