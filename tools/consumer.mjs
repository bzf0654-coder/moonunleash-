// Verify the actual library ZIP or a version installed from Mooncakes.
// This program never publishes a package or reads account credentials.
import assert from 'node:assert/strict';
import { downstreamSpec } from './downstream-spec.mjs';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync, realpathSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const args = process.argv.slice(2);
const registry = args[0] === '--registry';
if (args.length > 1 || (args[0]?.startsWith('-') && !registry)) throw Error('Usage: node tools/consumer.mjs [PYTHON | --registry]');
const python = args[0] || (process.platform === 'win32' ? 'python' : 'python3');
const read = path => readFileSync(path, 'utf8').replaceAll('\r\n', '\n');
const meta = read(join(root, 'moon.mod'));
const name = meta.match(/^name\s*=\s*"([^"]+)"/m)[1];
const version = meta.match(/^version\s*=\s*"([^"]+)"/m)[1];
const release = name + '@' + version;
const expected = [
  'LICENSE','NOTICE','README.mbt.md','moon.mod','moon.pkg','pkg.generated.mbti',
  'date_constraints.mbt','delta.mbt','dependencies.mbt','hash.mbt','ip.mbt',
  'metrics.mbt','regex.mbt','resolution.mbt','sdk.mbt','semver.mbt','store.mbt',
  'validation.mbt','variants.mbt','online/client.mbt','online/moon.pkg','online/pkg.generated.mbti',
  'third_party/moonbitlang-regexp/LICENSE','third_party/moonbitlang-regexp/NOTICE',
  'third_party/unleash-node-sdk/LICENSE',
].sort();
assert.equal(name, 'bzf0654-coder/sdk');
assert.ok(read(join(root, 'online/client.mbt')).includes('"moonunleash:' + version + '"'));
const work = mkdtempSync(join(tmpdir(), 'moonunleash-consumer-'));
const app = join(work, 'consumer');
const lib = registry ? join(app, '.mooncakes', ...name.split('/')) : join(work, 'sdk');
function execute(cwd, tool, ...argv) {
  const p = spawnSync(tool, argv, {cwd, encoding:'utf8', maxBuffer:8*1024*1024});
  const output = (p.stdout || '') + (p.stderr || '');
  if (p.status !== 0) throw Error([tool,...argv,p.error,output].join(' '));
  return p;
}
function run(...args) {
  const p = execute(...args);
  return p.stdout + p.stderr;
}
try {
  mkdirSync(app);
  writeFileSync(join(app, 'moon.mod'), 'name = "review/consumer"\nversion = "0.1.0"\n' +
    (registry ? '' : 'import { "' + release + '", }\n'));
  writeFileSync(join(app, 'moon.pkg'), 'import { "' + name + '", }\n');
  if (registry) {
    run(app, 'moon', 'add', release);
    assert.ok(read(join(app, 'moon.mod')).includes(release), 'unexpected dependency version');
  } else {
    run(root, 'moon', 'package');
    const zip = join(root, '_build', 'publish', name.replace('/', '-') + '-' + version + '.zip');
    const entries = run(root, python, '-m', 'zipfile', '-l', zip).trim().split(/\r?\n/).slice(1)
      .map(line => line.trim().split(/\s+/)[0].replaceAll('\\','/'));
    assert.deepEqual(entries.sort(), expected, 'unexpected release files');
    run(root, python, '-m', 'zipfile', '-e', zip, lib);
    writeFileSync(join(work, 'moon.work'), 'members = ["sdk", "consumer"]\n');
    console.log('ZIP SHA-256', createHash('sha256').update(readFileSync(zip)).digest('hex'));
  }
  for (const path of expected) {
    assert.ok(readFileSync(join(lib,path)).equals(readFileSync(join(root,path))),path);
  }
  const docs = read(join(lib, 'README.mbt.md'));
  const snippets = Array.from(docs.matchAll(/```moonbit(?: nocheck)?\n([\s\S]*?)```/g), m => m[1]);
  assert.equal(snippets.length, 2);
  writeFileSync(join(app, 'use.mbt'), snippets.join('\n'));
  for (const target of ['wasm-gc','js','wasm']) {
    const result = run(app, 'moon', 'test', '.', '--target', target, '--deny-warn');
    assert.match(result, /Total tests: 2, passed: 2, failed: 0/);
    console.log(target, result.trim());
  }
  const verify = downstreamSpec(root,app);
  for (const target of ['wasm-gc','js','wasm']) {
    const report = JSON.parse(execute(app,'moon','run','cmd/conformance','--target',target,'--deny-warn').stdout);
    const proof = verify(target,report);
    const rollout = execute(app,'moon','run','cmd/rollout','--target',target,'--deny-warn').stdout;
    assert.deepEqual(rollout.trim().split(/\r?\n/),[
      'generation=1 user-1 enterprise checkout=true model=baseline preview=false',
      'generation=1 user-2 enterprise checkout=false model=model-v2 preview=true',
      'generation=1 user-2 free checkout=false model=disabled preview=false',
      'last-good=1 expiry=expired rollback=2 checkout=false',
    ]);
    // A matching summary alone must not allow modified or missing results.
    const bad = structuredClone(report);
    bad.cases[0].actual = bad.cases[0].expected = null;
    assert.throws(() => verify(target,bad), /expected value/);
    bad.cases[0] = bad.cases[1];
    assert.throws(() => verify(target,bad), /duplicate case/);
    bad.cases.shift();
    assert.throws(() => verify(target,bad), /missing cases/);
    console.log('PASS installed conformance and rollout',JSON.stringify(proof));
  }
  // Type-check a real downstream import of the transport, including resolve_many.
  writeFileSync(join(app, 'moon.pkg'), 'import { "' + name + '", "' + name + '/online", }\n');
  writeFileSync(join(app, 'client.mbt'), '///|\npub fn example(c : @online.Client, user : @sdk.Context) -> @sdk.ResolvedBatch {\n  c.resolve_many(["checkout"], user)\n}\n');
  run(app, 'moon', 'check', '.', '--target', 'wasm', '--deny-warn');
  // Regression control: an application must not be able to access private SDK state.
  writeFileSync(join(app, 'opaque.mbt'), '///|\npub fn leak_check(c : @sdk.Snapshot) -> Unit { ignore(c.features) }\n');
  assert.throws(() => run(app, 'moon', 'check', '.', '--target', 'wasm'), /features[\s\S]*(field|type|private|unbound)|(?:field|private|unbound)[\s\S]*features/i);
  console.log('PASS downstream', release, registry ? 'from registry' : 'from ZIP',
    expected.length, 'files, online import and opacity');
} finally {
  const resolved = realpathSync(work);
  assert.equal(dirname(resolved), realpathSync(tmpdir()));
  assert.match(basename(resolved), /^moonunleash-consumer-[A-Za-z0-9]{6}$/);
  rmSync(resolved, { recursive:true, force:true });
}
