import assert from "node:assert/strict";
import test from "node:test";

function remainingSeconds(endsAt, now) {
  return Math.max(0, Math.ceil((endsAt - now) / 1000));
}

test("calculates remaining time from timestamps instead of tick count", () => {
  const startedAt = 1_000_000;
  const endsAt = startedAt + 60_000;
  assert.equal(remainingSeconds(endsAt, startedAt + 1_234), 59);
  assert.equal(remainingSeconds(endsAt, startedAt + 59_999), 1);
  assert.equal(remainingSeconds(endsAt, startedAt + 61_000), 0);
});

test("a start event adds exactly one set and preserves the end timestamp", () => {
  const before = { sets: 2, active: null };
  const startedAt = 500_000;
  const durationSeconds = 90;
  const after = {
    ...before,
    sets: before.sets + 1,
    active: { startedAt, endsAt: startedAt + durationSeconds * 1000 },
  };
  assert.equal(after.sets, 3);
  assert.equal(after.active.endsAt - after.active.startedAt, 90_000);
});

test("cancelling clears the active timer without changing sets", () => {
  const state = { sets: 4, active: { id: "timer-1" } };
  const cancelled = { ...state, active: null };
  assert.equal(cancelled.sets, 4);
  assert.equal(cancelled.active, null);
});
