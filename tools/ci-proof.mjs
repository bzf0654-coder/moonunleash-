// Validation of public GitHub evidence. The caller provides the API reader.
import assert from 'node:assert/strict';
import { baseline, image } from './server-provenance.mjs';
const operations = ['registered', 'recommendation', 'recommendation-off', 'recommendation-zero', 'baseline', 'off', 'off-seen', 'on', 'on-seen', 'persisted', 'stop',
  'outage-seen', 'start', 'recovered', 'off-again', 'off-again-seen', 'on-again', 'on-again-seen', 'final-persisted', 'complete'];
const before = { 'ci-parent': { yes: 2, no: 1, variants: { blue: 1 } }, 'ci-child': { yes: 4, no: 2, variants: { gold: 2, disabled: 1 } } };
const final = { 'ci-parent': { yes: 3, no: 1, variants: { blue: 1 } }, 'ci-child': { yes: 6, no: 3, variants: { gold: 4, disabled: 2 } } };
const hash = value => typeof value === 'string' && /^[0-9a-f]{64}$/.test(value);
// The default jobs endpoint can return an older snapshot or jobs from a
// different attempt. Resolve the run first and never merge retries.
export async function readAttempt(get, { runId, expectedSha, repo, workflow }) {
  const path = `actions/runs/${runId}`;
  const run = await get(path);
  if (!Number.isSafeInteger(run.id) || String(run.id) !== runId ||
      run.head_sha !== expectedSha || run.repository?.full_name !== repo || run.path !== workflow ||
      !Number.isSafeInteger(run.run_attempt) || run.run_attempt < 1) throw Error('CI provenance mismatch');
  const [jobs, artifacts] = await Promise.all([
    get(`${path}/attempts/${run.run_attempt}/jobs?per_page=100`),
    get(`${path}/artifacts?per_page=100`),
  ]);
  if (jobs.total_count !== jobs.jobs.length || artifacts.total_count !== artifacts.artifacts.length) {
    throw Error('Unexpected pagination; do not silently omit evidence');
  }
  for (const job of jobs.jobs) {
    if (job.run_id !== run.id || job.run_attempt !== run.run_attempt || job.head_sha !== expectedSha) {
      throw Error('CI job does not belong to the requested run, attempt and commit');
    }
  }
  return { run, jobs, artifacts };
}

export function validateProof(proof, mode, target, sha) {
  assert.equal(proof.sha, sha, 'proof must use the exact workflow source SHA');
  assert.equal(proof.target, target, 'proof must use the exact job target');
  if (mode === 'sdk') {
    assert.equal(proof.revision, '9ef6efa01feabeb699857192ad8106fd7d990235');
    for (const [key, value] of Object.entries({ hashesVerified: 24, passed: 294, failed: 0, notRun: 0, suites: 22, requiredSuites: 22 })) assert.equal(proof[key], value, key);
    assert.ok(hash(proof.reportSha256), 'report must have a SHA-256');
  } else {
    assert.equal(mode, 'real-server');
    assert.equal(proof.status, 'PASS');
    assert.equal(proof.sourceRevision, baseline.revision);
    assert.equal(proof.image, image);
    assert.equal(proof.config, baseline.config);
    assert.ok(hash(proof.containerId), 'actual same-container identity must exist');
    assert.match(proof.toolchain, /moon[\s\S]*moonc/);
    assert.match(proof.databaseVersion, /^PostgreSQL 15\./);
    assert.equal(proof.registrations, 1);
    assert.equal(proof.acceptedMetrics, 2);
    assert.equal(proof.recommendationCases, 7, 'all proposal decisions must use real server snapshots');
    const generation = proof.resolvedBatch?.generation;
    assert.ok(Number.isSafeInteger(generation) && generation > 0, 'installed resolution generation');
    assert.deepEqual(proof.resolvedBatch, {
      generation, stale: false, names: ['ci-child', 'ci-parent'],
      variants: [
        { name: 'gold', enabled: true, feature_enabled: true, payload: 'child-gold' },
        { name: 'blue', enabled: true, feature_enabled: true, payload: 'parent-blue' },
      ],
    });
    assert.equal(proof.seen304, true);
    assert.ok(Array.isArray(proof.distinctETags) && new Set(proof.distinctETags).size >= 5);
    assert.ok(Array.isArray(proof.parentDistinctETags) && proof.parentDistinctETags.length === 5 &&
      new Set(proof.parentDistinctETags).size === 5 && proof.parentDistinctETags.every(tag => typeof tag === 'string' && tag.length > 0),
    'five real parent revisions must remain independent of recommendation updates');
    assert.deepEqual(proof.operations, operations);
    assert.deepEqual(proof.persistedBeforeOutage, before);
    assert.deepEqual(proof.persistedFinal, final);
    assert.ok(hash(proof.resultSha256), 'result must have a SHA-256');
  }
  return proof;
}
