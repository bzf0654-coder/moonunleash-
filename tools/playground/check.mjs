import assert from 'node:assert/strict';

// Check the actual compiled public API. The HTTP tests are separate.
export function checkEngine(engine) {
  const run = (id, plan = 'enterprise', ms = 10, percent = 100) =>
    JSON.parse(engine.resolveBatch(id, plan, ms, percent));
  const enabled = batch => batch.results.map(r => r.enabled);
  const first = run('user-1');
  const second = run('user-2');
  assert.deepEqual(first.results.map(r => r.name), ['checkout', 'preview', 'recommendation-ab']);
  assert.deepEqual(enabled(first), [true, false, true]);
  assert.deepEqual(enabled(second), [false, true, true]);
  assert.equal(first.results[2].payload, 'baseline');
  assert.equal(second.results[2].payload, 'model-v2');
  assert.deepEqual(enabled(run('user-2', 'free')), [false, false, false]);
  assert.deepEqual(second, run('user-2'));
  const bad = run('user-1', 'enterprise', 50);
  assert.ok(bad.rejected && bad.generation === 1 && !bad.stale);
  const stale = run('user-1', 'enterprise', 100);
  assert.ok(stale.stale && stale.results[0].enabled);
  assert.ok(run('user-1', 'enterprise', 500).results.every(r => !r.enabled && r.reason === 'expired'));
  const rollback = run('user-1', 'enterprise', 511);
  assert.equal(rollback.generation, 2);
  assert.deepEqual(rollback.results.map(r => r.reason), ['disabled', 'not_found', 'not_found']);
  const counts = { control: 0, treatment: 0 };
  for (let i = 1; i <= 100; i++) {
    const id = 'user-' + i;
    const rows = run(id).results;
    const variant = rows[2].variant;
    assert.ok(Object.hasOwn(counts, variant));
    counts[variant]++;
    assert.equal(rows[1].enabled, variant === 'treatment');
    assert.equal(run(id, 'enterprise', 10, 0).results[2].enabled, false);
    assert.equal(run(id, 'free').results[2].enabled, false);
  }
  assert.deepEqual(counts, { control: 47, treatment: 53 });
  const unicode = '用户🌙"<a>&';
  assert.deepEqual(run(unicode), run(unicode));
  return { users: 100, ...counts, timeline: [10, 50, 100, 500, 511] };
}
