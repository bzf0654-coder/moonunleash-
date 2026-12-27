///|
/// Deterministic checkout, recommendation, and tenant rollout. No HTTP or tokens.
fn main raise {
  let flags =
    #|{"version":2,"features":[
    #|  {"name":"checkout","enabled":true,"strategies":[{"name":"userWithId","parameters":{"userIds":"user-1"}}]},
    #|  {"name":"recommendation-ab","enabled":true,"strategies":[{
    #|    "name":"flexibleRollout","parameters":{"rollout":"100","groupId":"recommendation-ab-v1","stickiness":"userId"},
    #|    "constraints":[{"contextName":"plan","operator":"IN","values":["enterprise"]}],
    #|    "variants":[
    #|      {"name":"control","weight":500,"payload":{"type":"string","value":"baseline"}},
    #|      {"name":"treatment","weight":500,"payload":{"type":"string","value":"model-v2"}}
    #|    ]}]},
    #|  {"name":"preview","enabled":true,"strategies":[],"dependencies":[{"feature":"recommendation-ab","variants":["treatment"]}]}
    #|]}
  let store = @sdk.SnapshotStore::new(stale_after_ms=100L, max_stale_ms=500L)
  let names = ["checkout", "preview", "recommendation-ab"]
  assert_eq(store.install(flags, 0L), 1L)
  for
    (id, plan, checkout, model, preview) in [
      ("user-1", "enterprise", true, "baseline", false),
      ("user-2", "enterprise", false, "model-v2", true),
      ("user-2", "free", false, "disabled", false),
    ] {
    let ctx = @sdk.Context::parse(
      "{\"userId\":\"\{id}\",\"properties\":{\"plan\":\"\{plan}\"}}",
    )
    let batch = store.resolve_many(names, ctx, 10L)
    let results = batch.results
    let chosen = results[2].variant.payload
      .map(fn(p) { p.value })
      .unwrap_or("disabled")
    assert_eq(results[0].decision.enabled, checkout)
    assert_eq(results[1].decision.enabled, preview)
    assert_eq(chosen, model)
    println(
      "generation=\{batch.generation} \{id} \{plan} checkout=\{checkout} model=\{chosen} preview=\{preview}",
    )
  }
  // A rejected update leaves the previous generation in place, but the
  // caller's freshness limit eventually takes precedence.
  let ctx = @sdk.Context::new(user_id="user-1")
  let rejected = try {
    ignore(store.install("{", 50L))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
  store.record_failure("decode")
  let old = store.resolve_many(names, ctx, 100L)
  assert_true(old.stale && old.results[0].decision.enabled)
  assert_eq(old.generation, 1L)
  let expired = store.resolve_many(names, ctx, 500L)
  assert_true(expired.results.all(fn(r) { r.decision.reason == "expired" }))
  let rollback =
    #|{"version":2,"features":[{"name":"checkout","enabled":false,"strategies":[]}]}
  assert_eq(store.install(rollback, 510L), 2L)
  let latest = store.resolve_many(names, ctx, 511L)
  assert_false(latest.stale)
  assert_eq(latest.results[0].decision.reason, "disabled")
  assert_eq(latest.results[1].decision.reason, "not_found")
  println(
    "last-good=\{old.generation} expiry=\{expired.results[0].decision.reason} rollback=\{latest.generation} checkout=\{latest.results[0].decision.enabled}",
  )
}
