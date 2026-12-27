import assert from 'node:assert/strict';
import { readAttempt, validateProof } from './ci-proof.mjs';
import { baseline, image } from './server-provenance.mjs';
const sha = 'a'.repeat(40), digest = 'b'.repeat(64);
const request = { runId: '117', expectedSha: sha, repo: 'owner/sdk', workflow: '.github/workflows/ci.yml' };
const base = 'actions/runs/117';
const api = {
  [base]: { id: 117, run_attempt: 2, head_sha: sha, repository: { full_name: request.repo }, path: request.workflow },
  [base + '/attempts/2/jobs?per_page=100']: {
    total_count: 1, jobs: [{ run_id: 117, run_attempt: 2, head_sha: sha, status: 'completed' }],
  },
  [base + '/artifacts?per_page=100']: { total_count: 0, artifacts: [] },
  [base + '/jobs?per_page=100']: {
    total_count: 1, jobs: [{ run_id: 117, run_attempt: 1, head_sha: sha, status: 'in_progress' }],
  },
};
const paths = [];
const selected = await readAttempt(async path => { paths.push(path); return api[path]; }, request);
assert.equal(selected.jobs.jobs[0].status, 'completed');
assert.deepEqual(paths, [base, base + '/attempts/2/jobs?per_page=100', base + '/artifacts?per_page=100']);
for (const change of [{ id: 118 }, { run_attempt: 0 }, { run_attempt: '2' }, { repository: null },
  { head_sha: 'b'.repeat(40) }, { path: 'other' }]) {
  const calls = [];
  await assert.rejects(readAttempt(async path => {
    calls.push(path); return { ...api[base], ...change };
  }, request), /CI provenance/);
  assert.deepEqual(calls, [base]);
}
for (const change of [{ run_id: 118 }, { run_attempt: 1 }, { run_attempt: undefined }, { head_sha: 'b'.repeat(40) }]) {
  const tmp = structuredClone(api);
  Object.assign(tmp[base + '/attempts/2/jobs?per_page=100'].jobs[0], change);
  await assert.rejects(readAttempt(async path => tmp[path], request), /CI job does not belong/);
}
for (const endpoint of ['/attempts/2/jobs?per_page=100', '/artifacts?per_page=100']) {
  const tmp = structuredClone(api);
  tmp[base + endpoint].total_count++;
  await assert.rejects(readAttempt(async path => tmp[path], request), /pagination/);
}
console.log('Attempt selection passed, including stale default jobs, mismatched runs and incomplete responses.');

const sdk = { sha, target: 'native', revision: '9ef6efa01feabeb699857192ad8106fd7d990235', hashesVerified: 24, passed: 294, failed: 0, notRun: 0, suites: 22, requiredSuites: 22, reportSha256: digest };
const real = { sha, target: 'wasm', status: 'PASS', sourceRevision: baseline.revision, image, config: baseline.config, containerId: digest,
  toolchain: 'moon 0.1\nmoonc v0.10', databaseVersion: 'PostgreSQL 15.20 (Debian)', registrations: 1, acceptedMetrics: 2, seen304: true,
  distinctETags: ['"1"', '"2"', '"3"', '"4"', '"5"'],
  parentDistinctETags: ['"1"', '"2"', '"3"', '"4"', '"5"'], recommendationCases: 7,
  resolvedBatch: { generation: 6, stale: false, names: ['ci-child', 'ci-parent'],
    variants: [{ name: 'gold', enabled: true, feature_enabled: true, payload: 'child-gold' },
      { name: 'blue', enabled: true, feature_enabled: true, payload: 'parent-blue' }] },
  operations: ['registered', 'recommendation', 'recommendation-off', 'recommendation-zero', 'baseline', 'off', 'off-seen', 'on', 'on-seen', 'persisted', 'stop', 'outage-seen', 'start', 'recovered', 'off-again', 'off-again-seen', 'on-again', 'on-again-seen', 'final-persisted', 'complete'],
  persistedBeforeOutage: { 'ci-parent': { yes: 2, no: 1, variants: { blue: 1 } }, 'ci-child': { yes: 4, no: 2, variants: { gold: 2, disabled: 1 } } },
  persistedFinal: { 'ci-parent': { yes: 3, no: 1, variants: { blue: 1 } }, 'ci-child': { yes: 6, no: 3, variants: { gold: 4, disabled: 2 } } }, resultSha256: digest };
assert.equal(validateProof(sdk, 'sdk', 'native', sha), sdk);
assert.equal(validateProof(real, 'real-server', 'wasm', sha), real);
let rejected = 0;
function reject(original, mode, edit) {
  const copy = structuredClone(original); edit(copy);
  assert.throws(() => validateProof(copy, mode, original.target, sha)); rejected++;
}
for (const edit of [p => { delete p.sha; }, p => { p.sha = 'c'.repeat(40); }, p => { p.target = 'js'; },
  p => { p.passed = 293; }, p => { p.failed = 1; }, p => { p.notRun = 1; }, p => { p.hashesVerified = 23; },
  p => { p.requiredSuites = 21; }, p => { p.suites = 21; }, p => { p.revision = sha; }, p => { p.reportSha256 = 'bad'; }]) reject(sdk, 'sdk', edit);
for (const edit of [p => { p.sha = null; }, p => { p.target = 'native'; }, p => { p.status = 'FAIL'; },
  p => { p.sourceRevision = sha; }, p => { p.image = 'unleashorg/unleash-server:latest'; }, p => { p.config = 'bad'; },
  p => { delete p.containerId; }, p => { p.toolchain = ''; }, p => { p.databaseVersion = 'PostgreSQL 16'; },
  p => { p.registrations = 0; }, p => { p.acceptedMetrics = 1; }, p => { p.seen304 = false; },
  p => { delete p.recommendationCases; }, p => { p.recommendationCases = 6; },
  p => { delete p.resolvedBatch; }, p => { p.resolvedBatch.generation = 0; },
  p => { p.resolvedBatch.stale = true; }, p => { p.resolvedBatch.names.reverse(); },
  p => { p.resolvedBatch.variants[1].payload = 'other'; },
  p => { delete p.parentDistinctETags; }, p => { p.parentDistinctETags = Array(5).fill('same'); },
  p => { p.distinctETags = Array(5).fill('same'); }, p => { p.operations.pop(); }, p => { p.operations.reverse(); },
  p => { p.persistedBeforeOutage['ci-child'].yes++; }, p => { p.persistedFinal['ci-parent'].variants.blue++; }, p => { delete p.resultSha256; }]) reject(real, 'real-server', edit);
console.log(`Public CI proof validation: 2 valid summaries, ${rejected} corrupted/missing evidence summaries rejected.`);
