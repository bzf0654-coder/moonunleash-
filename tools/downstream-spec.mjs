// Independent package check. Only the reporter, business example and test
// data cross into the new app. All evaluation code comes from its dependency.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';

const digest = bytes => createHash('sha256').update(bytes).digest('hex');
const revision = '9ef6efa01feabeb699857192ad8106fd7d990235';
export function downstreamSpec(root, app) {
  const upstream = join(root,'tests','fixtures','upstream');
  const manifest = JSON.parse(readFileSync(join(upstream,'manifest.json')));
  assert.equal(manifest.revision,revision);
  const raw = new Map();
  for (const {name,sha256} of manifest.files) {
    assert.match(name,/^[\w.-]+$/);
    assert.ok(!raw.has(name));
    const bytes = readFileSync(join(upstream,name));
    assert.equal(digest(bytes),sha256,name);
    raw.set(name,bytes);
  }
  const index = JSON.parse(raw.get('index.json'));
  assert.equal(raw.size,24);
  assert.equal(index.length,22);
  assert.deepEqual(new Set(raw.keys()),new Set(['index.json','LICENSE',...index]));
  const cases = new Map();
  const suites = new Map();
  for (const file of index) {
    const parsed = JSON.parse(raw.get(file));
    let n = 0;
    for (const [kind,group] of Object.entries(parsed)) {
      if (!kind.toLowerCase().endsWith('tests')) continue;
      assert.ok(Array.isArray(group) && ['tests','variantTests'].includes(kind));
      group.forEach(({expectedResult},i) => {
        assert.notEqual(expectedResult,undefined);
        cases.set([file,kind,i].join(':'),expectedResult);
        n++;
      });
    }
    suites.set(file,n);
  }
  assert.equal(cases.size,294);
  for (const file of [
    'cmd/conformance/main.mbt','cmd/conformance/backend.mbt','cmd/conformance/moon.pkg',
    'cmd/rollout/main.mbt','cmd/rollout/moon.pkg',
    'internal/specdata/moon.pkg','internal/specdata/specs_generated.mbt',
  ]) {
    const dest = join(app,file);
    mkdirSync(dirname(dest),{recursive:true});
    let text = readFileSync(join(root,file),'utf8');
    if (file === 'cmd/conformance/moon.pkg') {
      text = text.replace('bzf0654-coder/sdk/internal/specdata','review/consumer/internal/specdata');
      assert.ok(text.includes('"bzf0654-coder/sdk"'));
    }
    writeFileSync(dest,text);
  }
  return function verify(target,report) {
    assert.equal(report.backend,target);
    assert.equal(report.revision,revision);
    assert.deepEqual(report.summary,{suites:22,requiredSuites:22,passed:294,failed:0,notRun:0});
    const pending = new Map(suites);
    for (const suite of report.suites) {
      assert.ok(pending.has(suite.file),'unexpected or duplicate suite');
      assert.deepEqual(suite,{file:suite.file,required:true,passed:pending.get(suite.file),failed:0,notRun:0});
      pending.delete(suite.file);
    }
    assert.equal(pending.size,0,'missing suites');
    const expected = new Map(cases);
    for (const test of report.cases) {
      const key = [test.file,test.kind,test.index].join(':');
      assert.ok(Number.isInteger(test.index) && expected.has(key),'unexpected or duplicate case ' + key);
      assert.ok(test.required === true && test.status === 'Pass',key);
      assert.deepEqual(test.expected,expected.get(key),key + ' expected value');
      assert.deepEqual(test.actual,expected.get(key),key + ' actual value');
      expected.delete(key);
    }
    assert.equal(expected.size,0,'missing cases');
    return {target,revision,files:raw.size,suites:suites.size,passed:cases.size,
      reportSha256:digest(JSON.stringify(report))};
  };
}
