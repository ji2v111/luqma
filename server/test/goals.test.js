// The goal formulas of the web app and the server. The iPhone's CoreTests check the same numbers.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Store, Journal, Goal, Day, defaultProfile, toRef } from '../../web/src/core.js';

const person = { ...defaultProfile(), sex: 'male', heightCm: 180, startWeightKg: 80, goalWeightKg: 70, weeklyKg: -0.5, birth: toRef(new Date(new Date().getFullYear() - 30, 0, 1)) };
const near = (a, b, e = 0.01) => assert.ok(Math.abs(a - b) <= e, `${a} is not ${b}`), split = { carbs: 50, protein: 20, fat: 30 };

test('protein by weight, a forecast that slows down, and what the diary corrects', () => {
  const p = Goal.macros(2000, split, 128); assert.equal(p.protein, 128); near(p.carbs, 232.5); near(p.fat, 62);
  assert.equal(Goal.macros(1200, split, 160).protein, 105); assert.equal(Goal.macros(2000, split, 60).protein, 100);
  near(Goal.projected(80, 2200, 1700), 77.8464, 0.001);
  const d = Goal.daysToGoal(person, 80); assert.ok(d > 140 && d < 178, String(d)); assert.equal(Goal.daysToGoal({ ...person, weeklyKg: 0 }, 80), null);
  const w = Array.from({ length: 10 }, (_, i) => [i * 3, 80 - 0.05 * i * 3]), net = n => Array(n).fill(2000);
  assert.equal(Goal.correction(net(20), w, () => 2225), 130);
  assert.equal(Goal.correction(net(13), w, () => 2225), null); assert.equal(Goal.correction(net(20), w.slice(0, 3), () => 2225), null);
});
test('once a week the goal follows the diary', () => {
  const j = new Journal(new Store()); j.setUp(person, '2025-12-01');
  for (let i = 0; i < 28; i++) { const d = Day.add('2025-12-28', i); j.quickAdd({ calories: 2600 }, d, 0); if (i % 3 === 0) j.logMeasure('weight', 80, d); }
  const before = j.suggestedCalories, by = j.retune('2026-01-28');
  assert.ok(by > 100); assert.equal(j.suggestedCalories, before + by); assert.equal(j.settings.tuning.day, '2026-01-25'); assert.equal(j.retune('2026-01-31'), 0);
  for (const d of ['2026-01-26', '2026-01-28']) j.store.save('exercise', { id: d, date: d, name: 'x', isCardio: false, minutes: 0, calories: 0 });
  j.retune('2026-02-01'); near(j.goal('2026-02-01').base.protein, 128);
  j.setSettings({ useTuning: false, proteinByWeight: false }); assert.equal(j.suggestedCalories, before); assert.ok(j.goal('2026-02-01').base.protein < 100);
});
