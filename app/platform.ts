export type ActiveCountdown = {
  id: string;
  durationSeconds: number;
  startedAt: number;
  endsAt: number;
};

function createCountdownId() {
  const cryptoApi = globalThis.crypto;
  if (typeof cryptoApi?.randomUUID === "function") {
    return cryptoApi.randomUUID();
  }

  // Some embedded browsers expose neither Web Crypto nor randomUUID. The ID
  // is only used to identify this local timer, so a unique fallback is enough.
  return `timer-${Date.now()}-${Math.random().toString(36).slice(2)}`;
}

export type PlatformCapabilities = {
  backgroundAlerts: boolean;
  lockScreenCountdown: boolean;
  dynamicIsland: boolean;
  haptics: boolean;
};

export interface TimerPlatform {
  readonly capabilities: PlatformCapabilities;
  startCountdown(input: { durationSeconds: number; startedAt: number }): Promise<ActiveCountdown>;
  cancelCountdown(id: string): Promise<void>;
  getActiveCountdown(): Promise<ActiveCountdown | null>;
  getAuthorizationState(): Promise<"authorized" | "denied" | "not-determined">;
}

/**
 * Browser implementation for phase one. The native AlarmKit adapter can replace
 * this object without changing the timer UI or its local data contract.
 */
export const webTimerPlatform: TimerPlatform = {
  capabilities: {
    backgroundAlerts: false,
    lockScreenCountdown: false,
    dynamicIsland: false,
    haptics: false,
  },
  async startCountdown({ durationSeconds, startedAt }) {
    return {
      id: createCountdownId(),
      durationSeconds,
      startedAt,
      endsAt: startedAt + durationSeconds * 1000,
    };
  },
  async cancelCountdown() {
    // Web timers are owned by the React page; this hook is the native seam.
  },
  async getActiveCountdown() {
    return null;
  },
  async getAuthorizationState() {
    return "not-determined";
  },
};
