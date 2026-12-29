// src/utils/ssoAuth.js
// Single Sign-On (SSO) session handler for WMD Logistics Dashboard
// Enforces MainApp Portal-only access restricted exclusively to Superadmin (Teja).

export const SSO_SESSION_STORAGE_KEY = 'wmd_logistics_sso_session';
export const SUPERADMIN_EMAIL = 'wmgteja@gmail.com';
const TOKEN_MAX_AGE_MS = 10 * 60 * 1000; // 10 minutes

export const DEFAULT_MAIN_PORTAL_URL =
  typeof window !== 'undefined' &&
  (window.location.hostname === 'localhost' || window.location.hostname === '127.0.0.1')
    ? 'http://localhost:5173/'
    : 'https://tejawmd.github.io/MainApp/';

/**
 * Returns true only when this page is embedded inside an iframe (West Malayan Hub shell).
 * Direct/standalone visits to https://tejawmd.github.io/Logistics/ return false.
 */
export function isEmbeddedInPortal() {
  if (typeof window === 'undefined') return false;
  try {
    return window.self !== window.top;
  } catch {
    return true;
  }
}

/**
 * Verifies that the SSO payload belongs strictly to Superadmin (Teja).
 */
export function isSuperAdminSession(payload) {
  if (!payload || typeof payload !== 'object') return false;
  const email = String(payload.email || '').trim().toLowerCase();
  const role = String(payload.role || '').trim().toLowerCase();
  return (
    email === SUPERADMIN_EMAIL &&
    (payload.is_superadmin === true || role === 'superadmin' || role === 'admin')
  );
}

/**
 * Clears any stored SSO session for Logistics.
 */
export function clearSSOSession() {
  if (typeof window === 'undefined') return;
  try {
    sessionStorage.removeItem(SSO_SESSION_STORAGE_KEY);
  } catch {
    // Ignore storage errors
  }
}

/**
 * Retrieves and validates the Superadmin SSO session from MainApp.
 * Returns null for any standalone visit, missing/expired token, or non-Superadmin user.
 */
export function getSSOSession() {
  if (typeof window === 'undefined') return null;

  // Never allow standalone access outside the MainApp Portal iframe
  if (!isEmbeddedInPortal()) {
    clearSSOSession();
    return null;
  }

  try {
    // 1. Check URL query string for sso_token (?sso_token=...)
    const urlParams = new URLSearchParams(window.location.search);
    let token = urlParams.get('sso_token');

    // 2. Also check URL hash fragment (#sso_token=...)
    if (!token && window.location.hash.includes('sso_token=')) {
      const match = window.location.hash.match(/sso_token=([^&]+)/);
      if (match) token = match[1];
    }

    if (token) {
      try {
        const decoded = decodeURIComponent(token);
        const jsonStr = decodeURIComponent(atob(decoded));
        const payload = JSON.parse(jsonStr);

        const issuedAt = Number(payload?.issued_at || 0);
        const isFresh =
          !issuedAt || Math.abs(Date.now() - issuedAt) <= TOKEN_MAX_AGE_MS;

        if (!isSuperAdminSession(payload) || !isFresh) {
          clearSSOSession();
          return null;
        }

        sessionStorage.setItem(SSO_SESSION_STORAGE_KEY, JSON.stringify(payload));

        // Strip sso_token and cache-buster _v from URL bar
        const cleanParams = new URLSearchParams(window.location.search);
        cleanParams.delete('sso_token');
        cleanParams.delete('_v');
        const cleanQuery = cleanParams.toString();
        const cleanUrl =
          window.location.origin +
          window.location.pathname +
          (cleanQuery ? `?${cleanQuery}` : '');
        window.history.replaceState({}, document.title, cleanUrl);

        return payload;
      } catch (err) {
        console.warn('Failed to parse incoming SSO token:', err);
        clearSSOSession();
        return null;
      }
    }

    // 3. Check active sessionStorage (within the same iframe tab)
    const saved = sessionStorage.getItem(SSO_SESSION_STORAGE_KEY);
    if (saved) {
      const parsed = JSON.parse(saved);
      if (isSuperAdminSession(parsed)) {
        return parsed;
      }
      clearSSOSession();
    }
  } catch (err) {
    console.error('Error in getSSOSession:', err);
    clearSSOSession();
  }

  return null;
}

/**
 * Returns to MainApp Hub, optionally navigating to the Restricted Access screen.
 */
export function returnToMainApp(portalUrl, restricted = false) {
  if (typeof window === 'undefined') return;
  clearSSOSession();

  const baseUrl =
    typeof portalUrl === 'string' && /^https?:\/\//i.test(portalUrl.trim())
      ? portalUrl.trim()
      : DEFAULT_MAIN_PORTAL_URL;
  const separator = baseUrl.includes('?') ? '&' : '?';
  const targetUrl = restricted ? `${baseUrl}${separator}restricted=true` : baseUrl;

  if (isEmbeddedInPortal()) {
    try {
      window.parent.postMessage({ type: 'WMD_RETURN_TO_HUB', restricted }, '*');
    } catch {
      // Ignore postMessage errors
    }
    window.setTimeout(() => {
      try {
        window.location.replace(targetUrl);
      } catch {
        // Ignore navigation errors
      }
    }, 150);
    return;
  }

  window.location.replace(targetUrl);
}
