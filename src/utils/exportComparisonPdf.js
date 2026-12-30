// src/utils/exportComparisonPdf.js
// Generates a neat, easy-to-read 1-page A4 executive PDF comparing GNPM vs SCH Logistics
// across Cost, Fulfilment, and Growth / Dual-Partner strategy.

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
    .replace(/×/g, 'x')
    .replace(/–|—/g, '-')
    .replace(/[‘’]/g, "'")
    .replace(/[“”]/g, '"')
    .replace(/✓/g, '')
    .replace(/•|·/g, '|');
}

function formatK(amount) {
  const num = Number(amount) || 0;
  if (Math.abs(num) >= 1000) return `RM ${(num / 1000).toFixed(1)}k`;
  return `RM ${Math.round(num)}`;
}

/**
 * Triggers a reliable browser PDF download even inside embedded iframes.
 */
function triggerPdfDownload(doc, filename) {
  if (typeof window === 'undefined' || typeof document === 'undefined') {
    return doc.output('arraybuffer');
  }
  try {
    const blob = doc.output('blob');
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    link.rel = 'noopener';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
    window.setTimeout(() => URL.revokeObjectURL(url), 4000);
  } catch {
    doc.save(filename);
  }
  return true;
}

export function buildComparisonPdfDoc({
  analytics,
  comparison,
  quoteConfig,
  selectedMonth = 'ALL',
  selectedStates = [],
}) {
  if (!analytics || !comparison) return null;

  const doc = new jsPDF({ orientation: 'portrait', unit: 'mm', format: 'a4' });
  const pageW = 210;
  const margin = 14;
  const contentW = pageW - margin * 2; // 182mm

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
  const periodUnit = isHybrid ? '/ mo' : selectedMonth === 'ALL' ? 'total' : formatLogisticsMonth(selectedMonth);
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

  const avgStopsTxt = Math.round(k.avgStopsPerTrip || k.avgDropsPerLorry || 10);
  const maxDaysTxt = k.maxTransitDays || 7;
  const avgDaysTxt = k.avgTransitDays != null ? k.avgTransitDays.toFixed(1) : '3.3';
  const smallDropPct = hd?.tierStats?.small?.dropSharePct != null ? Math.round(hd.tierStats.small.dropSharePct) : 96;
  const estPallets = Math.round(hd?.estPalletsPerMonth || 35);
  const minPallets = hd?.minPallets || 100;
  const avgMonthlyCtn = Math.round(isHybrid ? hd.avgMonthlyCtn : k.totalSelectedCtn);

  // Clean white page
  setFill(doc, C.white);
  doc.rect(0, 0, pageW, 297, 'F');

  // =========================================================================
  // 1. HEADER BAND (y: 0 -> 24mm)
  // =========================================================================
  setFill(doc, C.espresso);
  doc.rect(0, 0, pageW, 22.8, 'F');
  setFill(doc, C.gold);
  doc.rect(0, 22.8, pageW, 1.3, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.6);
  doc.text('WEST MALAYAN DISTRIBUTION  |  SOUTHERN LOGISTICS REVIEW', margin, 7.8);

  setText(doc, C.white);
  doc.setFontSize(15.5);
  doc.text(`GNPM vs. ${partner}`, margin, 15.2);

  setText(doc, C.sand);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.8);
  doc.text(`${statesLabel}  |  Excl. 99 Speedmart & Eco Shop`, margin, 20.2);

  setText(doc, C.white);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.8);
  doc.text(safePdfText(periodLabel), pageW - margin, 11.5, { align: 'right' });

  // =========================================================================
  // 2. EXECUTIVE VERDICT BANNER (y: 29 -> 59mm)
  // =========================================================================
  let y = 29;
  const verdictH = 30;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.35);
  doc.roundedRect(margin, y, contentW, verdictH, 3.2, 3.2, 'FD');

  setFill(doc, C.espresso);
  doc.roundedRect(margin, y, 2.8, verdictH, 1.4, 1.4, 'F');

  // Right-side KPI tiles (compute coordinates FIRST!)
  const tileW = 38;
  const tileH = 22;
  const tileY = y + 4;
  const tile2X = pageW - margin - tileW - 3.5;
  const tile1X = tile2X - tileW - 3;
  const leftTextMaxW = tile1X - (margin + 9);

  // Pill
  const pillLabel =
    gnpmWins && isHybrid
      ? 'RECOMMENDED: DUAL-PARTNER PLAN'
      : gnpmWins
        ? 'BEST COST: GNPM + BACKUP'
        : `RECOMMENDED: ${partnerShort.toUpperCase()}`;
  setFill(doc, C.espresso);
  doc.roundedRect(margin + 6.5, y + 4, 64, 5.6, 2.8, 2.8, 'F');
  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.9);
  doc.text(pillLabel, margin + 38.5, y + 7.7, { align: 'center' });

  // Headline
  setText(doc, C.espresso);
  doc.setFontSize(11.8);
  const headline =
    gnpmWins && isHybrid
      ? `Keep GNPM for Cost, Add ${partnerShort} for Growth`
      : gnpmWins
        ? `Save ${formatRM(Math.abs(displayDiff), 0)} ${periodUnit} with GNPM`
        : `Switch to ${partnerShort} & Save ${formatRM(Math.abs(displayDiff), 0)} ${periodUnit}`;
  doc.text(safePdfText(headline), margin + 6.5, y + 15.8);

  // Plain-English subtitle
  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(8);
  const subText =
    gnpmWins && isHybrid
      ? `GNPM saves ${formatRM(Math.abs(displayDiff), 0)}/mo (~${formatRM(annualImpact, 0)}/yr) today, but relying on one busy transporter puts fulfilment at risk as production grows.`
      : `Saves ~${formatRM(annualImpact, 0)}/yr (${partnerShort} is ${comparison.netDiff > 0 ? '+' : ''}${comparison.netDiffPct.toFixed(1)}% vs GNPM).`;
  const wrappedSub = doc.splitTextToSize(safePdfText(subText), leftTextMaxW);
  doc.text(wrappedSub, margin + 6.5, y + 21.4);

  // Tile 1: GNPM
  setFill(doc, gnpmWins ? C.espresso : C.white);
  setStroke(doc, gnpmWins ? C.espresso : C.camel);
  doc.roundedRect(tile1X, tileY, tileW, tileH, 2.4, 2.4, 'FD');
  setText(doc, gnpmWins ? C.gold : C.muted);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.8);
  doc.text(gnpmWins ? 'GNPM  |  BEST COST' : 'GNPM', tile1X + 3, tileY + 5.2);
  setText(doc, gnpmWins ? C.white : C.espresso);
  doc.setFontSize(11.6);
  doc.text(formatRM(displayGnpm, 0), tile1X + 3, tileY + 12.6);
  setText(doc, gnpmWins ? C.sand : C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.2);
  doc.text(`${formatRM(k.avgCostPerCtn)} / ctn`, tile1X + 3, tileY + 18.2);

  // Tile 2: SCH
  setFill(doc, !gnpmWins ? C.espresso : C.white);
  setStroke(doc, !gnpmWins ? C.espresso : C.camel);
  doc.roundedRect(tile2X, tileY, tileW, tileH, 2.4, 2.4, 'FD');
  setText(doc, !gnpmWins ? C.gold : C.mahogany);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.8);
  doc.text(
    `${partnerShort.toUpperCase()}  (${comparison.netDiff > 0 ? '+' : ''}${comparison.netDiffPct.toFixed(0)}%)`,
    tile2X + 3,
    tileY + 5.2
  );
  setText(doc, !gnpmWins ? C.white : C.espresso);
  doc.setFontSize(11.6);
  doc.text(formatRM(displayQuote, 0), tile2X + 3, tileY + 12.6);
  setText(doc, !gnpmWins ? C.sand : C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.2);
  doc.text(`${formatRM(quoteUnitCtn)} / ctn`, tile2X + 3, tileY + 18.2);

  // =========================================================================
  // 3. TWO-COLUMN NUMBERS SECTION (y: 65 -> 133mm)
  //    Left: Monthly Cost Breakdown | Right: Growth Scaling & Cost Bars
  // =========================================================================
  y = 65;
  const midGap = 6;
  const leftColW = 92;
  const rightColW = contentW - leftColW - midGap; // 84mm
  const rightColX = margin + leftColW + midGap;

  // --- LEFT: Compact Monthly Cost Breakdown ---
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.6);
  doc.text(isHybrid ? 'Monthly Cost Breakdown' : 'Cost Breakdown', margin, y);

  let ly = y + 3.2;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.3);
  doc.rect(margin, ly, leftColW, 6.8, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.3);
  doc.text('ITEM', margin + 3, ly + 4.5);
  doc.text('GNPM', margin + leftColW - 24, ly + 4.5, { align: 'right' });
  doc.text(partnerShort.toUpperCase(), margin + leftColW - 3, ly + 4.5, { align: 'right' });
  ly += 6.8;

  const rentMonthly = hd?.components.find((c) => c.key === 'storage')?.schMonthly || 0;
  const trunkUnloadMonthly =
    (hd?.components.find((c) => c.key === 'linehaul')?.schMonthly || 0) +
    (hd?.components.find((c) => c.key === 'inbound')?.schMonthly || 0);
  const pickMonthly = hd?.components.find((c) => c.key === 'picking')?.schMonthly || 0;
  const delMonthly = hd?.components.find((c) => c.key === 'delivery')?.schMonthly || 0;

  const costRows = isHybrid
    ? [
        { name: 'Warehouse Rent', note: `${minPallets} plt min (use ~${estPallets})`, gnpm: 'RM 0', sch: formatRM(rentMonthly, 0) },
        { name: 'Lorry + Unloading', note: `${hd.loadsPerMonth} x 40ft Penang to Melaka`, gnpm: 'Included', sch: formatRM(trunkUnloadMonthly, 0) },
        { name: 'Picking & POD', note: `RM ${(Number(quoteConfig?.rates?.pickingPerCtn ?? 0.2)).toFixed(2)} / ctn`, gnpm: 'Included', sch: formatRM(pickMonthly, 0) },
        { name: 'Outlet Delivery', note: `${smallDropPct}% drops under 100 ctn`, gnpm: formatRM(displayGnpm, 0), sch: formatRM(delMonthly, 0) },
      ]
    : comparison.breakdownRows.slice(0, 4).map((r) => ({
        name: r.label,
        note: r.volumeLabel,
        gnpm: formatRM(r.actualCost, 0),
        sch: formatRM(r.quotedCost, 0),
      }));

  costRows.forEach((row, idx) => {
    const rh = 9.4;
    if (idx % 2 === 1) {
      setFill(doc, C.ivory);
      doc.rect(margin, ly, leftColW, rh, 'F');
    }
    setStroke(doc, C.sand);
    doc.setLineWidth(0.2);
    doc.line(margin, ly + rh, margin + leftColW, ly + rh);

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(8);
    doc.text(safePdfText(row.name), margin + 3, ly + 4.1);

    setText(doc, C.muted);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.8);
    doc.text(safePdfText(row.note), margin + 3, ly + 7.6);

    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.9);
    doc.text(row.gnpm, margin + leftColW - 24, ly + 5.6, { align: 'right' });

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.text(row.sch, margin + leftColW - 3, ly + 5.6, { align: 'right' });
    ly += rh;
  });

  // Total row
  setFill(doc, C.winBg);
  setStroke(doc, C.bronze);
  doc.setLineWidth(0.35);
  doc.rect(margin, ly, leftColW, 7.6, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.1);
  doc.text('MONTHLY TOTAL', margin + 3, ly + 5.1);
  doc.text(formatRM(displayGnpm, 0), margin + leftColW - 24, ly + 5.1, { align: 'right' });
  setText(doc, gnpmWins ? C.mahogany : C.espresso);
  doc.text(formatRM(displayQuote, 0), margin + leftColW - 3, ly + 5.1, { align: 'right' });
  ly += 7.6;

  // Avg per carton row
  setFill(doc, C.tint);
  doc.rect(margin, ly, leftColW, 6.6, 'F');
  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.6);
  doc.text('COST PER CARTON', margin + 3, ly + 4.4);
  doc.text(formatRM(k.avgCostPerCtn), margin + leftColW - 24, ly + 4.4, { align: 'right' });
  setText(doc, gnpmWins ? C.mahogany : C.espresso);
  doc.text(formatRM(quoteUnitCtn), margin + leftColW - 3, ly + 4.4, { align: 'right' });
  ly += 6.6;

  // --- RIGHT: What Happens When Production Grows + Visual Bars ---
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.6);
  doc.text('Impact When Production Grows', rightColX, y);

  let ry = y + 3.2;
  const gnpm1x = displayGnpm;
  const schVar1x = isHybrid ? trunkUnloadMonthly + pickMonthly + delMonthly : displayQuote;
  const sch1x = displayQuote;
  const gnpm15 = gnpm1x * 1.5;
  const sch15 = isHybrid ? rentMonthly + schVar1x * 1.5 : displayQuote * 1.5;
  const gnpm2x = gnpm1x * 2;
  const sch2x = isHybrid ? rentMonthly + schVar1x * 2 : displayQuote * 2;
  // Negotiated SCH at 2x: 100 plt fully used (RM 4,000) + RM 300 unload + RM 2.50 flat delivery
  const negSch2x = isHybrid
    ? 4000 + (hd.loadsPerMonth * 2) * (Number(quoteConfig?.rates?.linehaul40Rate ?? 1300) + 300) + avgMonthlyCtn * 2 * (0.2 + 2.5)
    : displayQuote * 1.8;

  const scaleRows = [
    { label: `Today (1x · ~${estPallets} plt)`, gnpm: formatK(gnpm1x), sch: formatK(sch1x), gap: `+${Math.round(((sch1x - gnpm1x) / Math.max(gnpm1x, 1)) * 100)}%` },
    { label: `Growth (1.5x · ~${Math.round(estPallets * 1.5)} plt)`, gnpm: formatK(gnpm15), sch: formatK(sch15), gap: `+${Math.round(((sch15 - gnpm15) / Math.max(gnpm15, 1)) * 100)}%` },
    { label: `Double (2x · ~${Math.round(estPallets * 2)} plt)`, gnpm: formatK(gnpm2x), sch: formatK(sch2x), gap: `+${Math.round(((sch2x - gnpm2x) / Math.max(gnpm2x, 1)) * 100)}%` },
    { label: `Revised ${partnerShort} (2x)*`, gnpm: formatK(gnpm2x), sch: formatK(negSch2x), gap: `${negSch2x >= gnpm2x ? '+' : ''}${Math.round(((negSch2x - gnpm2x) / Math.max(gnpm2x, 1)) * 100)}%`, highlight: true },
  ];

  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.3);
  doc.rect(rightColX, ry, rightColW, 6.8, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.2);
  doc.text('VOLUME', rightColX + 2.8, ry + 4.5);
  doc.text('GNPM', rightColX + rightColW - 32, ry + 4.5, { align: 'right' });
  doc.text(partnerShort.toUpperCase(), rightColX + rightColW - 15, ry + 4.5, { align: 'right' });
  doc.text('GAP', rightColX + rightColW - 2.5, ry + 4.5, { align: 'right' });
  ry += 6.8;

  scaleRows.forEach((sr, idx) => {
    const rh = 7.4;
    if (sr.highlight) {
      setFill(doc, C.winBg);
      doc.rect(rightColX, ry, rightColW, rh, 'F');
    } else if (idx % 2 === 1) {
      setFill(doc, C.ivory);
      doc.rect(rightColX, ry, rightColW, rh, 'F');
    }
    setStroke(doc, C.sand);
    doc.setLineWidth(0.2);
    doc.line(rightColX, ry + rh, rightColX + rightColW, ry + rh);

    setText(doc, C.espresso);
    doc.setFont('helvetica', sr.highlight ? 'bold' : 'normal');
    doc.setFontSize(7.2);
    doc.text(safePdfText(sr.label), rightColX + 2.8, ry + 4.8);

    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    doc.text(sr.gnpm, rightColX + rightColW - 32, ry + 4.8, { align: 'right' });

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.text(sr.sch, rightColX + rightColW - 15, ry + 4.8, { align: 'right' });

    setText(doc, sr.highlight ? C.copper : C.mahogany);
    doc.text(sr.gap, rightColX + rightColW - 2.5, ry + 4.8, { align: 'right' });
    ry += rh;
  });

  // Compact visual comparison bar box underneath scaling table
  ry += 3;
  const miniBarH = 22.8;
  setFill(doc, C.ivory);
  setStroke(doc, C.sand);
  doc.setLineWidth(0.25);
  doc.roundedRect(rightColX, ry, rightColW, miniBarH, 2.2, 2.2, 'FD');

  const maxB = Math.max(displayGnpm, displayQuote, 1);
  const bx = rightColX + 14;
  const bMaxW = rightColW - 34;

  // GNPM bar
  const bw1 = Math.max(5, (displayGnpm / maxB) * bMaxW);
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.1);
  doc.text('GNPM', rightColX + 3, ry + 6);
  setFill(doc, C.espresso);
  doc.roundedRect(bx, ry + 2.8, bw1, 4.6, 1.2, 1.2, 'F');
  doc.text(formatK(displayGnpm), bx + bw1 + 2.2, ry + 6);

  // SCH bar (stacked if hybrid)
  setText(doc, C.espresso);
  doc.text(partnerShort, rightColX + 3, ry + 12.8);
  if (isHybrid) {
    const wDel = ((delMonthly + pickMonthly) / maxB) * bMaxW;
    const wTrk = (trunkUnloadMonthly / maxB) * bMaxW;
    const wRent = (rentMonthly / maxB) * bMaxW;
    let cx = bx;
    if (wDel > 0) { setFill(doc, C.gold); doc.rect(cx, ry + 9.6, wDel, 4.6, 'F'); cx += wDel; }
    if (wTrk > 0) { setFill(doc, C.copper); doc.rect(cx, ry + 9.6, wTrk, 4.6, 'F'); cx += wTrk; }
    if (wRent > 0) { setFill(doc, C.mahogany); doc.rect(cx, ry + 9.6, wRent, 4.6, 'F'); cx += wRent; }
    setText(doc, C.mahogany);
    doc.text(formatK(displayQuote), cx + 2.2, ry + 12.8);

    // Compact legend for stacked bar
    const legY = ry + 17.8;
    const legItems = [
      { col: C.gold, lbl: 'Delivery' },
      { col: C.copper, lbl: 'Lorry/Unload' },
      { col: C.mahogany, lbl: 'Rent' },
    ];
    let lx = rightColX + 3;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.2);
    legItems.forEach((li) => {
      setFill(doc, li.col);
      doc.roundedRect(lx, legY - 2, 2.2, 2.2, 0.4, 0.4, 'F');
      setText(doc, C.muted);
      doc.text(li.lbl, lx + 3.2, legY);
      lx += doc.getTextWidth(li.lbl) + 6.5;
    });
  } else {
    const bw2 = Math.max(5, (displayQuote / maxB) * bMaxW);
    setFill(doc, C.sienna);
    doc.roundedRect(bx, ry + 9.6, bw2, 4.6, 1.2, 1.2, 'F');
    setText(doc, C.mahogany);
    doc.text(formatK(displayQuote), bx + bw2 + 2.2, ry + 12.8);
  }

  setText(doc, C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.1);
  doc.text('*Revised SCH = RM 300 unload + RM 2.50 flat delivery', rightColX + 3, ry + 21.5);

  // =========================================================================
  // 4. THREE-PILLAR JUSTIFICATION CARDS (y: 138 -> 212mm)
  //    Cost | Fulfilment Risk | Growth & Warehouse
  // =========================================================================
  y = 138;
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.8);
  doc.text('Why This Plan Makes Sense (3 Key Factors)', margin, y);

  y += 3.5;
  const cardGap = 4;
  const cardW = (contentW - cardGap * 2) / 3; // 58mm each
  const cardH = 68;

  const pillars = [
    {
      accent: C.espresso,
      tag: '1. COSTING',
      title: 'GNPM Wins on Price',
      points: [
        `Saves ${formatRM(Math.abs(displayDiff), 0)}/mo (~${formatRM(annualImpact, 0)}/yr) with zero monthly rent.`,
        `${smallDropPct}% of outlet drops are under 100 cartons, which hits ${partnerShort}'s highest RM 3.00/ctn rate.`,
        'Includes return goods (RM 3/ctn) and shares lorries with KL/Selangor to keep unit cost low.',
      ],
    },
    {
      accent: C.copper,
      tag: '2. FULFILMENT',
      title: 'Why Not 1 Partner Only',
      points: [
        `GNPM runs busy multi-stop trips (avg ${avgStopsTxt} stops, up to 23 stops on one lorry).`,
        `Delivery averages ${avgDaysTxt} days and takes up to ${maxDaysTxt} days on congested runs.`,
        'Keeping 100% on one small fleet creates stockout and late-delivery risk during peak weeks.',
      ],
    },
    {
      accent: C.gold,
      tag: '3. GROWTH & STORAGE',
      title: `Where ${partnerShort} Helps`,
      points: [
        'Local Melaka warehouse holds ready stock for faster 1-2 day Southern delivery.',
        'Supports higher production without overloading Penang dispatch or needing urgent lorries.',
        `Today we only use ~${estPallets} of ${minPallets} pallets; once volume grows 1.5x-2x, warehouse cost pays off.`,
      ],
    },
  ];

  pillars.forEach((p, idx) => {
    const cx = margin + idx * (cardW + cardGap);
    setFill(doc, C.ivory);
    setStroke(doc, C.camel);
    doc.setLineWidth(0.32);
    doc.roundedRect(cx, y, cardW, cardH, 2.8, 2.8, 'FD');

    // Top accent bar
    setFill(doc, p.accent);
    doc.roundedRect(cx, y, cardW, 2.4, 1.2, 1.2, 'F');

    setText(doc, C.muted);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.9);
    doc.text(p.tag, cx + 4, y + 8);

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(9.2);
    doc.text(safePdfText(p.title), cx + 4, y + 13.5);

    let py = y + 20.5;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.8);
    p.points.forEach((pt) => {
      setFill(doc, p.accent);
      doc.circle(cx + 5.2, py - 1.1, 0.9, 'F');
      setText(doc, C.chestnut);
      const lines = doc.splitTextToSize(safePdfText(pt), cardW - 11.5);
      doc.text(lines, cx + 8, py);
      py += lines.length * 3.8 + 4.2;
    });
  });

  // =========================================================================
  // 5. NEGOTIATION CHIPS + FINAL DECISION BAR (y: 217 -> 281mm)
  // =========================================================================
  y = 217;
  const negH = 22;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.3);
  doc.roundedRect(margin, y, contentW, negH, 2.8, 2.8, 'FD');

  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.2);
  doc.text(`4 Terms to Negotiate with ${partnerShort} Before Signing`, margin + 4.5, y + 6.5);

  const chips = [
    'Lower min. to 50-60 pallets',
    'Cut RM 600 unload fee',
    'RM 2.50 for <100 ctn drops',
    `Cap RM ${(hd?.dieselBasePrice ?? 2.15).toFixed(2)}/L diesel & add returns`,
  ];
  const chipGap = 3;
  const chipW = (contentW - 9 - chipGap * 3) / 4;
  chips.forEach((txt, idx) => {
    const chX = margin + 4.5 + idx * (chipW + chipGap);
    setFill(doc, C.white);
    setStroke(doc, C.camel);
    doc.setLineWidth(0.25);
    doc.roundedRect(chX, y + 9.6, chipW, 9, 2, 2, 'FD');
    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.9);
    const cLines = doc.splitTextToSize(safePdfText(txt), chipW - 3.5);
    const textY = cLines.length > 1 ? y + 13.4 : y + 15.2;
    doc.text(cLines, chX + chipW / 2, textY, { align: 'center' });
  });

  // Final Conclusion Dark Bar (3 crisp numbered action steps)
  const fy = y + negH + 5;
  const fh = 34;
  setFill(doc, C.espresso);
  doc.roundedRect(margin, fy, contentW, fh, 3, 3, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.5);
  doc.text('FINAL RECOMMENDATION  |  PHASED DUAL-PARTNER PLAN', margin + 5, fy + 6.8);

  const steps = gnpmWins
    ? [
        `1. Keep GNPM as main partner (~70%) now to protect ${formatRM(Math.abs(displayDiff), 0)}/mo in cost savings.`,
        `2. Avoid single-partner risk: negotiate ${partnerShort} on the 4 terms above (and remove auto-renewal).`,
        '3. Once rates are revised or volume grows 1.5x-2x, store fast-moving Southern stock in Melaka for 1-2 day delivery.',
      ]
    : [
        `1. Move Southern stock to ${partnerShort} for lower cost (${formatRM(Math.abs(displayDiff), 0)}/mo saved) and 1-2 day delivery.`,
        '2. Keep GNPM for KL/Selangor deliveries, return goods, and peak-week backup.',
        '3. Confirm diesel price caps, return rates, and no auto-renewal in writing before signing.',
      ];

  let sy = fy + 13.5;
  setText(doc, C.white);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(8.1);
  steps.forEach((st) => {
    const sLines = doc.splitTextToSize(safePdfText(st), contentW - 10);
    doc.text(sLines, margin + 5, sy);
    sy += sLines.length * 4.2 + 2.4;
  });

  return doc;
}

export function exportComparisonPdf(params) {
  const doc = buildComparisonPdfDoc(params);
  if (!doc) return false;
  const monthTag = params?.selectedMonth === 'ALL' ? 'Oct-Nov-2026' : params?.selectedMonth || 'Report';
  return triggerPdfDownload(doc, `WMD_GNPM_vs_SCH_Comparison_${monthTag}.pdf`);
}
