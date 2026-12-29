// src/utils/exportComparisonPdf.js
// Generates a clean, simple, easy-to-read 1-page A4 PDF comparing GNPM vs SCH Logistics.

import { jsPDF } from 'jspdf';
import { formatLogisticsMonth, formatRM, formatNumber } from './fetchLogistics';

const C = {
  espresso: [54, 22, 9],      // #361609
  mahogany: [90, 19, 1],      // #5a1301
  chestnut: [101, 55, 5],     // #653705
  sienna: [139, 47, 0],       // #8b2f00
  copper: [191, 99, 7],       // #bf6307
  bronze: [163, 113, 50],     // #a37132
  gold: [225, 159, 72],       // #e19f48
  camel: [188, 155, 114],     // #bc9b72
  sand: [220, 194, 167],      // #dcc2a7
  ivory: [252, 250, 247],     // #fcfaf7
  tint: [245, 239, 231],      // #f5efe7
  winBg: [247, 238, 223],     // #f7eedf
  muted: [124, 91, 62],       // #7c5b3e
  white: [255, 255, 255],
};

function setFill(doc, rgb) {
  doc.setFillColor(rgb[0], rgb[1], rgb[2]);
}

function setStroke(doc, rgb) {
  doc.setDrawColor(rgb[0], rgb[1], rgb[2]);
}

function setText(doc, rgb) {
  doc.setTextColor(rgb[0], rgb[1], rgb[2]);
}

function safePdfText(text) {
  return String(text ?? '')
    .replace(/→/g, 'to')
    .replace(/≤/g, '<=')
    .replace(/≥/g, '>=')
    .replace(/✓/g, '')
    .replace(/•/g, '|');
}

export function exportComparisonPdf({
  analytics,
  comparison,
  quoteConfig,
  selectedMonth = 'ALL',
  selectedStates = [],
}) {
  if (!analytics || !comparison) return;

  const doc = new jsPDF({ orientation: 'portrait', unit: 'mm', format: 'a4' });
  const pageW = 210;
  const margin = 15;
  const contentW = pageW - margin * 2; // 180mm

  const k = analytics.kpis;
  const hd = comparison.hybridDetail || null;
  const isHybrid = quoteConfig?.pricing_model === 'hybrid' && Boolean(hd);
  const partnerRaw = quoteConfig?.transporter_name || 'SCH Logistics';
  const partner = /sch/i.test(partnerRaw) ? 'SCH Logistics' : partnerRaw;
  const partnerShort = /sch/i.test(partnerRaw) ? 'SCH' : partner.slice(0, 12);

  const gnpmWins = comparison.netDiff > 0.5;
  const displayGnpm = isHybrid ? hd.monthlyGnpm : comparison.totalActual;
  const displayQuote = isHybrid ? hd.monthlySch : comparison.totalQuoted;
  const displayDiff = isHybrid ? hd.monthlyDiff : comparison.netDiff;
  const periodUnit = isHybrid ? 'per month' : selectedMonth === 'ALL' ? 'total' : formatLogisticsMonth(selectedMonth);
  const quoteUnitCtn = k.totalSelectedCtn > 0 ? comparison.totalQuoted / k.totalSelectedCtn : 0;
  const annualImpact = isHybrid
    ? Math.abs(hd.annualDiff)
    : Math.abs(comparison.netDiff * (selectedMonth === 'ALL' ? 6 : 12));

  const periodLabel =
    selectedMonth === 'ALL'
      ? hd && hd.monthlyRows.length > 1
        ? `${hd.monthlyRows[0].label} - ${hd.monthlyRows[hd.monthlyRows.length - 1].label} Avg`
        : 'All Months'
      : formatLogisticsMonth(selectedMonth);
  const statesLabel =
    selectedStates.length === 3 ? 'Johor, Negeri Sembilan & Melaka' : selectedStates.join(', ');
  const todayStr = new Date().toLocaleDateString('en-MY', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });

  // Clean white page
  setFill(doc, C.white);
  doc.rect(0, 0, pageW, 297, 'F');

  // =========================================================================
  // 1. SIMPLE HEADER BAND (y: 0 -> 26mm)
  // =========================================================================
  setFill(doc, C.espresso);
  doc.rect(0, 0, pageW, 24.5, 'F');
  setFill(doc, C.gold);
  doc.rect(0, 24.5, pageW, 1.4, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8);
  doc.text('WEST MALAYAN GROUP  |  LOGISTICS COMPARISON', margin, 8.5);

  setText(doc, C.white);
  doc.setFontSize(16.5);
  doc.text(`GNPM vs. ${partner}`, margin, 16.5);

  setText(doc, C.sand);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(8.2);
  doc.text(`${statesLabel}  |  Excl. 99 Speedmart & Eco Shop`, margin, 21.8);

  setText(doc, C.white);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9);
  doc.text(periodLabel, pageW - margin, 12.5, { align: 'right' });

  setText(doc, C.sand);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(8);
  doc.text(
    `~${formatNumber(isHybrid ? hd.avgMonthlyCtn : k.totalSelectedCtn, 0)} cartons${isHybrid ? ' / month' : ''}`,
    pageW - margin,
    18.2,
    { align: 'right' }
  );

  // =========================================================================
  // 2. CLEAR RECOMMENDATION BANNER (y: 32 -> 64mm)
  // =========================================================================
  let y = 32;
  const verdictH = 31;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.35);
  doc.roundedRect(margin, y, contentW, verdictH, 3.5, 3.5, 'FD');

  setFill(doc, C.espresso);
  doc.roundedRect(margin, y, 2.8, verdictH, 1.4, 1.4, 'F');

  // Pill
  const pillLabel = gnpmWins ? 'BEST CHOICE: STAY WITH GNPM' : `BEST CHOICE: ${partnerShort.toUpperCase()}`;
  setFill(doc, C.espresso);
  doc.roundedRect(margin + 6.5, y + 4.5, 58, 6, 3, 3, 'F');
  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.2);
  doc.text(pillLabel, margin + 35.5, y + 8.5, { align: 'center' });

  // Main answer
  setText(doc, C.espresso);
  doc.setFontSize(14);
  doc.text(
    gnpmWins
      ? `Save ${formatRM(Math.abs(displayDiff), 0)} ${periodUnit}`
      : `Save ${formatRM(Math.abs(displayDiff), 0)} ${periodUnit}`,
    margin + 6.5,
    y + 18
  );

  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(9);
  doc.text(
    `~${formatRM(annualImpact, 0)} saved per year  (${partnerShort} is ${comparison.netDiff > 0 ? '+' : ''}${comparison.netDiffPct.toFixed(1)}% ${comparison.netDiff > 0 ? 'higher' : 'lower'})`,
    margin + 6.5,
    y + 25.2
  );

  // Two clean price tiles on right
  const tileW = 39;
  const tileH = 22.5;
  const tileY = y + 4.2;
  const tile2X = pageW - margin - tileW - 4;
  const tile1X = tile2X - tileW - 3.5;

  // GNPM Tile
  setFill(doc, gnpmWins ? C.espresso : C.white);
  setStroke(doc, gnpmWins ? C.espresso : C.camel);
  doc.roundedRect(tile1X, tileY, tileW, tileH, 2.5, 2.5, 'FD');
  setText(doc, gnpmWins ? C.gold : C.muted);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.2);
  doc.text(gnpmWins ? 'GNPM  (BEST)' : 'GNPM', tile1X + 3.2, tileY + 5.5);
  setText(doc, gnpmWins ? C.white : C.espresso);
  doc.setFontSize(12);
  doc.text(formatRM(displayGnpm, 0), tile1X + 3.2, tileY + 13);
  setText(doc, gnpmWins ? C.sand : C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.5);
  doc.text(`${formatRM(k.avgCostPerCtn)} / carton`, tile1X + 3.2, tileY + 18.8);

  // SCH Tile
  setFill(doc, !gnpmWins ? C.espresso : C.white);
  setStroke(doc, !gnpmWins ? C.espresso : C.camel);
  doc.roundedRect(tile2X, tileY, tileW, tileH, 2.5, 2.5, 'FD');
  setText(doc, !gnpmWins ? C.gold : C.mahogany);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.2);
  doc.text(
    `${partnerShort.toUpperCase()}  (${comparison.netDiff > 0 ? '+' : ''}${comparison.netDiffPct.toFixed(0)}%)`,
    tile2X + 3.2,
    tileY + 5.5
  );
  setText(doc, !gnpmWins ? C.white : C.espresso);
  doc.setFontSize(12);
  doc.text(formatRM(displayQuote, 0), tile2X + 3.2, tileY + 13);
  setText(doc, !gnpmWins ? C.sand : C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.5);
  doc.text(`${formatRM(quoteUnitCtn)} / carton`, tile2X + 3.2, tileY + 18.8);

  // =========================================================================
  // 3. VISUAL COST BARS (y: 71 -> 111mm)
  // =========================================================================
  y = 71;
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(10.5);
  doc.text('Monthly Cost Comparison', margin, y);

  y += 3.5;
  const barBoxH = 35.5;
  setFill(doc, C.ivory);
  setStroke(doc, C.sand);
  doc.setLineWidth(0.3);
  doc.roundedRect(margin, y, contentW, barBoxH, 3, 3, 'FD');

  const maxBar = Math.max(displayGnpm, displayQuote, 1);
  const lblW = 30;
  const barX = margin + lblW + 3;
  const barMaxW = contentW - lblW - 32;

  // Bar 1: GNPM
  const b1Y = y + 6;
  const b1W = Math.max(6, (displayGnpm / maxBar) * barMaxW);
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.5);
  doc.text('GNPM', margin + 5, b1Y + 5.5);

  setFill(doc, C.espresso);
  doc.roundedRect(barX, b1Y, b1W, 8, 1.8, 1.8, 'F');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.8);
  doc.text(formatRM(displayGnpm, 0), barX + b1W + 3.5, b1Y + 5.5);

  // Bar 2: SCH
  const b2Y = y + 17;
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.5);
  doc.text(partnerShort, margin + 5, b2Y + 5.5);

  if (isHybrid) {
    const rent = hd.components.find((c) => c.key === 'storage')?.schMonthly || 0;
    const lorryUnload =
      (hd.components.find((c) => c.key === 'linehaul')?.schMonthly || 0) +
      (hd.components.find((c) => c.key === 'inbound')?.schMonthly || 0);
    const delHandle =
      (hd.components.find((c) => c.key === 'delivery')?.schMonthly || 0) +
      (hd.components.find((c) => c.key === 'picking')?.schMonthly || 0);

    const w1 = (delHandle / maxBar) * barMaxW;
    const w2 = (lorryUnload / maxBar) * barMaxW;
    const w3 = (rent / maxBar) * barMaxW;

    let cx = barX;
    if (w1 > 0) {
      setFill(doc, C.gold);
      doc.rect(cx, b2Y, w1, 8, 'F');
      cx += w1;
    }
    if (w2 > 0) {
      setFill(doc, C.copper);
      doc.rect(cx, b2Y, w2, 8, 'F');
      cx += w2;
    }
    if (w3 > 0) {
      setFill(doc, C.mahogany);
      doc.rect(cx, b2Y, w3, 8, 'F');
      cx += w3;
    }

    setText(doc, C.mahogany);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(8.8);
    doc.text(formatRM(displayQuote, 0), cx + 3.5, b2Y + 5.5);

    // Clean legend
    const legY = y + 31;
    const items = [
      { color: C.gold, label: `Delivery & Picking (${formatRM(delHandle, 0)})` },
      { color: C.copper, label: `Lorry & Unloading (${formatRM(lorryUnload, 0)})` },
      { color: C.mahogany, label: `Warehouse Rent (${formatRM(rent, 0)})` },
    ];
    let lx = margin + 5;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.6);
    items.forEach((it) => {
      setFill(doc, it.color);
      doc.roundedRect(lx, legY - 2.5, 3, 3, 0.6, 0.6, 'F');
      setText(doc, C.chestnut);
      doc.text(it.label, lx + 4.5, legY);
      lx += doc.getTextWidth(it.label) + 11;
    });
  } else {
    const b2W = Math.max(6, (displayQuote / maxBar) * barMaxW);
    setFill(doc, comparison.netDiff > 0 ? C.sienna : C.bronze);
    doc.roundedRect(barX, b2Y, b2W, 8, 1.8, 1.8, 'F');
    setText(doc, comparison.netDiff > 0 ? C.mahogany : C.chestnut);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(8.8);
    doc.text(formatRM(displayQuote, 0), barX + b2W + 3.5, b2Y + 5.5);
  }

  // =========================================================================
  // 4. ONE CLEAN COST TABLE (y: 118 -> 188mm)
  // =========================================================================
  y = 118;
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(10.5);
  doc.text(isHybrid ? 'Where the Money Goes (Monthly Average)' : 'Cost Breakdown', margin, y);

  let ty = y + 3.5;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.35);
  doc.rect(margin, ty, contentW, 7.5, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8);
  doc.text('COST ITEM', margin + 4, ty + 5);
  doc.text('GNPM (CURRENT)', pageW - margin - 42, ty + 5, { align: 'right' });
  doc.text(partner.toUpperCase(), pageW - margin - 4, ty + 5, { align: 'right' });
  ty += 7.5;

  const plainNames = {
    storage: {
      name: 'Melaka Warehouse Rent',
      note: `Minimum ${hd?.minPallets || 100} pallets/month (we only use ~${Math.round(hd?.estPalletsPerMonth || 35)} pallets)`,
    },
    linehaul: {
      name: 'Lorry to Melaka',
      note: `${hd?.loadsPerMonth || 2} x 40ft lorries from Penang each month`,
    },
    inbound: {
      name: 'Unloading Fee',
      note: `${hd?.loadsPerMonth || 2} x 40ft containers unloaded at Melaka warehouse`,
    },
    picking: {
      name: 'Picking & Paperwork',
      note: `RM ${(Number(quoteConfig?.rates?.pickingPerCtn ?? 0.2)).toFixed(2)} per carton`,
    },
    delivery: {
      name: 'Delivery to Outlets',
      note: 'Johor, Negeri Sembilan & Melaka (96% of orders are under 100 cartons)',
    },
  };

  const tableRows = isHybrid
    ? hd.components.map((c) => {
        const info = plainNames[c.key] || { name: c.label, note: c.detail };
        return {
          name: info.name,
          note: info.note,
          gnpm: c.gnpmLabel || (c.gnpmMonthly > 0 ? formatRM(c.gnpmMonthly, 0) : 'RM 0'),
          sch: formatRM(c.schMonthly, 0),
        };
      })
    : comparison.breakdownRows.map((r) => ({
        name: r.label,
        note: r.volumeLabel,
        gnpm: formatRM(r.actualCost, 0),
        sch: formatRM(r.quotedCost, 0),
      }));

  tableRows.forEach((row, idx) => {
    const rh = 9.2;
    if (idx % 2 === 1) {
      setFill(doc, C.ivory);
      doc.rect(margin, ty, contentW, rh, 'F');
    }
    setStroke(doc, C.sand);
    doc.setLineWidth(0.2);
    doc.line(margin, ty + rh, margin + contentW, ty + rh);

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(8.5);
    doc.text(safePdfText(row.name), margin + 4, ty + 4.2);

    setText(doc, C.muted);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.2);
    doc.text(safePdfText(row.note), margin + 4, ty + 7.7);

    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(8.6);
    doc.text(row.gnpm, pageW - margin - 42, ty + 5.7, { align: 'right' });

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.text(row.sch, pageW - margin - 4, ty + 5.7, { align: 'right' });

    ty += rh;
  });

  // Total Row
  setFill(doc, C.winBg);
  setStroke(doc, C.bronze);
  doc.setLineWidth(0.4);
  doc.rect(margin, ty, contentW, 8.2, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.8);
  doc.text(`TOTAL (${isHybrid ? 'PER MONTH' : 'PERIOD'})`, margin + 4, ty + 5.5);
  doc.text(formatRM(displayGnpm, 0), pageW - margin - 42, ty + 5.5, { align: 'right' });
  setText(doc, gnpmWins ? C.mahogany : C.espresso);
  doc.text(formatRM(displayQuote, 0), pageW - margin - 4, ty + 5.5, { align: 'right' });
  ty += 8.2;

  // Cost per Carton Row
  setFill(doc, C.tint);
  doc.rect(margin, ty, contentW, 7.2, 'F');
  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.3);
  doc.text('AVERAGE COST PER CARTON', margin + 4, ty + 4.9);
  doc.text(formatRM(k.avgCostPerCtn), pageW - margin - 42, ty + 4.9, { align: 'right' });
  setText(doc, gnpmWins ? C.mahogany : C.espresso);
  doc.text(formatRM(quoteUnitCtn), pageW - margin - 4, ty + 4.9, { align: 'right' });
  ty += 7.2;

  // Compact 1-line Oct & Nov verification note
  if (isHybrid && hd.monthlyRows.length > 1) {
    ty += 5;
    const monthSummary = hd.monthlyRows
      .map(
        (m) =>
          `${m.label}: GNPM ${formatRM(m.gnpmCost, 0)} vs ${partnerShort} ${formatRM(m.schCost, 0)} (${m.diff > 0 ? '+' : ''}${formatRM(m.diff, 0)})`
      )
      .join('    |    ');
    setText(doc, C.muted);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.6);
    doc.text(monthSummary, margin, ty);
  }

  // =========================================================================
  // 5. SIMPLE PROS & RISKS + FINAL CONCLUSION (y: ~198 -> 278mm)
  // =========================================================================
  y = ty + 8;
  const colGap = 6;
  const boxW = (contentW - colGap) / 2;
  const boxH = 56;

  // Left Box: Why GNPM is Better
  setFill(doc, C.ivory);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.35);
  doc.roundedRect(margin, y, boxW, boxH, 3, 3, 'FD');

  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.5);
  doc.text(gnpmWins ? 'Why GNPM is Better' : `Why ${partnerShort} is Better`, margin + 5, y + 8);

  const leftPoints = gnpmWins
    ? [
        `Lower total cost: Saves ${formatRM(Math.abs(displayDiff), 0)} every month (~${formatRM(annualImpact, 0)} a year) with zero monthly rent.`,
        isHybrid
          ? `Better for small orders: ${hd.tierStats.small.dropSharePct.toFixed(0)}% of outlet drops are below 100 cartons, which triggers ${partnerShort}'s highest RM 3.00/carton rate.`
          : 'Cheaper average rate per carton across Southern deliveries.',
        'Covers everything: Includes return goods and shares lorries with KL/Selangor to keep costs down.',
      ]
    : [
        `Lower total cost: Saves ${formatRM(Math.abs(displayDiff), 0)} every month (~${formatRM(annualImpact, 0)} a year) compared to GNPM.`,
        'Faster delivery: Stock is stored in Melaka, cutting delivery time to 1-2 days.',
        'Clear written terms: 30-day payment terms and written cover for damaged goods.',
      ];

  let ly = y + 15;
  doc.setFontSize(8.2);
  leftPoints.forEach((pt) => {
    setFill(doc, C.copper);
    doc.circle(margin + 6.5, ly - 1.1, 1, 'F');
    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    const lines = doc.splitTextToSize(safePdfText(pt), boxW - 14);
    doc.text(lines, margin + 9.5, ly);
    ly += lines.length * 4.1 + 3;
  });

  // Right Box: Key Risks with SCH
  const rx = margin + boxW + colGap;
  setFill(doc, C.ivory);
  setStroke(doc, C.camel);
  doc.roundedRect(rx, y, boxW, boxH, 3, 3, 'FD');

  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.5);
  doc.text(`Watch Out with ${partnerShort}`, rx + 5, y + 8);

  const rightPoints = [
    isHybrid
      ? `Paying for empty space: We only need ~${Math.round(hd.estPalletsPerMonth)} pallets/mo, but ${partnerShort} bills a minimum of ${hd.minPallets} pallets.`
      : `Higher cost across current Southern delivery volume.`,
    `Diesel price risk: Quoted on RM ${(hd?.dieselBasePrice ?? 2.15).toFixed(2)}/L diesel — prices can rise immediately if diesel changes.`,
    'Missing items: Return goods and KL/Selangor are not included; contract auto-renews after 3 months.',
    'Main benefit: Faster local delivery (~1-2 days from Melaka vs ~3-4 days from Penang).',
  ];

  let ry = y + 15;
  doc.setFontSize(8.2);
  rightPoints.forEach((pt) => {
    setFill(doc, C.gold);
    doc.circle(rx + 6.5, ry - 1.1, 1, 'F');
    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    const lines = doc.splitTextToSize(safePdfText(pt), boxW - 14);
    doc.text(lines, rx + 9.5, ry);
    ry += lines.length * 4.1 + 2.4;
  });

  // =========================================================================
  // 6. FINAL CONCLUSION BAR (y: ~260 -> 279mm)
  // =========================================================================
  const fy = y + boxH + 6;
  const fh = 18;
  setFill(doc, C.espresso);
  doc.roundedRect(margin, fy, contentW, fh, 3, 3, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.5);
  doc.text('FINAL CONCLUSION', margin + 5, fy + 6.3);

  setText(doc, C.white);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(8.4);
  const conclusionText = gnpmWins
    ? `Stay with GNPM. Only reconsider ${partnerShort} if they lower the minimum rent to 50 pallets or less, waive the RM 600 unloading fee, remove instant diesel price hikes, and add a return rate.`
    : `Switch to ${partnerShort} only after confirming these revised rates, return charges, and diesel price protection in writing.`;
  const wrappedConc = doc.splitTextToSize(conclusionText, contentW - 10);
  doc.text(wrappedConc, margin + 5, fy + 11.5);

  // =========================================================================
  // 7. FOOTER (y: 291mm)
  // =========================================================================
  setText(doc, C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.5);
  doc.text(`West Malayan Group  |  Prepared ${todayStr}`, margin, 291);
  doc.text('Page 1 of 1', pageW - margin, 291, { align: 'right' });

  const monthTag = selectedMonth === 'ALL' ? 'Oct-Nov-2026' : selectedMonth;
  doc.save(`WMD_GNPM_vs_SCH_Comparison_${monthTag}.pdf`);
}
