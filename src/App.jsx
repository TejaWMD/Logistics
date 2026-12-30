// src/App.jsx
import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import LogisticsDashboard from './components/LogisticsDashboard';
import {
  fetchLogisticsData,
  readCachedLogisticsData,
  formatLogisticsMonth,
} from './utils/fetchLogistics';
import { getSSOSession, returnToMainApp } from './utils/ssoAuth';
import wmdLogo from './assets/wmd-logo.jpg';

const SUB_TABS = [
  { id: 'overview', label: 'GNPM Breakdown' },
  { id: 'compare', label: 'GNPM vs SCH' },
  { id: 'outlets', label: 'Outlets' },
  { id: 'routes', label: 'Routes' },
  { id: 'invoices', label: 'Invoices' },
  { id: 'advisor', label: 'AI Advisor' },
];

const VIEW_STATE_KEY = 'wmd_logistics_view_state_v1';

function readSavedViewState() {
  if (typeof window === 'undefined') return {};
  try {
    const raw = window.localStorage.getItem(VIEW_STATE_KEY);
    return raw ? JSON.parse(raw) : {};
  } catch {
    return {};
  }
}

function formatNowTime() {
  return new Date().toLocaleTimeString('en-MY', {
    hour: '2-digit',
    minute: '2-digit',
    hour12: true,
  });
}

function App() {
  // Strictly require MainApp Portal SSO session belonging to Superadmin (Teja)
  const [ssoSession] = useState(() => getSSOSession());
  const isAuthorized = Boolean(ssoSession && ssoSession.email);

  const initialCache = useMemo(
    () => (isAuthorized ? readCachedLogisticsData() : null),
    [isAuthorized]
  );
  const savedView = useMemo(() => readSavedViewState(), []);

  const [data, setData] = useState(
    () => initialCache || { invoices: [], items: [], quotations: [], notSetup: false }
  );
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState(null);
  const [lastUpdated, setLastUpdated] = useState('');
  const [isFullscreen, setIsFullscreen] = useState(false);

  const [selectedMonth, setSelectedMonth] = useState(
    () => savedView.selectedMonth || 'ALL'
  );
  const [subTab, setSubTab] = useState(() =>
    SUB_TABS.some((t) => t.id === savedView.subTab) ? savedView.subTab : 'overview'
  );

  const loadingRef = useRef(false);

  const availableMonths = useMemo(() => {
    const set = new Set();
    for (const inv of data.invoices || []) {
      if (inv?.billing_month) set.add(inv.billing_month);
    }
    return Array.from(set).sort((a, b) => b.localeCompare(a));
  }, [data.invoices]);

  useEffect(() => {
    if (
      selectedMonth !== 'ALL' &&
      availableMonths.length > 0 &&
      !availableMonths.includes(selectedMonth)
    ) {
      setSelectedMonth('ALL');
    }
  }, [availableMonths, selectedMonth]);

  useEffect(() => {
    try {
      window.localStorage.setItem(
        VIEW_STATE_KEY,
        JSON.stringify({ selectedMonth, subTab })
      );
    } catch {
      // Ignore storage errors
    }
  }, [selectedMonth, subTab]);

  const loadData = useCallback(async (isSilent = false) => {
    if (loadingRef.current) return;
    loadingRef.current = true;
    if (!isSilent) setLoading(true);
    setError(null);
    try {
      const payload = await fetchLogisticsData();
      setData(payload);
      setLastUpdated(formatNowTime());
    } catch (err) {
      console.error('Logistics load failed:', err);
      setError(err?.message || 'Unable to load logistics data from Supabase.');
    } finally {
      loadingRef.current = false;
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    if (!isAuthorized) {
      returnToMainApp(ssoSession?.portal_url, true);
    }
  }, [isAuthorized, ssoSession]);

  useEffect(() => {
    if (!isAuthorized) return;
    loadData(Boolean(initialCache));
  }, [isAuthorized, loadData, initialCache]);

  useEffect(() => {
    const onFsChange = () => setIsFullscreen(Boolean(document.fullscreenElement));
    document.addEventListener('fullscreenchange', onFsChange);
    return () => document.removeEventListener('fullscreenchange', onFsChange);
  }, []);

  const toggleFullscreen = async () => {
    try {
      if (!document.fullscreenElement) {
        await document.documentElement.requestFullscreen();
      } else {
        await document.exitFullscreen();
      }
    } catch {
      // Fullscreen may be unsupported on some mobile browsers
    }
  };

  const handleReturnToHub = () => {
    returnToMainApp(ssoSession?.portal_url, false);
  };

  // Block rendering completely when accessed outside MainApp or without Superadmin SSO
  if (!isAuthorized) {
    return null;
  }

  return (
    <div className={`app-container ${isFullscreen ? 'app-container--fullscreen' : ''}`}>
      <header className="app-header">
        <div className="app-header__branding">
          <img
            src={wmdLogo}
            alt="WMD Logo"
            className="app-header__logo"
          />
          <div className="app-header__titles">
            <h1 className="app-header__title">WMD Logistics</h1>
            <p className="app-header__subtitle">Southern Region Executive Report</p>
          </div>
        </div>

        <nav className="app-tabs" role="tablist" aria-label="Logistics Views">
          {SUB_TABS.map((tab) => (
            <button
              key={tab.id}
              type="button"
              role="tab"
              aria-selected={subTab === tab.id}
              className={`app-tabs__btn ${subTab === tab.id ? 'active' : ''}`}
              onClick={() => setSubTab(tab.id)}
            >
              {tab.label}
            </button>
          ))}
        </nav>

        <div className="app-header__controls">
          <div className="app-month-wrap">
            <label htmlFor="logistics-month-select" className="app-month-label">
              Month
            </label>
            <select
              id="logistics-month-select"
              className="app-month-select"
              value={selectedMonth}
              onChange={(e) => setSelectedMonth(e.target.value)}
            >
              <option value="ALL">All Months</option>
              {availableMonths.map((ym) => (
                <option key={ym} value={ym}>
                  {formatLogisticsMonth(ym)}
                </option>
              ))}
            </select>
          </div>

          <span className="app-sync-pill" title="Last synced">
            <span className={`app-sync-dot ${loading ? 'app-sync-dot--syncing' : ''}`} />
            {loading ? 'Syncing…' : lastUpdated || 'Live'}
          </span>

          <button
            type="button"
            className="app-icon-btn"
            onClick={() => loadData(false)}
            disabled={loading}
            title="Refresh data"
            aria-label="Refresh data"
          >
            <svg
              className={`app-icon ${loading ? 'spin' : ''}`}
              width="15"
              height="15"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="2.4"
              strokeLinecap="round"
              strokeLinejoin="round"
            >
              <polyline points="23 4 23 10 17 10" />
              <polyline points="1 20 1 14 7 14" />
              <path d="M3.51 9a9 9 0 0 1 14.85-3.36L23 10M1 14l4.64 4.36A9 9 0 0 0 20.49 15" />
            </svg>
            <span className="app-icon-btn__label">Refresh</span>
          </button>

          <button
            type="button"
            className="app-icon-btn"
            onClick={handleReturnToHub}
            title="Back to West Malayan Hub"
            aria-label="Back to West Malayan Hub"
          >
            <svg
              width="15"
              height="15"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="2.4"
              strokeLinecap="round"
              strokeLinejoin="round"
            >
              <line x1="19" y1="12" x2="5" y2="12" />
              <polyline points="12 19 5 12 12 5" />
            </svg>
            <span className="app-icon-btn__label">Hub</span>
          </button>

          <button
            type="button"
            className="app-icon-btn app-icon-btn--fs"
            onClick={toggleFullscreen}
            title={isFullscreen ? 'Exit Fullscreen' : 'Fullscreen'}
            aria-label={isFullscreen ? 'Exit Fullscreen' : 'Fullscreen'}
          >
            <svg
              width="15"
              height="15"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="2.4"
              strokeLinecap="round"
              strokeLinejoin="round"
            >
              {isFullscreen ? (
                <>
                  <polyline points="4 14 10 14 10 20" />
                  <polyline points="20 10 14 10 14 4" />
                  <line x1="14" y1="10" x2="21" y2="3" />
                  <line x1="3" y1="21" x2="10" y2="14" />
                </>
              ) : (
                <>
                  <polyline points="15 3 21 3 21 9" />
                  <polyline points="9 21 3 21 3 15" />
                  <line x1="21" y1="3" x2="14" y2="10" />
                  <line x1="3" y1="21" x2="10" y2="14" />
                </>
              )}
            </svg>
          </button>
        </div>
      </header>

      <main className="app-main">
        <LogisticsDashboard
          invoices={data.invoices}
          items={data.items}
          quotations={data.quotations}
          notSetup={data.notSetup}
          loading={loading}
          error={error}
          selectedMonth={selectedMonth}
          subTab={subTab}
          currentUserEmail={ssoSession.email}
          onQuotationsChanged={() => loadData(true)}
        />
      </main>
    </div>
  );
}

export default App;
