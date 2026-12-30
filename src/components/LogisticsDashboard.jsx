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
import LogisticsAdvisor from './LogisticsAdvisor';
import {
  LOGISTICS_TARGET_STATES,
  DEFAULT_SCH_QUOTATION,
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
import { exportComparisonPdf } from '../utils/exportComparisonPdf';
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

// Palette constants (Executive Espresso, Burnished Gold & Terracotta)
const PALETTE = {
  espresso: '#361609',
  mahogany: '#5a1301',
  chestnut: '#653705',
  sienna: '#8b2f00',
  copper: '#bf6307',
  bronze: '#a37132',
  gold: '#e19f48',
  camel: '#bc9b72',
  sand: '#dcc2a7',
  stone: '#d3cbc0',
  grid: 'rgba(188, 155, 114, 0.28)',
  axis: '#653705',
};

// Draws crisp RM totals directly on vertical (grouped/stacked) or horizontal bars
const barTotalLabelPlugin = {
  id: 'barTotalLabelPlugin',
  afterDatasetsDraw(chart) {
    const { ctx, data, scales, options } = chart;
    if (!data?.labels?.length) return;
    const isHorizontal = options?.indexAxis === 'y';
    const isStacked = Boolean(scales?.x?.options?.stacked || scales?.y?.options?.stacked);

    ctx.save();
    ctx.font = '800 11px "JetBrains Mono", monospace';
    ctx.fillStyle = PALETTE.espresso;

    if (isHorizontal) {
      ctx.textAlign = 'left';
      ctx.textBaseline = 'middle';
      const customLabels = options?.plugins?.barTotalLabelPlugin?.customLabels;
      data.datasets.forEach((ds, dsIdx) => {
        const meta = chart.getDatasetMeta(dsIdx);
        if (meta.hidden) return;
        meta.data.forEach((el, idx) => {
          const val = Number(ds.data[idx]) || 0;
          if (val <= 0) return;
          const label =
            customLabels?.[idx] ||
            (val >= 1000 ? `RM ${(val / 1000).toFixed(1)}k` : formatRM(val, 0));
          ctx.fillText(label, el.x + 8, el.y);
        });
      });
    } else if (isStacked) {
      ctx.textAlign = 'center';
      ctx.textBaseline = 'bottom';
      data.labels.forEach((_, idx) => {
        let sum = 0;
        let topY = null;
        let barX = null;
        data.datasets.forEach((ds, dsIdx) => {
          const meta = chart.getDatasetMeta(dsIdx);
          if (meta.hidden) return;
          const val = Number(ds.data[idx]) || 0;
          if (val > 0) {
            sum += val;
            const el = meta.data[idx];
            if (el) {
              barX = el.x;
              topY = topY == null ? el.y : Math.min(topY, el.y);
            }
          }
        });
        if (sum > 0 && barX != null && topY != null) {
          ctx.fillText(formatRM(sum, 0), barX, topY - 6);
        }
      });
    } else {
      ctx.textAlign = 'center';
      ctx.textBaseline = 'bottom';
      data.datasets.forEach((ds, dsIdx) => {
        const meta = chart.getDatasetMeta(dsIdx);
        if (meta.hidden) return;
        meta.data.forEach((el, idx) => {
          const val = Number(ds.data[idx]) || 0;
          if (val <= 0) return;
          const txt = val >= 1000 ? `RM ${(val / 1000).toFixed(1)}k` : formatRM(val, 0);
          ctx.fillText(txt, el.x, el.y - 5);
        });
      });
    }
    ctx.restore();
  },
};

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
      ...DEFAULT_SCH_QUOTATION.rates,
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

function buildQuoteFromSaved(found, analytics) {
  const defaults = buildInitialDraft(analytics);
  return {
    id: found.id ?? null,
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

  const [selectedQuoteId, setSelectedQuoteId] = useState('AUTO');
  const [quoteDraft, setQuoteDraft] = useState(null);
  const [compareView, setCompareView] = useState('report');
  const [isSavingQuote, setIsSavingQuote] = useState(false);
  const [quoteStatus, setQuoteStatus] = useState(null);
  const [pdfFeedback, setPdfFeedback] = useState('');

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

  const activeMonthCount = useMemo(() => {
    const set = new Set((analytics.matchedInvoices || []).map((inv) => inv.billing_month).filter(Boolean));
    return Math.max(1, set.size);
  }, [analytics.matchedInvoices]);

  useEffect(() => {
    if (analytics.matchedInvoices.length === 0) return;
    if (selectedQuoteId === 'AUTO') {
      if (quotations.length > 0) {
        const schQuote =
          quotations.find((q) => /sch/i.test(`${q.quote_name} ${q.transporter_name}`)) ||
          quotations[0];
        setSelectedQuoteId(String(schQuote.id));
        setQuoteDraft(buildQuoteFromSaved(schQuote, analytics));
      } else if (!quoteDraft) {
        setQuoteDraft(buildQuoteFromSaved(DEFAULT_SCH_QUOTATION, analytics));
      }
    } else if (!quoteDraft) {
      setQuoteDraft(buildInitialDraft(analytics));
    }
  }, [analytics, quotations, selectedQuoteId, quoteDraft]);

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

  const handleExportPdf = () => {
    try {
      const ok = exportComparisonPdf({
        analytics,
        comparison,
        quoteConfig: activeQuoteConfig,
        selectedMonth,
        selectedStates,
      });
      if (ok) {
        setPdfFeedback('Downloaded ✓');
        window.setTimeout(() => setPdfFeedback(''), 2500);
      }
    } catch (err) {
      console.error('PDF export failed:', err);
      setPdfFeedback('Export failed');
      window.setTimeout(() => setPdfFeedback(''), 3000);
    }
  };

  // Warm Espresso Tooltip & Legend
  const baseTooltip = useMemo(
    () => ({
      backgroundColor: PALETTE.espresso,
      titleColor: PALETTE.gold,
      bodyColor: '#fcfaf7',
      borderColor: 'rgba(225, 159, 72, 0.4)',
      borderWidth: 1,
      padding: 10,
      cornerRadius: 8,
    }),
    []
  );

  const baseLegend = useMemo(
    () => ({
      position: 'top',
      align: 'start',
      labels: {
        color: PALETTE.espresso,
        font: { size: chartFonts.legend, weight: '700' },
        boxWidth: chartFonts.boxWidth,
        padding: chartFonts.padding,
      },
    }),
    [chartFonts]
  );

  // Filtered & sorted rows for Outlets tab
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
      return b.cost - a.cost;
    });
    return sorted;
  }, [analytics, outletGroupBy, outletSearch, outletSort]);

  const outletTotals = useMemo(() => {
    const cost = outletRows.reduce((s, r) => s + (Number(r.cost) || 0), 0);
    const ctn = outletRows.reduce((s, r) => s + (Number(r.ctn) || 0), 0);
    const trips = outletRows.reduce((s, r) => s + (Number(r.deliveries ?? r.trips) || 0), 0);
    const uniqueOutlets = outletRows.reduce((s, r) => s + (Number(r.uniqueOutlets) || 0), 0);
    const sharePct = outletRows.reduce((s, r) => s + (Number(r.costSharePct) || 0), 0);
    return {
      cost,
      ctn,
      avgCostPerCtn: ctn > 0 ? cost / ctn : 0,
      trips,
      uniqueOutlets,
      sharePct,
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
    const hasSelected = invoiceTableRows.some((r) => r.selected_cost != null);
    return {
      fullAmt,
      fullCtn,
      avgCostPerCtn: fullCtn > 0 ? fullAmt / fullCtn : 0,
      selAmt,
      selCtn,
      hasSelected,
    };
  }, [invoiceTableRows]);

  // OVERVIEW CHART 1: Spend by State (Horizontal Bar with RM + % labels)
  const stateBreakdownChart = useMemo(() => {
    const colorForState = (st) => {
      if (st === 'Johor') return PALETTE.espresso;
      if (st === 'Negeri Sembilan') return PALETTE.bronze;
      return PALETTE.gold;
    };
    return {
      data: {
        labels: analytics.byState.map((s) => s.state),
        datasets: [
          {
            label: 'Spend (RM)',
            data: analytics.byState.map((s) => Number(s.cost.toFixed(2))),
            backgroundColor: analytics.byState.map((s) => colorForState(s.state)),
            borderRadius: 8,
            maxBarThickness: 38,
          },
        ],
      },
      labels: analytics.byState.map(
        (s) => `${formatCompactCurrency(s.cost)} (${s.costSharePct.toFixed(0)}%)`
      ),
    };
  }, [analytics.byState]);

  // OVERVIEW CHART 2: Top 6 Outlets by Spend
  const top6OutletsChart = useMemo(() => {
    const top = analytics.byOutlet.slice(0, 6);
    const maxLen = isMobile ? 16 : 22;
    return {
      data: {
        labels: top.map((r) => (r.outlet.length > maxLen ? `${r.outlet.slice(0, maxLen - 1)}…` : r.outlet)),
        datasets: [
          {
            label: 'Spend (RM)',
            data: top.map((r) => Number(r.cost.toFixed(2))),
            backgroundColor: PALETTE.copper,
            borderRadius: 7,
            maxBarThickness: 26,
          },
        ],
      },
      labels: top.map((r) => formatRM(r.cost, 0)),
    };
  }, [analytics.byOutlet, isMobile]);

  // OVERVIEW CHART 3: Lorry Load vs Cost / Carton
  const lorryUtilChartData = useMemo(() => {
    const trips = [...analytics.matchedInvoices].sort((a, b) => a.invoice_no.localeCompare(b.invoice_no));
    return {
      labels: trips.map((t) => `#${t.invoice_no}`),
      datasets: [
        {
          type: 'bar',
          label: 'Cartons / Lorry',
          data: trips.map((t) => t.total_ctn),
          backgroundColor: 'rgba(163, 113, 50, 0.85)',
          borderColor: PALETTE.bronze,
          borderWidth: 1,
          borderRadius: 5,
          maxBarThickness: 26,
          yAxisID: 'y',
        },
        {
          type: 'line',
          label: 'RM / Carton',
          data: trips.map((t) => Number(t.cost_per_ctn.toFixed(2))),
          borderColor: PALETTE.mahogany,
          backgroundColor: PALETTE.mahogany,
          borderWidth: 2.5,
          tension: 0.25,
          pointRadius: 3.5,
          yAxisID: 'y1',
        },
      ],
    };
  }, [analytics.matchedInvoices]);

  // OUTLETS TAB CHART: Top 10 Outlets / Chains / Areas
  const topOutletsChartData = useMemo(() => {
    const top = outletRows.slice(0, 10);
    const maxLen = isMobile ? 16 : 24;
    return {
      data: {
        labels: top.map((r) => {
          const name = outletGroupBy === 'chain' ? r.chain : outletGroupBy === 'area' ? r.area : r.outlet;
          return name.length > maxLen ? `${name.slice(0, maxLen - 1)}…` : name;
        }),
        datasets: [
          {
            label: 'Spend (RM)',
            data: top.map((r) => Number(r.cost.toFixed(2))),
            backgroundColor: PALETTE.bronze,
            borderRadius: 6,
            maxBarThickness: 22,
          },
        ],
      },
      labels: top.map((r) => formatRM(r.cost, 0)),
    };
  }, [outletRows, outletGroupBy, isMobile]);

  // COMPARE TAB: Quotation simulation & charts
  const activeQuoteConfig = quoteDraft || buildQuoteFromSaved(DEFAULT_SCH_QUOTATION, analytics);
  const comparison = useMemo(
    () => simulateQuotationComparison(analytics, activeQuoteConfig),
    [analytics, activeQuoteConfig]
  );

  const compareChartData = useMemo(() => {
    if (!comparison) return { labels: [], datasets: [] };
    const maxLen = isMobile ? 14 : 22;
    const isCostlier = comparison.netDiff > 0;
    const quoteBarColor = isCostlier ? PALETTE.sienna : PALETTE.bronze;
    const partnerLabel = /sch/i.test(activeQuoteConfig.transporter_name || '')
      ? 'SCH Logistics'
      : activeQuoteConfig.transporter_name || 'New Quote';

    if (comparison.hybridDetail && comparison.hybridDetail.monthlyRows.length > 1) {
      const hd = comparison.hybridDetail;
      return {
        labels: [...hd.monthlyRows.map((m) => m.label), 'Monthly Avg'],
        datasets: [
          {
            label: 'GNPM',
            data: [...hd.monthlyRows.map((m) => Number(m.gnpmCost.toFixed(2))), Number(hd.monthlyGnpm.toFixed(2))],
            backgroundColor: PALETTE.espresso,
            borderRadius: 7,
            maxBarThickness: 44,
          },
          {
            label: partnerLabel,
            data: [...hd.monthlyRows.map((m) => Number(m.schCost.toFixed(2))), Number(hd.monthlySch.toFixed(2))],
            backgroundColor: quoteBarColor,
            borderRadius: 7,
            maxBarThickness: 44,
          },
        ],
      };
    }

    return {
      labels: comparison.breakdownRows.map((r) =>
        r.label.length > maxLen ? `${r.label.slice(0, maxLen - 1)}…` : r.label
      ),
      datasets: [
        {
          label: 'GNPM',
          data: comparison.breakdownRows.map((r) => Number(r.actualCost.toFixed(2))),
          backgroundColor: PALETTE.espresso,
          borderRadius: 7,
          maxBarThickness: 40,
        },
        {
          label: partnerLabel,
          data: comparison.breakdownRows.map((r) => Number(r.quotedCost.toFixed(2))),
          backgroundColor: quoteBarColor,
          borderRadius: 7,
          maxBarThickness: 40,
        },
      ],
    };
  }, [comparison, activeQuoteConfig.transporter_name, isMobile]);

  const costStructureChartData = useMemo(() => {
    if (!comparison) return { labels: [], datasets: [] };
    const partnerLabel = /sch/i.test(activeQuoteConfig.transporter_name || '')
      ? 'SCH Logistics'
      : activeQuoteConfig.transporter_name || 'New Quote';
    const hd = comparison.hybridDetail;

    if (hd) {
      const storage = Number((hd.components.find((c) => c.key === 'storage')?.schMonthly || 0).toFixed(2));
      const trunkInbound = Number(
        (
          (hd.components.find((c) => c.key === 'linehaul')?.schMonthly || 0) +
          (hd.components.find((c) => c.key === 'inbound')?.schMonthly || 0)
        ).toFixed(2)
      );
      const deliveryPod = Number(
        (
          (hd.components.find((c) => c.key === 'delivery')?.schMonthly || 0) +
          (hd.components.find((c) => c.key === 'picking')?.schMonthly || 0)
        ).toFixed(2)
      );
      const gnpmTotal = Number(hd.monthlyGnpm.toFixed(2));

      return {
        labels: ['GNPM (Direct)', `${partnerLabel} (3PL)`],
        datasets: [
          {
            label: 'Direct Delivery (GNPM)',
            data: [gnpmTotal, 0],
            backgroundColor: PALETTE.espresso,
            borderRadius: 7,
            maxBarThickness: 78,
          },
          {
            label: 'Delivery & POD',
            data: [0, deliveryPod],
            backgroundColor: PALETTE.gold,
            borderRadius: 4,
            maxBarThickness: 78,
          },
          {
            label: 'Trunk & Inbound',
            data: [0, trunkInbound],
            backgroundColor: PALETTE.copper,
            borderRadius: 4,
            maxBarThickness: 78,
          },
          {
            label: 'Warehouse Rent',
            data: [0, storage],
            backgroundColor: PALETTE.mahogany,
            borderRadius: { topLeft: 7, topRight: 7 },
            maxBarThickness: 78,
          },
        ],
      };
    }

    return {
      labels: comparison.breakdownRows.map((r) => r.label),
      datasets: [
        {
          label: 'GNPM (RM/ctn)',
          data: comparison.breakdownRows.map((r) => Number(r.actualUnit.toFixed(2))),
          backgroundColor: PALETTE.espresso,
          borderRadius: 6,
          maxBarThickness: 38,
        },
        {
          label: `${partnerLabel} (RM/ctn)`,
          data: comparison.breakdownRows.map((r) => Number(r.quotedUnit.toFixed(2))),
          backgroundColor: comparison.netDiff > 0 ? PALETTE.sienna : PALETTE.bronze,
          borderRadius: 6,
          maxBarThickness: 38,
        },
      ],
    };
  }, [comparison, activeQuoteConfig.transporter_name]);

  const handleSelectSavedQuote = (val) => {
    setSelectedQuoteId(val);
    setQuoteStatus(null);
    if (val === 'NEW') {
      setQuoteDraft(buildInitialDraft(analytics));
      setCompareView('edit');
      return;
    }
    if (val === 'PRESET_SCH') {
      setQuoteDraft(buildQuoteFromSaved(DEFAULT_SCH_QUOTATION, analytics));
      return;
    }
    const found = quotations.find((q) => String(q.id) === String(val));
    if (found) {
      setQuoteDraft(buildQuoteFromSaved(found, analytics));
    }
  };

  const handleResetSchPreset = () => {
    const existingSch = quotations.find((q) => /sch/i.test(`${q.quote_name} ${q.transporter_name}`));
    setQuoteDraft(
      buildQuoteFromSaved(
        {
          ...DEFAULT_SCH_QUOTATION,
          id: existingSch ? existingSch.id : activeQuoteConfig.id,
        },
        analytics
      )
    );
    setQuoteStatus(null);
  };

  const updateHybridField = (key, value) => {
    setQuoteDraft((prev) => {
      const base = prev || buildQuoteFromSaved(DEFAULT_SCH_QUOTATION, analytics);
      return {
        ...base,
        rates: {
          ...base.rates,
          [key]: value,
        },
      };
    });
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
        <p>Run <code>supabase/00_all_in_one_setup.sql</code> in Supabase first.</p>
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
  const monthlyAvgSpend = k.totalAllocatedCost / activeMonthCount;

  return (
    <div className="lg-page">
      {/* Slim Executive Filter Strip (hidden on dedicated AI Advisor view) */}
      {subTab !== 'advisor' && (
        <div className="lg-toolbar">
          <div className="lg-toolbar__left">
            <div className="lg-state-group" role="group" aria-label="State filter">
              <button
                type="button"
                className={`lg-state-chip ${isAllStates ? 'active' : ''}`}
                onClick={selectAllStates}
              >
                All States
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
                    {st}
                  </button>
                );
              })}
            </div>

            {transporters.length > 1 && (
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
            <span className="lg-scope-note">Excl. 99 Speedmart &amp; Eco Shop</span>
            <button
              type="button"
              className="lg-btn"
              onClick={handleExportPdf}
              disabled={!comparison || loading}
              title="Download 1-page GNPM vs SCH Comparison PDF"
            >
              {pdfFeedback || 'Export PDF'}
            </button>
          </div>
        </div>
      )}

      {/* Main Content */}
      <div className="lg-body">
        {/* ==================== PAGE 1: GNPM BREAKDOWN ==================== */}
        {subTab === 'overview' && (
          <>
            <div className="lg-kpis">
              <KpiCard
                title="Total GNPM Spend"
                value={formatRM(k.totalAllocatedCost, 0)}
                badge={activeMonthCount > 1 ? `${formatRM(monthlyAvgSpend, 0)}/mo` : `${k.totalTrips} trips`}
                subtitle={`${formatNumber(k.totalSelectedCtn)} cartons · ${k.uniqueOutlets} outlets`}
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
                subtitle={k.freightPctOfValue != null ? `${k.freightPctOfValue.toFixed(1)}% of goods value` : 'All-in direct rate'}
                status="success"
              />
              <KpiCard
                title="Avg Lorry Load"
                value={`${formatNumber(k.avgCtnPerLorry, 0)} ctn`}
                badge={`${formatRM(k.avgCostPerLorry, 0)} / lorry`}
                subtitle={`${k.avgTransitDays != null ? `${k.avgTransitDays.toFixed(1)} days avg delivery` : `${k.avgDropsPerLorry.toFixed(1)} outlets/trip`}`}
                status="warning"
              />
              <KpiCard
                title="Returns (Separate)"
                value={formatRM(analytics.returns.totalCost, 0)}
                badge={`${formatNumber(analytics.returns.totalCtn)} ctn`}
                subtitle={`${formatRM(analytics.returns.costPerCtn)} / ctn · ${analytics.returns.count} invoices`}
                status="danger"
              />
            </div>

            {/* Row 1: Two Clear Visual Breakdown Charts */}
            <div className="lg-grid-2">
              <div className="tv-chart-box lg-chart-card">
                <div className="tv-panel-header">
                  <h2 className="tv-panel-title">Spend by State</h2>
                  <span className="tv-panel-subtitle">Where GNPM money goes</span>
                </div>
                <div className="tv-chart-container">
                  <Bar
                    data={stateBreakdownChart.data}
                    plugins={[barTotalLabelPlugin]}
                    options={{
                      indexAxis: 'y',
                      responsive: true,
                      maintainAspectRatio: false,
                      resizeDelay: 80,
                      layout: { padding: { right: 86 } },
                      plugins: {
                        legend: { display: false },
                        barTotalLabelPlugin: { customLabels: stateBreakdownChart.labels },
                        tooltip: {
                          ...baseTooltip,
                          callbacks: { label: (ctx) => `Spend: ${formatRM(ctx.parsed.x)}` },
                        },
                      },
                      scales: {
                        x: {
                          beginAtZero: true,
                          ticks: {
                            color: PALETTE.axis,
                            font: { size: chartFonts.tick, weight: '600' },
                            callback: (val) => formatCompactCurrency(val),
                          },
                          grid: { color: PALETTE.grid },
                        },
                        y: {
                          ticks: { color: PALETTE.espresso, font: { size: chartFonts.tick + 1, weight: '800' } },
                          grid: { display: false },
                        },
                      },
                    }}
                  />
                </div>
              </div>

              <div className="tv-chart-box lg-chart-card">
                <div className="tv-panel-header">
                  <h2 className="tv-panel-title">Top 6 Cost Outlets</h2>
                  <span className="tv-panel-subtitle">Highest GNPM spend</span>
                </div>
                <div className="tv-chart-container">
                  <Bar
                    data={top6OutletsChart.data}
                    plugins={[barTotalLabelPlugin]}
                    options={{
                      indexAxis: 'y',
                      responsive: true,
                      maintainAspectRatio: false,
                      resizeDelay: 80,
                      layout: { padding: { right: 64 } },
                      plugins: {
                        legend: { display: false },
                        barTotalLabelPlugin: { customLabels: top6OutletsChart.labels },
                        tooltip: {
                          ...baseTooltip,
                          callbacks: { label: (ctx) => `Spend: ${formatRM(ctx.parsed.x)}` },
                        },
                      },
                      scales: {
                        x: {
                          beginAtZero: true,
                          ticks: {
                            color: PALETTE.axis,
                            font: { size: chartFonts.tick, weight: '600' },
                            callback: (val) => formatCompactCurrency(val),
                          },
                          grid: { color: PALETTE.grid },
                        },
                        y: {
                          ticks: { color: PALETTE.espresso, font: { size: chartFonts.tick, weight: '700' } },
                          grid: { display: false },
                        },
                      },
                    }}
                  />
                </div>
              </div>
            </div>

            {/* Row 2: Lean State Table + Lorry Efficiency Chart */}
            <div className="lg-grid-2">
              <div className="lg-panel">
                <div className="lg-panel__head">
                  <div className="lg-panel__title-wrap">
                    <h2 className="tv-panel-title">State Summary</h2>
                    <span className="tv-panel-subtitle">Key numbers by state</span>
                  </div>
                </div>
                <div className="lg-table-scroll">
                  <table className="master-data-table">
                    <thead>
                      <tr>
                        <th className="text-left">State</th>
                        <th className="text-right">Spend</th>
                        <th className="text-right">Share</th>
                        <th className="text-right">Cartons</th>
                        <th className="text-right">RM / Ctn</th>
                        <th className="text-right">Trips</th>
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
                        </tr>
                      ))}
                    </tbody>
                    <tfoot>
                      <tr>
                        <td>TOTAL</td>
                        <td className="text-right font-mono">{formatRM(k.totalAllocatedCost)}</td>
                        <td className="text-right font-mono">100%</td>
                        <td className="text-right font-mono">{formatNumber(k.totalSelectedCtn)}</td>
                        <td className="text-right font-mono">{formatRM(k.avgCostPerCtn)}</td>
                        <td className="text-right font-mono">{k.totalTrips}</td>
                      </tr>
                    </tfoot>
                  </table>
                </div>
              </div>

              <div className="tv-chart-box lg-chart-card">
                <div className="tv-panel-header">
                  <h2 className="tv-panel-title">Lorry Load vs Cost / Carton</h2>
                  <span className="tv-panel-subtitle">Fuller lorries = lower RM/ctn</span>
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
                                ? `Load: ${formatNumber(ctx.parsed.y)} ctn`
                                : `Cost: ${formatRM(ctx.parsed.y)} / ctn`,
                          },
                        },
                      },
                      scales: {
                        x: {
                          ticks: { color: PALETTE.axis, autoSkip: true, maxRotation: isMobile ? 45 : 0, font: { size: chartFonts.tick, weight: '600' } },
                          grid: { display: false },
                        },
                        y: {
                          position: 'left',
                          beginAtZero: true,
                          ticks: { color: PALETTE.axis, font: { size: chartFonts.tick, weight: '600' } },
                          grid: { color: PALETTE.grid },
                        },
                        y1: {
                          position: 'right',
                          beginAtZero: true,
                          grid: { drawOnChartArea: false },
                          ticks: { color: PALETTE.mahogany, font: { size: chartFonts.tick, weight: '700' }, callback: (val) => `RM ${val}` },
                        },
                      },
                    }}
                  />
                </div>
              </div>
            </div>
          </>
        )}

        {/* ==================== PAGE 2: GNPM vs SCH ==================== */}
        {subTab === 'compare' && (() => {
          const hd = comparison?.hybridDetail || null;
          const isHybrid = activeQuoteConfig.pricing_model === 'hybrid' && Boolean(hd);
          const partnerName = activeQuoteConfig.transporter_name || 'New Partner';
          const shortPartner = /sch/i.test(partnerName) ? 'SCH Logistics' : partnerName;
          const gnpmWins = comparison ? comparison.netDiff > 0.5 : true;
          const displayGnpm = isHybrid ? hd.monthlyGnpm : comparison?.totalActual || 0;
          const displayQuote = isHybrid ? hd.monthlySch : comparison?.totalQuoted || 0;
          const displayDiff = isHybrid ? hd.monthlyDiff : comparison?.netDiff || 0;
          const periodUnit = isHybrid ? '/ mo' : selectedMonth === 'ALL' ? 'total' : formatLogisticsMonth(selectedMonth);
          const quoteUnitCtn = k.totalSelectedCtn > 0 && comparison ? comparison.totalQuoted / k.totalSelectedCtn : 0;
          const annualImpact = isHybrid ? Math.abs(hd.annualDiff) : Math.abs((comparison?.netDiff || 0) * (selectedMonth === 'ALL' ? 6 : 12));

          const schStorage = hd?.components.find((c) => c.key === 'storage')?.schMonthly || 0;

          return (
            <div className="lg-compare-wrap">
              {/* Minimal Top Switch Bar */}
              <div className="lg-compare-bar">
                <div className="lg-compare-bar__left">
                  <span className="lg-badge lg-badge--johor">GNPM</span>
                  <span className="lg-compare-bar__vs">vs</span>
                  <select
                    className="lg-select"
                    aria-label="Select Quotation"
                    value={selectedQuoteId === 'AUTO' ? (quotations[0] ? String(quotations[0].id) : 'PRESET_SCH') : selectedQuoteId}
                    onChange={(e) => handleSelectSavedQuote(e.target.value)}
                  >
                    {quotations.map((q) => (
                      <option key={q.id} value={String(q.id)}>
                        {q.quote_name}
                      </option>
                    ))}
                    {quotations.length === 0 && (
                      <option value="PRESET_SCH">SCH Logistics (23 Dec 2026)</option>
                    )}
                    <option value="NEW">+ Add New Quote</option>
                  </select>
                  <span className="lg-compare-scope">
                    {formatNumber(isHybrid ? hd.avgMonthlyCtn : k.totalSelectedCtn, 0)} ctn{isHybrid ? '/mo avg' : ''}
                  </span>
                </div>

                <div className="lg-seg" role="tablist" aria-label="Comparison view mode">
                  <button
                    type="button"
                    className={compareView === 'report' ? 'active' : ''}
                    onClick={() => setCompareView('report')}
                  >
                    Summary
                  </button>
                  <button
                    type="button"
                    className={compareView === 'edit' ? 'active' : ''}
                    onClick={() => setCompareView('edit')}
                  >
                    What-If Rates
                  </button>
                </div>
              </div>

              {/* VIEW 1: DIRECTOR SUMMARY & VERDICT */}
              {compareView === 'report' && comparison && (
                <>
                  {/* Dark Espresso Executive Hero Verdict */}
                  <div className="lg-hero-verdict">
                    <div className="lg-hero-verdict__left">
                      <span className="lg-verdict__pill">
                        ✓ {gnpmWins && isHybrid
                          ? 'Recommendation · Dual-Partner Plan'
                          : gnpmWins
                            ? 'Best Cost · GNPM + Backup'
                            : `Recommendation · ${shortPartner}`}
                      </span>
                      <h2 className="lg-hero-verdict__title">
                        {gnpmWins && isHybrid
                          ? `Use GNPM for Cost, Add ${shortPartner} as You Grow`
                          : gnpmWins
                            ? `Save ${formatRM(Math.abs(displayDiff), 0)} ${periodUnit} with GNPM`
                            : `Save ${formatRM(Math.abs(displayDiff), 0)} ${periodUnit} with ${shortPartner}`}
                      </h2>
                      <p className="lg-hero-verdict__sub">
                        {gnpmWins && isHybrid ? (
                          <>
                            GNPM saves <strong>{formatRM(Math.abs(displayDiff), 0)} {periodUnit}</strong> (~{formatRM(annualImpact, 0)}/yr) today, but busy multi-stop trips add fulfilment risk. Use Melaka stock once volume grows or {shortPartner} lowers rates.
                          </>
                        ) : (
                          <>
                            <strong>~{formatRM(annualImpact, 0)} / year</strong> saved · {shortPartner} is{' '}
                            <strong>
                              {comparison.netDiff > 0 ? '+' : ''}{comparison.netDiffPct.toFixed(1)}%
                            </strong>{' '}
                            {comparison.netDiff > 0 ? 'more expensive' : 'cheaper'}
                          </>
                        )}
                      </p>
                    </div>

                    <div className="lg-scoreboard">
                      <div className={`lg-score-card ${gnpmWins ? 'lg-score-card--winner' : ''}`}>
                        <div className="lg-score-card__head">
                          <span className="lg-score-card__name">GNPM</span>
                          {gnpmWins && <span className="lg-score-pill lg-score-pill--best">BEST COST</span>}
                        </div>
                        <div className="lg-score-card__price">
                          {formatRM(displayGnpm, 0)}
                          <span>{periodUnit}</span>
                        </div>
                        <div className="lg-score-card__unit">{formatRM(k.avgCostPerCtn)} / ctn · Direct</div>
                      </div>

                      <div className={`lg-score-card ${!gnpmWins ? 'lg-score-card--winner' : 'lg-score-card--loser'}`}>
                        <div className="lg-score-card__head">
                          <span className="lg-score-card__name">{shortPartner}</span>
                          <span className={`lg-score-pill ${!gnpmWins ? 'lg-score-pill--best' : 'lg-score-pill--high'}`}>
                            {comparison.netDiff > 0 ? `+${comparison.netDiffPct.toFixed(1)}%` : `${comparison.netDiffPct.toFixed(1)}%`}
                          </span>
                        </div>
                        <div className="lg-score-card__price">
                          {formatRM(displayQuote, 0)}
                          <span>{periodUnit}</span>
                        </div>
                        <div className="lg-score-card__unit">
                          {formatRM(quoteUnitCtn)} / ctn · {isHybrid ? 'Faster Fulfilment' : 'Quoted'}
                        </div>
                      </div>
                    </div>
                  </div>

                  {/* ROW 1: TWO EXECUTIVE CHARTS */}
                  <div className="lg-grid-2">
                    <div className="tv-chart-box lg-chart-card lg-chart-card--tall">
                      <div className="tv-panel-header">
                        <h2 className="tv-panel-title">
                          {isHybrid ? `Why ${shortPartner} Costs More` : 'Cost per Carton by State'}
                        </h2>
                        <span className="tv-panel-subtitle">
                          {isHybrid ? 'Monthly cost layers (RM)' : 'RM / carton'}
                        </span>
                      </div>
                      <div className="tv-chart-container">
                        <Bar
                          data={costStructureChartData}
                          plugins={[barTotalLabelPlugin]}
                          options={{
                            responsive: true,
                            maintainAspectRatio: false,
                            resizeDelay: 80,
                            plugins: {
                              legend: baseLegend,
                              tooltip: {
                                ...baseTooltip,
                                callbacks: {
                                  label: (ctx) =>
                                    ctx.parsed.y > 0
                                      ? `${ctx.dataset.label}: ${formatRM(ctx.parsed.y)}`
                                      : null,
                                },
                              },
                            },
                            scales: {
                              x: {
                                stacked: isHybrid,
                                ticks: { color: PALETTE.espresso, font: { size: chartFonts.tick + 1, weight: '800' } },
                                grid: { display: false },
                              },
                              y: {
                                stacked: isHybrid,
                                beginAtZero: true,
                                grace: '16%',
                                ticks: {
                                  color: PALETTE.axis,
                                  font: { size: chartFonts.tick, weight: '600' },
                                  callback: (val) => (isHybrid ? formatCompactCurrency(val) : `RM ${val}`),
                                },
                                grid: { color: PALETTE.grid },
                              },
                            },
                          }}
                        />
                      </div>
                      {isHybrid && (
                        <div className="lg-fact-pills">
                          <span className="lg-fact-pill">
                            <strong>~{Math.round(hd.estPalletsPerMonth)} / {hd.minPallets}</strong> pallets used
                          </span>
                          <span className="lg-fact-pill">
                            <strong>{hd.tierStats.small.dropSharePct.toFixed(0)}%</strong> drops &lt; 100 ctn
                          </span>
                          <span className="lg-fact-pill lg-fact-pill--warn">
                            Diesel <strong>RM {hd.dieselBasePrice.toFixed(2)}/L</strong> risk
                          </span>
                        </div>
                      )}
                    </div>

                    <div className="tv-chart-box lg-chart-card lg-chart-card--tall">
                      <div className="tv-panel-header">
                        <h2 className="tv-panel-title">
                          {isHybrid && hd.monthlyRows.length > 1 ? `Monthly Spend: GNPM vs ${shortPartner}` : 'Spend by State'}
                        </h2>
                        <span className="tv-panel-subtitle">
                          {isHybrid && hd.monthlyRows.length > 1 ? 'Oct, Nov & Monthly Avg (RM)' : 'Same cartons compared (RM)'}
                        </span>
                      </div>
                      <div className="tv-chart-container">
                        <Bar
                          data={compareChartData}
                          plugins={[barTotalLabelPlugin]}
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
                                ticks: { color: PALETTE.espresso, font: { size: chartFonts.tick + 1, weight: '800' } },
                                grid: { display: false },
                              },
                              y: {
                                beginAtZero: true,
                                grace: '16%',
                                ticks: {
                                  color: PALETTE.axis,
                                  font: { size: chartFonts.tick, weight: '600' },
                                  callback: (val) => formatCompactCurrency(val),
                                },
                                grid: { color: PALETTE.grid },
                              },
                            },
                          }}
                        />
                      </div>
                      {isHybrid && hd.monthlyRows.length > 1 && (
                        <div className="lg-fact-pills">
                          {hd.monthlyRows.map((m) => (
                            <span key={m.month} className="lg-fact-pill">
                              <strong>{m.label}:</strong>{' '}
                              <span className={m.diff > 0 ? 'lg-var-pos' : 'lg-var-neg'}>
                                {m.diff > 0 ? '+' : ''}{formatRM(m.diff, 0)}
                              </span>
                            </span>
                          ))}
                        </div>
                      )}
                    </div>
                  </div>

                  {/* ROW 2: HEAD-TO-HEAD TABLE + FINAL CONCLUSION */}
                  <div className="lg-grid-2">
                    <div className="lg-panel">
                      <div className="lg-panel__head">
                        <div className="lg-panel__title-wrap">
                          <h2 className="tv-panel-title">Head-to-Head</h2>
                        </div>
                        <span className="tv-panel-subtitle">✓ = Better</span>
                      </div>
                      <div className="lg-table-scroll">
                        <table className="master-data-table lg-h2h-table">
                          <thead>
                            <tr>
                              <th className="text-left">Item</th>
                              <th className="text-left">GNPM</th>
                              <th className="text-left">{shortPartner}</th>
                            </tr>
                          </thead>
                          <tbody>
                            <tr>
                              <td className="store-name-cell">Monthly Cost</td>
                              <td className={gnpmWins ? 'lg-cell-win' : ''}>
                                <strong>{formatRM(displayGnpm, 0)}</strong> ({formatRM(k.avgCostPerCtn)}/ctn)
                                {gnpmWins && <span className="lg-win-check">✓</span>}
                              </td>
                              <td className={!gnpmWins ? 'lg-cell-win' : ''}>
                                <strong>{formatRM(displayQuote, 0)}</strong> ({formatRM(quoteUnitCtn)}/ctn)
                                {!gnpmWins && <span className="lg-win-check">✓</span>}
                              </td>
                            </tr>
                            {isHybrid && (
                              <tr>
                                <td className="store-name-cell">Warehouse Stock</td>
                                <td>None (ships from Penang)</td>
                                <td className="lg-cell-win">
                                  <strong>Melaka Hub</strong> ({formatRM(schStorage, 0)}/mo)<span className="lg-win-check">✓</span>
                                </td>
                              </tr>
                            )}
                            <tr>
                              <td className="store-name-cell">Delivery Speed</td>
                              <td>
                                {k.avgTransitDays != null
                                  ? `${k.avgTransitDays.toFixed(1)} days (up to ${k.maxTransitDays || 7}d)`
                                  : '3–4 days'}
                              </td>
                              <td className="lg-cell-win">
                                <strong>1–2 days</strong> local<span className="lg-win-check">✓</span>
                              </td>
                            </tr>
                            <tr>
                              <td className="store-name-cell">Fulfilment Risk</td>
                              <td>Higher · busy trips (avg {Math.round(k.avgStopsPerTrip || 10)} stops)</td>
                              <td className="lg-cell-win">
                                <strong>Lower</strong> · local stock backup<span className="lg-win-check">✓</span>
                              </td>
                            </tr>
                            {isHybrid && (
                              <tr>
                                <td className="store-name-cell">Growth (1.5×–2×)</td>
                                <td>Needs more lorries &amp; trips</td>
                                <td className="lg-cell-win">
                                  <strong>Fills hub</strong> · cost gap shrinks<span className="lg-win-check">✓</span>
                                </td>
                              </tr>
                            )}
                            <tr>
                              <td className="store-name-cell">Terms &amp; Returns</td>
                              <td className="lg-cell-win">
                                Fixed trip · Returns incl.<span className="lg-win-check">✓</span>
                              </td>
                              <td>Diesel RM {(hd?.dieselBasePrice ?? 2.15).toFixed(2)}/L · No return rate</td>
                            </tr>
                          </tbody>
                        </table>
                      </div>
                    </div>

                    <div className="lg-panel">
                      <div className="lg-panel__head">
                        <div className="lg-panel__title-wrap">
                          <h2 className="tv-panel-title">Final Conclusion</h2>
                        </div>
                        <span className="lg-badge lg-badge--ok">
                          {gnpmWins && isHybrid
                            ? 'Dual-Partner Plan'
                            : gnpmWins
                              ? 'GNPM + Backup'
                              : `Switch to ${shortPartner}`}
                        </span>
                      </div>
                      <div className="lg-conclusion-body">
                        <ul className="lg-conclusion-list">
                          {gnpmWins ? (
                            <>
                              <li>
                                <span className="lg-dot" />
                                <span><strong>Best cost today:</strong> GNPM saves {formatRM(Math.abs(displayDiff), 0)}/mo (~{formatRM(annualImpact, 0)}/yr) with zero rent.</span>
                              </li>
                              <li>
                                <span className="lg-dot" />
                                <span><strong>Fulfilment risk:</strong> GNPM runs heavy multi-stop trips (up to {k.maxTransitDays || 7} days) — risky as a single partner.</span>
                              </li>
                              {isHybrid && (
                                <li>
                                  <span className="lg-dot" />
                                  <span><strong>Built for growth:</strong> Once volume hits 1.5×–2×, a Melaka hub stores stock and cuts delivery to 1–2 days.</span>
                                </li>
                              )}
                            </>
                          ) : (
                            <>
                              <li>
                                <span className="lg-dot" />
                                <span><strong>Lower cost &amp; faster:</strong> Saves {formatRM(Math.abs(displayDiff), 0)}/mo with 1–2 day local delivery.</span>
                              </li>
                              <li>
                                <span className="lg-dot" />
                                <span><strong>Ready for growth:</strong> Local Melaka stock supports higher production smoothly.</span>
                              </li>
                              <li>
                                <span className="lg-dot" />
                                <span><strong>Keep GNPM as backup:</strong> Use GNPM for KL/Selangor and return goods.</span>
                              </li>
                            </>
                          )}
                        </ul>

                        {isHybrid && gnpmWins && (
                          <div className="lg-reconsider-box">
                            <div className="lg-reconsider-box__title">Ask {shortPartner} to revise before signing:</div>
                            <div className="lg-reconsider-grid">
                              <span className="lg-req-chip">Min. 50–60 pallets</span>
                              <span className="lg-req-chip">Cut RM 600 unload fee</span>
                              <span className="lg-req-chip">RM 2.50 for &lt;100 ctn</span>
                              <span className="lg-req-chip">Fix diesel &amp; return terms</span>
                            </div>
                          </div>
                        )}

                        <div className="lg-conclusion-tip">
                          <strong>Next Step:</strong>{' '}
                          {gnpmWins
                            ? `Keep GNPM as main partner (~70%), negotiate ${shortPartner} on the 4 terms above, and split Southern stock once volume grows.`
                            : `Confirm ${shortPartner}’s diesel and return terms in writing, then move Southern stock while keeping GNPM as backup.`}
                        </div>
                      </div>
                    </div>
                  </div>
                </>
              )}

              {/* VIEW 2: WHAT-IF RATE SIMULATOR */}
              {compareView === 'edit' && (
                <div className="lg-quote-grid">
                  <div className="lg-panel">
                    <div className="lg-panel__head">
                      <div className="lg-panel__title-wrap">
                        <h2 className="tv-panel-title">Edit Rates</h2>
                      </div>
                      <button type="button" className="lg-btn lg-btn--ghost" onClick={handleResetSchPreset}>
                        Reset SCH
                      </button>
                    </div>
                    <div className="lg-quote-form">
                      <div className="lg-field">
                        <label>Quote Name</label>
                        <input
                          className="lg-input"
                          placeholder="e.g. SCH Logistics (23 Dec 2026)"
                          value={activeQuoteConfig.quote_name}
                          onChange={(e) => setQuoteDraft({ ...activeQuoteConfig, quote_name: e.target.value })}
                        />
                      </div>
                      <div className="lg-field">
                        <label>Company</label>
                        <input
                          className="lg-input"
                          placeholder="Company name"
                          value={activeQuoteConfig.transporter_name}
                          onChange={(e) => setQuoteDraft({ ...activeQuoteConfig, transporter_name: e.target.value })}
                        />
                      </div>
                      <div className="lg-field">
                        <label>Pricing Model</label>
                        <select
                          className="lg-input"
                          value={activeQuoteConfig.pricing_model}
                          onChange={(e) => setQuoteDraft({ ...activeQuoteConfig, pricing_model: e.target.value })}
                        >
                          <option value="hybrid">Warehouse + Delivery (3PL / SCH)</option>
                          <option value="per_ctn">Per Carton (by State)</option>
                          <option value="per_trip">Per Lorry Trip (by Route)</option>
                          <option value="per_pallet">Per Pallet (by State)</option>
                        </select>
                      </div>

                      {activeQuoteConfig.pricing_model === 'hybrid' && (
                        <>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Min. Pallets / Mo
                              <span className="lg-rate-row__hint">SCH: 100 pallets</span>
                            </div>
                            <input
                              type="number"
                              step="5"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.minPallets ?? 100}
                              onChange={(e) => updateHybridField('minPallets', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Storage (RM / plt / mo)
                              <span className="lg-rate-row__hint">SCH: RM 40</span>
                            </div>
                            <input
                              type="number"
                              step="1"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.palletMonthlyRate ?? 40}
                              onChange={(e) => updateHybridField('palletMonthlyRate', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              40&apos; Loads / Month
                              <span className="lg-rate-row__hint">Bi-weekly = 2</span>
                            </div>
                            <input
                              type="number"
                              step="0.5"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.loadsPerMonth ?? 2}
                              onChange={(e) => updateHybridField('loadsPerMonth', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Linehaul 40&apos; (RM)
                              <span className="lg-rate-row__hint">Penang → Melaka: 1,300</span>
                            </div>
                            <input
                              type="number"
                              step="50"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.linehaul40Rate ?? 1300}
                              onChange={(e) => updateHybridField('linehaul40Rate', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Inbound 40&apos; (RM)
                              <span className="lg-rate-row__hint">SCH: RM 600</span>
                            </div>
                            <input
                              type="number"
                              step="50"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.inbound40Rate ?? 600}
                              onChange={(e) => updateHybridField('inbound40Rate', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Picking &amp; POD (RM/ctn)
                              <span className="lg-rate-row__hint">SCH: RM 0.20</span>
                            </div>
                            <input
                              type="number"
                              step="0.05"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.pickingPerCtn ?? 0.2}
                              onChange={(e) => updateHybridField('pickingPerCtn', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Delivery &lt; 100 ctn
                              <span className="lg-rate-row__hint">SCH: RM 3.00</span>
                            </div>
                            <input
                              type="number"
                              step="0.10"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.tier1Rate ?? 3.0}
                              onChange={(e) => updateHybridField('tier1Rate', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Delivery 101–199 ctn
                              <span className="lg-rate-row__hint">SCH: RM 2.50</span>
                            </div>
                            <input
                              type="number"
                              step="0.10"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.tier2Rate ?? 2.5}
                              onChange={(e) => updateHybridField('tier2Rate', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              Delivery 200+ ctn
                              <span className="lg-rate-row__hint">SCH: RM 2.00</span>
                            </div>
                            <input
                              type="number"
                              step="0.10"
                              className="lg-input lg-input--num"
                              value={activeQuoteConfig.rates.tier3Rate ?? 2.0}
                              onChange={(e) => updateHybridField('tier3Rate', Number(e.target.value) || 0)}
                            />
                          </div>
                          <div className="lg-field">
                            <label>Tier Basis</label>
                            <select
                              className="lg-input"
                              value={activeQuoteConfig.rates.tierBasis || 'outlet_drop'}
                              onChange={(e) => updateHybridField('tierBasis', e.target.value)}
                            >
                              <option value="outlet_drop">Per Outlet Drop</option>
                              <option value="po_line">Per PO Line</option>
                            </select>
                          </div>
                        </>
                      )}

                      {activeQuoteConfig.pricing_model === 'per_ctn' &&
                        analytics.byState.map((s) => (
                          <div key={s.state} className="lg-rate-row">
                            <div className="lg-rate-row__label">
                              {s.state} (RM/ctn)
                              <span className="lg-rate-row__hint">GNPM: RM {s.avgCostPerCtn.toFixed(2)}</span>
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
                              <span className="lg-rate-row__hint">GNPM: RM {r.avgCostPerLorry.toFixed(0)}</span>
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
                              {s.state} (RM/plt)
                              <span className="lg-rate-row__hint">1 plt ≈ {k.avgCtnPerPallet.toFixed(0)} ctn</span>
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
                            title="GNPM Total"
                            value={formatRM(comparison.totalActual, 0)}
                            subtitle={`${formatRM(k.avgCostPerCtn)} / ctn`}
                            status="primary"
                          />
                          <KpiCard
                            title={`${shortPartner}`}
                            value={formatRM(comparison.totalQuoted, 0)}
                            subtitle={`${formatRM(quoteUnitCtn)} / ctn`}
                            status="neutral"
                          />
                          <KpiCard
                            title={comparison.savings >= 0 ? 'Savings' : 'Extra Cost'}
                            value={formatRM(Math.abs(comparison.savings), 0)}
                            badge={comparison.savings >= 0 ? 'Cheaper' : 'Costlier'}
                            status={comparison.savings >= 0 ? 'success' : 'danger'}
                          />
                          <KpiCard
                            title="Difference"
                            value={`${comparison.netDiff > 0 ? '+' : ''}${comparison.netDiffPct.toFixed(1)}%`}
                            subtitle={comparison.netDiff <= 0 ? 'Lower than GNPM' : 'Higher than GNPM'}
                            status={comparison.netDiff <= 0 ? 'success' : 'danger'}
                          />
                        </div>

                        <div className="tv-chart-box lg-chart-card">
                          <div className="tv-panel-header">
                            <h2 className="tv-panel-title">Live Simulation</h2>
                            <span className="tv-panel-subtitle">Updates as you edit rates</span>
                          </div>
                          <div className="tv-chart-container">
                            <Bar
                              data={compareChartData}
                              plugins={[barTotalLabelPlugin]}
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
                                    ticks: { color: PALETTE.espresso, font: { size: chartFonts.tick, weight: '700' } },
                                    grid: { display: false },
                                  },
                                  y: {
                                    beginAtZero: true,
                                    grace: '16%',
                                    ticks: { color: PALETTE.axis, font: { size: chartFonts.tick, weight: '600' }, callback: (val) => formatCompactCurrency(val) },
                                    grid: { color: PALETTE.grid },
                                  },
                                },
                              }}
                            />
                          </div>
                        </div>

                        <div className="lg-panel">
                          <div className="lg-panel__head">
                            <h2 className="tv-panel-title">Breakdown by State</h2>
                          </div>
                          <div className="lg-table-scroll">
                            <table className="master-data-table">
                              <thead>
                                <tr>
                                  <th className="text-left">State / Route</th>
                                  <th className="text-right">GNPM</th>
                                  <th className="text-right">{shortPartner}</th>
                                  <th className="text-right">Difference</th>
                                </tr>
                              </thead>
                              <tbody>
                                {comparison.breakdownRows.map((row) => (
                                  <tr key={row.label}>
                                    <td className="store-name-cell">{row.label}</td>
                                    <td className="text-right font-mono">{formatRM(row.actualCost)}</td>
                                    <td className="text-right font-mono font-bold">{formatRM(row.quotedCost)}</td>
                                    <td className={`text-right font-mono font-bold ${row.diff <= 0 ? 'lg-var-neg' : 'lg-var-pos'}`}>
                                      {row.diff > 0 ? '+' : ''}{formatRM(row.diff)} ({row.diff > 0 ? '+' : ''}{row.diffPct.toFixed(1)}%)
                                    </td>
                                  </tr>
                                ))}
                              </tbody>
                              <tfoot>
                                <tr>
                                  <td>TOTAL</td>
                                  <td className="text-right font-mono">{formatRM(comparison.totalActual)}</td>
                                  <td className="text-right font-mono">{formatRM(comparison.totalQuoted)}</td>
                                  <td className={`text-right font-mono ${comparison.netDiff <= 0 ? 'lg-var-neg' : 'lg-var-pos'}`}>
                                    {comparison.netDiff > 0 ? '+' : ''}{formatRM(comparison.netDiff)} ({comparison.netDiff > 0 ? '+' : ''}{comparison.netDiffPct.toFixed(1)}%)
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
            </div>
          );
        })()}

        {/* ==================== PAGE 3: OUTLETS ==================== */}
        {subTab === 'outlets' && (
          <>
            <div className="tv-chart-box lg-chart-card">
              <div className="tv-panel-header">
                <h2 className="tv-panel-title">
                  Top 10 {outletGroupBy === 'chain' ? 'Chains' : outletGroupBy === 'area' ? 'Areas' : 'Outlets'} by Spend
                </h2>
                <div className="lg-seg">
                  <button type="button" className={outletGroupBy === 'outlet' ? 'active' : ''} onClick={() => setOutletGroupBy('outlet')}>Outlets</button>
                  <button type="button" className={outletGroupBy === 'chain' ? 'active' : ''} onClick={() => setOutletGroupBy('chain')}>Chains</button>
                  <button type="button" className={outletGroupBy === 'area' ? 'active' : ''} onClick={() => setOutletGroupBy('area')}>Areas</button>
                </div>
              </div>
              <div className="tv-chart-container">
                <Bar
                  data={topOutletsChartData.data}
                  plugins={[barTotalLabelPlugin]}
                  options={{
                    indexAxis: 'y',
                    responsive: true,
                    maintainAspectRatio: false,
                    resizeDelay: 80,
                    layout: { padding: { right: 64 } },
                    plugins: {
                      legend: { display: false },
                      barTotalLabelPlugin: { customLabels: topOutletsChartData.labels },
                      tooltip: { ...baseTooltip, callbacks: { label: (ctx) => `Spend: ${formatRM(ctx.parsed.x)}` } },
                    },
                    scales: {
                      x: {
                        beginAtZero: true,
                        ticks: { color: PALETTE.axis, font: { size: chartFonts.tick, weight: '600' }, callback: (val) => formatCompactCurrency(val) },
                        grid: { color: PALETTE.grid },
                      },
                      y: {
                        ticks: { color: PALETTE.espresso, font: { size: chartFonts.tick, weight: '700' } },
                        grid: { display: false },
                      },
                    },
                  }}
                />
              </div>
            </div>

            <div className="lg-panel">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">
                    {outletGroupBy === 'chain' ? 'Customer Chains' : outletGroupBy === 'area' ? 'Areas' : 'Outlets'} ({outletRows.length})
                  </h2>
                </div>
                <div className="lg-panel__controls">
                  <input
                    type="text"
                    className="lg-search"
                    placeholder="Search…"
                    value={outletSearch}
                    onChange={(e) => setOutletSearch(e.target.value)}
                  />
                  <select className="lg-select" value={outletSort} onChange={(e) => setOutletSort(e.target.value)}>
                    <option value="cost">Highest Spend</option>
                    <option value="ctn">Most Cartons</option>
                    <option value="costPerCtn">Highest RM/Ctn</option>
                    <option value="deliveries">Most Trips</option>
                  </select>
                </div>
              </div>
              <div className="lg-table-scroll lg-table-scroll--bounded">
                <table className="master-data-table">
                  <thead>
                    <tr>
                      <th className="text-right">#</th>
                      {outletGroupBy === 'outlet' && (
                        <>
                          <th className="text-left">Outlet</th>
                          <th className="text-left">Chain</th>
                          <th className="text-left">State</th>
                        </>
                      )}
                      {outletGroupBy === 'chain' && (
                        <>
                          <th className="text-left">Chain</th>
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
                      <th className="text-right">Spend</th>
                      {outletGroupBy !== 'area' && <th className="text-right">Share</th>}
                      <th className="text-right">Cartons</th>
                      <th className="text-right">RM / Ctn</th>
                      <th className="text-right">Trips</th>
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
                            <td><span className={stateBadgeClass(row.state)}>{row.state}</span></td>
                          </>
                        )}
                        {outletGroupBy === 'chain' && (
                          <>
                            <td className="store-name-cell">{row.chain}</td>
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
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td colSpan={outletGroupBy === 'outlet' ? 4 : outletGroupBy === 'chain' ? 2 : 3}>TOTAL ({outletRows.length})</td>
                      {outletGroupBy !== 'outlet' && <td className="text-right font-mono">{outletTotals.uniqueOutlets}</td>}
                      <td className="text-right font-mono">{formatRM(outletTotals.cost)}</td>
                      {outletGroupBy !== 'area' && <td className="text-right font-mono">{outletTotals.sharePct.toFixed(1)}%</td>}
                      <td className="text-right font-mono">{formatNumber(outletTotals.ctn)}</td>
                      <td className="text-right font-mono">{formatRM(outletTotals.avgCostPerCtn)}</td>
                      <td className="text-right font-mono">{outletTotals.trips}</td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          </>
        )}

        {/* ==================== PAGE 4: ROUTES ==================== */}
        {subTab === 'routes' && (
          <>
            <div className="lg-panel">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">Routes ({analytics.byRoute.length})</h2>
                  <span className="tv-panel-subtitle">Average load &amp; cost per route</span>
                </div>
              </div>
              <div className="lg-table-scroll">
                <table className="master-data-table">
                  <thead>
                    <tr>
                      <th className="text-left">Route</th>
                      <th className="text-right">Trips</th>
                      <th className="text-right">RM / Lorry</th>
                      <th className="text-right">Avg Ctn</th>
                      <th className="text-right">RM / Ctn</th>
                      <th className="text-right">Selected Spend</th>
                    </tr>
                  </thead>
                  <tbody>
                    {analytics.byRoute.map((r) => (
                      <tr key={r.route}>
                        <td className="store-name-cell">{r.route}</td>
                        <td className="text-right font-mono">{r.trips}</td>
                        <td className="text-right font-mono">{formatRM(r.avgCostPerLorry, 0)}</td>
                        <td className="text-right font-mono">{r.avgCtnPerLorry.toFixed(0)}</td>
                        <td className="text-right font-mono font-bold">{formatRM(r.avgCostPerCtn)}</td>
                        <td className="text-right font-mono font-bold">{formatRM(r.selectedCost)}</td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td>TOTAL / AVG</td>
                      <td className="text-right font-mono">{routeTotals.trips}</td>
                      <td className="text-right font-mono">{formatRM(k.avgCostPerLorry, 0)}</td>
                      <td className="text-right font-mono">{routeTotals.avgCtnPerLorry.toFixed(0)}</td>
                      <td className="text-right font-mono">{formatRM(routeTotals.avgCostPerCtn)}</td>
                      <td className="text-right font-mono">{formatRM(routeTotals.selectedCost)}</td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>

            <div className="lg-panel">
              <div className="lg-panel__head">
                <div className="lg-panel__title-wrap">
                  <h2 className="tv-panel-title">By Lorry Plate ({analytics.byVehicle.length})</h2>
                  <span className="tv-panel-subtitle">Fleet utilization</span>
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
                      <th className="text-right">Avg Pallets</th>
                      <th className="text-right">RM / Ctn</th>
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
          </>
        )}

        {/* ==================== PAGE 5: INVOICES ==================== */}
        {subTab === 'invoices' && (
          <div className="lg-panel">
            <div className="lg-panel__head">
              <div className="lg-panel__title-wrap">
                <h2 className="tv-panel-title">Invoices ({invoiceTableRows.length})</h2>
                <span className="tv-panel-subtitle">Click a row to inspect outlets</span>
              </div>
              <div className="lg-panel__controls">
                <input
                  type="text"
                  className="lg-search"
                  placeholder="Search inv #, route, outlet…"
                  value={invoiceSearch}
                  onChange={(e) => setInvoiceSearch(e.target.value)}
                />
                <div className="lg-seg">
                  <button type="button" className={invoiceFilter === 'all' ? 'active' : ''} onClick={() => setInvoiceFilter('all')}>All ({analytics.matchedInvoices.length})</button>
                  <button type="button" className={invoiceFilter === 'pure' ? 'active' : ''} onClick={() => setInvoiceFilter('pure')}>Direct ({k.pureTripsCount})</button>
                  <button type="button" className={invoiceFilter === 'shared' ? 'active' : ''} onClick={() => setInvoiceFilter('shared')}>Shared ({k.sharedTripsCount})</button>
                  <button type="button" className={invoiceFilter === 'returns' ? 'active' : ''} onClick={() => setInvoiceFilter('returns')}>Returns ({analytics.returns.count})</button>
                  <button type="button" className={invoiceFilter === 'excluded' ? 'active' : ''} onClick={() => setInvoiceFilter('excluded')}>Excluded ({analytics.excluded.invoiceCount})</button>
                </div>
              </div>
            </div>
            <div className="lg-table-scroll lg-table-scroll--bounded">
              <table className="master-data-table">
                <thead>
                  <tr>
                    <th className="text-left">Inv #</th>
                    <th className="text-left">Date</th>
                    <th className="text-left">Route</th>
                    <th className="text-left">States</th>
                    <th className="text-right">Full Bill</th>
                    <th className="text-right">Full Ctn</th>
                    <th className="text-right">RM / Ctn</th>
                    <th className="text-right">Southern Cost</th>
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
                          <td className="text-right font-mono">{formatRM(inv.invoice_amount, 0)}</td>
                          <td className="text-right font-mono">{formatNumber(inv.total_ctn)}</td>
                          <td className="text-right font-mono font-bold">{formatRM(inv.cost_per_ctn)}</td>
                          <td className="text-right font-mono font-bold">
                            {inv.selected_cost != null ? formatRM(inv.selected_cost) : '-'}
                          </td>
                          <td>
                            {inv.has_gdn && inv.has_wmd_table ? (
                              <span className="lg-badge lg-badge--ok">Full</span>
                            ) : (
                              <span className="lg-badge lg-badge--warn">
                                {!inv.has_gdn ? 'No GDN' : 'No Table'}
                              </span>
                            )}
                          </td>
                        </tr>
                        {isOpen && (
                          <tr className="lg-inv-detail">
                            <td colSpan={9}>
                              <div className="lg-inv-meta">
                                <span>Plate: <strong>{inv.vehicle_no || '-'}</strong></span>
                                <span>Driver: <strong>{inv.driver_name || '-'}</strong></span>
                                <span>Pallets: <strong>{inv.total_pallets ?? '-'}</strong></span>
                                <span>Transit: <strong>{inv.transit_days != null ? `${inv.transit_days} days` : '-'}</strong></span>
                              </div>
                              {lineItems.length > 0 && (
                                <div className="lg-table-scroll">
                                  <table className="master-data-table">
                                    <thead>
                                      <tr>
                                        <th className="text-left">Outlet</th>
                                        <th className="text-left">State</th>
                                        <th className="text-left">PO No</th>
                                        <th className="text-right">Cartons</th>
                                        <th className="text-right">Cost</th>
                                        <th className="text-left">Tag</th>
                                      </tr>
                                    </thead>
                                    <tbody>
                                      {lineItems.map((it) => {
                                        const isExclRow = Boolean(it.is_excluded);
                                        const inScope = !isExclRow && selectedStates.includes(it.state);
                                        return (
                                          <tr key={it.id || `${it.seq}-${it.outlet_name}`} style={{ opacity: inScope ? 1 : 0.48 }}>
                                            <td className="store-name-cell">{it.outlet_name}</td>
                                            <td><span className={stateBadgeClass(it.state)}>{it.state}</span></td>
                                            <td className="font-mono">{it.po_no || '-'}</td>
                                            <td className="text-right font-mono">{formatNumber(it.ctn)}</td>
                                            <td className="text-right font-mono font-bold">{formatRM(it.allocated_cost)}</td>
                                            <td>
                                              {isExclRow && <span className="lg-badge lg-badge--warn">Excluded</span>}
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
                    <td className="text-right font-mono">{formatRM(invoiceTotals.fullAmt, 0)}</td>
                    <td className="text-right font-mono">{formatNumber(invoiceTotals.fullCtn)}</td>
                    <td className="text-right font-mono">{formatRM(invoiceTotals.avgCostPerCtn)}</td>
                    <td className="text-right font-mono">{invoiceTotals.hasSelected ? formatRM(invoiceTotals.selAmt) : '-'}</td>
                    <td />
                  </tr>
                </tfoot>
              </table>
            </div>
          </div>
        )}
        {/* ==================== PAGE 6: AI ADVISOR ==================== */}
        {subTab === 'advisor' && (
          <LogisticsAdvisor
            currentUserEmail={currentUserEmail}
            selectedMonth={selectedMonth}
            selectedStates={selectedStates}
            activeQuoteConfig={activeQuoteConfig}
            comparison={comparison}
          />
        )}
      </div>
    </div>
  );
}

export default LogisticsDashboard;
