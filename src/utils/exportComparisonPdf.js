// src/utils/exportComparisonPdf.js
// Generates a clear, easy-to-understand 2-page A4 Executive & Calculation PDF comparing GNPM vs SCH Logistics.
// Page 1: Executive Summary, Growth Scaling, 3 Key Reasons, Negotiation Terms & Final Recommendation.
// Page 2: Plain-English Definitions & Full Step-by-Step Cost Calculations showing where every number comes from.

import { jsPDF } from 'jspdf';
import { formatLogisticsMonth, formatRM, formatNumber } from './fetchLogistics';

const C = {
  espresso: [54, 22, 9],      // #361609
  mahogany: [139, 30, 14],    // #8b1e0e
  chestnut: [92, 52, 16],     // #5c3410
  sienna: [139, 47, 0],       // #8b2f00
  copper: [191, 99, 7],       // #bf6307
  bronze: [163, 113, 50],     // #a37132
  gold: [225, 159, 72],       // #e19f48
  camel: [194, 164, 128],     // #c2a480
  sand: [224, 204, 180],      // #e0ccb4
  ivory: [252, 250, 247],     // #fcfaf7
  tint: [246, 240, 232],      // #f6f0e8
  winBg: [244, 234, 218],     // #f4eada
  diffBg: [252, 239, 235],    // #fcefeb
  saveBg: [236, 247, 238],    // #ecf7ee
  saveText: [28, 102, 48],    // #1c6630
  muted: [118, 90, 66],       // #765a42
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
    .replace(/→/g, '->')
    .replace(/≤/g, '<=')
    .replace(/≥/g, '>=')
    .replace(/×/g, 'x')
    .replace(/÷/g, '/')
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

function fmtAmt(value, decimals = 2) {
  const num = Number(value) || 0;
  return num.toLocaleString('en-MY', {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  });
}

function fmtSignedAmt(value, decimals = 2) {
  const num = Number(value) || 0;
  const sign = num > 0 ? '+' : num < 0 ? '-' : '';
  return `${sign}${fmtAmt(Math.abs(num), decimals)}`;
}

function fmtSignedPct(value, decimals = 1) {
  const num = Number(value) || 0;
  const sign = num > 0 ? '+' : '';
  return `${sign}${num.toFixed(decimals)}%`;
}

function drawSectionHeader(doc, margin, contentW, y, title, rightNote = '') {
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.4);
  doc.text(safePdfText(title), margin, y);

  if (rightNote) {
    setText(doc, C.muted);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.6);
    doc.text(safePdfText(rightNote), margin + contentW, y, { align: 'right' });
  }
}

function drawFormulaStrip(doc, margin, contentW, y, text) {
  const h = 5.4;
  setFill(doc, C.tint);
  setStroke(doc, C.sand);
  doc.setLineWidth(0.24);
  doc.roundedRect(margin, y, contentW, h, 1.2, 1.2, 'FD');

  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.6);
  doc.text(safePdfText(text), margin + 2.6, y + 3.7);
  return y + h + 1.1;
}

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
  const pageH = 297;

  const k = analytics.kpis;
  const hd = comparison.hybridDetail || null;
  const isHybrid = quoteConfig?.pricing_model === 'hybrid' && Boolean(hd);
  const partnerRaw = quoteConfig?.transporter_name || 'SCH Logistics';
  const partner = /sch/i.test(partnerRaw) ? 'SCH Logistics' : partnerRaw;
  const partnerShort = /sch/i.test(partnerRaw) ? 'SCH' : partner.slice(0, 12);

  const monthCount = isHybrid
    ? hd.monthCount
    : Math.max(
        1,
        new Set((analytics.matchedInvoices || []).map((inv) => inv.billing_month).filter(Boolean)).size
      );
  const isMultiMonth = monthCount > 1;
  const includeReturns = Boolean(quoteConfig?.rates?.includeReturns);
  const returnRatePerCtn = Number(quoteConfig?.rates?.returnRatePerCtn) || 0;

  const gnpmWins = comparison.netDiff > 0.5;
  const totalGnpm = comparison.totalActual;
  const totalPartner = comparison.totalQuoted;
  const totalDiff = comparison.netDiff;
  const monthlyGnpm = totalGnpm / monthCount;
  const monthlyPartner = totalPartner / monthCount;
  const monthlyDiff = totalDiff / monthCount;
  const annualImpact = Math.abs(monthlyDiff * 12);
  const gnpmPerCtn = k.totalSelectedCtn > 0 ? totalGnpm / k.totalSelectedCtn : 0;
  const partnerPerCtn = k.totalSelectedCtn > 0 ? totalPartner / k.totalSelectedCtn : 0;
  const diffPerCtn = partnerPerCtn - gnpmPerCtn;
  const periodUnit = isMultiMonth ? '/ mo' : '';

  const periodLabel =
    selectedMonth === 'ALL'
      ? hd && hd.monthlyRows.length > 1
        ? `${hd.monthlyRows[0].label} - ${hd.monthlyRows[hd.monthlyRows.length - 1].label} (${monthCount} Months)`
        : `All Months (${monthCount}m)`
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
  const smallDropPct =
    hd?.tierStats?.small?.dropSharePct != null ? Math.round(hd.tierStats.small.dropSharePct) : 96;
  const estPallets = Math.round(hd?.estPalletsPerMonth || 33);
  const minPallets = hd?.minPallets || 100;
  const avgMonthlyCtn = isHybrid ? hd.avgMonthlyCtn : k.totalSelectedCtn / monthCount;

  // ===========================================================================
  // PAGE 1: EXECUTIVE SUMMARY, JUSTIFICATION & FINAL CONCLUSION
  // ===========================================================================
  const m1 = 13;
  const w1 = pageW - m1 * 2; // 184mm

  setFill(doc, C.white);
  doc.rect(0, 0, pageW, pageH, 'F');

  // 1. Header Band (y: 0 -> 23.5mm)
  setFill(doc, C.espresso);
  doc.rect(0, 0, pageW, 22.2, 'F');
  setFill(doc, C.gold);
  doc.rect(0, 22.2, pageW, 1.3, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.4);
  doc.text('WEST MALAYAN DISTRIBUTION  |  SOUTHERN LOGISTICS REVIEW', m1, 7.4);

  setText(doc, C.white);
  doc.setFontSize(15.2);
  doc.text(safePdfText(`GNPM vs. ${partner}`), m1, 14.8);

  setText(doc, C.sand);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.6);
  doc.text(safePdfText(`${statesLabel}  |  Excludes 99 Speedmart & Eco Shop`), m1, 19.6);

  setText(doc, C.white);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.4);
  doc.text(safePdfText(periodLabel), pageW - m1, 10.5, { align: 'right' });

  setText(doc, C.gold);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.1);
  doc.text('Page 1: Summary & Conclusion  |  Page 2: Full Calculations', pageW - m1, 16.5, { align: 'right' });

  // 2. Executive Verdict Banner (y: 28 -> 58mm)
  let y = 28;
  const verdictH = 30;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.35);
  doc.roundedRect(m1, y, w1, verdictH, 3.0, 3.0, 'FD');

  setFill(doc, C.espresso);
  doc.roundedRect(m1, y, 2.8, verdictH, 1.4, 1.4, 'F');

  const tileW = 39.5;
  const tileH = 22;
  const tileY = y + 4;
  const tile2X = pageW - m1 - tileW - 3.5;
  const tile1X = tile2X - tileW - 3;
  const leftTextMaxW = tile1X - (m1 + 8.5);

  const pillLabel =
    gnpmWins && isHybrid
      ? 'RECOMMENDED: DUAL-PARTNER PLAN'
      : gnpmWins
        ? 'LOWER COST: GNPM + BACKUP'
        : `RECOMMENDED: ${partnerShort.toUpperCase()}`;
  setFill(doc, C.espresso);
  doc.roundedRect(m1 + 6.5, y + 3.8, 65, 5.5, 2.7, 2.7, 'F');
  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.8);
  doc.text(pillLabel, m1 + 39, y + 7.4, { align: 'center' });

  setText(doc, C.espresso);
  doc.setFontSize(10.5);
  const headline =
    gnpmWins && isHybrid
      ? `Keep GNPM for Cost, Add ${partnerShort} as We Grow`
      : gnpmWins
        ? `Save ${formatRM(Math.abs(monthlyDiff), 0)} ${periodUnit} with GNPM`
        : `Switch to ${partnerShort} & Save ${formatRM(Math.abs(monthlyDiff), 0)} ${periodUnit}`;
  const headlineLines = doc.splitTextToSize(safePdfText(headline), leftTextMaxW - 2);
  doc.text(headlineLines[0], m1 + 6.5, y + 15.1);

  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.9);
  const subText =
    gnpmWins && isHybrid
      ? `GNPM saves ${formatRM(Math.abs(monthlyDiff), 0)}/month (~${formatRM(annualImpact, 0)}/year) today. However, relying on only one busy transporter puts deliveries at risk as our sales grow.`
      : `Saves ~${formatRM(annualImpact, 0)}/year (${partnerShort} is ${fmtSignedPct(comparison.netDiffPct, 1)} vs GNPM).`;
  const wrappedSub = doc.splitTextToSize(safePdfText(subText), leftTextMaxW);
  doc.text(wrappedSub, m1 + 6.5, y + 20.8);

  // Tile 1: GNPM
  setFill(doc, gnpmWins ? C.espresso : C.white);
  setStroke(doc, gnpmWins ? C.espresso : C.camel);
  doc.roundedRect(tile1X, tileY, tileW, tileH, 2.4, 2.4, 'FD');
  setText(doc, gnpmWins ? C.gold : C.muted);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.5);
  doc.text(gnpmWins ? 'GNPM  |  LOWER COST' : 'GNPM ACTUAL', tile1X + 3, tileY + 5.0);
  setText(doc, gnpmWins ? C.white : C.espresso);
  doc.setFontSize(11.2);
  doc.text(formatRM(monthlyGnpm, 0), tile1X + 3, tileY + 12.2);
  setText(doc, gnpmWins ? C.sand : C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.9);
  doc.text(`${isMultiMonth ? 'per month | ' : ''}${formatRM(gnpmPerCtn)} / ctn`, tile1X + 3, tileY + 18.0);

  // Tile 2: SCH
  setFill(doc, !gnpmWins ? C.espresso : C.white);
  setStroke(doc, !gnpmWins ? C.espresso : C.camel);
  doc.roundedRect(tile2X, tileY, tileW, tileH, 2.4, 2.4, 'FD');
  setText(doc, !gnpmWins ? C.gold : C.mahogany);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.5);
  doc.text(
    `${partnerShort.toUpperCase()}  (${fmtSignedPct(comparison.netDiffPct, 1)})`,
    tile2X + 3,
    tileY + 5.0
  );
  setText(doc, !gnpmWins ? C.white : C.espresso);
  doc.setFontSize(11.2);
  doc.text(formatRM(monthlyPartner, 0), tile2X + 3, tileY + 12.2);
  setText(doc, !gnpmWins ? C.sand : C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.9);
  doc.text(`${isMultiMonth ? 'per month | ' : ''}${formatRM(partnerPerCtn)} / ctn`, tile2X + 3, tileY + 18.0);

  // 3. Two-Column Cost Summary & Growth Scaling (y: 64 -> 132mm)
  y = 64;
  const midGap = 6;
  const leftColW = 94;
  const rightColW = w1 - leftColW - midGap; // 84mm
  const rightColX = m1 + leftColW + midGap;

  // --- LEFT: Plain-English Monthly Cost Summary ---
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.4);
  doc.text(isMultiMonth ? 'Average Monthly Cost Summary' : 'Monthly Cost Summary', m1, y);

  let ly = y + 3.0;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.3);
  doc.rect(m1, ly, leftColW, 6.6, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.0);
  doc.text('WHAT WE PAY FOR', m1 + 3, ly + 4.4);
  doc.text('GNPM', m1 + leftColW - 25, ly + 4.4, { align: 'right' });
  doc.text(partnerShort.toUpperCase(), m1 + leftColW - 3, ly + 4.4, { align: 'right' });
  ly += 6.6;

  const rentMonthly = isHybrid ? hd.monthlyStorage : 0;
  const trunkUnloadMonthly = isHybrid ? hd.monthlyLinehaul + hd.monthlyInbound : 0;
  const pickMonthly = isHybrid ? hd.totalPickingCost / monthCount : 0;
  const delMonthly = isHybrid ? hd.totalDeliveryCost / monthCount : 0;

  const costRows = isHybrid
    ? [
        {
          name: 'Warehouse Rental (Melaka)',
          note: `Must pay ${minPallets} pallets min. (we use ~${estPallets} pallets)`,
          gnpm: 'RM 0',
          sch: formatRM(rentMonthly, 0),
        },
        {
          name: 'Main Lorry + Unloading',
          note: `${hd.loadsPerMonth} x 40ft container from Penang to Melaka`,
          gnpm: 'Included',
          sch: formatRM(trunkUnloadMonthly, 0),
        },
        {
          name: 'Picking, Checking & Paperwork',
          note: `RM ${fmtAmt(hd.pickingPerCtn)} per carton handled`,
          gnpm: 'Included',
          sch: formatRM(pickMonthly, 0),
        },
        {
          name: 'Delivery to Customer Outlets',
          note: `${smallDropPct}% of outlet deliveries are under 100 cartons`,
          gnpm: formatRM(monthlyGnpm, 0),
          sch: formatRM(delMonthly, 0),
        },
      ]
    : comparison.breakdownRows.slice(0, 4).map((r) => ({
        name: r.label,
        note: r.volumeLabel,
        gnpm: formatRM(r.actualCost / monthCount, 0),
        sch: formatRM(r.quotedCost / monthCount, 0),
      }));

  costRows.forEach((row, idx) => {
    const rh = 9.4;
    if (idx % 2 === 1) {
      setFill(doc, C.ivory);
      doc.rect(m1, ly, leftColW, rh, 'F');
    }
    setStroke(doc, C.sand);
    doc.setLineWidth(0.2);
    doc.line(m1, ly + rh, m1 + leftColW, ly + rh);

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.8);
    doc.text(safePdfText(row.name), m1 + 3, ly + 4.0);

    setText(doc, C.muted);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.5);
    doc.text(safePdfText(row.note), m1 + 3, ly + 7.5);

    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.8);
    doc.text(row.gnpm, m1 + leftColW - 25, ly + 5.5, { align: 'right' });

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.text(row.sch, m1 + leftColW - 3, ly + 5.5, { align: 'right' });
    ly += rh;
  });

  // Total row
  setFill(doc, C.winBg);
  setStroke(doc, C.bronze);
  doc.setLineWidth(0.32);
  doc.rect(m1, ly, leftColW, 7.4, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.9);
  doc.text('TOTAL PER MONTH', m1 + 3, ly + 5.0);
  doc.text(formatRM(monthlyGnpm, 0), m1 + leftColW - 25, ly + 5.0, { align: 'right' });
  setText(doc, gnpmWins ? C.mahogany : C.espresso);
  doc.text(formatRM(monthlyPartner, 0), m1 + leftColW - 3, ly + 5.0, { align: 'right' });
  ly += 7.4;

  // Avg per carton row
  setFill(doc, C.tint);
  doc.rect(m1, ly, leftColW, 6.4, 'F');
  setText(doc, C.chestnut);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.4);
  doc.text('AVERAGE COST PER CARTON', m1 + 3, ly + 4.3);
  doc.text(formatRM(gnpmPerCtn), m1 + leftColW - 25, ly + 4.3, { align: 'right' });
  setText(doc, gnpmWins ? C.mahogany : C.espresso);
  doc.text(formatRM(partnerPerCtn), m1 + leftColW - 3, ly + 4.3, { align: 'right' });

  // --- RIGHT: What Happens When Sales Grow ---
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.4);
  doc.text('What Happens When Sales Volume Grows', rightColX, y);

  let ry = y + 3.0;
  const gnpm1x = monthlyGnpm;
  const schVar1x = isHybrid ? trunkUnloadMonthly + pickMonthly + delMonthly : monthlyPartner;
  const sch1x = monthlyPartner;
  const gnpm15 = gnpm1x * 1.5;
  const sch15 = isHybrid ? rentMonthly + schVar1x * 1.5 : monthlyPartner * 1.5;
  const gnpm2x = gnpm1x * 2;
  const sch2x = isHybrid ? rentMonthly + schVar1x * 2 : monthlyPartner * 2;
  const negSch2x = isHybrid
    ? 4000 + hd.loadsPerMonth * 2 * (hd.linehaul40Rate + 300) + avgMonthlyCtn * 2 * (hd.pickingPerCtn + 2.5)
    : monthlyPartner * 1.8;

  const scaleRows = [
    {
      label: `Today (1x | ~${estPallets} plt)`,
      gnpm: formatK(gnpm1x),
      sch: formatK(sch1x),
      gap: fmtSignedPct(((sch1x - gnpm1x) / Math.max(gnpm1x, 1)) * 100, 0),
    },
    {
      label: `1.5x Sales (~${Math.round(estPallets * 1.5)} plt)`,
      gnpm: formatK(gnpm15),
      sch: formatK(sch15),
      gap: fmtSignedPct(((sch15 - gnpm15) / Math.max(gnpm15, 1)) * 100, 0),
    },
    {
      label: `2x Sales (~${Math.round(estPallets * 2)} plt)`,
      gnpm: formatK(gnpm2x),
      sch: formatK(sch2x),
      gap: fmtSignedPct(((sch2x - gnpm2x) / Math.max(gnpm2x, 1)) * 100, 0),
    },
    {
      label: `If ${partnerShort} Revises (2x)*`,
      gnpm: formatK(gnpm2x),
      sch: formatK(negSch2x),
      gap: fmtSignedPct(((negSch2x - gnpm2x) / Math.max(gnpm2x, 1)) * 100, 0),
      highlight: true,
    },
  ];

  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.3);
  doc.rect(rightColX, ry, rightColW, 6.6, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.9);
  doc.text('SALES VOLUME', rightColX + 2.6, ry + 4.4);
  doc.text('GNPM', rightColX + rightColW - 31, ry + 4.4, { align: 'right' });
  doc.text(partnerShort.toUpperCase(), rightColX + rightColW - 15, ry + 4.4, { align: 'right' });
  doc.text('EXTRA', rightColX + rightColW - 2.4, ry + 4.4, { align: 'right' });
  ry += 6.6;

  scaleRows.forEach((sr, idx) => {
    const rh = 7.3;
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
    doc.setFontSize(7.0);
    doc.text(safePdfText(sr.label), rightColX + 2.6, ry + 4.7);

    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    doc.text(sr.gnpm, rightColX + rightColW - 31, ry + 4.7, { align: 'right' });

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.text(sr.sch, rightColX + rightColW - 15, ry + 4.7, { align: 'right' });

    setText(doc, sr.highlight ? C.copper : C.mahogany);
    doc.text(sr.gap, rightColX + rightColW - 2.4, ry + 4.7, { align: 'right' });
    ry += rh;
  });

  // Compact visual comparison bar box underneath scaling table
  ry += 2.8;
  const miniBarH = 22.8;
  setFill(doc, C.ivory);
  setStroke(doc, C.sand);
  doc.setLineWidth(0.25);
  doc.roundedRect(rightColX, ry, rightColW, miniBarH, 2.2, 2.2, 'FD');

  const maxB = Math.max(monthlyGnpm, monthlyPartner, 1);
  const bx = rightColX + 14;
  const bMaxW = rightColW - 34;

  const bw1 = Math.max(5, (monthlyGnpm / maxB) * bMaxW);
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.0);
  doc.text('GNPM', rightColX + 3, ry + 5.8);
  setFill(doc, C.espresso);
  doc.roundedRect(bx, ry + 2.7, bw1, 4.5, 1.1, 1.1, 'F');
  doc.text(formatK(monthlyGnpm), bx + bw1 + 2.2, ry + 5.8);

  setText(doc, C.espresso);
  doc.text(partnerShort, rightColX + 3, ry + 12.4);
  if (isHybrid) {
    const wDel = ((delMonthly + pickMonthly) / maxB) * bMaxW;
    const wTrk = (trunkUnloadMonthly / maxB) * bMaxW;
    const wRent = (rentMonthly / maxB) * bMaxW;
    let cx = bx;
    if (wDel > 0) {
      setFill(doc, C.gold);
      doc.rect(cx, ry + 9.3, wDel, 4.5, 'F');
      cx += wDel;
    }
    if (wTrk > 0) {
      setFill(doc, C.copper);
      doc.rect(cx, ry + 9.3, wTrk, 4.5, 'F');
      cx += wTrk;
    }
    if (wRent > 0) {
      setFill(doc, C.mahogany);
      doc.rect(cx, ry + 9.3, wRent, 4.5, 'F');
      cx += wRent;
    }
    setText(doc, C.mahogany);
    doc.text(formatK(monthlyPartner), cx + 2.2, ry + 12.4);

    const legY = ry + 17.5;
    const legItems = [
      { col: C.gold, lbl: 'Delivery & Picking' },
      { col: C.copper, lbl: 'Lorry & Unload' },
      { col: C.mahogany, lbl: 'Rent' },
    ];
    let lx = rightColX + 3;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.0);
    legItems.forEach((li) => {
      setFill(doc, li.col);
      doc.roundedRect(lx, legY - 1.9, 2.1, 2.1, 0.4, 0.4, 'F');
      setText(doc, C.muted);
      doc.text(li.lbl, lx + 3.0, legY);
      lx += doc.getTextWidth(li.lbl) + 6.0;
    });
  } else {
    const bw2 = Math.max(5, (monthlyPartner / maxB) * bMaxW);
    setFill(doc, C.sienna);
    doc.roundedRect(bx, ry + 9.3, bw2, 4.5, 1.1, 1.1, 'F');
    setText(doc, C.mahogany);
    doc.text(formatK(monthlyPartner), bx + bw2 + 2.2, ry + 12.4);
  }

  setText(doc, C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(5.9);
  doc.text('*Revised SCH = RM 300 unload + RM 2.50 flat delivery/carton', rightColX + 3, ry + 21.3);

  // 4. Three-Pillar Justification Cards (y: 137 -> 208mm)
  y = 137;
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(9.5);
  doc.text('Why This Plan Makes Sense (3 Simple Reasons)', m1, y);

  y += 3.3;
  const cardGap = 4;
  const cardW = (w1 - cardGap * 2) / 3; // 58.67mm each
  const cardH = 68;

  const pillars = [
    {
      accent: C.espresso,
      tag: '1. COST COMPARISON',
      title: 'GNPM Costs Less Today',
      points: [
        `Saves ${formatRM(Math.abs(monthlyDiff), 0)}/month (~${formatRM(annualImpact, 0)}/year) because there is RM 0 monthly warehouse rent.`,
        `${smallDropPct}% of our outlet deliveries are under 100 cartons, which hits ${partnerShort}'s highest RM 3.00/carton rate.`,
        'GNPM shares lorries with KL/Selangor and handles return goods (RM 3/ctn), keeping our cost per carton low.',
      ],
    },
    {
      accent: C.copper,
      tag: '2. DELIVERY RISK',
      title: 'Why Not 1 Partner Only',
      points: [
        `GNPM runs busy multi-stop lorries (avg ${avgStopsTxt} stops, up to 23 stops on one lorry).`,
        `Deliveries take ${avgDaysTxt} days on average and up to ${maxDaysTxt} days during busy weeks.`,
        'Depending 100% on one small fleet creates late-delivery and stockout risk when orders spike.',
      ],
    },
    {
      accent: C.gold,
      tag: '3. FUTURE GROWTH',
      title: `How ${partnerShort} Warehouse Helps`,
      points: [
        'Keeping ready stock in Melaka speeds up Southern outlet delivery to 1-2 days.',
        'Handles higher factory production smoothly without overloading Penang dispatch.',
        `Today we only use ~${estPallets} of ${minPallets} minimum pallets; once sales grow 1.5x-2x, warehouse rent becomes worthwhile.`,
      ],
    },
  ];

  pillars.forEach((p, idx) => {
    const cx = m1 + idx * (cardW + cardGap);
    setFill(doc, C.ivory);
    setStroke(doc, C.camel);
    doc.setLineWidth(0.3);
    doc.roundedRect(cx, y, cardW, cardH, 2.8, 2.8, 'FD');

    setFill(doc, p.accent);
    doc.roundedRect(cx, y, cardW, 2.4, 1.2, 1.2, 'F');

    setText(doc, C.muted);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.7);
    doc.text(p.tag, cx + 3.8, y + 7.8);

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(9.0);
    doc.text(safePdfText(p.title), cx + 3.8, y + 13.2);

    let py = y + 19.8;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(7.6);
    p.points.forEach((pt) => {
      setFill(doc, p.accent);
      doc.circle(cx + 5.0, py - 1.1, 0.85, 'F');
      setText(doc, C.chestnut);
      const lines = doc.splitTextToSize(safePdfText(pt), cardW - 11);
      doc.text(lines, cx + 7.6, py);
      py += lines.length * 3.7 + 3.8;
    });
  });

  // 5. Negotiation Terms Box (y: 213 -> 235mm)
  y = 213;
  const negH = 22;
  setFill(doc, C.tint);
  setStroke(doc, C.camel);
  doc.setLineWidth(0.3);
  doc.roundedRect(m1, y, w1, negH, 2.8, 2.8, 'FD');

  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.1);
  doc.text(`4 Things to Ask ${partnerShort} to Revise Before Signing`, m1 + 4.5, y + 6.4);

  const chips = [
    'Lower min. to 50-60 pallets',
    'Cut RM 600 unloading fee',
    'RM 2.50/ctn under 100 ctn',
    `Cap RM ${(hd?.dieselBasePrice ?? 2.15).toFixed(2)}/L diesel & returns`,
  ];
  const chipGap = 3;
  const chipW = (w1 - 9 - chipGap * 3) / 4;
  chips.forEach((txt, idx) => {
    const chX = m1 + 4.5 + idx * (chipW + chipGap);
    setFill(doc, C.white);
    setStroke(doc, C.camel);
    doc.setLineWidth(0.25);
    doc.roundedRect(chX, y + 9.5, chipW, 9.2, 2, 2, 'FD');
    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.8);
    const cLines = doc.splitTextToSize(safePdfText(txt), chipW - 3.5);
    const textY = cLines.length > 1 ? y + 13.3 : y + 15.1;
    doc.text(cLines, chX + chipW / 2, textY, { align: 'center' });
  });

  // 6. Final Recommendation Dark Bar (y: 240 -> 276mm)
  const fy = y + negH + 5;
  const fh = 36;
  setFill(doc, C.espresso);
  doc.roundedRect(m1, fy, w1, fh, 3, 3, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(8.4);
  doc.text('FINAL CONCLUSION & RECOMMENDATION  |  PHASED DUAL-PARTNER PLAN', m1 + 5, fy + 6.8);

  const steps = gnpmWins
    ? [
        `1. Keep GNPM as our main Southern transporter (~70%) now to protect ${formatRM(Math.abs(monthlyDiff), 0)}/month in cost savings.`,
        `2. Avoid relying on one transporter: ask ${partnerShort} to revise the 4 terms above (and remove auto-renewal).`,
        '3. Once rates are revised or sales grow 1.5x-2x, keep fast-moving Southern stock in Melaka for faster 1-2 day delivery.',
      ]
    : [
        `1. Move Southern stock to ${partnerShort} for lower cost (${formatRM(Math.abs(monthlyDiff), 0)}/month saved) and 1-2 day delivery.`,
        '2. Keep GNPM for KL/Selangor deliveries, return goods, and backup during peak weeks.',
        '3. Confirm diesel price caps, return rates, and no auto-renewal in writing before signing.',
      ];

  let sy = fy + 13.5;
  setText(doc, C.white);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(7.9);
  steps.forEach((st) => {
    const sLines = doc.splitTextToSize(safePdfText(st), w1 - 10);
    doc.text(sLines, m1 + 5, sy);
    sy += sLines.length * 4.1 + 2.4;
  });

  // Page 1 Footer
  setText(doc, C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.6);
  doc.text(`Generated ${todayStr}  |  West Malayan Distribution`, m1, pageH - 6);
  doc.setFont('helvetica', 'bold');
  doc.text('See Page 2 for full step-by-step cost calculations  |  Page 1 of 2', pageW - m1, pageH - 6, {
    align: 'right',
  });

  // ===========================================================================
  // PAGE 2: STEP-BY-STEP COST CALCULATIONS (SIMPLE WORDS)
  // ===========================================================================
  doc.addPage('a4', 'portrait');
  const margin = 12;
  const contentW = pageW - margin * 2; // 186mm

  setFill(doc, C.white);
  doc.rect(0, 0, pageW, pageH, 'F');

  // Header Band (y: 0 -> 18mm)
  setFill(doc, C.espresso);
  doc.rect(0, 0, pageW, 16.8, 'F');
  setFill(doc, C.gold);
  doc.rect(0, 16.8, pageW, 1.2, 'F');

  setText(doc, C.gold);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.1);
  doc.text('WEST MALAYAN DISTRIBUTION  |  STEP-BY-STEP COST CALCULATIONS', margin, 5.8);

  setText(doc, C.white);
  doc.setFontSize(12.6);
  doc.text('Where Every Number Comes From', margin, 12.8);

  setText(doc, C.white);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.8);
  doc.text(safePdfText(periodLabel), pageW - margin, 7.2, { align: 'right' });
  setText(doc, C.sand);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.9);
  doc.text(safePdfText(`${statesLabel}  |  Excl. 99 Speedmart & Eco Shop`), pageW - margin, 12.4, {
    align: 'right',
  });

  // Plain-English Quick Guide Strip (y: 20.5 -> 36.5mm)
  y = 20.5;
  const guideGap = 3;
  const guideW = (contentW - guideGap * 2) / 3; // 60mm each
  const guideH = 16.5;
  const guideItems = [
    {
      title: 'What is "% of Total Cartons"?',
      desc: 'How much of our total carton volume goes to each state (State Cartons divided by All Cartons).',
    },
    {
      title: 'What is an "Outlet Delivery"?',
      desc: 'One stop at a customer outlet on a lorry trip. Multiple POs to the same outlet on the same lorry = 1 delivery.',
    },
    {
      title: 'What is "Melaka Hub Cost"?',
      desc: `${partnerShort}'s fixed monthly warehouse charges: Warehouse Rental + Penang-to-Melaka Lorry + Container Unloading.`,
    },
  ];

  guideItems.forEach((g, idx) => {
    const gx = margin + idx * (guideW + guideGap);
    setFill(doc, C.tint);
    setStroke(doc, C.camel);
    doc.setLineWidth(0.24);
    doc.roundedRect(gx, y, guideW, guideH, 1.8, 1.8, 'FD');

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.8);
    doc.text(safePdfText(g.title), gx + 2.6, y + 4.4);

    setText(doc, C.chestnut);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.2);
    const lines = doc.splitTextToSize(safePdfText(g.desc), guideW - 5.2);
    doc.text(lines, gx + 2.6, y + 8.1);
  });

  y += guideH + 4.6;

  // Common table sizes for Page 2
  const thH = 5.5;
  const rowH = 5.2;
  const totH = 5.6;

  // ---------------------------------------------------------------------------
  // SECTION 1: HOW GNPM'S COST IS CALCULATED
  // ---------------------------------------------------------------------------
  drawSectionHeader(
    doc,
    margin,
    contentW,
    y,
    '1. HOW GNPM COST IS CALCULATED (FROM ACTUAL INVOICES)',
    `${k.totalTrips} unique lorry trips (${k.pureTripsCount} Southern-only, ${k.sharedTripsCount} shared with KL/Selangor)`
  );
  y += 1.9;
  y = drawFormulaStrip(
    doc,
    margin,
    contentW,
    y,
    'How each lorry bill is split:  Lorry Cost Per Carton = Lorry Bill / Total Cartons on Lorry  ->  State Cost = State Cartons x Lorry Cost Per Carton'
  );

  setFill(doc, C.espresso);
  doc.rect(margin, y, contentW, thH, 'F');
  setText(doc, C.white);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(6.5);

  const s1Col = isMultiMonth
    ? { state: margin + 2.5, trips: margin + 56, ctn: margin + 78, share: margin + 102, total: margin + 132, monthly: margin + 160, unit: margin + 183.5 }
    : { state: margin + 2.5, trips: margin + 66, ctn: margin + 94, share: margin + 122, total: margin + 155, monthly: null, unit: margin + 183.5 };

  doc.text('STATE', s1Col.state, y + 3.8);
  doc.text('LORRY TRIPS*', s1Col.trips, y + 3.8, { align: 'right' });
  doc.text('CARTONS', s1Col.ctn, y + 3.8, { align: 'right' });
  doc.text('% OF CARTONS', s1Col.share, y + 3.8, { align: 'right' });
  doc.text(isMultiMonth ? `${monthCount}-MO COST (RM)` : 'TOTAL COST (RM)', s1Col.total, y + 3.8, { align: 'right' });
  if (isMultiMonth) doc.text('AVG / MO (RM)', s1Col.monthly, y + 3.8, { align: 'right' });
  doc.text('COST / CTN', s1Col.unit, y + 3.8, { align: 'right' });
  y += thH;

  analytics.byState.forEach((s, idx) => {
    if (idx % 2 === 1) {
      setFill(doc, C.ivory);
      doc.rect(margin, y, contentW, rowH, 'F');
    }
    setStroke(doc, C.sand);
    doc.setLineWidth(0.18);
    doc.line(margin, y + rowH, margin + contentW, y + rowH);

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    doc.text(safePdfText(s.state), s1Col.state, y + 3.7);

    doc.setFont('helvetica', 'normal');
    setText(doc, C.chestnut);
    doc.text(String(s.trips), s1Col.trips, y + 3.7, { align: 'right' });
    doc.text(formatNumber(s.ctn), s1Col.ctn, y + 3.7, { align: 'right' });
    doc.text(`${s.ctnSharePct.toFixed(1)}%`, s1Col.share, y + 3.7, { align: 'right' });

    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.text(fmtAmt(s.cost), s1Col.total, y + 3.7, { align: 'right' });
    if (isMultiMonth) doc.text(fmtAmt(s.cost / monthCount), s1Col.monthly, y + 3.7, { align: 'right' });
    doc.setFont('helvetica', 'normal');
    doc.text(`RM ${fmtAmt(s.avgCostPerCtn)}`, s1Col.unit, y + 3.7, { align: 'right' });
    y += rowH;
  });

  setFill(doc, C.winBg);
  setStroke(doc, C.bronze);
  doc.setLineWidth(0.26);
  doc.rect(margin, y, contentW, totH, 'FD');
  setText(doc, C.espresso);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(7.1);
  doc.text(includeReturns ? 'OUTBOUND TOTAL (GNPM)' : 'TOTAL GNPM ACTUAL', s1Col.state, y + 4.0);
  doc.text(String(k.totalTrips), s1Col.trips, y + 4.0, { align: 'right' });
  doc.text(formatNumber(k.totalSelectedCtn), s1Col.ctn, y + 4.0, { align: 'right' });
  doc.text('100.0%', s1Col.share, y + 4.0, { align: 'right' });
  doc.text(fmtAmt(k.totalAllocatedCost), s1Col.total, y + 4.0, { align: 'right' });
  if (isMultiMonth) doc.text(fmtAmt(k.totalAllocatedCost / monthCount), s1Col.monthly, y + 4.0, { align: 'right' });
  doc.text(`RM ${fmtAmt(k.avgCostPerCtn)}`, s1Col.unit, y + 4.0, { align: 'right' });
  y += totH + 3.2;

  setText(doc, C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.2);
  doc.text(
    '*State lorry trip numbers add up higher than 34 because a single lorry often delivers to 2 or 3 states on the same trip.',
    margin,
    y
  );
  y += 4.6;

  // ---------------------------------------------------------------------------
  // HYBRID MODEL SECTIONS 2 - 5 (SCH LOGISTICS)
  // ---------------------------------------------------------------------------
  if (isHybrid) {
    // SECTION 2: HOW SCH COST IS CALCULATED (ITEM BY ITEM)
    drawSectionHeader(
      doc,
      margin,
      contentW,
      y,
      `2. HOW ${partnerShort.toUpperCase()} COST IS CALCULATED (ITEM BY ITEM)`,
      `Based on ${partner} quotation dated ${hd.quoteDate || '23 Dec 2026'}`
    );
    y += 1.9;

    setFill(doc, C.espresso);
    doc.rect(margin, y, contentW, thH, 'F');
    setText(doc, C.white);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.5);

    const s2Col = isMultiMonth
      ? { item: margin + 2.5, formula: margin + 52, monthly: margin + 141, total: margin + 165, unit: margin + 183.5 }
      : { item: margin + 2.5, formula: margin + 54, monthly: null, total: margin + 161, unit: margin + 183.5 };

    doc.text(`${partnerShort.toUpperCase()} CHARGE ITEM`, s2Col.item, y + 3.8);
    doc.text('HOW IT IS CALCULATED (QTY x RATE)', s2Col.formula, y + 3.8);
    if (isMultiMonth) doc.text('PER MONTH (RM)', s2Col.monthly, y + 3.8, { align: 'right' });
    doc.text(isMultiMonth ? `${monthCount}-MO TOTAL (RM)` : 'TOTAL (RM)', s2Col.total, y + 3.8, { align: 'right' });
    doc.text('COST / CTN', s2Col.unit, y + 3.8, { align: 'right' });
    y += thH;

    const totalCtn = Math.max(1, k.totalSelectedCtn);
    const schRows = [
      {
        name: '1. Warehouse Rental (Melaka)',
        formula: `Min. ${formatNumber(hd.minPallets)} pallets x RM ${fmtAmt(hd.palletMonthlyRate)} / pallet / month`,
        monthly: hd.monthlyStorage,
        total: hd.totalStorage,
      },
      {
        name: '2. Penang to Melaka Lorry',
        formula: `${hd.loadsPerMonth} x 40ft containers/mo x RM ${fmtAmt(hd.linehaul40Rate)} each`,
        monthly: hd.monthlyLinehaul,
        total: hd.totalLinehaul,
      },
      {
        name: '3. Container Unloading Fee',
        formula: `${hd.loadsPerMonth} x 40ft containers/mo x RM ${fmtAmt(hd.inbound40Rate)} each`,
        monthly: hd.monthlyInbound,
        total: hd.totalInbound,
      },
      {
        name: '4. Picking, Checking & POD',
        formula: isMultiMonth
          ? `${formatNumber(hd.avgMonthlyCtn, 1)} cartons/mo x RM ${fmtAmt(hd.pickingPerCtn)} (${formatNumber(k.totalSelectedCtn)} total)`
          : `${formatNumber(k.totalSelectedCtn)} cartons x RM ${fmtAmt(hd.pickingPerCtn)} per carton`,
        monthly: hd.totalPickingCost / monthCount,
        total: hd.totalPickingCost,
      },
      {
        name: '5. Delivery to Customer Outlets',
        formula: `${hd.tierStats.totalDrops} outlet deliveries, ${formatNumber(k.totalSelectedCtn)} cartons (see Section 3)`,
        monthly: hd.totalDeliveryCost / monthCount,
        total: hd.totalDeliveryCost,
      },
    ];

    if (includeReturns && analytics.returns.totalCtn > 0) {
      schRows.push({
        name: '6. Return Goods',
        formula: `${formatNumber(analytics.returns.totalCtn)} return cartons x RM ${fmtAmt(returnRatePerCtn)} / carton`,
        monthly: comparison.quotedReturns / monthCount,
        total: comparison.quotedReturns,
      });
    }

    schRows.forEach((r, idx) => {
      if (idx % 2 === 1) {
        setFill(doc, C.ivory);
        doc.rect(margin, y, contentW, rowH, 'F');
      }
      setStroke(doc, C.sand);
      doc.setLineWidth(0.18);
      doc.line(margin, y + rowH, margin + contentW, y + rowH);

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.9);
      doc.text(safePdfText(r.name), s2Col.item, y + 3.7);

      setText(doc, C.chestnut);
      doc.setFont('helvetica', 'normal');
      doc.setFontSize(6.7);
      doc.text(safePdfText(r.formula), s2Col.formula, y + 3.7);

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.9);
      if (isMultiMonth) doc.text(fmtAmt(r.monthly), s2Col.monthly, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(r.total), s2Col.total, y + 3.7, { align: 'right' });

      setText(doc, C.muted);
      doc.setFont('helvetica', 'normal');
      doc.text(fmtAmt(r.total / totalCtn), s2Col.unit, y + 3.7, { align: 'right' });
      y += rowH;
    });

    // Total SCH row
    setFill(doc, C.winBg);
    setStroke(doc, C.bronze);
    doc.setLineWidth(0.26);
    doc.rect(margin, y, contentW, totH, 'FD');
    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    doc.text(`TOTAL ${partnerShort.toUpperCase()} COST`, s2Col.item, y + 3.9);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.7);
    doc.text(`Sum of Items 1 to ${schRows.length}`, s2Col.formula, y + 3.9);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    if (isMultiMonth) doc.text(fmtAmt(monthlyPartner), s2Col.monthly, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(totalPartner), s2Col.total, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(partnerPerCtn), s2Col.unit, y + 3.9, { align: 'right' });
    y += totH;

    // Difference row
    setFill(doc, totalDiff > 0 ? C.diffBg : C.saveBg);
    setStroke(doc, C.camel);
    doc.setLineWidth(0.24);
    doc.rect(margin, y, contentW, totH, 'FD');
    setText(doc, totalDiff > 0 ? C.mahogany : C.saveText);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    doc.text(
      totalDiff > 0 ? `EXTRA COST (${partnerShort.toUpperCase()} MINUS GNPM)` : `SAVINGS (${partnerShort.toUpperCase()} MINUS GNPM)`,
      s2Col.item,
      y + 3.9
    );
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(6.6);
    doc.text(
      safePdfText(`RM ${fmtAmt(monthlyPartner)} minus RM ${fmtAmt(monthlyGnpm)} (${fmtSignedPct(comparison.netDiffPct, 1)})`),
      s2Col.formula,
      y + 3.9
    );
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    if (isMultiMonth) doc.text(fmtSignedAmt(monthlyDiff), s2Col.monthly, y + 3.9, { align: 'right' });
    doc.text(fmtSignedAmt(totalDiff), s2Col.total, y + 3.9, { align: 'right' });
    doc.text(fmtSignedAmt(diffPerCtn), s2Col.unit, y + 3.9, { align: 'right' });
    y += totH + 4.4;

    // SECTION 3: HOW OUTLET DELIVERY COST (ITEM 5) IS CALCULATED
    drawSectionHeader(
      doc,
      margin,
      contentW,
      y,
      `3. HOW ${partnerShort.toUpperCase()} OUTLET DELIVERY COST (ITEM 5) IS CALCULATED`,
      'Rate depends on how many cartons go to an outlet on one trip'
    );
    y += 1.9;

    setFill(doc, C.espresso);
    doc.rect(margin, y, contentW, thH, 'F');
    setText(doc, C.white);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.3);

    const s3Col = isMultiMonth
      ? { tier: margin + 2.5, drops: margin + 52, dropPct: margin + 70, ctn: margin + 91, ctnPct: margin + 109, rate: margin + 131, total: margin + 158, monthly: margin + 183.5 }
      : { tier: margin + 2.5, drops: margin + 58, dropPct: margin + 80, ctn: margin + 105, ctnPct: margin + 127, rate: margin + 153, total: margin + 183.5, monthly: null };

    doc.text('ORDER SIZE PER DELIVERY', s3Col.tier, y + 3.8);
    doc.text('DELIVERIES', s3Col.drops, y + 3.8, { align: 'right' });
    doc.text('% OF DELIV.', s3Col.dropPct, y + 3.8, { align: 'right' });
    doc.text('CARTONS', s3Col.ctn, y + 3.8, { align: 'right' });
    doc.text('% OF CTN', s3Col.ctnPct, y + 3.8, { align: 'right' });
    doc.text('x RATE / CTN', s3Col.rate, y + 3.8, { align: 'right' });
    doc.text(isMultiMonth ? `= ${monthCount}-MO COST` : '= TOTAL (RM)', s3Col.total, y + 3.8, { align: 'right' });
    if (isMultiMonth) doc.text('AVG / MO (RM)', s3Col.monthly, y + 3.8, { align: 'right' });
    y += thH;

    const tierList = [
      { ...hd.tierStats.small, plainLabel: `Under ${hd.tier1MaxCtn + 1} Cartons` },
      { ...hd.tierStats.medium, plainLabel: `${hd.tier1MaxCtn + 1} to ${hd.tier2MaxCtn} Cartons` },
      { ...hd.tierStats.large, plainLabel: `${hd.tier2MaxCtn + 1}+ Cartons` },
    ];

    tierList.forEach((tr, idx) => {
      if (idx % 2 === 1) {
        setFill(doc, C.ivory);
        doc.rect(margin, y, contentW, rowH, 'F');
      }
      setStroke(doc, C.sand);
      doc.setLineWidth(0.18);
      doc.line(margin, y + rowH, margin + contentW, y + rowH);

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.9);
      doc.text(safePdfText(tr.plainLabel), s3Col.tier, y + 3.7);

      setText(doc, C.chestnut);
      doc.setFont('helvetica', 'normal');
      doc.text(formatNumber(tr.drops), s3Col.drops, y + 3.7, { align: 'right' });
      doc.text(`${tr.dropSharePct.toFixed(1)}%`, s3Col.dropPct, y + 3.7, { align: 'right' });
      doc.text(formatNumber(tr.ctn), s3Col.ctn, y + 3.7, { align: 'right' });
      doc.text(`${tr.ctnSharePct.toFixed(1)}%`, s3Col.ctnPct, y + 3.7, { align: 'right' });
      doc.text(`RM ${fmtAmt(tr.rate)}`, s3Col.rate, y + 3.7, { align: 'right' });

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.text(fmtAmt(tr.cost), s3Col.total, y + 3.7, { align: 'right' });
      if (isMultiMonth) doc.text(fmtAmt(tr.cost / monthCount), s3Col.monthly, y + 3.7, { align: 'right' });
      y += rowH;
    });

    const avgDelRate = hd.tierStats.totalCtn > 0 ? hd.totalDeliveryCost / hd.tierStats.totalCtn : 0;
    setFill(doc, C.winBg);
    setStroke(doc, C.bronze);
    doc.setLineWidth(0.26);
    doc.rect(margin, y, contentW, totH, 'FD');
    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    doc.text('TOTAL OUTLET DELIVERY (Item 5)', s3Col.tier, y + 3.9);
    doc.text(formatNumber(hd.tierStats.totalDrops), s3Col.drops, y + 3.9, { align: 'right' });
    doc.text('100.0%', s3Col.dropPct, y + 3.9, { align: 'right' });
    doc.text(formatNumber(hd.tierStats.totalCtn), s3Col.ctn, y + 3.9, { align: 'right' });
    doc.text('100.0%', s3Col.ctnPct, y + 3.9, { align: 'right' });
    doc.text(`RM ${fmtAmt(avgDelRate)} avg`, s3Col.rate, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(hd.totalDeliveryCost), s3Col.total, y + 3.9, { align: 'right' });
    if (isMultiMonth) doc.text(fmtAmt(hd.totalDeliveryCost / monthCount), s3Col.monthly, y + 3.9, { align: 'right' });
    y += totH + 4.4;

    // SECTION 4: MONTH-BY-MONTH COST CHECK
    drawSectionHeader(
      doc,
      margin,
      contentW,
      y,
      '4. MONTH-BY-MONTH COST CHECK',
      'All costs in RM  |  Lorry+Unload = Penang-Melaka Lorry + Unloading'
    );
    y += 1.9;

    setFill(doc, C.espresso);
    doc.rect(margin, y, contentW, thH, 'F');
    setText(doc, C.white);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.3);

    const s4Col = {
      month: margin + 2.5,
      ctn: margin + 35,
      gnpm: margin + 55,
      storage: margin + 74,
      trunk: margin + 95,
      pick: margin + 112,
      del: margin + 131,
      sch: margin + 152,
      diff: margin + 183.5,
    };

    doc.text('MONTH', s4Col.month, y + 3.8);
    doc.text('CARTONS', s4Col.ctn, y + 3.8, { align: 'right' });
    doc.text('GNPM', s4Col.gnpm, y + 3.8, { align: 'right' });
    doc.text('RENT', s4Col.storage, y + 3.8, { align: 'right' });
    doc.text('LORRY+UNLD', s4Col.trunk, y + 3.8, { align: 'right' });
    doc.text('PICKING', s4Col.pick, y + 3.8, { align: 'right' });
    doc.text('DELIVERY', s4Col.del, y + 3.8, { align: 'right' });
    doc.text(`${partnerShort.toUpperCase()} TOTAL`, s4Col.sch, y + 3.8, { align: 'right' });
    doc.text('EXTRA (RM / %)', s4Col.diff, y + 3.8, { align: 'right' });
    y += thH;

    hd.monthlyRows.slice(0, 4).forEach((m, idx) => {
      if (idx % 2 === 1) {
        setFill(doc, C.ivory);
        doc.rect(margin, y, contentW, rowH, 'F');
      }
      setStroke(doc, C.sand);
      doc.setLineWidth(0.18);
      doc.line(margin, y + rowH, margin + contentW, y + rowH);

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.8);
      doc.text(safePdfText(m.label), s4Col.month, y + 3.7);

      setText(doc, C.chestnut);
      doc.setFont('helvetica', 'normal');
      doc.text(formatNumber(m.ctn), s4Col.ctn, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(m.gnpmCost), s4Col.gnpm, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(m.storageCost), s4Col.storage, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(m.linehaulCost + m.inboundCost), s4Col.trunk, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(m.pickingCost), s4Col.pick, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(m.deliveryCost), s4Col.del, y + 3.7, { align: 'right' });

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.text(fmtAmt(m.schCost), s4Col.sch, y + 3.7, { align: 'right' });

      setText(doc, m.diff > 0 ? C.mahogany : C.saveText);
      doc.text(`${fmtSignedAmt(m.diff)} (${fmtSignedPct(m.diffPct, 1)})`, s4Col.diff, y + 3.7, { align: 'right' });
      y += rowH;
    });

    if (isMultiMonth) {
      const outDiff = comparison.quotedOutbound - comparison.actualOutbound;
      const outDiffPct = comparison.actualOutbound > 0 ? (outDiff / comparison.actualOutbound) * 100 : 0;

      setFill(doc, C.winBg);
      setStroke(doc, C.bronze);
      doc.setLineWidth(0.24);
      doc.rect(margin, y, contentW, rowH + 0.2, 'FD');
      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.8);
      doc.text(`${monthCount}-Month Total`, s4Col.month, y + 3.8);
      doc.text(formatNumber(k.totalSelectedCtn), s4Col.ctn, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(comparison.actualOutbound), s4Col.gnpm, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.totalStorage), s4Col.storage, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.totalLinehaul + hd.totalInbound), s4Col.trunk, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.totalPickingCost), s4Col.pick, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.totalDeliveryCost), s4Col.del, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(comparison.quotedOutbound), s4Col.sch, y + 3.8, { align: 'right' });
      setText(doc, outDiff > 0 ? C.mahogany : C.saveText);
      doc.text(`${fmtSignedAmt(outDiff)} (${fmtSignedPct(outDiffPct, 1)})`, s4Col.diff, y + 3.8, { align: 'right' });
      y += rowH + 0.2;

      setFill(doc, C.tint);
      setStroke(doc, C.camel);
      doc.setLineWidth(0.2);
      doc.rect(margin, y, contentW, rowH + 0.2, 'FD');
      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.text('Monthly Average', s4Col.month, y + 3.8);
      doc.text(formatNumber(hd.avgMonthlyCtn, 1), s4Col.ctn, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.monthlyGnpm), s4Col.gnpm, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.monthlyStorage), s4Col.storage, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.monthlyLinehaul + hd.monthlyInbound), s4Col.trunk, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.totalPickingCost / monthCount), s4Col.pick, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.totalDeliveryCost / monthCount), s4Col.del, y + 3.8, { align: 'right' });
      doc.text(fmtAmt(hd.monthlySch), s4Col.sch, y + 3.8, { align: 'right' });
      setText(doc, hd.monthlyDiff > 0 ? C.mahogany : C.saveText);
      doc.text(`${fmtSignedAmt(hd.monthlyDiff)} (${fmtSignedPct(outDiffPct, 1)})`, s4Col.diff, y + 3.8, { align: 'right' });
      y += rowH + 0.2;
    }

    y += 4.4;

    // SECTION 5: COST COMPARISON BY STATE
    drawSectionHeader(
      doc,
      margin,
      contentW,
      y,
      '5. COST COMPARISON BY STATE (JOHOR, NEGERI SEMBILAN & MELAKA)',
      isMultiMonth ? `${monthCount}-Month Total (RM)` : 'Selected Month (RM)'
    );
    y += 1.9;
    y = drawFormulaStrip(
      doc,
      margin,
      contentW,
      y,
      `How ${partnerShort} State Cost is split:  (State's % of Cartons x Total Melaka Hub Cost RM ${fmtAmt(hd.totalHubOverhead)}) + State Picking + State Outlet Delivery`
    );

    setFill(doc, C.espresso);
    doc.rect(margin, y, contentW, thH, 'F');
    setText(doc, C.white);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.4);

    const s5Col = {
      state: margin + 2.5,
      ctn: margin + 59,
      gnpm: margin + 84,
      hub: margin + 109,
      varCost: margin + 133,
      sch: margin + 155,
      diff: margin + 183.5,
    };

    doc.text('STATE', s5Col.state, y + 3.8);
    doc.text('CARTONS (% OF TOTAL)', s5Col.ctn, y + 3.8, { align: 'right' });
    doc.text('GNPM ACTUAL', s5Col.gnpm, y + 3.8, { align: 'right' });
    doc.text('HUB COST SHARE', s5Col.hub, y + 3.8, { align: 'right' });
    doc.text('PICK + DELIVERY', s5Col.varCost, y + 3.8, { align: 'right' });
    doc.text(`${partnerShort.toUpperCase()} TOTAL`, s5Col.sch, y + 3.8, { align: 'right' });
    doc.text('EXTRA (RM / %)', s5Col.diff, y + 3.8, { align: 'right' });
    y += thH;

    comparison.breakdownRows.forEach((r, idx) => {
      if (idx % 2 === 1) {
        setFill(doc, C.ivory);
        doc.rect(margin, y, contentW, rowH, 'F');
      }
      setStroke(doc, C.sand);
      doc.setLineWidth(0.18);
      doc.line(margin, y + rowH, margin + contentW, y + rowH);

      const hub = Number(r.hubOverhead) || 0;
      const pickDel = (Number(r.pickingCost) || 0) + (Number(r.deliveryCost) || 0);
      const shareStr =
        r.ctnSharePct != null ? `${formatNumber(r.ctn)} (${r.ctnSharePct.toFixed(1)}%)` : r.volumeLabel;

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.9);
      doc.text(safePdfText(r.label), s5Col.state, y + 3.7);

      setText(doc, C.chestnut);
      doc.setFont('helvetica', 'normal');
      doc.text(safePdfText(shareStr), s5Col.ctn, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(r.actualCost), s5Col.gnpm, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(hub), s5Col.hub, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(pickDel), s5Col.varCost, y + 3.7, { align: 'right' });

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.text(fmtAmt(r.quotedCost), s5Col.sch, y + 3.7, { align: 'right' });

      setText(doc, r.diff > 0 ? C.mahogany : C.saveText);
      doc.text(`${fmtSignedAmt(r.diff)} (${fmtSignedPct(r.diffPct, 1)})`, s5Col.diff, y + 3.7, { align: 'right' });
      y += rowH;
    });

    const outDiff = comparison.quotedOutbound - comparison.actualOutbound;
    const outDiffPct = comparison.actualOutbound > 0 ? (outDiff / comparison.actualOutbound) * 100 : 0;
    setFill(doc, C.winBg);
    setStroke(doc, C.bronze);
    doc.setLineWidth(0.26);
    doc.rect(margin, y, contentW, totH, 'FD');
    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.9);
    doc.text('TOTAL OUTBOUND', s5Col.state, y + 3.9);
    doc.text(`${formatNumber(k.totalSelectedCtn)} (100%)`, s5Col.ctn, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(comparison.actualOutbound), s5Col.gnpm, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(hd.totalHubOverhead), s5Col.hub, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(hd.totalPickingCost + hd.totalDeliveryCost), s5Col.varCost, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(comparison.quotedOutbound), s5Col.sch, y + 3.9, { align: 'right' });
    setText(doc, outDiff > 0 ? C.mahogany : C.saveText);
    doc.text(`${fmtSignedAmt(outDiff)} (${fmtSignedPct(outDiffPct, 1)})`, s5Col.diff, y + 3.9, { align: 'right' });
    y += totH + 3.8;

    // Plain-English Notes Box
    const noteLines = [
      `Pallets Used vs. Paid For: We actually use ~${hd.estPalletsPerMonth.toFixed(1)} pallets/month (${formatNumber(hd.avgMonthlyCtn, 1)} cartons / ${hd.ctnPerPallet.toFixed(1)} cartons per pallet), but ${partnerShort} bills a minimum of ${hd.minPallets} pallets/month.`,
      includeReturns
        ? `Return Goods Included: GNPM RM ${fmtAmt(comparison.actualReturns)} (${formatNumber(analytics.returns.totalCtn)} cartons) vs. ${partnerShort} RM ${fmtAmt(comparison.quotedReturns)} (@ RM ${fmtAmt(returnRatePerCtn)}/ctn).`
        : `Return Goods Excluded: GNPM actual returns = RM ${fmtAmt(analytics.returns.totalCost)} (${formatNumber(analytics.returns.totalCtn)} cartons); ${partnerShort} did not quote return rates.`,
      `Fair Comparison Scope: 99 Speedmart & Eco Shop excluded from both sides. ${partnerShort} rates are from their ${hd.quoteDate || '23 Dec 2026'} quote (diesel base RM ${hd.dieselBasePrice.toFixed(2)}/L, ${hd.paymentTermsDays}-day payment).`,
    ];

    const boxH = 15.8;
    if (y + boxH <= pageH - 8) {
      setFill(doc, C.tint);
      setStroke(doc, C.camel);
      doc.setLineWidth(0.24);
      doc.roundedRect(margin, y, contentW, boxH, 1.8, 1.8, 'FD');

      setText(doc, C.chestnut);
      doc.setFont('helvetica', 'normal');
      doc.setFontSize(6.3);
      let ny = y + 4.1;
      noteLines.forEach((line) => {
        doc.text(safePdfText(`- ${line}`), margin + 2.6, ny);
        ny += 4.3;
      });
    }
  } else {
    // Non-hybrid models on Page 2
    const modelLabels = {
      per_ctn: 'Per Carton (by State)',
      per_trip: 'Per Lorry Trip (by Route)',
      per_pallet: 'Per Pallet (by State)',
    };
    drawSectionHeader(
      doc,
      margin,
      contentW,
      y,
      `2. HOW ${partnerShort.toUpperCase()} COST IS CALCULATED (${(modelLabels[comparison.model] || comparison.model).toUpperCase()})`,
      `Same ${formatNumber(k.totalSelectedCtn)} cartons compared`
    );
    y += 1.9;

    setFill(doc, C.espresso);
    doc.rect(margin, y, contentW, thH, 'F');
    setText(doc, C.white);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(6.5);

    const nhCol = {
      label: margin + 2.5,
      vol: margin + 62,
      gnpm: margin + 96,
      gUnit: margin + 116,
      qCost: margin + 142,
      qUnit: margin + 160,
      diff: margin + 183.5,
    };
    doc.text('STATE / ROUTE', nhCol.label, y + 3.8);
    doc.text('VOLUME', nhCol.vol, y + 3.8, { align: 'right' });
    doc.text('GNPM (RM)', nhCol.gnpm, y + 3.8, { align: 'right' });
    doc.text('RM/CTN', nhCol.gUnit, y + 3.8, { align: 'right' });
    doc.text(`${partnerShort.toUpperCase()} (RM)`, nhCol.qCost, y + 3.8, { align: 'right' });
    doc.text('RM/CTN', nhCol.qUnit, y + 3.8, { align: 'right' });
    doc.text('EXTRA (RM / %)', nhCol.diff, y + 3.8, { align: 'right' });
    y += thH;

    comparison.breakdownRows.slice(0, 18).forEach((r, idx) => {
      if (idx % 2 === 1) {
        setFill(doc, C.ivory);
        doc.rect(margin, y, contentW, rowH, 'F');
      }
      setStroke(doc, C.sand);
      doc.setLineWidth(0.18);
      doc.line(margin, y + rowH, margin + contentW, y + rowH);

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(6.9);
      doc.text(safePdfText(r.label.slice(0, 28)), nhCol.label, y + 3.7);

      setText(doc, C.chestnut);
      doc.setFont('helvetica', 'normal');
      doc.text(safePdfText(r.volumeLabel), nhCol.vol, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(r.actualCost), nhCol.gnpm, y + 3.7, { align: 'right' });
      doc.text(fmtAmt(r.actualUnit), nhCol.gUnit, y + 3.7, { align: 'right' });

      setText(doc, C.espresso);
      doc.setFont('helvetica', 'bold');
      doc.text(fmtAmt(r.quotedCost), nhCol.qCost, y + 3.7, { align: 'right' });
      doc.setFont('helvetica', 'normal');
      doc.text(fmtAmt(r.quotedUnit), nhCol.qUnit, y + 3.7, { align: 'right' });

      setText(doc, r.diff > 0 ? C.mahogany : C.saveText);
      doc.setFont('helvetica', 'bold');
      doc.text(`${fmtSignedAmt(r.diff)} (${fmtSignedPct(r.diffPct, 1)})`, nhCol.diff, y + 3.7, { align: 'right' });
      y += rowH;
    });

    setFill(doc, C.winBg);
    setStroke(doc, C.bronze);
    doc.setLineWidth(0.26);
    doc.rect(margin, y, contentW, totH, 'FD');
    setText(doc, C.espresso);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(7.0);
    doc.text('TOTAL', nhCol.label, y + 3.9);
    doc.text(`${formatNumber(k.totalSelectedCtn)} ctn`, nhCol.vol, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(totalGnpm), nhCol.gnpm, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(gnpmPerCtn), nhCol.gUnit, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(totalPartner), nhCol.qCost, y + 3.9, { align: 'right' });
    doc.text(fmtAmt(partnerPerCtn), nhCol.qUnit, y + 3.9, { align: 'right' });
    setText(doc, totalDiff > 0 ? C.mahogany : C.saveText);
    doc.text(`${fmtSignedAmt(totalDiff)} (${fmtSignedPct(comparison.netDiffPct, 1)})`, nhCol.diff, y + 3.9, { align: 'right' });
  }

  // Page 2 Footer
  setText(doc, C.muted);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(6.5);
  doc.text(`Generated ${todayStr}  |  West Malayan Distribution`, margin, pageH - 5);
  doc.setFont('helvetica', 'bold');
  doc.text('Page 2 of 2', pageW - margin, pageH - 5, { align: 'right' });

  return doc;
}

export function exportComparisonPdf(params) {
  const doc = buildComparisonPdfDoc(params);
  if (!doc) return false;
  const monthTag = params?.selectedMonth === 'ALL' ? 'Oct-Nov-2026' : params?.selectedMonth || 'Report';
  return triggerPdfDownload(doc, `WMD_GNPM_vs_SCH_Report_${monthTag}.pdf`);
}
