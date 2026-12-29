// src/components/LogisticsDashboard.jsx
import React, { useMemo, useState, useEffect } from 'react';
import { Bar } from 'react-chartjs-2';
import {
  Chart as ChartJS,
  BarController,
  LineController,
  CategoryScale,
  LinearScale,
  BarElement,
  PointElement,
  LineElement,
  Filler,
  Title,
  Tooltip,
  Legend,
} from 'chart.js';
import KpiCard from './KpiCard';
import {
  LOGISTICS_TARGET_STATES,
  computeLogisticsAnalytics,
  simulateQuotationComparison,
  saveLogisticsQuotation,
  deleteLogisticsQuotation,
  formatLogisticsMonth,
  formatRM,
  formatNumber,
  formatCompactCurrency,
  getChartResponsiveFonts,
} from '../utils/fetchLogistics';
import { exportLogisticsWorkbook } from '../utils/exportLogisticsExcel';
import './LogisticsDashboard.css';

ChartJS.register(
  BarController,
  LineController,
  CategoryScale,
  LinearScale,
  BarElement,
  PointElement,
  LineElement,
  Filler,
  Title,
  Tooltip,
  Legend
);

function stateBadgeClass(state) {
  if (state === 'Johor') return 'lg-badge lg-badge--johor';
  if (state === 'Negeri Sembilan') return 'lg-badge lg-badge--ns';
  if (state === 'Melaka') return 'lg-badge lg-badge--melaka';
  return 'lg-badge lg-badge--other';
}

function buildInitialDraft(analytics) {
  const stateCtnRates = {};
  const statePalletRates = {};
  for (const st of LOGISTICS_TARGET_STATES) {
    const found = analytics?.byState?.find((s) => s.state === st);
    stateCtnRates[st] = found ? Number(found.avgCostPerCtn.toFixed(2)) : 4.0;
    statePalletRates[st] = analytics?.kpis?.avgCostPerPallet
      ? Number(analytics.kpis.avgCostPerPallet.toFixed(0))
      : 220;
  }
  const routeTripRates = {};
  for (const r of analytics?.byRoute || []) {
    routeTripRates[r.route] = Number(r.avgCostPerLorry.toFixed(0));
  }
  return {
    id: null,
    quote_name: '',
    transporter_name: '',
    pricing_model: 'per_ctn',
    notes: '',
    rates: {
      stateCtnRates,
      routeTripRates,
      statePalletRates,
      freeDrops: 5,
      extraDropFee: 0,
      includeReturns: false,
      returnRatePerCtn: 3.0,
    },
  };
}

function LogisticsDashboard({
  invoices = [],
  items = [],
  quotations = [],
  notSetup = false,
  loading = false,
  error = null,
  selectedMonth = 'ALL',
  subTab = 'overview',
  currentUserEmail = null,
  onQuotationsChanged,
}) {
  const [selectedStates, setSelectedStates] = useState(LOGISTICS_TARGET_STATES);
  const [selectedTransporter, setSelectedTransporter] = useState('ALL');

  const [outletGroupBy, setOutletGroupBy] = useState('outlet');
  const [outletSearch, setOutletSearch] = useState('');
  const [outletSort, setOutletSort] = useState('cost');

  const [invoiceSearch, setInvoiceSearch] = useState('');
  const [invoiceFilter, setInvoiceFilter] = useState('all');
  const [expandedInvoiceId, setExpandedInvoiceId] = useState(null);

  const [selectedQuoteId, setSelectedQuoteId] = useState('NEW');
  const [quoteDraft, setQuoteDraft] = useState(null);
  const [isSavingQuote, setIsSavingQuote] = useState(false);
  const [quoteStatus, setQuoteStatus] = useState(null);

  const [viewportWidth, setViewportWidth] = useState(() =>
    typeof window !== 'undefined' ? window.innerWidth : 1280
  );
  const [chartFonts, setChartFonts] = useState(getChartResponsiveFonts);

  useEffect(() => {
    const handleResize = () => {
      setViewportWidth(window.innerWidth);
      setChartFonts(getChartResponsiveFonts());
    };
    window.addEventListener('resize', handleResize);
    return () => window.removeEventListener('resize', handleResize);
  }, []);

  const isMobile = viewportWidth <= 640;

  const transporters = useMemo(() => {
    const map = new Map();
    for (const inv of invoices) {
      if (inv.transporter_code && !map.has(inv.transporter_code)) {
        map.set(inv.transporter_code, inv.transporter_name || inv.transporter_code);
      }
    }
    return Array.from(map.entries()).map(([code, name]) => ({ code, name }));
  }, [invoices]);

  const analytics = useMemo(
    () =>
      computeLogisticsAnalytics(invoices, items, {
        selectedMonth,
        selectedTransporter,
        selectedStates,
      }),
    [invoices, items, selectedMonth, selectedTransporter, selectedStates]
  );

  useEffect(() => {
    if (!quoteDraft && analytics.matchedInvoices.length > 0) {
      setQuoteDraft(buildInitialDraft(analytics));
    }
  }, [analytics, quoteDraft]);

  const toggleState = (state) => {
    setSelectedStates((prev) => {
      if (prev.includes(state)) {
        if (prev.length === 1) return prev;
        return prev.filter((s) => s !== state);
      }
      return LOGISTICS_TARGET_STATES.filter((s) => s === state || prev.includes(s));
    });
  };

  const selectAllStates = () => setSelectedStates([...LOGISTICS_TARGET_STATES]);
  const isAllStates = selectedStates.length === LOGISTICS_TARGET_STATES.length;

  const handleExportExcel = async () => {
    const transporterLabel =
      selectedTransporter === 'ALL'
        ? 'All Companies'
        : transporters.find((t) => t.code === selectedTransporter)?.name || selectedTransporter;
    await exportLogisticsWorkbook({
      analytics,
      selectedMonth,
      selectedStates,
      transporterLabel,
    });
  };

  // Standard WMD tooltip & legend styling (matches SalesDashboard & OrderTrackingOverview)
  const baseTooltip = useMemo(
    () => ({
      backgroundColor: '#0c0b0c',
      titleColor: '#f8f54b',
      bodyColor: '#ffffff',
      borderColor: 'rgba(248, 245, 75, 0.35)',
      borderWidth: 1,
      padding: 10,
    }),
    []
  );

  const baseLegend = useMemo(
    () => ({
      position: 'top',
      align: 'start',
      labels: {
        color: '#334155',
        font: { size: chartFonts.legend, weight: '700' },
        boxWidth: chartFonts.boxWidth,
        padding: chartFonts.padding,
      },
    }),
    [chartFonts]
  );

  // Filtered & sorted rows for Outlets tab + footer totals
  const outletRows = useMemo(() => {
    const q = outletSearch.trim().toLowerCase();
    const base =
      outletGroupBy === 'chain'
        ? analytics.byChain
        : outletGroupBy === 'area'
          ? analytics.byArea
          : analytics.byOutlet;

    const filtered = !q
      ? base
      : base.filter((row) => {
          const hay =
            outletGroupBy === 'chain'
              ? `${row.chain} ${row.states.join(' ')}`
              : outletGroupBy === 'area'
                ? `${row.area} ${row.state}`
                : `${row.outlet} ${row.chain} ${row.area} ${row.state}`;
          return hay.toLowerCase().includes(q);
        });

    const sorted = [...filtered];
    sorted.sort((a, b) => {
      if (outletSort === 'ctn') return b.ctn - a.ctn;
      if (outletSort === 'costPerCtn') return b.avgCostPerCtn - a.avgCostPerCtn;
      if (outletSort === 'deliveries') return (b.deliveries ?? b.trips ?? 0) - (a.deliveries ?? a.trips ?? 0);
      if (outletSort === 'freightPct') return (b.freightPctOfValue ?? -1) - (a.freightPctOfValue ?? -1);
      return b.cost - a.cost;
    });
    return sorted;
  }, [analytics, outletGroupBy, outletSearch, outletSort]);

  const outletTotals = useMemo(() => {
    const cost = outletRows.reduce((s, r) => s + (Number(r.cost) || 0), 0);
    const ctn = outletRows.reduce((s, r) => s + (Number(r.ctn) || 0), 0);
    const goodsValue = outletRows.reduce((s, r) => s + (Number(r.goodsValue) || 0), 0);
    const trips = outletRows.reduce((s, r) => s + (Number(r.deliveries ?? r.trips) || 0), 0);
    const uniqueOutlets = outletRows.reduce((s, r) => s + (Number(r.uniqueOutlets) || 0), 0);
    const sharePct = outletRows.reduce((s, r) => s + (Number(r.costSharePct) || 0), 0);
    return {
      cost,
      ctn,
      avgCostPerCtn: ctn > 0 ? cost / ctn : 0,
      goodsValue,
      trips,
      uniqueOutlets,
      sharePct,
      avgCtnPerDrop: trips > 0 ? ctn / trips : 0,
    };
  }, [outletRows]);

  const routeTotals = useMemo(() => {
    const rows = analytics.byRoute;
    const trips = rows.reduce((s, r) => s + r.trips, 0);
    const fullCost = rows.reduce((s, r) => s + r.fullCost, 0);
    const fullCtn = rows.reduce((s, r) => s + r.fullCtn, 0);
    const selectedCost = rows.reduce((s, r) => s + r.selectedCost, 0);
    const selectedCtn = rows.reduce((s, r) => s + r.selectedCtn, 0);
    return {
      trips,
      fullCost,
      fullCtn,
      avgCtnPerLorry: trips > 0 ? fullCtn / trips : 0,
      selectedCost,
      selectedCtn,
      avgCostPerCtn: fullCtn > 0 ? fullCost / fullCtn : 0,
    };
  }, [analytics.byRoute]);

  const rateTierTotals = useMemo(() => {
    const rows = analytics.byRateTier;
    const trips = rows.reduce((s, r) => s + r.trips, 0);
    const fullCost = rows.reduce((s, r) => s + r.fullCost, 0);
    const fullCtn = rows.reduce((s, r) => s + r.fullCtn, 0);
    return {
      trips,
      fullCost,
      fullCtn,
      avgCtnPerLorry: trips > 0 ? fullCtn / trips : 0,
      avgCostPerCtn: fullCtn > 0 ? fullCost / fullCtn : 0,
    };
  }, [analytics.byRateTier]);

  const vehicleTotals = useMemo(() => {
    const rows = analytics.byVehicle;
    const trips = rows.reduce((s, r) => s + r.trips, 0);
    const fullCost = rows.reduce((s, r) => s + r.fullCost, 0);
    const fullCtn = rows.reduce((s, r) => s + r.fullCtn, 0);
    return {
      trips,
      fullCost,
      fullCtn,
      avgCtnPerTrip: trips > 0 ? fullCtn / trips : 0,
      avgCostPerCtn: fullCtn > 0 ? fullCost / fullCtn : 0,
    };
  }, [analytics.byVehicle]);

  const invoiceTableRows = useMemo(() => {
    const q = invoiceSearch.trim().toLowerCase();
    let list = [];
    if (invoiceFilter === 'returns') {
      list = analytics.returns.invoices;
    } else if (invoiceFilter === 'excluded') {
      list = analytics.excluded.invoices;
    } else {
      list = analytics.matchedInvoices;
      if (invoiceFilter === 'pure') list = list.filter((r) => r.is_pure_southern);
      else if (invoiceFilter === 'shared') list = list.filter((r) => !r.is_pure_southern);
      else if (invoiceFilter === 'audit') {
        const flagged = list.filter(
          (r) => !r.has_gdn || !r.has_wmd_table || r.handwritten_revision || r.audit_notes
        );
        const unalloc = analytics.audit?.unallocatedInvoices || [];
        const seen = new Set(flagged.map((r) => r.id));
        list = [...flagged, ...unalloc.filter((r) => !seen.has(r.id))];
      }
    }
    if (!q) return list;
    return list.filter((r) => {
      const hay = `${r.invoice_no} ${r.route_details} ${r.vehicle_no || ''} ${r.driver_name || ''} ${(r.selected_items || []).map((i) => `${i.outlet_name} ${i.area}`).join(' ')}`.toLowerCase();
      return hay.includes(q);
    });
  }, [analytics, invoiceFilter, invoiceSearch]);

  const invoiceTotals = useMemo(() => {
    const fullAmt = invoiceTableRows.reduce((s, r) => s + (Number(r.invoice_amount) || 0), 0);
    const fullCtn = invoiceTableRows.reduce((s, r) => s + (Number(r.total_ctn) || 0), 0);
    const selAmt = invoiceTableRows.reduce((s, r) => s + (Number(r.selected_cost) || 0), 0);
    const selCtn = invoiceTableRows.reduce((s, r) => s + (Number(r.selected_ctn) || 0), 0);
    const drops = invoiceTableRows.reduce((s, r) => s + (Number(r.location_count) || 0), 0);
    const hasSelected = invoiceTableRows.some((r) => r.selected_cost != null);
    return {
      fullAmt,
      fullCtn,
      avgCostPerCtn: fullCtn > 0 ? fullAmt / fullCtn : 0,
      selAmt,
      selCtn,
      drops,
      hasSelected,
    };
  }, [invoiceTableRows]);

  // Chart 1: Daily Cost (Navy Bar) & Cartons (Gold Line) — 2 clean colors only
  const dailyChartData = useMemo(
    () => ({
      labels: analytics.dailyTrend.map((d) => d.date.slice(5)),
      datasets: [
        {
          type: 'bar',
          label: 'Cost (RM)',
          data: analytics.dailyTrend.map((d) => Number(d.selectedCost.toFixed(2))),
          backgroundColor: 'rgba(10, 56, 125, 0.86)',
          borderColor: '#0a387d',
          borderWidth: 1,
          borderRadius: 5,
          maxBarThickness: 32,
          yAxisID: 'y',
        },
        {
          type: 'line',
          label: 'Cartons',
          data: analytics.dailyTrend.map((d) => d.selectedCtn),
          borderColor: '#c89200',
          backgroundColor: '#c89200',
          borderWidth: 2.5,
          tension: 0.25,
          pointRadius: 3.5,
          yAxisID: 'y1',
        },
      ],
    }),
    [analytics.dailyTrend]
  );

  // Chart 2: Cartons in 1 Lorry (Single Blue Bar) vs Cost / Carton (Single Red Line) — 2 clean colors only!
  const lorryUtilChartData = useMemo(() => {
    const trips = [...analytics.matchedInvoices].sort((a, b) => a.invoice_no.localeCompare(b.invoice_no));
    return {
      labels: trips.map((t) => `#${t.invoice_no}`),
      datasets: [
        {
          type: 'bar',
          label: 'Cartons / Lorry',
          data: trips.map((t) => t.total_ctn),
          backgroundColor: 'rgba(0, 155, 214, 0.82)',
          borderColor: '#009bd6',
          borderWidth: 1,
          borderRadius: 5,
          maxBarThickness: 28,
          yAxisID: 'y',
        },
        {
          type: 'line',
          label: 'Cost / Carton (RM)',
          data: trips.map((t) => Number(t.cost_per_ctn.toFixed(2))),
          borderColor: '#e54330',
          backgroundColor: '#e54330',
          borderWidth: 2.5,
          tension: 0.2,
          pointRadius: 3.5,
          yAxisID: 'y1',
        },
      ],
    };
  }, [analytics.matchedInvoices]);

  const topOutletsChartData = useMemo(() => {
    const top = outletRows.slice(0, 10);
    const maxLen = isMobile ? 18 : 26;
    return {
      labels: top.map((r) => {
        const name = outletGroupBy === 'chain' ? r.chain : outletGroupBy === 'area' ? r.area : r.outlet;
        return name.length > maxLen ? `${name.slice(0, maxLen - 1)}…` : name;
      }),
      datasets: [
        {
          label: 'Cost (RM)',
          data: top.map((r) => Number(r.cost.toFixed(2))),
          backgroundColor: 'rgba(10, 56, 125, 0.86)',
          borderColor: '#0a387d',
          borderWidth: 1,
          borderRadius: 5,
          maxBarThickness: 22,
        },
      ],
    };
  }, [outletRows, outletGroupBy, isMobile]);

  const activeQuoteConfig = quoteDraft || buildInitialDraft(analytics);
  const comparison = useMemo(
    () => simulateQuotationComparison(analytics, activeQuoteConfig),
    [analytics, activeQuoteConfig]
  );

  const compareChartData = useMemo(() => {
    if (!comparison) return { labels: [], datasets: [] };
    const maxLen = isMobile ? 16 : 24;
    return {
      labels: comparison.breakdownRows.map((r) =>
        r.label.length > maxLen ? `${r.label.slice(0, maxLen - 1)}…` : r.label
      ),
      datasets: [
        {
          label: 'Current (PNS Maju)',
          data: comparison.breakdownRows.map((r) => Number(r.actualCost.toFixed(2))),
          backgroundColor: 'rgba(10, 56, 125, 0.86)',
          borderColor: '#0a387d',
          borderWidth: 1,
          borderRadius: 5,
          maxBarThickness: 36,
        },
        {
          label: activeQuoteConfig.transporter_name || 'New Quote',
          data: comparison.breakdownRows.map((r) => Number(r.quotedCost.toFixed(2))),
          backgroundColor: 'rgba(86, 142, 70, 0.88)',
          borderColor: '#568e46',
          borderWidth: 1,
          borderRadius: 5,
          maxBarThickness: 36,
        },
      ],
    };
  }, [comparison, activeQuoteConfig.transporter_name, isMobile]);

  const handleSelectSavedQuote = (val) => {
    setSelectedQuoteId(val);
    setQuoteStatus(null);
    if (val === 'NEW') {
      setQuoteDraft(buildInitialDraft(analytics));
      return;
    }
    const found = quotations.find((q) => String(q.id) === String(val));
    if (found) {
      const defaults = buildInitialDraft(analytics);
      setQuoteDraft({
        id: found.id,
        quote_name: found.quote_name || '',
        transporter_name: found.transporter_name || '',
        pricing_model: found.pricing_model || 'per_ctn',
        notes: found.notes || '',
        rates: {
          ...defaults.rates,
          ...(found.rates || {}),
          stateCtnRates: { ...defaults.rates.stateCtnRates, ...(found.rates?.stateCtnRates || {}) },
          routeTripRates: { ...defaults.rates.routeTripRates, ...(found.rates?.routeTripRates || {}) },
          statePalletRates: { ...defaults.rates.statePalletRates, ...(found.rates?.statePalletRates || {}) },
        },
      });
    }
  };

  const handleSaveQuote = async () => {
    if (!activeQuoteConfig.quote_name.trim() || !activeQuoteConfig.transporter_name.trim()) {
      setQuoteStatus({ type: 'error', text: 'Enter Quote Name and Company Name.' });
      return;
    }
    setIsSavingQuote(true);
    setQuoteStatus(null);
    try {
      const saved = await saveLogisticsQuotation({
        ...activeQuoteConfig,
        created_by: currentUserEmail,
      });
      setSelectedQuoteId(String(saved.id));
      setQuoteDraft((prev) => ({ ...prev, id: saved.id }));
      setQuoteStatus({ type: 'ok', text: 'Saved.' });
      if (onQuotationsChanged) await onQuotationsChanged();
    } catch (err) {
      setQuoteStatus({ type: 'error', text: err.message || 'Save failed.' });
    } finally {
      setIsSavingQuote(false);
    }
  };

  const handleDeleteQuote = async () => {
    if (!activeQuoteConfig.id) return;
    setIsSavingQuote(true);
    setQuoteStatus(null);
    try {
      await deleteLogisticsQuotation(activeQuoteConfig.id);
      setSelectedQuoteId('NEW');
      setQuoteDraft(buildInitialDraft(analytics));
      setQuoteStatus({ type: 'ok', text: 'Deleted.' });
      if (onQuotationsChanged) await onQuotationsChanged();
    } catch (err) {
      setQuoteStatus({ type: 'error', text: err.message || 'Delete failed.' });
    } finally {
      setIsSavingQuote(false);
    }
  };

  const updateRateField = (group, key, value) => {
    const num = value === '' ? '' : Number(value);
    setQuoteDraft((prev) => {
      const base = prev || buildInitialDraft(analytics);
      return {
        ...base,
        rates: {
          ...base.rates,
          [group]: {
            ...(base.rates[group] || {}),
            [key]: num,
          },
        },
      };
    });
  };

  if (loading && invoices.length === 0) {
    return (
      <div className="lg-empty">
        <div className="loading-spinner" />
        <h3>Loading Logistics Data…</h3>
      </div>
    );
  }

  if (notSetup) {
    return (
      <div className="lg-empty">
        <h3>Logistics Tables Not Ready</h3>
        <p>Run <code>supabase/00_all_in_one_setup.sql</code> in your Logistics Supabase SQL Editor first.</p>
      </div>
    );
  }

  if (error && invoices.length === 0) {
    return (
      <div className="lg-empty">
        <h3>Unable to Load Logistics</h3>
        <p>{error}</p>
      </div>
    );
  }

  const k = analytics.kpis;

  return (
    <div className="lg-page">
      {/* Filter Toolbar */}
      <div className="lg-toolbar">
        <div className="lg-toolbar__left">
          <div className="lg-state-group" role="group" aria-label="State filter">
            <button
              type="button"
              className={`lg-state-chip ${isAllStates ? 'active' : ''}`}
              onClick={selectAllStates}
            >
              All (3)
            </button>
            {LOGISTICS_TARGET_STATES.map((st) => {
              const active = selectedStates.includes(st);
              return (
                <button
                  key={st}
                  type="button"
                  className={`lg-state-chip ${active ? 'active' : ''}`}
                  onClick={() => toggleState(st)}
                  aria-pressed={active}
                >
                  <span>{active ? '✓' : '+'}</span>
                  {st}
                </button>
              );
            })}
          </div>

          {transporters.length > 0 && (
            <select
              className="lg-select"
              aria-label="Transport Company"
              value={selectedTransporter}
              onChange={(e) => setSelectedTransporter(e.target.value)}
            >
              <option value="ALL">All Companies</option>
              {transporters.map((t) => (
                <option key={t.code} value={t.code}>
                  {t.name}
                </option>
              ))}
            </select>
          )}
        </div>

        <div className="lg-toolbar__right">
          <span className="lg-meta-pill">
            Trips <strong>{k.totalTrips}</strong>
          </span>
          <span className="lg-meta-pill">
            Outlets <strong>{k.uniqueOutlets}</strong>
          </span>
          <span className="lg-meta-pill lg-meta-pill--warn">
            No 99 Speedmart / Eco Shop
          </span>
          <button type="button" className="lg-btn lg-btn--ghost" onClick={handleExportExcel}>
            Export Excel
          </button>
        </div>
      </div>

      {/* Main Content Area */}
      <div className="lg-body">
        {/* ==================== TAB 1: OVERVIEW ==================== */}
        {subTab === 'overview' && (
          <>
            <div className="lg-kpis">
              <KpiCard
                title="Total Delivery Cost"
                value={formatRM(k.totalAllocatedCost)}
                badge={`${formatNumber(k.totalSelectedCtn)} ctn`}
                subtitle={`${k.totalTrips} trips · ${k.uniqueOutlets} outlets`}
                status="primary"
              />
              <KpiCard
                title="Avg Cost / Carton"
                value={formatRM(k.avgCostPerCtn)}
                badge={
                  k.cheapestTrip && k.costliestTrip
                    ? `RM ${k.cheapestTrip.cost_per_ctn.toFixed(2)}–${k.costliestTrip.cost_per_ctn.toFixed(2)}`
                    : undefined
                }
                subtitle={k.freightPctOfValue != null ? `${k.freightPctOfValue.toFixed(2)}% of goods value` : 'Per carton delivered'}
                status="success"
              />
              <KpiCard
                title="1 Lorry = Avg Cartons"
                value={`${formatNumber(k.avgCtnPerLorry, 0)} ctn`}
                badge={`${formatRM(k.avgCostPerLorry, 0)} / lorry`}
                subtitle={`${k.minCtnPerLorry}–${k.maxCtnPerLorry} ctn · avg ${k.avgDropsPerLorry.toFixed(1)} outlets`}
                status="primary"
              />
              <KpiCard
                title="1 Pallet = Avg Cartons"
                value={k.avgCtnPerPallet > 0 ? `${formatNumber(k.avgCtnPerPallet, 0)} ctn` : '-'}
                badge={k.avgPalletsPerLorry > 0 ? `${k.avgPalletsPerLorry.toFixed(1)} plt / lorry` : undefined}
                subtitle={
                  `${k.avgCostPerPallet > 0 ? `Avg ${formatRM(k.avgCostPerPallet, 0)} / plt` : ''}${
                    k.avgTransitDays != null ? ` · ${k.avgTransitDays.toFixed(1)}d delivery` : ''
                  }`
                }
                status="purple"
              />
              <KpiCard
                title="Highest Cost Outlet"
                value={k.highestOutlet ? k.highestOutlet.outlet : '-'}
                badge={k.highestOutlet ? formatRM(k.highestOutlet.cost) : undefined}
                subtitle={
                  k.highestOutlet
                    ? `${formatNumber(k.highestOutlet.ctn)} ctn · ${formatRM(k.highestOutlet.avgCostPerCtn)}/ctn · ${k.highestOutlet.state}`
                    : ''
                }
                status="danger"
              />
              <KpiCard
                title="Returns (Separate)"
                value={formatRM(analytics.returns.totalCost)}
                badge={`${formatNumber(analytics.returns.totalCtn)} ctn`}
                subtitle={`${formatRM(analytics.returns.costPerCtn)} / ctn · ${analytics.returns.count} inv`}
                status="warning"
              />
            </div>

            {/* State Breakdown Table */}
            <div className="lg-panel lg-panel--shrink">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">Cost by State</h2>
                  <span className="tv-panel-subtitle">Johor, Negeri Sembilan &amp; Melaka</span>
                </div>
              </div>
              <div className="lg-table-scroll">
                <table className="master-data-table">
                  <thead>
                    <tr>
                      <th className="text-left">State</th>
                      <th className="text-right">Cost (RM)</th>
                      <th className="text-right">Share %</th>
                      <th className="text-right">Cartons</th>
                      <th className="text-right">Avg / Carton</th>
                      <th className="text-right">Trips</th>
                      <th className="text-right">Outlets</th>
                      <th className="text-right">Goods Value</th>
                      <th className="text-right">Cost % of Value</th>
                    </tr>
                  </thead>
                  <tbody>
                    {analytics.byState.map((s) => (
                      <tr key={s.state}>
                        <td><span className={stateBadgeClass(s.state)}>{s.state}</span></td>
                        <td className="text-right font-mono font-bold">{formatRM(s.cost)}</td>
                        <td className="text-right font-mono">{s.costSharePct.toFixed(1)}%</td>
                        <td className="text-right font-mono">{formatNumber(s.ctn)}</td>
                        <td className="text-right font-mono font-bold">{formatRM(s.avgCostPerCtn)}</td>
                        <td className="text-right font-mono">{s.trips}</td>
                        <td className="text-right font-mono">{s.uniqueOutlets}</td>
                        <td className="text-right font-mono">{s.goodsValue > 0 ? formatRM(s.goodsValue) : '-'}</td>
                        <td className="text-right font-mono">{s.freightPctOfValue != null ? `${s.freightPctOfValue.toFixed(2)}%` : '-'}</td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td>TOTAL</td>
                      <td className="text-right font-mono">{formatRM(k.totalAllocatedCost)}</td>
                      <td className="text-right font-mono">100.0%</td>
                      <td className="text-right font-mono">{formatNumber(k.totalSelectedCtn)}</td>
                      <td className="text-right font-mono">{formatRM(k.avgCostPerCtn)}</td>
                      <td className="text-right font-mono">{k.totalTrips}</td>
                      <td className="text-right font-mono">{k.uniqueOutlets}</td>
                      <td className="text-right font-mono">{k.totalGoodsValue > 0 ? formatRM(k.totalGoodsValue) : '-'}</td>
                      <td className="text-right font-mono">{k.freightPctOfValue != null ? `${k.freightPctOfValue.toFixed(2)}%` : '-'}</td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>

            {/* 2 Balanced Charts using standard .tv-chart-box & .tv-chart-container */}
            <div className="lg-grid-2 lg-grid-2--fill">
              <div className="tv-chart-box lg-chart-card">
                <div className="tv-panel-header">
                  <h2 className="tv-panel-title">Daily Cost &amp; Cartons</h2>
                  <span className="tv-panel-subtitle">Spend vs cartons per day</span>
                </div>
                <div className="tv-chart-container">
                  <Bar
                    data={dailyChartData}
                    options={{
                      responsive: true,
                      maintainAspectRatio: false,
                      resizeDelay: 80,
                      interaction: { mode: 'index', intersect: false },
                      plugins: {
                        legend: baseLegend,
                        tooltip: {
                          ...baseTooltip,
                          callbacks: {
                            label: (ctx) =>
                              ctx.datasetIndex === 0
                                ? `Cost: ${formatRM(ctx.parsed.y)}`
                                : `Cartons: ${formatNumber(ctx.parsed.y)} ctn`,
                          },
                        },
                      },
                      scales: {
                        x: {
                          ticks: { color: '#334155', autoSkip: true, maxRotation: isMobile ? 45 : 0, font: { size: chartFonts.tick, weight: '600' } },
                          grid: { display: false },
                        },
                        y: {
                          position: 'left',
                          beginAtZero: true,
                          ticks: { color: '#334155', font: { size: chartFonts.tick, weight: '600' }, callback: (val) => formatCompactCurrency(val) },
                          grid: { color: 'rgba(7, 43, 97, 0.1)' },
                        },
                        y1: {
                          position: 'right',
                          beginAtZero: true,
                          grid: { drawOnChartArea: false },
                          ticks: { color: '#8b6500', font: { size: chartFonts.tick, weight: '600' } },
                        },
                      },
                    }}
                  />
                </div>
              </div>

              <div className="tv-chart-box lg-chart-card">
                <div className="tv-panel-header">
                  <h2 className="tv-panel-title">Cartons / Lorry vs Cost / Carton</h2>
                  <span className="tv-panel-subtitle">More cartons = lower cost per carton</span>
                </div>
                <div className="tv-chart-container">
                  <Bar
                    data={lorryUtilChartData}
                    options={{
                      responsive: true,
                      maintainAspectRatio: false,
                      resizeDelay: 80,
                      interaction: { mode: 'index', intersect: false },
                      plugins: {
                        legend: baseLegend,
                        tooltip: {
                          ...baseTooltip,
                          callbacks: {
                            label: (ctx) =>
                              ctx.datasetIndex === 0
                                ? `Cartons / Lorry: ${formatNumber(ctx.parsed.y)} ctn`
                                : `Cost / Carton: ${formatRM(ctx.parsed.y)}`,
                          },
                        },
                      },
                      scales: {
                        x: {
                          ticks: { color: '#334155', autoSkip: true, maxRotation: isMobile ? 45 : 0, font: { size: chartFonts.tick, weight: '600' } },
                          grid: { display: false },
                        },
                        y: {
                          position: 'left',
                          beginAtZero: true,
                          ticks: { color: '#334155', font: { size: chartFonts.tick, weight: '600' } },
                          grid: { color: 'rgba(7, 43, 97, 0.1)' },
                        },
                        y1: {
                          position: 'right',
                          beginAtZero: true,
                          grid: { drawOnChartArea: false },
                          ticks: { color: '#b8463a', font: { size: chartFonts.tick, weight: '600' }, callback: (val) => `RM ${val}` },
                        },
                      },
                    }}
                  />
                </div>
              </div>
            </div>
          </>
        )}

        {/* ==================== TAB 2: OUTLETS ==================== */}
        {subTab === 'outlets' && (
          <>
            <div className="tv-chart-box lg-chart-card lg-chart-card--outlets">
              <div className="tv-panel-header">
                <h2 className="tv-panel-title">
                  Top 10 Highest Cost {outletGroupBy === 'chain' ? 'Chains' : outletGroupBy === 'area' ? 'Areas' : 'Outlets'}
                </h2>
                <div className="lg-seg">
                  <button type="button" className={outletGroupBy === 'outlet' ? 'active' : ''} onClick={() => setOutletGroupBy('outlet')}>Outlets</button>
                  <button type="button" className={outletGroupBy === 'chain' ? 'active' : ''} onClick={() => setOutletGroupBy('chain')}>Chains</button>
                  <button type="button" className={outletGroupBy === 'area' ? 'active' : ''} onClick={() => setOutletGroupBy('area')}>Areas</button>
                </div>
              </div>
              <div className="tv-chart-container">
                <Bar
                  data={topOutletsChartData}
                  options={{
                    indexAxis: 'y',
                    responsive: true,
                    maintainAspectRatio: false,
                    resizeDelay: 80,
                    plugins: {
                      legend: { display: false },
                      tooltip: { ...baseTooltip, callbacks: { label: (ctx) => `Cost: ${formatRM(ctx.parsed.x)}` } },
                    },
                    scales: {
                      x: {
                        beginAtZero: true,
                        ticks: { color: '#334155', font: { size: chartFonts.tick, weight: '600' }, callback: (val) => formatCompactCurrency(val) },
                        grid: { color: 'rgba(7, 43, 97, 0.1)' },
                      },
                      y: {
                        ticks: { color: '#334155', font: { size: chartFonts.tick, weight: '700' } },
                        grid: { display: false },
                      },
                    },
                  }}
                />
              </div>
            </div>

            <div className="lg-panel lg-panel--fill">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">
                    {outletGroupBy === 'chain' ? 'By Customer Chain' : outletGroupBy === 'area' ? 'By Area' : 'By Outlet'} ({outletRows.length})
                  </h2>
                </div>
                <div className="lg-panel__controls">
                  <input
                    type="text"
                    className="lg-search"
                    placeholder="Search outlet, chain, area…"
                    value={outletSearch}
                    onChange={(e) => setOutletSearch(e.target.value)}
                  />
                  <select className="lg-select" value={outletSort} onChange={(e) => setOutletSort(e.target.value)}>
                    <option value="cost">Highest Cost</option>
                    <option value="ctn">Most Cartons</option>
                    <option value="costPerCtn">Highest Cost / Carton</option>
                    <option value="deliveries">Most Trips</option>
                    <option value="freightPct">Highest Cost % of Value</option>
                  </select>
                </div>
              </div>
              <div className="lg-table-scroll">
                <table className="master-data-table">
                  <thead>
                    <tr>
                      <th className="text-right">#</th>
                      {outletGroupBy === 'outlet' && (
                        <>
                          <th className="text-left">Outlet</th>
                          <th className="text-left">Chain</th>
                          <th className="text-left">Area</th>
                          <th className="text-left">State</th>
                        </>
                      )}
                      {outletGroupBy === 'chain' && (
                        <>
                          <th className="text-left">Customer Chain</th>
                          <th className="text-left">States</th>
                          <th className="text-right">Outlets</th>
                        </>
                      )}
                      {outletGroupBy === 'area' && (
                        <>
                          <th className="text-left">Area</th>
                          <th className="text-left">State</th>
                          <th className="text-right">Outlets</th>
                        </>
                      )}
                      <th className="text-right">Cost (RM)</th>
                      {outletGroupBy !== 'area' && <th className="text-right">Share %</th>}
                      <th className="text-right">Cartons</th>
                      <th className="text-right">Avg / Carton</th>
                      <th className="text-right">Trips</th>
                      {outletGroupBy === 'outlet' && <th className="text-right">Avg Ctn / Trip</th>}
                      {outletGroupBy !== 'area' && (
                        <>
                          <th className="text-right">Goods Value</th>
                          <th className="text-right">Cost % of Value</th>
                        </>
                      )}
                    </tr>
                  </thead>
                  <tbody>
                    {outletRows.map((row, idx) => (
                      <tr key={row.key || row.chain || `${row.area}-${row.state}`}>
                        <td className="text-right font-mono">{idx + 1}</td>
                        {outletGroupBy === 'outlet' && (
                          <>
                            <td className="store-name-cell">
                              {row.outlet}
                              {row.urgentLines > 0 && <span className="lg-badge lg-badge--urgent" style={{ marginLeft: 6 }}>Urgent</span>}
                            </td>
                            <td>{row.chain}</td>
                            <td>{row.area}</td>
                            <td><span className={stateBadgeClass(row.state)}>{row.state}</span></td>
                          </>
                        )}
                        {outletGroupBy === 'chain' && (
                          <>
                            <td className="store-name-cell">{row.chain}</td>
                            <td>
                              {row.states.map((st) => (
                                <span key={st} className={stateBadgeClass(st)} style={{ marginRight: 4 }}>{st}</span>
                              ))}
                            </td>
                            <td className="text-right font-mono">{row.uniqueOutlets}</td>
                          </>
                        )}
                        {outletGroupBy === 'area' && (
                          <>
                            <td className="store-name-cell">{row.area}</td>
                            <td><span className={stateBadgeClass(row.state)}>{row.state}</span></td>
                            <td className="text-right font-mono">{row.uniqueOutlets}</td>
                          </>
                        )}
                        <td className="text-right font-mono font-bold">{formatRM(row.cost)}</td>
                        {outletGroupBy !== 'area' && <td className="text-right font-mono">{row.costSharePct.toFixed(1)}%</td>}
                        <td className="text-right font-mono">{formatNumber(row.ctn)}</td>
                        <td className="text-right font-mono font-bold">{formatRM(row.avgCostPerCtn)}</td>
                        <td className="text-right font-mono">{row.deliveries ?? row.trips}</td>
                        {outletGroupBy === 'outlet' && <td className="text-right font-mono">{row.avgCtnPerDelivery.toFixed(1)}</td>}
                        {outletGroupBy !== 'area' && (
                          <>
                            <td className="text-right font-mono">{row.goodsValue > 0 ? formatRM(row.goodsValue) : '-'}</td>
                            <td className="text-right font-mono">{row.freightPctOfValue != null ? `${row.freightPctOfValue.toFixed(2)}%` : '-'}</td>
                          </>
                        )}
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td colSpan={outletGroupBy === 'outlet' ? 5 : 3}>TOTAL ({outletRows.length})</td>
                      {outletGroupBy !== 'outlet' && <td className="text-right font-mono">{outletTotals.uniqueOutlets}</td>}
                      <td className="text-right font-mono">{formatRM(outletTotals.cost)}</td>
                      {outletGroupBy !== 'area' && <td className="text-right font-mono">{outletTotals.sharePct.toFixed(1)}%</td>}
                      <td className="text-right font-mono">{formatNumber(outletTotals.ctn)}</td>
                      <td className="text-right font-mono">{formatRM(outletTotals.avgCostPerCtn)}</td>
                      <td className="text-right font-mono">{outletTotals.trips}</td>
                      {outletGroupBy === 'outlet' && <td className="text-right font-mono">{outletTotals.avgCtnPerDrop.toFixed(1)}</td>}
                      {outletGroupBy !== 'area' && (
                        <>
                          <td className="text-right font-mono">{outletTotals.goodsValue > 0 ? formatRM(outletTotals.goodsValue) : '-'}</td>
                          <td className="text-right font-mono">
                            {k.freightPctOfValue != null ? `${k.freightPctOfValue.toFixed(2)}%` : '-'}
                          </td>
                        </>
                      )}
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          </>
        )}

        {/* ==================== TAB 3: ROUTES & LORRY ==================== */}
        {subTab === 'routes' && (
          <>
            <div className="lg-panel lg-routes-top">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">Breakdown by Route</h2>
                  <span className="tv-panel-subtitle">1 lorry capacity, cost per carton &amp; stops</span>
                </div>
              </div>
              <div className="lg-table-scroll">
                <table className="master-data-table">
                  <thead>
                    <tr>
                      <th className="text-left">Route</th>
                      <th className="text-left">Type</th>
                      <th className="text-right">Trips</th>
                      <th className="text-right">Lorry Rate</th>
                      <th className="text-right">1 Lorry Avg Ctn</th>
                      <th className="text-right">Cost (RM)</th>
                      <th className="text-right">Cartons</th>
                      <th className="text-right">Avg / Carton</th>
                      <th className="text-right">Avg Outlets</th>
                      <th className="text-right">Avg Pallets</th>
                    </tr>
                  </thead>
                  <tbody>
                    {analytics.byRoute.map((r) => (
                      <tr key={r.route}>
                        <td className="store-name-cell">{r.route}</td>
                        <td>
                          <span className={`lg-badge ${r.isPureSouthern ? 'lg-badge--ok' : 'lg-badge--warn'}`}>
                            {r.isPureSouthern ? 'Direct' : 'Shared'}
                          </span>
                        </td>
                        <td className="text-right font-mono">{r.trips}</td>
                        <td className="text-right font-mono">{r.tripRates.map((x) => `RM ${formatNumber(x)}`).join(' / ')}</td>
                        <td className="text-right font-mono font-bold">{r.avgCtnPerLorry.toFixed(0)}</td>
                        <td className="text-right font-mono font-bold">{formatRM(r.selectedCost)}</td>
                        <td className="text-right font-mono">{formatNumber(r.selectedCtn)}</td>
                        <td className="text-right font-mono font-bold">{formatRM(r.avgCostPerCtn)}</td>
                        <td className="text-right font-mono">{r.avgDropsPerLorry.toFixed(1)}</td>
                        <td className="text-right font-mono">{r.avgPalletsPerLorry != null ? r.avgPalletsPerLorry.toFixed(1) : '-'}</td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td colSpan={2}>TOTAL / AVG</td>
                      <td className="text-right font-mono">{routeTotals.trips}</td>
                      <td className="text-right font-mono">-</td>
                      <td className="text-right font-mono">{routeTotals.avgCtnPerLorry.toFixed(0)}</td>
                      <td className="text-right font-mono">{formatRM(routeTotals.selectedCost)}</td>
                      <td className="text-right font-mono">{formatNumber(routeTotals.selectedCtn)}</td>
                      <td className="text-right font-mono">{formatRM(routeTotals.avgCostPerCtn)}</td>
                      <td className="text-right font-mono">{k.avgDropsPerLorry.toFixed(1)}</td>
                      <td className="text-right font-mono">{k.avgPalletsPerLorry > 0 ? k.avgPalletsPerLorry.toFixed(1) : '-'}</td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>

            <div className="lg-grid-2 lg-routes-bottom">
              <div className="lg-panel lg-panel--fill">
                <div className="lg-panel__head">
                  <div className="lg-panel__title-wrap">
                    <h2 className="tv-panel-title">By Lorry Price</h2>
                    <span className="tv-panel-subtitle">1 lorry load by rate</span>
                  </div>
                </div>
                <div className="lg-table-scroll">
                  <table className="master-data-table">
                    <thead>
                      <tr>
                        <th className="text-right">Price / Lorry</th>
                        <th className="text-right">Trips</th>
                        <th className="text-right">Total Bill</th>
                        <th className="text-right">1 Lorry Avg Ctn</th>
                        <th className="text-right">Avg / Carton</th>
                        <th className="text-right">Avg Outlets</th>
                      </tr>
                    </thead>
                    <tbody>
                      {analytics.byRateTier.map((t) => (
                        <tr key={t.rate}>
                          <td className="text-right font-mono store-name-cell">{formatRM(t.rate, 0)}</td>
                          <td className="text-right font-mono">{t.trips}</td>
                          <td className="text-right font-mono font-bold">{formatRM(t.fullCost)}</td>
                          <td className="text-right font-mono">{t.avgCtnPerLorry.toFixed(0)}</td>
                          <td className="text-right font-mono font-bold">{formatRM(t.avgCostPerCtn)}</td>
                          <td className="text-right font-mono">{t.avgDropsPerLorry.toFixed(1)}</td>
                        </tr>
                      ))}
                    </tbody>
                    <tfoot>
                      <tr>
                        <td>TOTAL / AVG</td>
                        <td className="text-right font-mono">{rateTierTotals.trips}</td>
                        <td className="text-right font-mono">{formatRM(rateTierTotals.fullCost)}</td>
                        <td className="text-right font-mono">{rateTierTotals.avgCtnPerLorry.toFixed(0)}</td>
                        <td className="text-right font-mono">{formatRM(rateTierTotals.avgCostPerCtn)}</td>
                        <td className="text-right font-mono">{k.avgDropsPerLorry.toFixed(1)}</td>
                      </tr>
                    </tfoot>
                  </table>
                </div>
              </div>

              <div className="lg-panel lg-panel--fill">
                <div className="lg-panel__head">
                  <div className="lg-panel__title-wrap">
                    <h2 className="tv-panel-title">By Lorry Plate ({analytics.byVehicle.length})</h2>
                    <span className="tv-panel-subtitle">Trips &amp; avg load per lorry</span>
                  </div>
                </div>
                <div className="lg-table-scroll">
                  <table className="master-data-table">
                    <thead>
                      <tr>
                        <th className="text-left">Lorry Plate</th>
                        <th className="text-left">Driver</th>
                        <th className="text-right">Trips</th>
                        <th className="text-right">Avg Ctn</th>
                        <th className="text-right">Avg Plt</th>
                        <th className="text-right">Avg / Carton</th>
                      </tr>
                    </thead>
                    <tbody>
                      {analytics.byVehicle.map((v) => (
                        <tr key={v.vehicleNo}>
                          <td className="font-mono store-name-cell">{v.vehicleNo}</td>
                          <td>{v.drivers.join(', ') || '-'}</td>
                          <td className="text-right font-mono">{v.trips}</td>
                          <td className="text-right font-mono">{v.avgCtnPerTrip.toFixed(0)}</td>
                          <td className="text-right font-mono">{v.avgPalletsPerTrip != null ? v.avgPalletsPerTrip.toFixed(1) : '-'}</td>
                          <td className="text-right font-mono font-bold">{formatRM(v.avgCostPerCtn)}</td>
                        </tr>
                      ))}
                    </tbody>
                    <tfoot>
                      <tr>
                        <td colSpan={2}>TOTAL / AVG</td>
                        <td className="text-right font-mono">{vehicleTotals.trips}</td>
                        <td className="text-right font-mono">{vehicleTotals.avgCtnPerTrip.toFixed(0)}</td>
                        <td className="text-right font-mono">{k.avgPalletsPerLorry > 0 ? k.avgPalletsPerLorry.toFixed(1) : '-'}</td>
                        <td className="text-right font-mono">{formatRM(vehicleTotals.avgCostPerCtn)}</td>
                      </tr>
                    </tfoot>
                  </table>
                </div>
              </div>
            </div>
          </>
        )}

        {/* ==================== TAB 4: COMPARE QUOTATION ==================== */}
        {subTab === 'compare' && (
          <div className="lg-quote-grid">
            <div className="lg-panel lg-panel--fill">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">New Quotation</h2>
                </div>
                <select
                  className="lg-select"
                  value={selectedQuoteId}
                  onChange={(e) => handleSelectSavedQuote(e.target.value)}
                >
                  <option value="NEW">+ New Quote</option>
                  {quotations.map((q) => (
                    <option key={q.id} value={q.id}>
                      {q.quote_name} ({q.transporter_name})
                    </option>
                  ))}
                </select>
              </div>
              <div className="lg-quote-form">
                <div className="lg-field">
                  <label>Quote Name</label>
                  <input
                    className="lg-input"
                    placeholder="e.g. Company B Quote"
                    value={activeQuoteConfig.quote_name}
                    onChange={(e) => setQuoteDraft({ ...activeQuoteConfig, quote_name: e.target.value })}
                  />
                </div>
                <div className="lg-field">
                  <label>Transport Company</label>
                  <input
                    className="lg-input"
                    placeholder="Company name"
                    value={activeQuoteConfig.transporter_name}
                    onChange={(e) => setQuoteDraft({ ...activeQuoteConfig, transporter_name: e.target.value })}
                  />
                </div>
                <div className="lg-field">
                  <label>Charge Method</label>
                  <select
                    className="lg-input"
                    value={activeQuoteConfig.pricing_model}
                    onChange={(e) => setQuoteDraft({ ...activeQuoteConfig, pricing_model: e.target.value })}
                  >
                    <option value="per_ctn">Per Carton (by State)</option>
                    <option value="per_trip">Per Lorry Trip (by Route)</option>
                    <option value="per_pallet">Per Pallet (by State)</option>
                  </select>
                </div>

                {activeQuoteConfig.pricing_model === 'per_ctn' &&
                  analytics.byState.map((s) => (
                    <div key={s.state} className="lg-rate-row">
                      <div className="lg-rate-row__label">
                        {s.state} (RM / carton)
                        <span className="lg-rate-row__hint">Current: RM {s.avgCostPerCtn.toFixed(2)} / ctn</span>
                      </div>
                      <input
                        type="number"
                        step="0.05"
                        className="lg-input lg-input--num"
                        value={activeQuoteConfig.rates.stateCtnRates?.[s.state] ?? ''}
                        onChange={(e) => updateRateField('stateCtnRates', s.state, e.target.value)}
                      />
                    </div>
                  ))}

                {activeQuoteConfig.pricing_model === 'per_trip' &&
                  analytics.byRoute.map((r) => (
                    <div key={r.route} className="lg-rate-row">
                      <div className="lg-rate-row__label">
                        {r.route}
                        <span className="lg-rate-row__hint">Current: RM {r.avgCostPerLorry.toFixed(0)} / lorry</span>
                      </div>
                      <input
                        type="number"
                        step="50"
                        className="lg-input lg-input--num"
                        value={activeQuoteConfig.rates.routeTripRates?.[r.route] ?? ''}
                        onChange={(e) => updateRateField('routeTripRates', r.route, e.target.value)}
                      />
                    </div>
                  ))}

                {activeQuoteConfig.pricing_model === 'per_pallet' &&
                  analytics.byState.map((s) => (
                    <div key={s.state} className="lg-rate-row">
                      <div className="lg-rate-row__label">
                        {s.state} (RM / pallet)
                        <span className="lg-rate-row__hint">1 pallet ≈ {k.avgCtnPerPallet.toFixed(0)} ctn</span>
                      </div>
                      <input
                        type="number"
                        step="10"
                        className="lg-input lg-input--num"
                        value={activeQuoteConfig.rates.statePalletRates?.[s.state] ?? ''}
                        onChange={(e) => updateRateField('statePalletRates', s.state, e.target.value)}
                      />
                    </div>
                  ))}

                <div className="lg-rate-row">
                  <div className="lg-rate-row__label">Extra Outlet Fee (RM)</div>
                  <input
                    type="number"
                    step="10"
                    className="lg-input lg-input--num"
                    value={activeQuoteConfig.rates.extraDropFee ?? 0}
                    onChange={(e) =>
                      setQuoteDraft({
                        ...activeQuoteConfig,
                        rates: { ...activeQuoteConfig.rates, extraDropFee: Number(e.target.value) || 0 },
                      })
                    }
                  />
                </div>
                <div className="lg-rate-row">
                  <div className="lg-rate-row__label">Free Outlets / Lorry</div>
                  <input
                    type="number"
                    step="1"
                    className="lg-input lg-input--num"
                    value={activeQuoteConfig.rates.freeDrops ?? 0}
                    onChange={(e) =>
                      setQuoteDraft({
                        ...activeQuoteConfig,
                        rates: { ...activeQuoteConfig.rates, freeDrops: Number(e.target.value) || 0 },
                      })
                    }
                  />
                </div>

                {analytics.returns.count > 0 && (
                  <>
                    <label className="lg-check-row">
                      <input
                        type="checkbox"
                        checked={Boolean(activeQuoteConfig.rates.includeReturns)}
                        onChange={(e) =>
                          setQuoteDraft({
                            ...activeQuoteConfig,
                            rates: { ...activeQuoteConfig.rates, includeReturns: e.target.checked },
                          })
                        }
                      />
                      Include Returns ({formatNumber(analytics.returns.totalCtn)} ctn)
                    </label>
                    {activeQuoteConfig.rates.includeReturns && (
                      <div className="lg-rate-row">
                        <div className="lg-rate-row__label">
                          Return Rate (RM / ctn)
                          <span className="lg-rate-row__hint">Current: RM {analytics.returns.costPerCtn.toFixed(2)}</span>
                        </div>
                        <input
                          type="number"
                          step="0.10"
                          className="lg-input lg-input--num"
                          value={activeQuoteConfig.rates.returnRatePerCtn ?? 3}
                          onChange={(e) =>
                            setQuoteDraft({
                              ...activeQuoteConfig,
                              rates: { ...activeQuoteConfig.rates, returnRatePerCtn: Number(e.target.value) || 0 },
                            })
                          }
                        />
                      </div>
                    )}
                  </>
                )}

                {quoteStatus && (
                  <span className={`lg-badge ${quoteStatus.type === 'ok' ? 'lg-badge--ok' : 'lg-badge--urgent'}`}>
                    {quoteStatus.text}
                  </span>
                )}

                <div className="lg-quote-actions">
                  <button type="button" className="lg-btn" onClick={handleSaveQuote} disabled={isSavingQuote}>
                    {isSavingQuote ? 'Saving…' : activeQuoteConfig.id ? 'Update Quote' : 'Save Quote'}
                  </button>
                  {activeQuoteConfig.id && (
                    <button type="button" className="lg-btn lg-btn--danger" onClick={handleDeleteQuote} disabled={isSavingQuote}>
                      Delete
                    </button>
                  )}
                </div>
              </div>
            </div>

            <div className="lg-quote-right">
              {comparison && (
                <>
                  <div className="lg-kpis lg-kpis--4">
                    <KpiCard
                      title="Current (PNS Maju)"
                      value={formatRM(comparison.totalActual)}
                      subtitle={`${formatRM(k.avgCostPerCtn)} / ctn`}
                      status="primary"
                    />
                    <KpiCard
                      title="New Quote Total"
                      value={formatRM(comparison.totalQuoted)}
                      subtitle={`${formatRM(k.totalSelectedCtn > 0 ? comparison.totalQuoted / k.totalSelectedCtn : 0)} / ctn`}
                      status="neutral"
                    />
                    <KpiCard
                      title={comparison.savings >= 0 ? 'You Save' : 'Extra Cost'}
                      value={formatRM(Math.abs(comparison.savings))}
                      badge={comparison.savings >= 0 ? 'Cheaper' : 'Costlier'}
                      status={comparison.savings >= 0 ? 'success' : 'danger'}
                    />
                    <KpiCard
                      title="Difference"
                      value={`${comparison.netDiff > 0 ? '+' : ''}${comparison.netDiffPct.toFixed(1)}%`}
                      subtitle={comparison.netDiff <= 0 ? 'Lower than current' : 'Higher than current'}
                      status={comparison.netDiff <= 0 ? 'success' : 'danger'}
                    />
                  </div>

                  <div className="tv-chart-box lg-chart-card lg-panel--fill">
                    <div className="tv-panel-header">
                      <h2 className="tv-panel-title">Current vs New Quote</h2>
                      <span className="tv-panel-subtitle">
                        {selectedMonth === 'ALL'
                          ? 'Same cartons compared side-by-side'
                          : `${formatLogisticsMonth(selectedMonth)} cartons compared side-by-side`}
                      </span>
                    </div>
                    <div className="tv-chart-container">
                      <Bar
                        data={compareChartData}
                        options={{
                          responsive: true,
                          maintainAspectRatio: false,
                          resizeDelay: 80,
                          plugins: {
                            legend: baseLegend,
                            tooltip: {
                              ...baseTooltip,
                              callbacks: { label: (ctx) => `${ctx.dataset.label}: ${formatRM(ctx.parsed.y)}` },
                            },
                          },
                          scales: {
                            x: {
                              ticks: { color: '#334155', autoSkip: true, maxRotation: isMobile ? 35 : 0, font: { size: chartFonts.tick, weight: '600' } },
                              grid: { display: false },
                            },
                            y: {
                              beginAtZero: true,
                              ticks: { color: '#334155', font: { size: chartFonts.tick, weight: '600' }, callback: (val) => formatCompactCurrency(val) },
                              grid: { color: 'rgba(7, 43, 97, 0.1)' },
                            },
                          },
                        }}
                      />
                    </div>
                  </div>

                  <div className="lg-panel lg-panel--shrink">
                    <div className="lg-panel__head">
                      <div className="lg-panel__title-wrap">
                        <h2 className="tv-panel-title">Price Comparison Table</h2>
                      </div>
                    </div>
                    <div className="lg-table-scroll">
                      <table className="master-data-table">
                        <thead>
                          <tr>
                            <th className="text-left">State / Route</th>
                            <th className="text-left">Volume</th>
                            <th className="text-right">Current</th>
                            <th className="text-right">New Quote</th>
                            <th className="text-right">Current / Ctn</th>
                            <th className="text-right">New / Ctn</th>
                            <th className="text-right">Difference</th>
                            <th className="text-left">Result</th>
                          </tr>
                        </thead>
                        <tbody>
                          {comparison.breakdownRows.map((row) => (
                            <tr key={row.label}>
                              <td className="store-name-cell">{row.label}</td>
                              <td>{row.volumeLabel}</td>
                              <td className="text-right font-mono">{formatRM(row.actualCost)}</td>
                              <td className="text-right font-mono font-bold">{formatRM(row.quotedCost)}</td>
                              <td className="text-right font-mono">{formatRM(row.actualUnit)}</td>
                              <td className="text-right font-mono">{formatRM(row.quotedUnit)}</td>
                              <td className={`text-right font-mono font-bold ${row.diff <= 0 ? 'lg-var-neg' : 'lg-var-pos'}`}>
                                {row.diff > 0 ? '+' : ''}{formatRM(row.diff)} ({row.diff > 0 ? '+' : ''}{row.diffPct.toFixed(1)}%)
                              </td>
                              <td>
                                <span className={`lg-badge ${row.diff < -0.5 ? 'lg-badge--ok' : row.diff > 0.5 ? 'lg-badge--urgent' : 'lg-badge--other'}`}>
                                  {row.diff < -0.5 ? 'Cheaper' : row.diff > 0.5 ? 'Costlier' : 'Same'}
                                </span>
                              </td>
                            </tr>
                          ))}
                        </tbody>
                        <tfoot>
                          <tr>
                            <td colSpan={2}>TOTAL</td>
                            <td className="text-right font-mono">{formatRM(comparison.totalActual)}</td>
                            <td className="text-right font-mono">{formatRM(comparison.totalQuoted)}</td>
                            <td className="text-right font-mono">{formatRM(k.avgCostPerCtn)}</td>
                            <td className="text-right font-mono">
                              {formatRM(k.totalSelectedCtn > 0 ? comparison.totalQuoted / k.totalSelectedCtn : 0)}
                            </td>
                            <td className={`text-right font-mono ${comparison.netDiff <= 0 ? 'lg-var-neg' : 'lg-var-pos'}`}>
                              {comparison.netDiff > 0 ? '+' : ''}{formatRM(comparison.netDiff)} ({comparison.netDiff > 0 ? '+' : ''}{comparison.netDiffPct.toFixed(1)}%)
                            </td>
                            <td>
                              <span className={`lg-badge ${comparison.netDiff < -0.5 ? 'lg-badge--ok' : comparison.netDiff > 0.5 ? 'lg-badge--urgent' : 'lg-badge--other'}`}>
                                {comparison.netDiff < -0.5 ? 'Save' : comparison.netDiff > 0.5 ? 'Higher' : 'Same'}
                              </span>
                            </td>
                          </tr>
                        </tfoot>
                      </table>
                    </div>
                  </div>
                </>
              )}
            </div>
          </div>
        )}

        {/* ==================== TAB 5: INVOICES ==================== */}
        {subTab === 'invoices' && (
          <div className="lg-panel lg-panel--fill">
            <div className="lg-panel__head">
              <div className="lg-panel__title-wrap">
                <h2 className="tv-panel-title">Invoices ({invoiceTableRows.length})</h2>
                <span className="tv-panel-subtitle">Click any row to view outlets</span>
              </div>
              <div className="lg-panel__controls">
                <input
                  type="text"
                  className="lg-search"
                  placeholder="Search inv #, route, outlet, plate…"
                  value={invoiceSearch}
                  onChange={(e) => setInvoiceSearch(e.target.value)}
                />
                <div className="lg-seg">
                  <button type="button" className={invoiceFilter === 'all' ? 'active' : ''} onClick={() => setInvoiceFilter('all')}>All ({analytics.matchedInvoices.length})</button>
                  <button type="button" className={invoiceFilter === 'pure' ? 'active' : ''} onClick={() => setInvoiceFilter('pure')}>Direct ({k.pureTripsCount})</button>
                  <button type="button" className={invoiceFilter === 'shared' ? 'active' : ''} onClick={() => setInvoiceFilter('shared')}>Shared ({k.sharedTripsCount})</button>
                  <button type="button" className={invoiceFilter === 'returns' ? 'active' : ''} onClick={() => setInvoiceFilter('returns')}>Returns ({analytics.returns.count})</button>
                  <button type="button" className={invoiceFilter === 'excluded' ? 'active' : ''} onClick={() => setInvoiceFilter('excluded')}>Excluded ({analytics.excluded.invoiceCount})</button>
                  <button type="button" className={invoiceFilter === 'audit' ? 'active' : ''} onClick={() => setInvoiceFilter('audit')}>Notes</button>
                </div>
              </div>
            </div>
            <div className="lg-table-scroll">
              <table className="master-data-table">
                <thead>
                  <tr>
                    <th className="text-left">Inv #</th>
                    <th className="text-left">Date</th>
                    <th className="text-left">Route</th>
                    <th className="text-left">States</th>
                    <th className="text-right">Full Bill</th>
                    <th className="text-right">Full Ctn</th>
                    <th className="text-right">Avg / Ctn</th>
                    <th className="text-right">Selected Cost</th>
                    <th className="text-right">Selected Ctn</th>
                    <th className="text-right">Outlets</th>
                    <th className="text-left">Lorry Plate</th>
                    <th className="text-left">Docs</th>
                  </tr>
                </thead>
                <tbody>
                  {invoiceTableRows.map((inv) => {
                    const isOpen = expandedInvoiceId === inv.id;
                    const lineItems = inv.all_items || inv.selected_items || [];
                    return (
                      <React.Fragment key={inv.id}>
                        <tr
                          className="lg-inv-row"
                          onClick={() => setExpandedInvoiceId(isOpen ? null : inv.id)}
                        >
                          <td className="font-mono store-name-cell">
                            {isOpen ? '▾' : '▸'} {inv.invoice_no}
                          </td>
                          <td>{inv.invoice_date}</td>
                          <td>{inv.route_details}</td>
                          <td>
                            {(inv.matched_states || inv.states_covered || []).map((st) => (
                              <span key={st} className={stateBadgeClass(st)} style={{ marginRight: 4 }}>{st}</span>
                            ))}
                          </td>
                          <td className="text-right font-mono">{formatRM(inv.invoice_amount)}</td>
                          <td className="text-right font-mono">{formatNumber(inv.total_ctn)}</td>
                          <td className="text-right font-mono font-bold">{formatRM(inv.cost_per_ctn)}</td>
                          <td className="text-right font-mono font-bold">
                            {inv.selected_cost != null ? formatRM(inv.selected_cost) : '-'}
                          </td>
                          <td className="text-right font-mono">
                            {inv.selected_ctn != null ? formatNumber(inv.selected_ctn) : '-'}
                          </td>
                          <td className="text-right font-mono">{inv.location_count}</td>
                          <td className="font-mono">{inv.vehicle_no || '-'}</td>
                          <td>
                            {inv.has_gdn && inv.has_wmd_table ? (
                              <span className="lg-badge lg-badge--ok">Full</span>
                            ) : (
                              <span className="lg-badge lg-badge--warn">
                                {!inv.has_gdn ? 'No GDN' : 'No Table'}
                              </span>
                            )}
                            {inv.handwritten_revision && (
                              <span className="lg-badge lg-badge--urgent" style={{ marginLeft: 4 }}>Edited</span>
                            )}
                          </td>
                        </tr>
                        {isOpen && (
                          <tr className="lg-inv-detail">
                            <td colSpan={12}>
                              <div className="lg-inv-meta">
                                <span>Driver: <strong>{inv.driver_name || '-'}</strong></span>
                                <span>Pallets: <strong>{inv.total_pallets ?? '-'}</strong></span>
                                <span>Load: <strong>{inv.loading_date || '-'}</strong></span>
                                <span>Deliver: <strong>{inv.delivery_date || '-'}</strong></span>
                                <span>Days: <strong>{inv.transit_days != null ? `${inv.transit_days}d` : '-'}</strong></span>
                                {inv.audit_notes && <span>Note: <strong>{inv.audit_notes}</strong></span>}
                              </div>
                              {lineItems.length > 0 && (
                                <div className="lg-table-scroll">
                                  <table className="master-data-table">
                                    <thead>
                                      <tr>
                                        <th className="text-left">Outlet</th>
                                        <th className="text-left">Chain</th>
                                        <th className="text-left">Area</th>
                                        <th className="text-left">State</th>
                                        <th className="text-left">PO No</th>
                                        <th className="text-right">Cartons</th>
                                        <th className="text-right">Goods Value</th>
                                        <th className="text-right">Cost (RM)</th>
                                        <th className="text-left">Status</th>
                                      </tr>
                                    </thead>
                                    <tbody>
                                      {lineItems.map((it) => {
                                        const isExclRow = Boolean(it.is_excluded);
                                        const inScope = !isExclRow && selectedStates.includes(it.state);
                                        return (
                                          <tr key={it.id || `${it.seq}-${it.outlet_name}`} style={{ opacity: inScope ? 1 : 0.5 }}>
                                            <td className="store-name-cell">{it.outlet_name}</td>
                                            <td>{it.customer_chain}</td>
                                            <td>{it.area}</td>
                                            <td><span className={stateBadgeClass(it.state)}>{it.state}</span></td>
                                            <td className="font-mono">{it.po_no || '-'}</td>
                                            <td className="text-right font-mono">{formatNumber(it.ctn)}</td>
                                            <td className="text-right font-mono">
                                              {it.is_consignment ? 'Consignment' : it.goods_value != null ? formatRM(it.goods_value) : '-'}
                                            </td>
                                            <td className="text-right font-mono font-bold">{formatRM(it.allocated_cost)}</td>
                                            <td>
                                              {isExclRow && (
                                                <span className="lg-badge lg-badge--warn">
                                                  Excluded ({it.exclusion_reason || '99/Eco'})
                                                </span>
                                              )}
                                              {!isExclRow && it.is_urgent && <span className="lg-badge lg-badge--urgent">Urgent</span>}
                                              {!isExclRow && !inScope && <span className="lg-badge lg-badge--other">Other State</span>}
                                            </td>
                                          </tr>
                                        );
                                      })}
                                    </tbody>
                                  </table>
                                </div>
                              )}
                            </td>
                          </tr>
                        )}
                      </React.Fragment>
                    );
                  })}
                </tbody>
                <tfoot>
                  <tr>
                    <td colSpan={4}>TOTAL ({invoiceTableRows.length} invoices)</td>
                    <td className="text-right font-mono">{formatRM(invoiceTotals.fullAmt)}</td>
                    <td className="text-right font-mono">{formatNumber(invoiceTotals.fullCtn)}</td>
                    <td className="text-right font-mono">{formatRM(invoiceTotals.avgCostPerCtn)}</td>
                    <td className="text-right font-mono">{invoiceTotals.hasSelected ? formatRM(invoiceTotals.selAmt) : '-'}</td>
                    <td className="text-right font-mono">{invoiceTotals.hasSelected ? formatNumber(invoiceTotals.selCtn) : '-'}</td>
                    <td className="text-right font-mono">{invoiceTotals.drops}</td>
                    <td colSpan={2} />
                  </tr>
                </tfoot>
              </table>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}

export default LogisticsDashboard;
