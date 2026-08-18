"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  webTimerPlatform,
  type ActiveCountdown,
  type TimerPlatform,
} from "./platform";

const STORAGE_KEY = "rest-countdown-state";
const STORAGE_VERSION = 1;
const SHORTCUTS = [60, 90, 120, 150];
const MIN_SECONDS = 1;
const MAX_SECONDS = 99 * 60 + 59;

type TimerStatus = "idle" | "running" | "complete";

type StoredState = {
  version: typeof STORAGE_VERSION;
  sets: number;
  durationSeconds: number;
  active: ActiveCountdown | null;
  completedAt: number | null;
};

function isValidSeconds(value: number) {
  return Number.isInteger(value) && value >= MIN_SECONDS && value <= MAX_SECONDS;
}

function formatTime(totalSeconds: number) {
  const safeSeconds = Math.max(0, Math.ceil(totalSeconds));
  const minutes = Math.floor(safeSeconds / 60);
  const seconds = safeSeconds % 60;
  return `${String(minutes).padStart(2, "0")}:${String(seconds).padStart(2, "0")}`;
}

function parseStoredState(value: string | null): StoredState | null {
  if (!value) return null;
  try {
    const parsed = JSON.parse(value) as Partial<StoredState>;
    if (
      parsed.version !== STORAGE_VERSION ||
      !Number.isInteger(parsed.sets) ||
      parsed.sets < 0 ||
      !isValidSeconds(parsed.durationSeconds ?? 0)
    ) {
      return null;
    }

    const active = parsed.active;
    if (
      active &&
      (!Number.isFinite(active.startedAt) ||
        !Number.isFinite(active.endsAt) ||
        !isValidSeconds(active.durationSeconds))
    ) {
      return null;
    }

    return {
      version: STORAGE_VERSION,
      sets: parsed.sets,
      durationSeconds: parsed.durationSeconds,
      active: active ?? null,
      completedAt: Number.isFinite(parsed.completedAt) ? parsed.completedAt ?? null : null,
    };
  } catch {
    return null;
  }
}

function saveState(state: StoredState) {
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // Storage can be unavailable in private browsing; the timer still works in memory.
  }
}

function createInitialState(): StoredState {
  return {
    version: STORAGE_VERSION,
    sets: 0,
    durationSeconds: 60,
    active: null,
    completedAt: null,
  };
}

let alertAudioContext: AudioContext | null = null;

function getAlertAudioContext() {
  try {
    const AudioContextClass = window.AudioContext ||
      (window as typeof window & { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!AudioContextClass) return null;
    alertAudioContext ??= new AudioContextClass();
    return alertAudioContext;
  } catch {
    return null;
  }
}

function unlockAlertAudio() {
  const context = getAlertAudioContext();
  if (context?.state === "suspended") void context.resume().catch(() => undefined);
}

function playCountdownAlert() {
  try {
    const context = getAlertAudioContext();
    if (!context) return;
    const now = context.currentTime;
    const oscillator = context.createOscillator();
    const gain = context.createGain();
    oscillator.type = "sine";
    oscillator.frequency.value = 740;
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(0.14, now + 0.01);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.14);
    oscillator.connect(gain);
    gain.connect(context.destination);
    oscillator.start(now);
    oscillator.stop(now + 0.16);
  } catch {
    // Audio is a progressive enhancement and may be blocked by browser policy.
  }
}

function playCompletionAlert() {
  try {
    const context = getAlertAudioContext();
    if (!context) return;
    const now = context.currentTime;
    [0, 0.2, 0.4].forEach((offset) => {
      const oscillator = context.createOscillator();
      const gain = context.createGain();
      oscillator.type = "sine";
      oscillator.frequency.value = offset === 0.4 ? 880 : 660;
      gain.gain.setValueAtTime(0.0001, now + offset);
      gain.gain.exponentialRampToValueAtTime(0.18, now + offset + 0.015);
      gain.gain.exponentialRampToValueAtTime(0.0001, now + offset + 0.16);
      oscillator.connect(gain);
      gain.connect(context.destination);
      oscillator.start(now + offset);
      oscillator.stop(now + offset + 0.18);
    });
  } catch {
    // Audio is a progressive enhancement and may be blocked by browser policy.
  }
}

function useTimerPlatform(platform: TimerPlatform = webTimerPlatform) {
  return platform;
}

export default function Home() {
  const platform = useTimerPlatform();
  const [stored, setStored] = useState<StoredState>(createInitialState);
  const [status, setStatus] = useState<TimerStatus>("idle");
  const [now, setNow] = useState(() => Date.now());
  const [customMinutes, setCustomMinutes] = useState("1");
  const [customSeconds, setCustomSeconds] = useState("00");
  const [isReady, setIsReady] = useState(false);
  const [actionError, setActionError] = useState<string | null>(null);
  const completionHandled = useRef(false);
  const countdownAlertSeconds = useRef<Set<number>>(new Set());

  const active = stored.active;
  const remainingSeconds = active ? Math.max(0, (active.endsAt - now) / 1000) : 0;
  const displaySeconds = status === "running" ? remainingSeconds : status === "complete" ? 0 : stored.durationSeconds;
  const progress = active
    ? Math.min(100, Math.max(0, ((active.endsAt - now) / (active.durationSeconds * 1000)) * 100))
    : 100;

  useEffect(() => {
    const hydrate = window.setTimeout(() => {
      const parsed = parseStoredState(window.localStorage.getItem(STORAGE_KEY));
      const next = parsed ?? createInitialState();
      const hasActiveTimer = next.active && next.active.endsAt > Date.now();
      if (next.active && !hasActiveTimer) {
        next.active = null;
        next.completedAt = Date.now();
        saveState(next);
      }
      setStored(next);
      setStatus(hasActiveTimer ? "running" : next.completedAt ? "complete" : "idle");
      setCustomMinutes(String(Math.floor(next.durationSeconds / 60)));
      setCustomSeconds(String(next.durationSeconds % 60).padStart(2, "0"));
      setIsReady(true);
    }, 0);
    return () => window.clearTimeout(hydrate);
  }, []);

  useEffect(() => {
    if (!isReady || status !== "running" || !active) return;
    const interval = window.setInterval(() => {
      const currentNow = Date.now();
      setNow(currentNow);
      const remainingWholeSeconds = Math.ceil((active.endsAt - currentNow) / 1000);
      if (
        remainingWholeSeconds >= 1 &&
        remainingWholeSeconds <= 3 &&
        !countdownAlertSeconds.current.has(remainingWholeSeconds)
      ) {
        countdownAlertSeconds.current.add(remainingWholeSeconds);
        playCountdownAlert();
      }
      if (active.endsAt > currentNow) return;
      const completedAt = currentNow;
      const next = { ...stored, active: null, completedAt };
      setStored(next);
      setStatus("complete");
      saveState(next);
      if (!completionHandled.current) {
        completionHandled.current = true;
        playCompletionAlert();
      }
    }, 250);
    return () => window.clearInterval(interval);
  }, [active, isReady, status, stored]);

  useEffect(() => {
    if (status === "running") {
      completionHandled.current = false;
      countdownAlertSeconds.current.clear();
    }
  }, [status]);

  useEffect(() => {
    if (typeof navigator === "undefined" || !("serviceWorker" in navigator)) return;

    void navigator.serviceWorker.getRegistrations()
      .then((registrations) => Promise.all(registrations.map((registration) => registration.unregister())))
      .catch(() => undefined);

    if (!("caches" in window)) return;
    void window.caches.keys()
      .then((keys) => Promise.all(
        keys
          .filter((key) => key.startsWith("rest-countdown-shell-"))
          .map((key) => window.caches.delete(key)),
      ))
      .catch(() => undefined);
  }, []);

  const startCountdown = useCallback(async (seconds: number) => {
    if (!isReady || status === "running" || !isValidSeconds(seconds)) return;
    setActionError(null);
    try {
      unlockAlertAudio();
      const startedAt = Date.now();
      const nextActive = await platform.startCountdown({ durationSeconds: seconds, startedAt });
      const next = {
        ...stored,
        sets: stored.sets + 1,
        durationSeconds: seconds,
        active: nextActive,
        completedAt: null,
      };
      setStored(next);
      setStatus("running");
      setNow(startedAt);
      setCustomMinutes(String(Math.floor(seconds / 60)));
      setCustomSeconds(String(seconds % 60).padStart(2, "0"));
      saveState(next);
    } catch {
      setActionError("無法開始倒數，請重新整理頁面後再試。");
    }
  }, [isReady, platform, status, stored]);

  const cancelCountdown = useCallback(async () => {
    if (!active) return;
    setActionError(null);
    try {
      await platform.cancelCountdown(active.id);
      const next = { ...stored, active: null };
      setStored(next);
      setStatus("idle");
      saveState(next);
    } catch {
      setActionError("無法取消倒數，請重新整理頁面後再試。");
    }
  }, [active, platform, stored]);

  const resetSets = useCallback(async () => {
    if (stored.sets > 0 && !window.confirm("要將目前組數歸零嗎？")) return;
    setActionError(null);
    try {
      if (active) {
        await platform.cancelCountdown(active.id);
      }
      const next = { ...stored, sets: 0, active: null, completedAt: null };
      setStored(next);
      setStatus("idle");
      setNow(Date.now());
      saveState(next);
    } catch {
      setActionError("無法重設組數，請重新整理頁面後再試。");
    }
  }, [active, platform, stored]);

  const submitCustom = (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    const minutes = Number.parseInt(customMinutes, 10) || 0;
    const seconds = Number.parseInt(customSeconds, 10) || 0;
    const total = minutes * 60 + seconds;
    if (!isValidSeconds(total)) return;
    void startCountdown(total);
  };

  const formattedSets = useMemo(() => String(stored.sets).padStart(2, "0"), [stored.sets]);
  const statusLabel = status === "running" ? "休息進行中" : status === "complete" ? "休息結束" : null;

  return (
    <main className="rest-app">
      <div className="app-shell">
        <header className="topbar">
          <div className="brand-lockup" aria-label="休息倒數">
            <span className="brand-mark dumbbell-mark" aria-hidden="true">
              <span className="dumbbell-bar" />
              <span className="dumbbell-weight weight-left" />
              <span className="dumbbell-weight weight-right" />
            </span>
            <span>
              <span className="brand-name">REST</span>
              <span className="brand-subtitle">訓練間歇</span>
            </span>
          </div>
          <span className="local-pill"><span className="status-dot" /> 本機模式</span>
        </header>

        <section className="hero-copy" aria-labelledby="page-title">
          <div>
            <p className="eyebrow">WORK / RECOVER / REPEAT</p>
            <h1 id="page-title">休息倒數</h1>
            <p className="hero-description">把注意力留在訓練，下一組準時開始。</p>
          </div>
        </section>

        <section className={`timer-card ${status}`} aria-label={statusLabel ?? "休息計時器"}>
          {statusLabel ? (
            <div className="timer-card-topline">
              <span>{statusLabel}</span>
            </div>
          ) : null}
          <div className="timer-display-wrap" style={{ "--progress": `${progress}%` } as React.CSSProperties}>
            <div className="timer-display-row">
              <div className="timer-display" role="timer" aria-live="polite" aria-atomic="true">
                {formatTime(displaySeconds)}
              </div>
              <div className="sets-summary timer-sets-summary" aria-label={`目前第 ${stored.sets} 組`}>
                <span className="sets-label">目前組數</span>
                <strong>{formattedSets}</strong>
              </div>
            </div>
          </div>
          {status !== "idle" ? (
            <div className="timer-card-footer">
              <span>{status === "running" ? "維持節奏，呼吸放慢" : "準備好就開始下一組"}</span>
              {status === "running" && active ? <span>結束於 {new Date(active.endsAt).toLocaleTimeString("zh-TW", { hour: "2-digit", minute: "2-digit" })}</span> : null}
            </div>
          ) : null}
        </section>

        {actionError ? <p className="timer-error" role="alert">{actionError}</p> : null}

        <section className="control-panel" aria-label="休息時間控制">
          <div className="section-heading">
            <div>
              <p className="section-kicker">QUICK REST</p>
              <h2>常用時間</h2>
            </div>
          </div>
          <div className="shortcut-grid">
            {SHORTCUTS.map((seconds) => (
              <button
                className={`shortcut-button ${stored.durationSeconds === seconds ? "selected" : ""}`}
                disabled={status === "running" || !isReady}
                key={seconds}
                onClick={() => void startCountdown(seconds)}
                type="button"
              >
                <strong>{seconds}</strong><span>秒</span>
              </button>
            ))}
          </div>

          <div className="custom-divider"><span>自訂時間</span></div>
          <form className="custom-form" onSubmit={submitCustom}>
            <label>
              <span>分鐘</span>
              <input aria-label="自訂分鐘" disabled={status === "running" || !isReady} inputMode="numeric" max="99" min="0" onChange={(event) => setCustomMinutes(event.target.value.replace(/\D/g, "").slice(0, 2))} type="text" value={customMinutes} />
            </label>
            <span className="time-colon">:</span>
            <label>
              <span>秒數</span>
              <input aria-label="自訂秒數" disabled={status === "running" || !isReady} inputMode="numeric" max="59" min="0" onChange={(event) => setCustomSeconds(event.target.value.replace(/\D/g, "").slice(0, 2))} type="text" value={customSeconds} />
            </label>
            <button className="start-button" disabled={status === "running" || !isReady} type="submit">開始休息</button>
          </form>
        </section>

        <section className="action-row" aria-label="計時器操作">
          <button className="secondary-button" disabled={status !== "running"} onClick={() => void cancelCountdown()} type="button">
            <span className="button-icon pause-icon" aria-hidden="true">■</span> 取消倒數
          </button>
          <button className="reset-button" onClick={() => void resetSets()} type="button">
            <span className="button-icon reset-icon" aria-hidden="true">↻</span> 組數 Reset
          </button>
        </section>

      </div>
    </main>
  );
}
