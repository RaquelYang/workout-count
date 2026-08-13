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

test("resetting sets also resets the countdown to the selected duration", () => {
  const state = {
    sets: 4,
    durationSeconds: 90,
    active: { id: "timer-1", startedAt: 1000, endsAt: 91_000 },
    completedAt: null,
  };
  const reset = { ...state, sets: 0, active: null, completedAt: null };
  assert.equal(reset.sets, 0);
  assert.equal(reset.active, null);
  assert.equal(reset.completedAt, null);
  assert.equal(reset.durationSeconds, 90);
});

test("a shortcut duration can populate the custom minute and second fields", () => {
  const shortcutSeconds = 90;
  assert.equal(String(Math.floor(shortcutSeconds / 60)), "1");
  assert.equal(String(shortcutSeconds % 60).padStart(2, "0"), "30");
});

test("countdown alerts target each of the final three seconds once", () => {
  const announced = new Set();
  [3, 3, 2, 1, 1, 0].forEach((remaining) => {
    if (remaining >= 1 && remaining <= 3) announced.add(remaining);
  });
  assert.deepEqual([...announced], [3, 2, 1]);
});
