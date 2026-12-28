import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const vectors = JSON.parse(
  fs.readFileSync(path.resolve(__dirname, '../../tests/golden/attendance_math_vectors.json'), 'utf8'),
);

// Mirrors web-src/src/domain/attendance.ts for zero-dependency Node test verification.
import {
  buildCsvReport,
  calculateCanBunk,
  calculateClassesNeeded,
  computePercentage,
  getAdvice,
  getHealth,
  simulate,
} from '../src/domain/attendance.ts';

test('golden threshold vectors match web PWA math', () => {
  for (const v of vectors.thresholds) {
    const pct = computePercentage(v.present, v.total);
    if (v.percentage === null) {
      assert.equal(pct, null);
    } else {
      assert.ok(Math.abs(pct - v.percentage) < 1e-6);
    }
    assert.equal(getHealth(pct), v.health);
    assert.equal(calculateClassesNeeded(v.present, v.total, v.target), v.classesNeeded);
    assert.equal(calculateCanBunk(v.present, v.total, v.target), v.canBunk);
  }
});

test('golden simulation vectors match web PWA math', () => {
  for (const v of vectors.simulations) {
    const res = simulate(v.present, v.total, v.addPresent, v.addAbsent, v.borderlineThreshold ?? 70);
    assert.equal(res.projectedPresent, v.projPresent);
    assert.equal(res.projectedTotal, v.projTotal);
    assert.ok(Math.abs((res.projectedPercentage ?? 0) - v.projPct) < 1e-5);
    assert.ok(Math.abs(res.delta - v.delta) < 1e-5);
    assert.equal(res.health, v.health);
  }
});

test('golden advice vectors match web PWA math', () => {
  for (const v of vectors.advice) {
    const res = getAdvice(v.present, v.total);
    assert.equal(res.isSafe, v.isSafe);
    assert.equal(res.canBunk75, v.canBunk75);
    assert.equal(res.needed75, v.needed75);
  }
});

test('CSV export contains zero developer branding', () => {
  const csv = buildCsvReport([{ name: 'Physics', present: 30, absent: 10, total: 40 }], 30, 40);
  assert.match(csv, /"Physics",30,10,40,"75\.0%"/);
  assert.doesNotMatch(csv, /nikhil/i);
});
