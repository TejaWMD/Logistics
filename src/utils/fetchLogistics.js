// src/utils/fetchLogistics.js
// Fetches Logistics Invoices, Line Items, and Comparison Quotations from Logistics Supabase,
// and computes detailed breakdowns (multi-state, outlet, chain, route, lorry, quotation comparison).

import { LOGISTICS_SUPABASE_URL, LOGISTICS_SUPABASE_ANON_KEY } from './supabaseClient';

export const LOGISTICS_TARGET_STATES = ['Johor', 'Negeri Sembilan', 'Melaka'];

const LOGISTICS_CACHE_KEY = 'wmd_logistics_standalone_cache_v1';
const LOGISTICS_CACHE_MAX_AGE_MS = 10 * 60 * 1000;

function getHeaders(extra = {}) {
  return {
    apikey: LOGISTICS_SUPABASE_ANON_KEY,
    Authorization: `Bearer ${LOGISTICS_SUPABASE_ANON_KEY}`,
    ...extra,
  };
}

function isMissingTableError(status, text) {
  const s = String(text || '').toLowerCase();
  return (
    status === 404 ||
    s.includes('pgrst205') ||
    s.includes('could not find the table') ||
    s.includes('does not exist')
  );
}

/**
 * Excludes 99 Speedmart & Eco Shop (including typos like "Eco Chop") even on future mixed lorries.
 */
export function isExcludedLogisticsName(text = '') {
  const s = String(text || '').toLowerCase().replace(/\s+/g, ' ').trim();
  if (!s) return false;
  return (
    /^99\b/.test(s) ||
    s.includes('99 speedmart') ||
    s.includes('99 speed mart') ||
    s.includes('speedmart') ||
    s.includes('ecoshop') ||
    s.includes('eco shop') ||
    s.includes('eco chop') ||
    s.includes('ecochop')
  );
}

export function readCachedLogisticsData() {
  if (typeof window === 'undefined') return null;
  try {
    const raw = window.localStorage.getItem(LOGISTICS_CACHE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (!parsed || Date.now() - (Number(parsed.savedAt) || 0) > LOGISTICS_CACHE_MAX_AGE_MS) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export function writeCachedLogisticsData(payload) {
  if (typeof window === 'undefined' || !payload) return;
  try {
    window.localStorage.setItem(
      LOGISTICS_CACHE_KEY,
      JSON.stringify({ ...payload, savedAt: Date.now() })
    );
  } catch {
    // Ignore storage quota errors
  }
}

async function fetchAllPaginated(table, selectCols, orderParam = 'id.asc') {
  const PAGE_SIZE = 1000;
  let offset = 0;
  const all = [];
  while (true) {
    const url = `${LOGISTICS_SUPABASE_URL}/rest/v1/${table}?select=${encodeURIComponent(selectCols)}&order=${encodeURIComponent(orderParam)}&limit=${PAGE_SIZE}&offset=${offset}`;
    const res = await fetch(url, { headers: getHeaders(), cache: 'no-store' });
    if (!res.ok) {
      const text = await res.text().catch(() => '');
      if (isMissingTableError(res.status, text)) {
        return { rows: [], notSetup: true };
      }
      throw new Error(`Supabase ${table} fetch failed (${res.status}): ${text || res.statusText}`);
    }
    const batch = await res.json();
    if (!Array.isArray(batch) || batch.length === 0) break;
    all.push(...batch);
    if (batch.length < PAGE_SIZE) break;
    offset += PAGE_SIZE;
  }
  return { rows: all, notSetup: false };
}

export async function fetchLogisticsData() {
  const [invRes, itemRes, quoteRes] = await Promise.all([
    fetchAllPaginated(
      'logistics_invoices',
      'id,transporter_code,transporter_name,billing_month,invoice_no,invoice_date,route_details,states_covered,record_type,is_excluded,exclusion_reason,invoice_amount,total_ctn,cost_per_ctn,location_count,has_gdn,has_wmd_table,gdn_date,loading_date,delivery_date,transit_days,wmd_region_tag,supplier_code,vehicle_no,driver_name,total_pallets,handwritten_revision,audit_notes',
      'invoice_date.desc,invoice_no.desc'
    ),
    fetchAllPaginated(
      'logistics_line_items',
      'id,invoice_id,transporter_code,billing_month,invoice_no,seq,outlet_name,customer_chain,area,state,ctn,po_no,goods_value,is_consignment,is_urgent,is_excluded,exclusion_reason,allocated_cost,cost_per_ctn',
      'invoice_id.asc,seq.asc'
    ),
    fetchAllPaginated(
      'logistics_quotations',
      'id,quote_name,transporter_name,pricing_model,rates,notes,is_active,created_by,updated_at',
      'updated_at.desc'
    ),
  ]);

  if (invRes.notSetup || itemRes.notSetup) {
    return { invoices: [], items: [], quotations: [], notSetup: true };
  }

  const payload = {
    invoices: invRes.rows,
    items: itemRes.rows,
    quotations: quoteRes.notSetup ? [] : quoteRes.rows,
    notSetup: false,
  };
  writeCachedLogisticsData(payload);
  return payload;
}

export async function saveLogisticsQuotation(quote) {
  const isUpdate = Boolean(quote.id);
  const url = isUpdate
    ? `${LOGISTICS_SUPABASE_URL}/rest/v1/logistics_quotations?id=eq.${encodeURIComponent(quote.id)}`
    : `${LOGISTICS_SUPABASE_URL}/rest/v1/logistics_quotations`;

  const body = {
    quote_name: String(quote.quote_name || '').trim(),
    transporter_name: String(quote.transporter_name || '').trim(),
    pricing_model: quote.pricing_model || 'per_ctn',
    rates: quote.rates || {},
    notes: quote.notes ? String(quote.notes).trim() : null,
    is_active: quote.is_active !== false,
    created_by: quote.created_by || null,
  };

  const res = await fetch(url, {
    method: isUpdate ? 'PATCH' : 'POST',
    headers: getHeaders({
      'Content-Type': 'application/json',
      Prefer: 'return=representation',
    }),
    body: JSON.stringify(body),
  });

  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`Failed to save quotation (${res.status}): ${text || res.statusText}`);
  }
  const rows = await res.json();
  return Array.isArray(rows) ? rows[0] : rows;
}

export async function deleteLogisticsQuotation(id) {
  const url = `${LOGISTICS_SUPABASE_URL}/rest/v1/logistics_quotations?id=eq.${encodeURIComponent(id)}`;
  const res = await fetch(url, {
    method: 'DELETE',
    headers: getHeaders(),
  });
  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`Failed to delete quotation (${res.status}): ${text || res.statusText}`);
  }
  return true;
}

export function formatLogisticsMonth(ym) {
  if (!ym) return '';
  const [yStr, mStr] = String(ym).split('-');
  const y = Number(yStr);
  const m = Number(mStr);
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  if (!y || !m || m < 1 || m > 12) return ym;
  return `${months[m - 1]} ${y}`;
}

export function formatCompactCurrency(amount) {
  if (amount === null || amount === undefined) return '-';
  const num = Number(amount);
  if (Number.isNaN(num)) return '-';
  if (Math.abs(num) >= 1000000) return `RM ${(num / 1000000).toFixed(2)}M`;
  if (Math.abs(num) >= 1000) return `RM ${(num / 1000).toFixed(1)}k`;
  return `RM ${num.toFixed(0)}`;
}

export function getChartResponsiveFonts() {
  if (typeof window === 'undefined') {
    return { tick: 10, legend: 11, boxWidth: 12, padding: 8 };
  }
  const w = window.innerWidth;
  if (w >= 2560) return { tick: 15, legend: 16, boxWidth: 18, padding: 12 };
  if (w >= 1920) return { tick: 12, legend: 13, boxWidth: 14, padding: 10 };
  return { tick: 11, legend: 12, boxWidth: 12, padding: 10 };
}

export function formatRM(value, decimals = 2) {
  const num = Number(value) || 0;
  return `RM ${num.toLocaleString('en-MY', {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  })}`;
}

export function formatNumber(value, decimals = 0) {
  const num = Number(value) || 0;
  return num.toLocaleString('en-MY', {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  });
}

function median(values) {
  if (!values.length) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 0 ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid];
}

/**
 * Computes full logistics breakdown analytics for the selected Month, Transporter, and Multi-Select States.
 * Automatically enforces exclusion of 99 Speedmart & Eco Shop / Eco Chop (both full-lorry and mixed-lorry rows).
 */
export function computeLogisticsAnalytics(
  invoices = [],
  items = [],
  {
    selectedMonth = 'ALL',
    selectedTransporter = 'ALL',
    selectedStates = LOGISTICS_TARGET_STATES,
  } = {}
) {
  const stateSet = new Set(
    (selectedStates && selectedStates.length > 0 ? selectedStates : LOGISTICS_TARGET_STATES).map(
      (s) => String(s).trim()
    )
  );

  // Filter by month & transporter
  const scopedInvoices = invoices.filter((inv) => {
    if (selectedMonth !== 'ALL' && inv.billing_month !== selectedMonth) return false;
    if (selectedTransporter !== 'ALL' && inv.transporter_code !== selectedTransporter) return false;
    return true;
  });

  const scopedInvoiceById = new Map(scopedInvoices.map((inv) => [inv.id, inv]));
  const itemsByInvoiceId = new Map();
  for (const item of items) {
    if (!scopedInvoiceById.has(item.invoice_id)) continue;
    if (!itemsByInvoiceId.has(item.invoice_id)) itemsByInvoiceId.set(item.invoice_id, []);
    itemsByInvoiceId.get(item.invoice_id).push(item);
  }

  // Separate excluded invoices & returns
  const excludedInvoices = [];
  const returnInvoices = [];
  const outboundInvoices = [];

  for (const inv of scopedInvoices) {
    const rawInvItems = itemsByInvoiceId.get(inv.id) || [];
    const allItemsExcluded =
      rawInvItems.length > 0 &&
      rawInvItems.every(
        (it) =>
          it.is_excluded ||
          isExcludedLogisticsName(it.outlet_name) ||
          isExcludedLogisticsName(it.customer_chain)
      );
    const routeOnlyExcluded =
      rawInvItems.length === 0 && isExcludedLogisticsName(inv.route_details);

    if (inv.is_excluded || allItemsExcluded || routeOnlyExcluded) {
      excludedInvoices.push({ ...inv, all_items: rawInvItems });
    } else if (inv.record_type === 'return') {
      returnInvoices.push({ ...inv, all_items: rawInvItems });
    } else {
      outboundInvoices.push(inv);
    }
  }

  // Filter outbound line items & invoices matching selectedStates
  const matchedItems = [];
  const excludedMixedItems = [];
  const matchedInvoiceRows = [];
  const unallocatedMissingDocInvoices = [];

  for (const inv of outboundInvoices) {
    const rawInvItems = itemsByInvoiceId.get(inv.id) || [];
    const activeInvItems = [];
    const invExcludedItems = [];
    for (const it of rawInvItems) {
      if (it.is_excluded || isExcludedLogisticsName(it.outlet_name) || isExcludedLogisticsName(it.customer_chain)) {
        invExcludedItems.push(it);
      } else {
        activeInvItems.push(it);
      }
    }

    // Recompute effective cost/ctn for this invoice (based on full lorry cartons)
    const invAmount = Number(inv.invoice_amount) || 0;
    const invTotalCtn =
      Number(inv.total_ctn) || rawInvItems.reduce((s, x) => s + (Number(x.ctn) || 0), 0);
    const invCostPerCtn = invTotalCtn > 0 ? invAmount / invTotalCtn : Number(inv.cost_per_ctn) || 0;

    // Missing GDN & WMD Table invoice (cannot allocate cartons by outlet yet)
    if (rawInvItems.length === 0 && !inv.has_gdn && !inv.has_wmd_table) {
      const covered = Array.isArray(inv.states_covered) ? inv.states_covered : [];
      if (covered.length === 0 || covered.some((st) => stateSet.has(st))) {
        unallocatedMissingDocInvoices.push({
          ...inv,
          invoice_amount: invAmount,
          total_ctn: invTotalCtn,
          cost_per_ctn: invCostPerCtn,
          selected_ctn: null,
          selected_cost: null,
          all_items: [],
          active_items: [],
          selected_items: [],
        });
      }
      continue;
    }

    // Items inside selected states
    const stateItems = activeInvItems.filter((it) => stateSet.has(it.state));

    if (stateItems.length > 0) {
      for (const exIt of invExcludedItems) {
        if (stateSet.has(exIt.state)) excludedMixedItems.push(exIt);
      }
      const selectedCtn = stateItems.reduce((s, x) => s + (Number(x.ctn) || 0), 0);
      const selectedCost = stateItems.reduce((s, x) => {
        const ctn = Number(x.ctn) || 0;
        const alloc = Number(x.allocated_cost);
        return s + (alloc > 0 ? alloc : ctn * invCostPerCtn);
      }, 0);
      const selectedGoodsValue = stateItems.reduce(
        (s, x) => s + (!x.is_consignment && x.goods_value != null ? Number(x.goods_value) || 0 : 0),
        0
      );
      const selectedUniqueOutlets = new Set(stateItems.map((x) => `${x.outlet_name}||${x.area}`)).size;
      const isPureSelectedStates = stateItems.length === activeInvItems.length;
      const isPureSouthern = activeInvItems.every((x) => LOGISTICS_TARGET_STATES.includes(x.state));

      const statesInThisTrip = Array.from(new Set(stateItems.map((x) => x.state)));

      for (const it of stateItems) {
        const ctn = Number(it.ctn) || 0;
        const allocCost = Number(it.allocated_cost) > 0 ? Number(it.allocated_cost) : ctn * invCostPerCtn;
        matchedItems.push({
          ...it,
          ctn,
          allocated_cost: allocCost,
          effective_cost_per_ctn: ctn > 0 ? allocCost / ctn : invCostPerCtn,
          invoice_date: inv.invoice_date,
          route_details: inv.route_details,
          vehicle_no: inv.vehicle_no,
          driver_name: inv.driver_name,
          transit_days: inv.transit_days,
          loading_date: inv.loading_date,
          delivery_date: inv.delivery_date,
          invoice_amount: invAmount,
          invoice_total_ctn: invTotalCtn,
        });
      }

      matchedInvoiceRows.push({
        ...inv,
        invoice_amount: invAmount,
        total_ctn: invTotalCtn,
        cost_per_ctn: invCostPerCtn,
        selected_ctn: selectedCtn,
        selected_cost: selectedCost,
        selected_goods_value: selectedGoodsValue,
        selected_drops: selectedUniqueOutlets,
        selected_share_pct: invTotalCtn > 0 ? (selectedCtn / invTotalCtn) * 100 : 100,
        is_pure_selected: isPureSelectedStates,
        is_pure_southern: isPureSouthern,
        matched_states: statesInThisTrip,
        all_items: rawInvItems,
        active_items: activeInvItems,
        selected_items: stateItems,
      });
    }
  }

  // Core KPIs (allocated strictly to selectedStates)
  const totalAllocatedCost = matchedItems.reduce((s, x) => s + x.allocated_cost, 0);
  const totalSelectedCtn = matchedItems.reduce((s, x) => s + x.ctn, 0);
  const avgCostPerCtn = totalSelectedCtn > 0 ? totalAllocatedCost / totalSelectedCtn : 0;

  const totalTrips = matchedInvoiceRows.length;
  const pureTrips = matchedInvoiceRows.filter((r) => r.is_pure_southern);
  const sharedTrips = matchedInvoiceRows.filter((r) => !r.is_pure_southern);

  // Lorry utilization (measured on full lorry loads of matching trips; pure trips give cleanest southern lorry benchmark)
  const lorryBase = pureTrips.length > 0 ? pureTrips : matchedInvoiceRows;
  const fullLorryCostSum = lorryBase.reduce((s, r) => s + r.invoice_amount, 0);
  const fullLorryCtnSum = lorryBase.reduce((s, r) => s + r.total_ctn, 0);
  const fullLorryDropsSum = lorryBase.reduce((s, r) => s + (Number(r.location_count) || r.all_items.length || 0), 0);
  const avgCtnPerLorry = lorryBase.length > 0 ? fullLorryCtnSum / lorryBase.length : 0;
  const medianCtnPerLorry = median(lorryBase.map((r) => r.total_ctn));
  const minCtnPerLorry = lorryBase.length > 0 ? Math.min(...lorryBase.map((r) => r.total_ctn)) : 0;
  const maxCtnPerLorry = lorryBase.length > 0 ? Math.max(...lorryBase.map((r) => r.total_ctn)) : 0;
  const avgCostPerLorry = lorryBase.length > 0 ? fullLorryCostSum / lorryBase.length : 0;
  const avgDropsPerLorry = lorryBase.length > 0 ? fullLorryDropsSum / lorryBase.length : 0;

  const palletTrips = lorryBase.filter((r) => Number(r.total_pallets) > 0);
  const totalPallets = palletTrips.reduce((s, r) => s + Number(r.total_pallets), 0);
  const totalPalletTripCtn = palletTrips.reduce((s, r) => s + r.total_ctn, 0);
  const totalPalletTripCost = palletTrips.reduce((s, r) => s + r.invoice_amount, 0);
  const avgPalletsPerLorry = palletTrips.length > 0 ? totalPallets / palletTrips.length : 0;
  const avgCtnPerPallet = totalPallets > 0 ? totalPalletTripCtn / totalPallets : 0;
  const avgCostPerPallet = totalPallets > 0 ? totalPalletTripCost / totalPallets : 0;

  // Transit lead time & operational stop density
  const transitTrips = matchedInvoiceRows.filter((r) => r.transit_days != null && Number(r.transit_days) >= 0);
  const avgTransitDays =
    transitTrips.length > 0
      ? transitTrips.reduce((s, r) => s + Number(r.transit_days), 0) / transitTrips.length
      : null;
  const maxTransitDays =
    transitTrips.length > 0
      ? Math.max(...transitTrips.map((r) => Number(r.transit_days)))
      : null;
  const trips4PlusDays = transitTrips.filter((r) => Number(r.transit_days) >= 4).length;
  const trips10PlusStops = matchedInvoiceRows.filter(
    (r) => (Number(r.location_count) || r.all_items.length || 0) >= 10
  ).length;
  const avgStopsPerTrip =
    matchedInvoiceRows.length > 0
      ? matchedInvoiceRows.reduce((s, r) => s + (Number(r.location_count) || r.all_items.length || 0), 0) /
        matchedInvoiceRows.length
      : 0;

  // Goods value & Freight % of Goods Value (non-consignment rows with value > 0)
  const valuedItems = matchedItems.filter((x) => !x.is_consignment && Number(x.goods_value) > 0);
  const totalGoodsValue = valuedItems.reduce((s, x) => s + Number(x.goods_value), 0);
  const valuedAllocatedCost = valuedItems.reduce((s, x) => s + x.allocated_cost, 0);
  const freightPctOfValue = totalGoodsValue > 0 ? (valuedAllocatedCost / totalGoodsValue) * 100 : null;
  const consignmentCtn = matchedItems.filter((x) => x.is_consignment).reduce((s, x) => s + x.ctn, 0);
  const urgentItems = matchedItems.filter((x) => x.is_urgent);
  const urgentCtn = urgentItems.reduce((s, x) => s + x.ctn, 0);
  const urgentCost = urgentItems.reduce((s, x) => s + x.allocated_cost, 0);

  // Unique outlets & deliveries
  const outletMap = new Map();
  const chainMap = new Map();
  const areaMap = new Map();
  const stateMap = new Map();
  const routeMap = new Map();
  const vehicleMap = new Map();
  const rateTierMap = new Map();
  const dailyMap = new Map();

  for (const st of LOGISTICS_TARGET_STATES) {
    if (stateSet.has(st)) {
      stateMap.set(st, {
        state: st,
        cost: 0,
        ctn: 0,
        goodsValue: 0,
        valuedCost: 0,
        poLines: 0,
        tripIds: new Set(),
        outlets: new Set(),
        areas: new Set(),
        urgentCtn: 0,
        consignmentCtn: 0,
      });
    }
  }

  for (const it of matchedItems) {
    // State
    if (!stateMap.has(it.state)) {
      stateMap.set(it.state, {
        state: it.state,
        cost: 0,
        ctn: 0,
        goodsValue: 0,
        valuedCost: 0,
        poLines: 0,
        tripIds: new Set(),
        outlets: new Set(),
        areas: new Set(),
        urgentCtn: 0,
        consignmentCtn: 0,
      });
    }
    const sb = stateMap.get(it.state);
    sb.cost += it.allocated_cost;
    sb.ctn += it.ctn;
    sb.poLines += 1;
    sb.tripIds.add(it.invoice_id);
    sb.outlets.add(`${it.outlet_name}||${it.area}`);
    if (it.area) sb.areas.add(it.area);
    if (it.is_urgent) sb.urgentCtn += it.ctn;
    if (it.is_consignment) sb.consignmentCtn += it.ctn;
    if (!it.is_consignment && Number(it.goods_value) > 0) {
      sb.goodsValue += Number(it.goods_value);
      sb.valuedCost += it.allocated_cost;
    }

    // Outlet (branch-level)
    const outletKey = `${it.outlet_name}||${it.area}||${it.state}`;
    if (!outletMap.has(outletKey)) {
      outletMap.set(outletKey, {
        key: outletKey,
        outlet: it.outlet_name,
        chain: it.customer_chain,
        area: it.area,
        state: it.state,
        cost: 0,
        ctn: 0,
        goodsValue: 0,
        valuedCost: 0,
        poLines: 0,
        tripIds: new Set(),
        urgentLines: 0,
        consignmentLines: 0,
        minCostPerCtn: Infinity,
        maxCostPerCtn: 0,
      });
    }
    const ob = outletMap.get(outletKey);
    ob.cost += it.allocated_cost;
    ob.ctn += it.ctn;
    ob.poLines += 1;
    ob.tripIds.add(it.invoice_id);
    if (it.is_urgent) ob.urgentLines += 1;
    if (it.is_consignment) ob.consignmentLines += 1;
    if (!it.is_consignment && Number(it.goods_value) > 0) {
      ob.goodsValue += Number(it.goods_value);
      ob.valuedCost += it.allocated_cost;
    }
    ob.minCostPerCtn = Math.min(ob.minCostPerCtn, it.effective_cost_per_ctn);
    ob.maxCostPerCtn = Math.max(ob.maxCostPerCtn, it.effective_cost_per_ctn);

    // Customer Chain
    const chainKey = it.customer_chain || 'OTHER';
    if (!chainMap.has(chainKey)) {
      chainMap.set(chainKey, {
        chain: chainKey,
        cost: 0,
        ctn: 0,
        goodsValue: 0,
        valuedCost: 0,
        poLines: 0,
        tripIds: new Set(),
        outlets: new Set(),
        states: new Set(),
        urgentLines: 0,
      });
    }
    const cb = chainMap.get(chainKey);
    cb.cost += it.allocated_cost;
    cb.ctn += it.ctn;
    cb.poLines += 1;
    cb.tripIds.add(it.invoice_id);
    cb.outlets.add(outletKey);
    cb.states.add(it.state);
    if (it.is_urgent) cb.urgentLines += 1;
    if (!it.is_consignment && Number(it.goods_value) > 0) {
      cb.goodsValue += Number(it.goods_value);
      cb.valuedCost += it.allocated_cost;
    }

    // Area / Town
    const areaKey = `${it.area || 'UNSPECIFIED'}||${it.state}`;
    if (!areaMap.has(areaKey)) {
      areaMap.set(areaKey, {
        area: it.area || 'UNSPECIFIED',
        state: it.state,
        cost: 0,
        ctn: 0,
        tripIds: new Set(),
        outlets: new Set(),
      });
    }
    const ab = areaMap.get(areaKey);
    ab.cost += it.allocated_cost;
    ab.ctn += it.ctn;
    ab.tripIds.add(it.invoice_id);
    ab.outlets.add(outletKey);
  }

  // Route, Vehicle, Rate Tier, Daily trends from matchedInvoiceRows
  for (const inv of matchedInvoiceRows) {
    // Route
    const routeKey = inv.route_details;
    if (!routeMap.has(routeKey)) {
      routeMap.set(routeKey, {
        route: routeKey,
        trips: 0,
        fullCost: 0,
        fullCtn: 0,
        selectedCost: 0,
        selectedCtn: 0,
        totalDrops: 0,
        totalPallets: 0,
        palletTrips: 0,
        minCostPerCtn: Infinity,
        maxCostPerCtn: 0,
        isPureSouthern: true,
        tripRates: new Set(),
      });
    }
    const rb = routeMap.get(routeKey);
    rb.trips += 1;
    rb.fullCost += inv.invoice_amount;
    rb.fullCtn += inv.total_ctn;
    rb.selectedCost += inv.selected_cost;
    rb.selectedCtn += inv.selected_ctn;
    rb.totalDrops += Number(inv.location_count) || inv.all_items.length || 0;
    if (Number(inv.total_pallets) > 0) {
      rb.totalPallets += Number(inv.total_pallets);
      rb.palletTrips += 1;
    }
    rb.minCostPerCtn = Math.min(rb.minCostPerCtn, inv.cost_per_ctn);
    rb.maxCostPerCtn = Math.max(rb.maxCostPerCtn, inv.cost_per_ctn);
    if (!inv.is_pure_southern) rb.isPureSouthern = false;
    rb.tripRates.add(inv.invoice_amount);

    // Vehicle
    const vKey = inv.vehicle_no ? String(inv.vehicle_no).trim().toUpperCase() : 'UNRECORDED';
    if (!vehicleMap.has(vKey)) {
      vehicleMap.set(vKey, {
        vehicleNo: vKey,
        drivers: new Set(),
        trips: 0,
        fullCost: 0,
        fullCtn: 0,
        selectedCost: 0,
        selectedCtn: 0,
        totalPallets: 0,
        palletTrips: 0,
        totalDrops: 0,
      });
    }
    const vb = vehicleMap.get(vKey);
    vb.trips += 1;
    vb.fullCost += inv.invoice_amount;
    vb.fullCtn += inv.total_ctn;
    vb.selectedCost += inv.selected_cost;
    vb.selectedCtn += inv.selected_ctn;
    vb.totalDrops += Number(inv.location_count) || inv.all_items.length || 0;
    if (inv.driver_name) vb.drivers.add(inv.driver_name);
    if (Number(inv.total_pallets) > 0) {
      vb.totalPallets += Number(inv.total_pallets);
      vb.palletTrips += 1;
    }

    // Rate Tier (RM per lorry)
    const tierKey = Number(inv.invoice_amount) || 0;
    if (!rateTierMap.has(tierKey)) {
      rateTierMap.set(tierKey, {
        rate: tierKey,
        trips: 0,
        fullCost: 0,
        fullCtn: 0,
        totalDrops: 0,
        routes: new Set(),
      });
    }
    const tb = rateTierMap.get(tierKey);
    tb.trips += 1;
    tb.fullCost += inv.invoice_amount;
    tb.fullCtn += inv.total_ctn;
    tb.totalDrops += Number(inv.location_count) || inv.all_items.length || 0;
    tb.routes.add(inv.route_details);

    // Daily trend
    const dKey = String(inv.invoice_date || '').slice(0, 10);
    if (dKey) {
      if (!dailyMap.has(dKey)) {
        dailyMap.set(dKey, { date: dKey, trips: 0, selectedCost: 0, selectedCtn: 0, fullCost: 0, fullCtn: 0 });
      }
      const db = dailyMap.get(dKey);
      db.trips += 1;
      db.selectedCost += inv.selected_cost;
      db.selectedCtn += inv.selected_ctn;
      db.fullCost += inv.invoice_amount;
      db.fullCtn += inv.total_ctn;
    }
  }

  const byState = Array.from(stateMap.values())
    .map((s) => ({
      state: s.state,
      cost: s.cost,
      costSharePct: totalAllocatedCost > 0 ? (s.cost / totalAllocatedCost) * 100 : 0,
      ctn: s.ctn,
      ctnSharePct: totalSelectedCtn > 0 ? (s.ctn / totalSelectedCtn) * 100 : 0,
      avgCostPerCtn: s.ctn > 0 ? s.cost / s.ctn : 0,
      trips: s.tripIds.size,
      uniqueOutlets: s.outlets.size,
      uniqueAreas: s.areas.size,
      poLines: s.poLines,
      goodsValue: s.goodsValue,
      freightPctOfValue: s.goodsValue > 0 ? (s.valuedCost / s.goodsValue) * 100 : null,
      urgentCtn: s.urgentCtn,
      consignmentCtn: s.consignmentCtn,
    }))
    .sort((a, b) => b.cost - a.cost);

  const byOutlet = Array.from(outletMap.values())
    .map((o) => ({
      key: o.key,
      outlet: o.outlet,
      chain: o.chain,
      area: o.area,
      state: o.state,
      cost: o.cost,
      costSharePct: totalAllocatedCost > 0 ? (o.cost / totalAllocatedCost) * 100 : 0,
      ctn: o.ctn,
      avgCostPerCtn: o.ctn > 0 ? o.cost / o.ctn : 0,
      deliveries: o.tripIds.size,
      avgCtnPerDelivery: o.tripIds.size > 0 ? o.ctn / o.tripIds.size : 0,
      avgCostPerDelivery: o.tripIds.size > 0 ? o.cost / o.tripIds.size : 0,
      poLines: o.poLines,
      goodsValue: o.goodsValue,
      freightPctOfValue: o.goodsValue > 0 ? (o.valuedCost / o.goodsValue) * 100 : null,
      urgentLines: o.urgentLines,
      consignmentLines: o.consignmentLines,
      minCostPerCtn: o.minCostPerCtn === Infinity ? 0 : o.minCostPerCtn,
      maxCostPerCtn: o.maxCostPerCtn,
    }))
    .sort((a, b) => b.cost - a.cost);

  const byChain = Array.from(chainMap.values())
    .map((c) => ({
      chain: c.chain,
      cost: c.cost,
      costSharePct: totalAllocatedCost > 0 ? (c.cost / totalAllocatedCost) * 100 : 0,
      ctn: c.ctn,
      avgCostPerCtn: c.ctn > 0 ? c.cost / c.ctn : 0,
      trips: c.tripIds.size,
      uniqueOutlets: c.outlets.size,
      states: Array.from(c.states),
      goodsValue: c.goodsValue,
      freightPctOfValue: c.goodsValue > 0 ? (c.valuedCost / c.goodsValue) * 100 : null,
      urgentLines: c.urgentLines,
    }))
    .sort((a, b) => b.cost - a.cost);

  const byArea = Array.from(areaMap.values())
    .map((a) => ({
      area: a.area,
      state: a.state,
      cost: a.cost,
      ctn: a.ctn,
      avgCostPerCtn: a.ctn > 0 ? a.cost / a.ctn : 0,
      trips: a.tripIds.size,
      uniqueOutlets: a.outlets.size,
    }))
    .sort((a, b) => b.cost - a.cost);

  const byRoute = Array.from(routeMap.values())
    .map((r) => ({
      route: r.route,
      trips: r.trips,
      fullCost: r.fullCost,
      fullCtn: r.fullCtn,
      selectedCost: r.selectedCost,
      selectedCtn: r.selectedCtn,
      avgCostPerLorry: r.trips > 0 ? r.fullCost / r.trips : 0,
      avgCtnPerLorry: r.trips > 0 ? r.fullCtn / r.trips : 0,
      avgCostPerCtn: r.fullCtn > 0 ? r.fullCost / r.fullCtn : 0,
      avgDropsPerLorry: r.trips > 0 ? r.totalDrops / r.trips : 0,
      avgPalletsPerLorry: r.palletTrips > 0 ? r.totalPallets / r.palletTrips : null,
      minCostPerCtn: r.minCostPerCtn === Infinity ? 0 : r.minCostPerCtn,
      maxCostPerCtn: r.maxCostPerCtn,
      isPureSouthern: r.isPureSouthern,
      tripRates: Array.from(r.tripRates).sort((a, b) => a - b),
    }))
    .sort((a, b) => b.selectedCost - a.selectedCost);

  const byVehicle = Array.from(vehicleMap.values())
    .map((v) => ({
      vehicleNo: v.vehicleNo,
      drivers: Array.from(v.drivers),
      trips: v.trips,
      fullCost: v.fullCost,
      fullCtn: v.fullCtn,
      selectedCost: v.selectedCost,
      selectedCtn: v.selectedCtn,
      avgCtnPerTrip: v.trips > 0 ? v.fullCtn / v.trips : 0,
      avgCostPerTrip: v.trips > 0 ? v.fullCost / v.trips : 0,
      avgCostPerCtn: v.fullCtn > 0 ? v.fullCost / v.fullCtn : 0,
      avgPalletsPerTrip: v.palletTrips > 0 ? v.totalPallets / v.palletTrips : null,
      avgDropsPerTrip: v.trips > 0 ? v.totalDrops / v.trips : 0,
    }))
    .sort((a, b) => b.trips - a.trips || b.fullCost - a.fullCost);

  const byRateTier = Array.from(rateTierMap.values())
    .map((t) => ({
      rate: t.rate,
      trips: t.trips,
      fullCost: t.fullCost,
      fullCtn: t.fullCtn,
      avgCtnPerLorry: t.trips > 0 ? t.fullCtn / t.trips : 0,
      avgCostPerCtn: t.fullCtn > 0 ? t.fullCost / t.fullCtn : 0,
      avgDropsPerLorry: t.trips > 0 ? t.totalDrops / t.trips : 0,
      routes: Array.from(t.routes),
    }))
    .sort((a, b) => b.rate - a.rate);

  const dailyTrend = Array.from(dailyMap.values()).sort((a, b) => a.date.localeCompare(b.date));

  // Returns (separate section)
  const returnsSummary = {
    count: returnInvoices.length,
    totalCost: returnInvoices.reduce((s, r) => s + (Number(r.invoice_amount) || 0), 0),
    totalCtn: returnInvoices.reduce((s, r) => s + (Number(r.total_ctn) || 0), 0),
    costPerCtn: 0,
    invoices: returnInvoices,
  };
  returnsSummary.costPerCtn =
    returnsSummary.totalCtn > 0 ? returnsSummary.totalCost / returnsSummary.totalCtn : 0;

  // Excluded audit
  const excludedSummary = {
    invoiceCount: excludedInvoices.length,
    mixedItemCount: excludedMixedItems.length,
    totalCost:
      excludedInvoices.reduce((s, r) => s + (Number(r.invoice_amount) || 0), 0) +
      excludedMixedItems.reduce((s, x) => s + (Number(x.allocated_cost) || 0), 0),
    totalCtn:
      excludedInvoices.reduce((s, r) => s + (Number(r.total_ctn) || 0), 0) +
      excludedMixedItems.reduce((s, x) => s + (Number(x.ctn) || 0), 0),
    invoices: excludedInvoices,
  };

  // Audit flags
  const missingGdnInvoices = [
    ...matchedInvoiceRows.filter((r) => !r.has_gdn),
    ...unallocatedMissingDocInvoices,
  ];
  const missingWmdTableInvoices = [
    ...matchedInvoiceRows.filter((r) => !r.has_wmd_table),
    ...unallocatedMissingDocInvoices,
  ];
  const revisedInvoices = matchedInvoiceRows.filter((r) => r.handwritten_revision);

  return {
    kpis: {
      totalAllocatedCost,
      totalSelectedCtn,
      avgCostPerCtn,
      totalTrips,
      pureTripsCount: pureTrips.length,
      sharedTripsCount: sharedTrips.length,
      avgCtnPerLorry,
      medianCtnPerLorry,
      minCtnPerLorry,
      maxCtnPerLorry,
      avgCostPerLorry,
      avgDropsPerLorry,
      totalPallets,
      avgPalletsPerLorry,
      avgCtnPerPallet,
      avgCostPerPallet,
      avgTransitDays,
      maxTransitDays,
      trips4PlusDays,
      trips10PlusStops,
      avgStopsPerTrip,
      totalGoodsValue,
      freightPctOfValue,
      consignmentCtn,
      urgentCtn,
      urgentCost,
      urgentLines: urgentItems.length,
      uniqueOutlets: byOutlet.length,
      uniqueChains: byChain.length,
      uniqueAreas: byArea.length,
      highestOutlet: byOutlet[0] || null,
      highestChain: byChain[0] || null,
      costliestTrip: [...matchedInvoiceRows].sort((a, b) => b.cost_per_ctn - a.cost_per_ctn)[0] || null,
      cheapestTrip: [...matchedInvoiceRows].sort((a, b) => a.cost_per_ctn - b.cost_per_ctn)[0] || null,
    },
    byState,
    byOutlet,
    byChain,
    byArea,
    byRoute,
    byVehicle,
    byRateTier,
    dailyTrend,
    matchedInvoices: matchedInvoiceRows,
    matchedItems,
    returns: returnsSummary,
    excluded: excludedSummary,
    audit: {
      missingGdnInvoices,
      missingWmdTableInvoices,
      revisedInvoices,
      unallocatedInvoices: unallocatedMissingDocInvoices,
    },
  };
}

/**
 * Simulates a competitor quotation against current analytics volume so admin can compare immediately.
 * Supports:
 * - 'per_ctn': stateRates = { Johor, 'Negeri Sembilan', Melaka } RM/ctn + optional dropFee + returnRatePerCtn
 * - 'per_trip': routeRates = { [route]: RM/trip } + freeDrops + extraDropFee + returnRatePerCtn
 * - 'per_pallet': stateRates = { Johor, 'Negeri Sembilan', Melaka } RM/pallet (fallback to avgCtnPerPallet) + returnRatePerCtn
 * - 'hybrid': Warehouse Storage + Linehaul + Inbound Break-Bulk + Picking/POD + Tiered Delivery (e.g. SCH Logistics 3PL model)
 */
export const DEFAULT_SCH_QUOTATION = {
  id: null,
  quote_name: 'SCH Logistics (23 Dec 2026)',
  transporter_name: 'SCH Logistics Sdn. Bhd.',
  pricing_model: 'hybrid',
  notes:
    'Melaka 3PL Hub (Taman Teknologi Cheng). 3-month probation with auto-renewal, 30-day payment terms, rates based on RM 2.15/L diesel.',
  rates: {
    minPallets: 100,
    palletMonthlyRate: 40,
    tolerancePallets: 50,
    extraPalletDailyRate: 1.2,
    linehaul40Rate: 1300,
    inbound40Rate: 600,
    inbound20Rate: 300,
    loadsPerMonth: 2,
    pickingPerCtn: 0.2,
    tier1MaxCtn: 99,
    tier1Rate: 3.0,
    tier2MaxCtn: 199,
    tier2Rate: 2.5,
    tier3Rate: 2.0,
    tierBasis: 'outlet_drop',
    includeReturns: false,
    returnRatePerCtn: 3.0,
    quoteDate: '2026-12-23',
    dieselBasePrice: 2.15,
    paymentTermsDays: 30,
    probationMonths: 3,
    claimWindowDays: 7,
  },
};

export function simulateQuotationComparison(analytics, quoteConfig) {
  if (!analytics || !quoteConfig) return null;
  const model = quoteConfig.pricing_model || 'per_ctn';
  const rates = quoteConfig.rates || {};
  const includeReturns = Boolean(rates.includeReturns);
  const returnRatePerCtn = Number(rates.returnRatePerCtn) || 0;
  const extraDropFee = Number(rates.extraDropFee) || 0;
  const freeDrops = Number(rates.freeDrops) || 0;

  let actualOutbound = 0;
  let quotedOutbound = 0;
  const breakdownRows = [];
  let hybridDetail = null;

  if (model === 'hybrid') {
    const minPallets = Math.max(0, Number(rates.minPallets ?? 100) || 0);
    const palletMonthlyRate = Math.max(0, Number(rates.palletMonthlyRate ?? 40) || 0);
    const loadsPerMonth = Math.max(0, Number(rates.loadsPerMonth ?? 2) || 0);
    const linehaul40Rate = Math.max(0, Number(rates.linehaul40Rate ?? 1300) || 0);
    const inbound40Rate = Math.max(0, Number(rates.inbound40Rate ?? 600) || 0);
    const pickingPerCtn = Math.max(0, Number(rates.pickingPerCtn ?? 0.2) || 0);
    const tier1MaxCtn = Math.max(1, Number(rates.tier1MaxCtn ?? 99) || 99);
    const tier1Rate = Math.max(0, Number(rates.tier1Rate ?? 3.0) || 0);
    const tier2MaxCtn = Math.max(tier1MaxCtn + 1, Number(rates.tier2MaxCtn ?? 199) || 199);
    const tier2Rate = Math.max(0, Number(rates.tier2Rate ?? 2.5) || 0);
    const tier3Rate = Math.max(0, Number(rates.tier3Rate ?? 2.0) || 0);
    const tierBasis = rates.tierBasis === 'po_line' ? 'po_line' : 'outlet_drop';

    const distinctMonths = Array.from(
      new Set((analytics.matchedInvoices || []).map((inv) => inv.billing_month).filter(Boolean))
    ).sort();
    const monthCount = Math.max(1, distinctMonths.length);

    // Group matched items into drops (outlet per trip) or individual PO lines
    const dropMap = new Map();
    for (const it of analytics.matchedItems || []) {
      const key =
        tierBasis === 'po_line'
          ? `po||${it.id || `${it.invoice_id}-${it.seq}`}`
          : `drop||${it.invoice_id}||${it.outlet_name}||${it.area || ''}`;
      if (!dropMap.has(key)) {
        dropMap.set(key, {
          month: it.billing_month || distinctMonths[0] || 'ALL',
          state: it.state,
          ctn: 0,
          gnpmCost: 0,
        });
      }
      const d = dropMap.get(key);
      d.ctn += Number(it.ctn) || 0;
      d.gnpmCost += Number(it.allocated_cost) || 0;
    }

    const tierStats = {
      small: { label: `Below ${tier1MaxCtn + 1} CTN`, rate: tier1Rate, drops: 0, ctn: 0, cost: 0 },
      medium: { label: `${tier1MaxCtn + 1}–${tier2MaxCtn} CTN`, rate: tier2Rate, drops: 0, ctn: 0, cost: 0 },
      large: { label: `${tier2MaxCtn + 1}+ CTN`, rate: tier3Rate, drops: 0, ctn: 0, cost: 0 },
      totalDrops: 0,
      totalCtn: 0,
    };

    const monthAgg = new Map();
    for (const ym of distinctMonths) {
      monthAgg.set(ym, { month: ym, ctn: 0, gnpmCost: 0, deliveryCost: 0, pickingCost: 0 });
    }
    const stateDeliveryMap = new Map();
    for (const s of analytics.byState || []) {
      stateDeliveryMap.set(s.state, { deliveryCost: 0, pickingCost: 0, ctn: 0 });
    }

    let totalDeliveryCost = 0;
    let totalPickingCost = 0;

    for (const d of dropMap.values()) {
      let bucket = tierStats.small;
      if (d.ctn > tier2MaxCtn) bucket = tierStats.large;
      else if (d.ctn > tier1MaxCtn) bucket = tierStats.medium;

      const delCost = d.ctn * bucket.rate;
      const pickCost = d.ctn * pickingPerCtn;

      bucket.drops += 1;
      bucket.ctn += d.ctn;
      bucket.cost += delCost;
      tierStats.totalDrops += 1;
      tierStats.totalCtn += d.ctn;

      totalDeliveryCost += delCost;
      totalPickingCost += pickCost;

      if (!monthAgg.has(d.month)) {
        monthAgg.set(d.month, { month: d.month, ctn: 0, gnpmCost: 0, deliveryCost: 0, pickingCost: 0 });
      }
      const mb = monthAgg.get(d.month);
      mb.ctn += d.ctn;
      mb.gnpmCost += d.gnpmCost;
      mb.deliveryCost += delCost;
      mb.pickingCost += pickCost;

      if (!stateDeliveryMap.has(d.state)) {
        stateDeliveryMap.set(d.state, { deliveryCost: 0, pickingCost: 0, ctn: 0 });
      }
      const sb = stateDeliveryMap.get(d.state);
      sb.deliveryCost += delCost;
      sb.pickingCost += pickCost;
      sb.ctn += d.ctn;
    }

    for (const key of ['small', 'medium', 'large']) {
      tierStats[key].dropSharePct =
        tierStats.totalDrops > 0 ? (tierStats[key].drops / tierStats.totalDrops) * 100 : 0;
      tierStats[key].ctnSharePct =
        tierStats.totalCtn > 0 ? (tierStats[key].ctn / tierStats.totalCtn) * 100 : 0;
    }

    const monthlyStorage = minPallets * palletMonthlyRate;
    const monthlyLinehaul = loadsPerMonth * linehaul40Rate;
    const monthlyInbound = loadsPerMonth * inbound40Rate;

    const totalStorage = monthlyStorage * monthCount;
    const totalLinehaul = monthlyLinehaul * monthCount;
    const totalInbound = monthlyInbound * monthCount;
    const totalHubOverhead = totalStorage + totalLinehaul + totalInbound;

    actualOutbound = analytics.kpis.totalAllocatedCost;
    quotedOutbound = totalHubOverhead + totalPickingCost + totalDeliveryCost;

    const totalCtn = analytics.kpis.totalSelectedCtn;
    const ctnPerPallet = analytics.kpis.avgCtnPerPallet > 0 ? analytics.kpis.avgCtnPerPallet : 71;
    const avgMonthlyCtn = totalCtn / monthCount;
    const estPalletsPerMonth = ctnPerPallet > 0 ? avgMonthlyCtn / ctnPerPallet : 0;

    // State-level breakdown (allocating hub overhead proportionally by carton share)
    for (const s of analytics.byState || []) {
      const sd = stateDeliveryMap.get(s.state) || { deliveryCost: 0, pickingCost: 0, ctn: 0 };
      const ctnShare = totalCtn > 0 ? s.ctn / totalCtn : 0;
      const hubOverheadShare = totalHubOverhead * ctnShare;
      const qCost = hubOverheadShare + sd.pickingCost + sd.deliveryCost;
      breakdownRows.push({
        label: s.state,
        volumeLabel: `${formatNumber(s.ctn)} ctn`,
        ctn: s.ctn,
        ctnSharePct: ctnShare * 100,
        hubOverhead: hubOverheadShare,
        pickingCost: sd.pickingCost,
        deliveryCost: sd.deliveryCost,
        actualCost: s.cost,
        actualUnit: s.avgCostPerCtn,
        quotedCost: qCost,
        quotedUnit: s.ctn > 0 ? qCost / s.ctn : 0,
        diff: qCost - s.cost,
        diffPct: s.cost > 0 ? ((qCost - s.cost) / s.cost) * 100 : 0,
      });
    }

    const monthlyRows = Array.from(monthAgg.values())
      .sort((a, b) => a.month.localeCompare(b.month))
      .map((m) => {
        const schCost = monthlyStorage + monthlyLinehaul + monthlyInbound + m.pickingCost + m.deliveryCost;
        const diff = schCost - m.gnpmCost;
        return {
          month: m.month,
          label: formatLogisticsMonth(m.month),
          ctn: m.ctn,
          gnpmCost: m.gnpmCost,
          gnpmPerCtn: m.ctn > 0 ? m.gnpmCost / m.ctn : 0,
          storageCost: monthlyStorage,
          linehaulCost: monthlyLinehaul,
          inboundCost: monthlyInbound,
          pickingCost: m.pickingCost,
          deliveryCost: m.deliveryCost,
          schCost,
          schPerCtn: m.ctn > 0 ? schCost / m.ctn : 0,
          diff,
          diffPct: m.gnpmCost > 0 ? (diff / m.gnpmCost) * 100 : 0,
        };
      });

    const components = [
      {
        key: 'storage',
        label: 'Warehouse Storage',
        detail: `Min. ${formatNumber(minPallets)} pallets × RM ${formatNumber(palletMonthlyRate)}/mo`,
        gnpmTotal: 0,
        gnpmMonthly: 0,
        schTotal: totalStorage,
        schMonthly: monthlyStorage,
      },
      {
        key: 'linehaul',
        label: 'Linehaul (Penang → Melaka)',
        detail: `${loadsPerMonth} × 40' container/mo @ RM ${formatNumber(linehaul40Rate)}`,
        gnpmTotal: 0,
        gnpmMonthly: 0,
        gnpmLabel: 'Included',
        schTotal: totalLinehaul,
        schMonthly: monthlyLinehaul,
      },
      {
        key: 'inbound',
        label: 'Inbound Break-Bulk',
        detail: `${loadsPerMonth} × 40' unload/mo @ RM ${formatNumber(inbound40Rate)}`,
        gnpmTotal: 0,
        gnpmMonthly: 0,
        schTotal: totalInbound,
        schMonthly: monthlyInbound,
      },
      {
        key: 'picking',
        label: 'Picking, Checking & POD',
        detail: `RM ${pickingPerCtn.toFixed(2)} / ctn`,
        gnpmTotal: 0,
        gnpmMonthly: 0,
        schTotal: totalPickingCost,
        schMonthly: totalPickingCost / monthCount,
      },
      {
        key: 'delivery',
        label: 'Last-Mile Delivery',
        detail: `Tiered RM ${tier1Rate.toFixed(2)} / ${tier2Rate.toFixed(2)} / ${tier3Rate.toFixed(2)} per ctn`,
        gnpmTotal: actualOutbound,
        gnpmMonthly: actualOutbound / monthCount,
        schTotal: totalDeliveryCost,
        schMonthly: totalDeliveryCost / monthCount,
      },
    ];

    hybridDetail = {
      monthCount,
      totalCtn,
      avgMonthlyCtn,
      ctnPerPallet,
      estPalletsPerMonth,
      minPallets,
      palletMonthlyRate,
      loadsPerMonth,
      linehaul40Rate,
      inbound40Rate,
      pickingPerCtn,
      tier1MaxCtn,
      tier1Rate,
      tier2MaxCtn,
      tier2Rate,
      tier3Rate,
      tierBasis,
      monthlyStorage,
      monthlyLinehaul,
      monthlyInbound,
      monthlyHubOverhead: monthlyStorage + monthlyLinehaul + monthlyInbound,
      totalStorage,
      totalLinehaul,
      totalInbound,
      totalHubOverhead,
      totalPickingCost,
      totalDeliveryCost,
      monthlyGnpm: actualOutbound / monthCount,
      monthlySch: quotedOutbound / monthCount,
      monthlyDiff: (quotedOutbound - actualOutbound) / monthCount,
      annualDiff: ((quotedOutbound - actualOutbound) / monthCount) * 12,
      variablePerCtn:
        totalCtn > 0 ? (totalLinehaul + totalInbound + totalPickingCost + totalDeliveryCost) / totalCtn : 0,
      components,
      monthlyRows,
      tierStats,
      dieselBasePrice: Number(rates.dieselBasePrice ?? 2.15) || 2.15,
      paymentTermsDays: Number(rates.paymentTermsDays ?? 30) || 30,
      probationMonths: Number(rates.probationMonths ?? 3) || 3,
      claimWindowDays: Number(rates.claimWindowDays ?? 7) || 7,
      quoteDate: rates.quoteDate || '2026-12-23',
    };
  } else if (model === 'per_ctn') {
    for (const s of analytics.byState) {
      const rate = Number(rates.stateCtnRates?.[s.state]) || 0;
      const dropCharges = extraDropFee > 0 ? Math.max(0, s.poLines - freeDrops * s.trips) * extraDropFee : 0;
      const qCost = s.ctn * rate + dropCharges;
      actualOutbound += s.cost;
      quotedOutbound += qCost;
      breakdownRows.push({
        label: s.state,
        volumeLabel: `${formatNumber(s.ctn)} ctn`,
        actualCost: s.cost,
        actualUnit: s.avgCostPerCtn,
        quotedCost: qCost,
        quotedUnit: s.ctn > 0 ? qCost / s.ctn : 0,
        diff: qCost - s.cost,
        diffPct: s.cost > 0 ? ((qCost - s.cost) / s.cost) * 100 : 0,
      });
    }
  } else if (model === 'per_trip') {
    // Compare across pure southern routes (and pro-rated shared routes)
    for (const r of analytics.byRoute) {
      const quotedTripRate = Number(rates.routeTripRates?.[r.route]) || 0;
      const avgExtraDrops = Math.max(0, r.avgDropsPerLorry - freeDrops);
      const effectiveTripRate = quotedTripRate + avgExtraDrops * extraDropFee;
      // Scale to selected-state share for mixed trips so comparison is apples-to-apples
      const shareRatio = r.fullCtn > 0 ? r.selectedCtn / r.fullCtn : 1;
      const qCost = effectiveTripRate * r.trips * shareRatio;
      actualOutbound += r.selectedCost;
      quotedOutbound += qCost;
      breakdownRows.push({
        label: r.route,
        volumeLabel: `${r.trips} trips • ${formatNumber(r.selectedCtn)} ctn`,
        actualCost: r.selectedCost,
        actualUnit: r.selectedCtn > 0 ? r.selectedCost / r.selectedCtn : 0,
        quotedCost: qCost,
        quotedUnit: r.selectedCtn > 0 ? qCost / r.selectedCtn : 0,
        diff: qCost - r.selectedCost,
        diffPct: r.selectedCost > 0 ? ((qCost - r.selectedCost) / r.selectedCost) * 100 : 0,
      });
    }
  } else if (model === 'per_pallet') {
    const ctnPerPallet = analytics.kpis.avgCtnPerPallet > 0 ? analytics.kpis.avgCtnPerPallet : 55;
    for (const s of analytics.byState) {
      const estPallets = s.ctn / ctnPerPallet;
      const rate = Number(rates.statePalletRates?.[s.state]) || 0;
      const qCost = estPallets * rate;
      actualOutbound += s.cost;
      quotedOutbound += qCost;
      breakdownRows.push({
        label: s.state,
        volumeLabel: `~${estPallets.toFixed(1)} plt (${formatNumber(s.ctn)} ctn)`,
        actualCost: s.cost,
        actualUnit: s.avgCostPerCtn,
        quotedCost: qCost,
        quotedUnit: s.ctn > 0 ? qCost / s.ctn : 0,
        diff: qCost - s.cost,
        diffPct: s.cost > 0 ? ((qCost - s.cost) / s.cost) * 100 : 0,
      });
    }
  }

  const actualReturns = includeReturns ? analytics.returns.totalCost : 0;
  const quotedReturns = includeReturns ? analytics.returns.totalCtn * returnRatePerCtn : 0;
  const totalActual = actualOutbound + actualReturns;
  const totalQuoted = quotedOutbound + quotedReturns;
  const netDiff = totalQuoted - totalActual; // negative = savings vs PNS Maju
  const netDiffPct = totalActual > 0 ? (netDiff / totalActual) * 100 : 0;

  return {
    model,
    totalActual,
    totalQuoted,
    actualOutbound,
    quotedOutbound,
    actualReturns,
    quotedReturns,
    netDiff,
    netDiffPct,
    savings: -netDiff,
    breakdownRows,
    hybridDetail,
  };
}

/**
 * Calls the Supabase Edge Function (Gemini AI) grounded on uploaded quotations & invoices.
 * Supports live SSE token streaming via `onDelta` so replies appear immediately.
 */
export async function askLogisticsAdvisor(
  messages = [],
  context = null,
  { mode = 'fast', onDelta, onMeta } = {}
) {
  const url = `${LOGISTICS_SUPABASE_URL}/functions/v1/logistics-advisor`;
  const wantStream = typeof onDelta === 'function';

  const res = await fetch(url, {
    method: 'POST',
    headers: getHeaders({ 'Content-Type': 'application/json' }),
    body: JSON.stringify({ messages, context, mode, stream: wantStream }),
  });

  const contentType = res.headers.get('content-type') || '';

  if (!res.ok) {
    const data = await res.json().catch(() => ({}));
    const err = new Error(data?.error || `Advisor request failed (${res.status})`);
    err.code = data?.code || null;
    throw err;
  }

  if (wantStream && contentType.includes('text/event-stream') && res.body) {
    const reader = res.body.getReader();
    const decoder = new TextDecoder();
    let buffer = '';
    let fullText = '';
    let model = null;

    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      buffer += decoder.decode(value, { stream: true });
      const lines = buffer.split('\n');
      buffer = lines.pop() || '';

      for (const rawLine of lines) {
        const line = rawLine.trim();
        if (!line.startsWith('data:')) continue;
        const dataStr = line.slice(5).trim();
        if (!dataStr || dataStr === '[DONE]') continue;
        try {
          const evt = JSON.parse(dataStr);
          if (evt.error) {
            throw new Error(evt.error);
          }
          if (evt.meta) {
            model = evt.meta.model || model;
            if (typeof onMeta === 'function') onMeta(evt.meta);
          }
          if (typeof evt.delta === 'string' && evt.delta.length > 0) {
            fullText += evt.delta;
            onDelta(evt.delta, fullText);
          }
        } catch (parseErr) {
          if (parseErr instanceof SyntaxError) continue;
          throw parseErr;
        }
      }
    }

    if (!fullText.trim()) {
      throw new Error('Gemini returned an empty response. Please try again.');
    }
    return { reply: fullText.trim(), model };
  }

  const data = await res.json().catch(() => ({}));
  if (typeof onDelta === 'function' && data?.reply) {
    onDelta(data.reply, data.reply);
  }
  return data;
}
