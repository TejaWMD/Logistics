// src/utils/exportLogisticsExcel.js
// Exports detailed Logistics breakdown (Summary, State, Outlets, Chains, Routes, Vehicles, Invoices) to XLSX.

import ExcelJS from 'exceljs';
import { formatLogisticsMonth } from './fetchLogistics';

const NAVY_HEADER = {
  type: 'pattern',
  pattern: 'solid',
  fgColor: { argb: 'FF0A387D' },
};

const LIGHT_ACCENT = {
  type: 'pattern',
  pattern: 'solid',
  fgColor: { argb: 'FFE6EEFB' },
};

const WHITE_BOLD = { name: 'Calibri', size: 11, bold: true, color: { argb: 'FFFFFFFF' } };
const NAVY_BOLD = { name: 'Calibri', size: 11, bold: true, color: { argb: 'FF072B61' } };

function styleHeaderRow(ws, rowIdx = 1) {
  const row = ws.getRow(rowIdx);
  row.height = 24;
  row.eachCell((cell) => {
    cell.fill = NAVY_HEADER;
    cell.font = WHITE_BOLD;
    cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
  });
  ws.views = [{ state: 'frozen', ySplit: rowIdx }];
}

function autoFitColumns(ws, minWidth = 10, maxWidth = 42) {
  ws.columns.forEach((col) => {
    let maxLen = minWidth;
    col.eachCell({ includeEmpty: false }, (cell) => {
      const val = cell.value == null ? '' : String(cell.value);
      maxLen = Math.max(maxLen, val.length + 3);
    });
    col.width = Math.min(maxWidth, maxLen);
  });
}

export async function exportLogisticsWorkbook({
  analytics,
  selectedMonth = 'ALL',
  selectedStates = [],
  transporterLabel = 'All Transporters',
}) {
  if (!analytics) return;

  const wb = new ExcelJS.Workbook();
  wb.creator = 'WMD Logistics Dashboard';
  wb.created = new Date();

  const monthLabel = selectedMonth === 'ALL' ? 'All Months' : formatLogisticsMonth(selectedMonth);
  const statesLabel = selectedStates.join(', ');

  // Sheet 1: Executive Summary & State Benchmark
  const wsSummary = wb.addWorksheet('Summary');
  wsSummary.addRow(['WMD Logistics Cost Breakdown', monthLabel, transporterLabel, statesLabel]);
  wsSummary.getRow(1).font = { name: 'Calibri', size: 13, bold: true, color: { argb: 'FF072B61' } };
  wsSummary.addRow([]);
  wsSummary.addRow(['Metric', 'Value']);
  styleHeaderRow(wsSummary, 3);

  const k = analytics.kpis;
  const kpiRows = [
    ['Total Outbound Spend (RM)', Number(k.totalAllocatedCost.toFixed(2))],
    ['Total Cartons (Outbound)', k.totalSelectedCtn],
    ['Avg Cost / Carton (RM)', Number(k.avgCostPerCtn.toFixed(2))],
    ['Outbound Lorry Trips (Total / Pure / Shared)', `${k.totalTrips} (${k.pureTripsCount} Pure / ${k.sharedTripsCount} Shared)`],
    ['Avg Cartons / Lorry (Full Load)', Number(k.avgCtnPerLorry.toFixed(1))],
    ['Median / Min / Max Cartons / Lorry', `${k.medianCtnPerLorry.toFixed(0)} / ${k.minCtnPerLorry} / ${k.maxCtnPerLorry}`],
    ['Avg Cost / Lorry (RM)', Number(k.avgCostPerLorry.toFixed(2))],
    ['Avg Drops / Lorry', Number(k.avgDropsPerLorry.toFixed(1))],
    ['Avg Pallets / Lorry', Number(k.avgPalletsPerLorry.toFixed(1))],
    ['Avg Cartons / Pallet', Number(k.avgCtnPerPallet.toFixed(1))],
    ['Avg Cost / Pallet (RM)', Number(k.avgCostPerPallet.toFixed(2))],
    ['Avg Transit Lead Time (Days)', k.avgTransitDays != null ? Number(k.avgTransitDays.toFixed(1)) : '-'],
    ['Goods Value Covered (RM, excl. consignment)', Number(k.totalGoodsValue.toFixed(2))],
    ['Freight % of Goods Value', k.freightPctOfValue != null ? `${k.freightPctOfValue.toFixed(2)}%` : '-'],
    ['Returns (Separate) — Spend (RM)', Number(analytics.returns.totalCost.toFixed(2))],
    ['Returns (Separate) — Cartons', analytics.returns.totalCtn],
    ['Excluded (99 Speedmart / Eco Shop) — Invoices', analytics.excluded.invoiceCount],
    ['Excluded (99 Speedmart / Eco Shop) — Spend (RM)', Number(analytics.excluded.totalCost.toFixed(2))],
  ];
  kpiRows.forEach((r) => wsSummary.addRow(r));

  wsSummary.addRow([]);
  const stateStart = wsSummary.rowCount + 1;
  wsSummary.addRow([
    'State',
    'Spend (RM)',
    'Spend %',
    'Cartons',
    'Avg Cost/CTN (RM)',
    'Trips',
    'Unique Outlets',
    'Areas',
    'Goods Value (RM)',
    'Freight %',
  ]);
  styleHeaderRow(wsSummary, stateStart);
  analytics.byState.forEach((s) => {
    wsSummary.addRow([
      s.state,
      Number(s.cost.toFixed(2)),
      Number(s.costSharePct.toFixed(1)),
      s.ctn,
      Number(s.avgCostPerCtn.toFixed(2)),
      s.trips,
      s.uniqueOutlets,
      s.uniqueAreas,
      Number(s.goodsValue.toFixed(2)),
      s.freightPctOfValue != null ? Number(s.freightPctOfValue.toFixed(2)) : null,
    ]);
  });
  autoFitColumns(wsSummary);

  // Sheet 2: Outlet Breakdown
  const wsOutlets = wb.addWorksheet('Outlets');
  wsOutlets.addRow([
    'Rank',
    'Outlet',
    'Customer Chain',
    'Area',
    'State',
    'Allocated Cost (RM)',
    'Share %',
    'Cartons',
    'Avg Cost/CTN (RM)',
    'Deliveries',
    'Avg CTN/Drop',
    'Goods Value (RM)',
    'Freight %',
    'Urgent Lines',
  ]);
  styleHeaderRow(wsOutlets, 1);
  analytics.byOutlet.forEach((o, i) => {
    wsOutlets.addRow([
      i + 1,
      o.outlet,
      o.chain,
      o.area,
      o.state,
      Number(o.cost.toFixed(2)),
      Number(o.costSharePct.toFixed(1)),
      o.ctn,
      Number(o.avgCostPerCtn.toFixed(2)),
      o.deliveries,
      Number(o.avgCtnPerDelivery.toFixed(1)),
      Number(o.goodsValue.toFixed(2)),
      o.freightPctOfValue != null ? Number(o.freightPctOfValue.toFixed(2)) : null,
      o.urgentLines,
    ]);
  });
  autoFitColumns(wsOutlets);

  // Sheet 3: Customer Chains
  const wsChains = wb.addWorksheet('Customer Chains');
  wsChains.addRow([
    'Rank',
    'Customer Chain',
    'States',
    'Outlets',
    'Allocated Cost (RM)',
    'Share %',
    'Cartons',
    'Avg Cost/CTN (RM)',
    'Trips',
    'Goods Value (RM)',
    'Freight %',
  ]);
  styleHeaderRow(wsChains, 1);
  analytics.byChain.forEach((c, i) => {
    wsChains.addRow([
      i + 1,
      c.chain,
      c.states.join(', '),
      c.uniqueOutlets,
      Number(c.cost.toFixed(2)),
      Number(c.costSharePct.toFixed(1)),
      c.ctn,
      Number(c.avgCostPerCtn.toFixed(2)),
      c.trips,
      Number(c.goodsValue.toFixed(2)),
      c.freightPctOfValue != null ? Number(c.freightPctOfValue.toFixed(2)) : null,
    ]);
  });
  autoFitColumns(wsChains);

  // Sheet 4: Routes & Vehicles
  const wsRoutes = wb.addWorksheet('Routes & Lorries');
  wsRoutes.addRow([
    'Route',
    'Scope',
    'Trips',
    'Lorry Rate (RM)',
    'Full Avg CTN/Lorry',
    'Selected Spend (RM)',
    'Selected CTN',
    'Avg Cost/CTN (RM)',
    'Min Cost/CTN',
    'Max Cost/CTN',
    'Avg Drops/Lorry',
    'Avg Pallets/Lorry',
  ]);
  styleHeaderRow(wsRoutes, 1);
  analytics.byRoute.forEach((r) => {
    wsRoutes.addRow([
      r.route,
      r.isPureSouthern ? 'Pure' : 'Shared',
      r.trips,
      r.tripRates.join(' / '),
      Number(r.avgCtnPerLorry.toFixed(1)),
      Number(r.selectedCost.toFixed(2)),
      r.selectedCtn,
      Number(r.avgCostPerCtn.toFixed(2)),
      Number(r.minCostPerCtn.toFixed(2)),
      Number(r.maxCostPerCtn.toFixed(2)),
      Number(r.avgDropsPerLorry.toFixed(1)),
      r.avgPalletsPerLorry != null ? Number(r.avgPalletsPerLorry.toFixed(1)) : null,
    ]);
  });
  wsRoutes.addRow([]);
  const vehRow = wsRoutes.rowCount + 1;
  wsRoutes.addRow([
    'Vehicle No',
    'Driver(s)',
    'Trips',
    'Full Cost (RM)',
    'Full CTN',
    'Avg CTN/Trip',
    'Avg Cost/CTN',
    'Avg Pallets/Trip',
    'Avg Drops/Trip',
  ]);
  styleHeaderRow(wsRoutes, vehRow);
  analytics.byVehicle.forEach((v) => {
    wsRoutes.addRow([
      v.vehicleNo,
      v.drivers.join(', '),
      v.trips,
      Number(v.fullCost.toFixed(2)),
      v.fullCtn,
      Number(v.avgCtnPerTrip.toFixed(1)),
      Number(v.avgCostPerCtn.toFixed(2)),
      v.avgPalletsPerTrip != null ? Number(v.avgPalletsPerTrip.toFixed(1)) : null,
      Number(v.avgDropsPerTrip.toFixed(1)),
    ]);
  });
  autoFitColumns(wsRoutes);

  // Sheet 5: Invoices
  const wsInv = wb.addWorksheet('Invoices');
  wsInv.addRow([
    'Invoice No',
    'Date',
    'Route',
    'States',
    'Full Amount (RM)',
    'Full CTN',
    'Cost/CTN (RM)',
    'Selected Spend (RM)',
    'Selected CTN',
    'Drops',
    'Pallets',
    'Vehicle No',
    'Driver',
    'Transit Days',
    'GDN',
    'WMD Table',
    'Audit Notes',
  ]);
  styleHeaderRow(wsInv, 1);
  analytics.matchedInvoices.forEach((inv) => {
    wsInv.addRow([
      inv.invoice_no,
      inv.invoice_date,
      inv.route_details,
      inv.matched_states.join(', '),
      Number(inv.invoice_amount.toFixed(2)),
      inv.total_ctn,
      Number(inv.cost_per_ctn.toFixed(2)),
      Number(inv.selected_cost.toFixed(2)),
      inv.selected_ctn,
      inv.location_count,
      inv.total_pallets ?? '',
      inv.vehicle_no ?? '',
      inv.driver_name ?? '',
      inv.transit_days ?? '',
      inv.has_gdn ? 'Yes' : 'Missing',
      inv.has_wmd_table ? 'Yes' : 'Missing',
      inv.audit_notes ?? '',
    ]);
  });
  autoFitColumns(wsInv);

  // Apply light highlight to summary title
  wsSummary.getRow(1).eachCell((c) => {
    c.fill = LIGHT_ACCENT;
    c.font = NAVY_BOLD;
  });

  const buffer = await wb.xlsx.writeBuffer();
  const blob = new Blob([buffer], {
    type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `WMD_Logistics_${selectedMonth}_${selectedStates.join('_').replace(/\s+/g, '')}.xlsx`;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}
