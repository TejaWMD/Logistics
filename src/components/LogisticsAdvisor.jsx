// src/components/LogisticsAdvisor.jsx
import React, { useEffect, useMemo, useRef, useState } from 'react';
import { askLogisticsAdvisor } from '../utils/fetchLogistics';
import './LogisticsAdvisor.css';

const CHAT_STORAGE_PREFIX = 'wmd_logistics_advisor_chat_v1';

const STARTER_PROMPTS = [
  {
    title: 'Production Growth (2×)',
    text: 'If our Southern production doubles next quarter, should we stay with GNPM, switch to SCH, or split between both?',
  },
  {
    title: 'Fulfilment Bottlenecks',
    text: 'Where are GNPM’s biggest delivery delays and fulfilment risks based on our Oct–Nov invoices?',
  },
  {
    title: 'SCH Counter-Offer',
    text: 'What exact rate revisions should we ask SCH Logistics for before signing, and how much would that save us?',
  },
  {
    title: 'Warehouse Pallet Sizing',
    text: 'How many pallets do we actually need in a Melaka warehouse today vs at 1.5× and 2× volume?',
  },
];

function getStorageKey(email) {
  const safe = String(email || 'default').trim().toLowerCase().replace(/[^a-z0-9@._-]/g, '');
  return `${CHAT_STORAGE_PREFIX}_${safe || 'default'}`;
}

function loadSavedMessages(storageKey) {
  if (typeof window === 'undefined') return [];
  try {
    const raw = window.localStorage.getItem(storageKey);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter(
      (m) => m && typeof m.text === 'string' && (m.role === 'user' || m.role === 'assistant')
    );
  } catch {
    return [];
  }
}

function saveMessages(storageKey, messages) {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(storageKey, JSON.stringify(messages.slice(-60)));
  } catch {
    // Ignore storage quota errors
  }
}

function formatTime(ts) {
  try {
    return new Date(ts).toLocaleTimeString('en-MY', {
      hour: '2-digit',
      minute: '2-digit',
      hour12: true,
    });
  } catch {
    return '';
  }
}

/**
 * Lightweight, safe inline formatter for **bold** and `code` tokens.
 */
function renderInline(text) {
  const tokens = String(text || '').split(/(\*\*[^*]+\*\*|`[^`]+`)/g);
  return tokens.map((tok, i) => {
    if (tok.startsWith('**') && tok.endsWith('**') && tok.length > 4) {
      return <strong key={i}>{tok.slice(2, -2)}</strong>;
    }
    if (tok.startsWith('`') && tok.endsWith('`') && tok.length > 2) {
      return (
        <code key={i} className="adv-inline-code">
          {tok.slice(1, -1)}
        </code>
      );
    }
    return <React.Fragment key={i}>{tok}</React.Fragment>;
  });
}

/**
 * Clean, zero-dependency Markdown renderer supporting headings, bullets, numbered lists, and tables.
 */
function renderMarkdown(text) {
  const lines = String(text || '').replace(/\r\n/g, '\n').split('\n');
  const blocks = [];
  let i = 0;

  while (i < lines.length) {
    const line = lines[i].trim();
    if (!line) {
      i += 1;
      continue;
    }

    // Markdown table
    if (line.includes('|') && i + 1 < lines.length && /^\|?[\s:-]+\|[\s|:-]+\|?$/.test(lines[i + 1].trim())) {
      const parseRow = (rowStr) =>
        rowStr
          .trim()
          .replace(/^\|/, '')
          .replace(/\|$/, '')
          .split('|')
          .map((c) => c.trim());

      const headers = parseRow(line);
      i += 2; // skip header + separator
      const rows = [];
      while (i < lines.length && lines[i].trim().includes('|') && lines[i].trim().length > 1) {
        rows.push(parseRow(lines[i]));
        i += 1;
      }

      blocks.push(
        <div key={`tbl-${i}`} className="adv-table-wrap">
          <table className="adv-table">
            <thead>
              <tr>
                {headers.map((h, idx) => (
                  <th key={idx}>{renderInline(h)}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {rows.map((r, rIdx) => (
                <tr key={rIdx}>
                  {headers.map((_, cIdx) => (
                    <td key={cIdx}>{renderInline(r[cIdx] ?? '')}</td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      );
      continue;
    }

    // Headings
    const headingMatch = line.match(/^(#{1,4})\s+(.+)$/);
    if (headingMatch) {
      const level = headingMatch[1].length;
      blocks.push(
        <div key={`h-${i}`} className={`adv-heading adv-heading--h${Math.min(level, 3)}`}>
          {renderInline(headingMatch[2])}
        </div>
      );
      i += 1;
      continue;
    }

    // Horizontal rule
    if (/^[-*_]{3,}$/.test(line)) {
      blocks.push(<hr key={`hr-${i}`} className="adv-hr" />);
      i += 1;
      continue;
    }

    // Unordered list
    if (/^[-*•]\s+/.test(line)) {
      const items = [];
      while (i < lines.length && /^\s*[-*•]\s+/.test(lines[i])) {
        items.push(lines[i].replace(/^\s*[-*•]\s+/, '').trim());
        i += 1;
      }
      blocks.push(
        <ul key={`ul-${i}`} className="adv-list">
          {items.map((item, idx) => (
            <li key={idx}>{renderInline(item)}</li>
          ))}
        </ul>
      );
      continue;
    }

    // Ordered list
    if (/^\d+\.\s+/.test(line)) {
      const items = [];
      while (i < lines.length && /^\s*\d+\.\s+/.test(lines[i])) {
        items.push(lines[i].replace(/^\s*\d+\.\s+/, '').trim());
        i += 1;
      }
      blocks.push(
        <ol key={`ol-${i}`} className="adv-list adv-list--ol">
          {items.map((item, idx) => (
            <li key={idx}>{renderInline(item)}</li>
          ))}
        </ol>
      );
      continue;
    }

    // Regular paragraph (merge consecutive plain lines)
    const paraLines = [];
    while (
      i < lines.length &&
      lines[i].trim() &&
      !/^(#{1,4})\s+/.test(lines[i].trim()) &&
      !/^\s*[-*•]\s+/.test(lines[i]) &&
      !/^\s*\d+\.\s+/.test(lines[i]) &&
      !/^[-*_]{3,}$/.test(lines[i].trim()) &&
      !(lines[i].includes('|') && i + 1 < lines.length && /^\|?[\s:-]+\|[\s|:-]+\|?$/.test(lines[i + 1].trim()))
    ) {
      paraLines.push(lines[i].trim());
      i += 1;
    }
    blocks.push(
      <p key={`p-${i}`} className="adv-para">
        {renderInline(paraLines.join(' '))}
      </p>
    );
  }

  return blocks;
}

function LogisticsAdvisor({
  currentUserEmail = null,
  selectedMonth = 'ALL',
  selectedStates = [],
  activeQuoteConfig = null,
  comparison = null,
}) {
  const storageKey = useMemo(() => getStorageKey(currentUserEmail), [currentUserEmail]);
  const [messages, setMessages] = useState(() => loadSavedMessages(storageKey));
  const [input, setInput] = useState('');
  const [isSending, setIsSending] = useState(false);
  const [streamingText, setStreamingText] = useState('');
  const [speedMode, setSpeedMode] = useState('fast');
  const [errorInfo, setErrorInfo] = useState(null);
  const [confirmClear, setConfirmClear] = useState(false);

  const scrollRef = useRef(null);
  const textareaRef = useRef(null);

  // Sync storageKey change (if user changes)
  useEffect(() => {
    setMessages(loadSavedMessages(storageKey));
  }, [storageKey]);

  // Persist chat history until user clicks Clear Chat
  useEffect(() => {
    saveMessages(storageKey, messages);
  }, [storageKey, messages]);

  // Auto-scroll to latest message or streamed token
  useEffect(() => {
    const el = scrollRef.current;
    if (!el) return;
    el.scrollTo({ top: el.scrollHeight, behavior: streamingText ? 'auto' : 'smooth' });
  }, [messages, isSending, streamingText]);

  // Reset confirmClear after 4 seconds
  useEffect(() => {
    if (!confirmClear) return undefined;
    const t = window.setTimeout(() => setConfirmClear(false), 4000);
    return () => window.clearTimeout(t);
  }, [confirmClear]);

  // Auto-resize textarea
  useEffect(() => {
    const ta = textareaRef.current;
    if (!ta) return;
    ta.style.height = 'auto';
    ta.style.height = `${Math.min(ta.scrollHeight, 130)}px`;
  }, [input]);

  const buildActiveContext = () => ({
    selectedMonth,
    selectedStates,
    simulatedQuote: activeQuoteConfig
      ? {
          quote_name: activeQuoteConfig.quote_name,
          transporter_name: activeQuoteConfig.transporter_name,
          pricing_model: activeQuoteConfig.pricing_model,
          rates: activeQuoteConfig.rates,
        }
      : null,
    simulatedComparison: comparison
      ? {
          totalActual: Number(comparison.totalActual?.toFixed?.(2) || 0),
          totalQuoted: Number(comparison.totalQuoted?.toFixed?.(2) || 0),
          netDiff: Number(comparison.netDiff?.toFixed?.(2) || 0),
          netDiffPct: Number(comparison.netDiffPct?.toFixed?.(1) || 0),
        }
      : null,
  });

  const sendMessage = async (textToSend) => {
    const clean = String(textToSend || '').trim();
    if (!clean || isSending) return;

    const userMsg = {
      id: `u-${Date.now()}`,
      role: 'user',
      text: clean,
      ts: Date.now(),
    };

    const nextHistory = [...messages, userMsg];
    setMessages(nextHistory);
    setInput('');
    setErrorInfo(null);
    setConfirmClear(false);
    setStreamingText('');
    setIsSending(true);

    try {
      const payloadMessages = nextHistory.map((m) => ({
        role: m.role === 'assistant' ? 'model' : 'user',
        text: m.text,
      }));
      const res = await askLogisticsAdvisor(payloadMessages, buildActiveContext(), {
        mode: speedMode,
        onDelta: (_chunk, fullSoFar) => {
          setStreamingText(fullSoFar);
        },
      });
      const aiMsg = {
        id: `a-${Date.now()}`,
        role: 'assistant',
        text: res.reply,
        ts: Date.now(),
      };
      setMessages((prev) => [...prev, aiMsg]);
      setStreamingText('');
    } catch (err) {
      setStreamingText('');
      setErrorInfo({
        text: err?.message || 'Unable to reach AI Advisor right now.',
        code: err?.code || null,
        retryPrompt: clean,
      });
    } finally {
      setIsSending(false);
    }
  };

  const handleClearChat = () => {
    if (messages.length === 0) return;
    if (!confirmClear) {
      setConfirmClear(true);
      return;
    }
    setMessages([]);
    setErrorInfo(null);
    setConfirmClear(false);
    try {
      window.localStorage.removeItem(storageKey);
    } catch {
      // Ignore storage errors
    }
  };

  const handleRetry = () => {
    if (!errorInfo?.retryPrompt || isSending) return;
    // Remove the failed trailing user message so sendMessage doesn't duplicate it
    const prompt = errorInfo.retryPrompt;
    setMessages((prev) => {
      if (prev.length > 0 && prev[prev.length - 1].role === 'user' && prev[prev.length - 1].text === prompt) {
        return prev.slice(0, -1);
      }
      return prev;
    });
    setErrorInfo(null);
    window.setTimeout(() => sendMessage(prompt), 0);
  };

  const handleKeyDown = (e) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      sendMessage(input);
    }
  };

  return (
    <section className="adv-shell" aria-label="Logistics AI Advisor">
      {/* Compact Header */}
      <header className="adv-header">
        <div className="adv-header__left">
          <div className="adv-avatar" aria-hidden="true">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.1" strokeLinecap="round" strokeLinejoin="round">
              <path d="M12 3l1.8 4.6L18.5 9l-4.7 1.4L12 15l-1.8-4.6L5.5 9l4.7-1.4L12 3z" />
              <path d="M19 15l.9 2.1L22 18l-2.1.9L19 21l-.9-2.1L16 18l2.1-.9L19 15z" />
            </svg>
          </div>
          <div className="adv-header__titles">
            <div className="adv-header__row">
              <h2 className="adv-title">Logistics AI Advisor</h2>
              <span className="adv-model-pill">Gemini AI</span>
            </div>
            <p className="adv-subtitle">
              Grounded on your uploaded GNPM invoices &amp; SCH quotation
            </p>
          </div>
        </div>

        <div className="adv-header__actions">
          <div className="adv-mode-seg" role="group" aria-label="Response speed mode">
            <button
              type="button"
              className={speedMode === 'fast' ? 'active' : ''}
              onClick={() => setSpeedMode('fast')}
              disabled={isSending}
              title="Fast streaming replies (~1-3s)"
            >
              Fast
            </button>
            <button
              type="button"
              className={speedMode === 'deep' ? 'active' : ''}
              onClick={() => setSpeedMode('deep')}
              disabled={isSending}
              title="Deeper multi-step reasoning"
            >
              Deep
            </button>
          </div>
          {messages.length > 0 && (
            <button
              type="button"
              className={`adv-clear-btn ${confirmClear ? 'adv-clear-btn--confirm' : ''}`}
              onClick={handleClearChat}
              disabled={isSending}
              title="Clear conversation history"
            >
              {confirmClear ? 'Confirm Clear?' : 'Clear Chat'}
            </button>
          )}
        </div>
      </header>

      {/* Scrollable Chat Thread */}
      <div className="adv-thread" ref={scrollRef}>
        {messages.length === 0 ? (
          <div className="adv-empty">
            <div className="adv-empty__badge">Cost · Fulfilment · Growth</div>
            <h3 className="adv-empty__title">Ask anything about GNPM vs SCH</h3>
            <p className="adv-empty__desc">
              Compare costing, delivery speed, warehouse space, production growth, or counter-offer rates. Your chat stays saved until you click Clear Chat.
            </p>

            <div className="adv-starters">
              {STARTER_PROMPTS.map((item) => (
                <button
                  key={item.title}
                  type="button"
                  className="adv-starter-card"
                  onClick={() => sendMessage(item.text)}
                  disabled={isSending}
                >
                  <span className="adv-starter-card__title">{item.title}</span>
                  <span className="adv-starter-card__text">{item.text}</span>
                </button>
              ))}
            </div>
          </div>
        ) : (
          <div className="adv-messages">
            {messages.map((msg) => (
              <div
                key={msg.id}
                className={`adv-msg ${msg.role === 'user' ? 'adv-msg--user' : 'adv-msg--ai'}`}
              >
                <div className="adv-msg__meta">
                  <span className="adv-msg__who">{msg.role === 'user' ? 'You' : 'AI Advisor'}</span>
                  {msg.ts && <span className="adv-msg__time">{formatTime(msg.ts)}</span>}
                </div>
                <div className="adv-msg__bubble">
                  {msg.role === 'user' ? (
                    <p className="adv-user-text">{msg.text}</p>
                  ) : (
                    <div className="adv-md">{renderMarkdown(msg.text)}</div>
                  )}
                </div>
              </div>
            ))}

            {isSending && (
              <div className="adv-msg adv-msg--ai">
                <div className="adv-msg__meta">
                  <span className="adv-msg__who">AI Advisor</span>
                </div>
                {streamingText ? (
                  <div className="adv-msg__bubble">
                    <div className="adv-md">
                      {renderMarkdown(streamingText)}
                      <span className="adv-stream-cursor" aria-hidden="true" />
                    </div>
                  </div>
                ) : (
                  <div className="adv-msg__bubble adv-msg__bubble--thinking">
                    <span className="adv-dots" aria-hidden="true">
                      <span />
                      <span />
                      <span />
                    </span>
                    <span className="adv-thinking-label">Thinking…</span>
                  </div>
                )}
              </div>
            )}

            {errorInfo && (
              <div className="adv-error-card" role="alert">
                <div className="adv-error-card__text">
                  <strong>
                    {errorInfo.code === 'MISSING_API_KEY'
                      ? 'Gemini API Key Needed'
                      : 'Could not get a reply'}
                  </strong>
                  <span>{errorInfo.text}</span>
                </div>
                <button type="button" className="adv-retry-btn" onClick={handleRetry}>
                  Retry
                </button>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Bottom Input Composer */}
      <form
        className="adv-composer"
        onSubmit={(e) => {
          e.preventDefault();
          sendMessage(input);
        }}
      >
        <div className="adv-composer__box">
          <textarea
            ref={textareaRef}
            className="adv-textarea"
            rows={1}
            placeholder="Ask a question about GNPM, SCH, growth, or warehouse sizing…"
            value={input}
            onChange={(e) => setInput(e.target.value)}
            onKeyDown={handleKeyDown}
            disabled={isSending}
            aria-label="Ask the Logistics AI Advisor"
          />
          <button
            type="submit"
            className="adv-send-btn"
            disabled={isSending || !input.trim()}
            aria-label="Send message"
          >
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round">
              <line x1="22" y1="2" x2="11" y2="13" />
              <polygon points="22 2 15 22 11 13 2 9 22 2" />
            </svg>
            <span className="adv-send-btn__label">Send</span>
          </button>
        </div>
        <div className="adv-composer__hint">
          Knowledge base: GNPM invoices (Oct–Nov 2026) · SCH quotation (23 Dec 2026)
        </div>
      </form>
    </section>
  );
}

export default LogisticsAdvisor;
