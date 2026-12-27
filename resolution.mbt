// SPDX-License-Identifier: Apache-2.0

///|
/// One requested feature, its decision reason and the variant from that match.
/// A feature with no assigned variant may be enabled with a disabled variant.
pub(all) struct Resolution {
  name : String
  decision : Decision
  variant : Variant
}

///|
/// Store revision and freshness captured once for the complete ordered result.
pub(all) struct ResolvedBatch {
  results : Array[Resolution]
  generation : Int64
  stale : Bool
}

///|
// resolve_once only recurses after dependencies_satisfied rejects missing parents,
// cycles and second-level dependencies. Never cache across requests or contexts.
fn Snapshot::resolve_once(
  self : Snapshot,
  name : String,
  ctx : Context,
  random : () -> Double,
  cache : Map[String, Resolution],
) -> Resolution {
  if cache.get(name) is Some(result) {
    return result
  }
  let (decision, strategy) = self.evaluate_with_strategy(
    name,
    ctx,
    false,
    random,
    cache~,
  )
  let variant = self.variant_for(name, ctx, random, decision, strategy)
  let result : Resolution = { name, decision, variant, }
  cache[name] = result
  result
}

///|
/// Resolve names in input order, including repetitions. Shared parents, even
/// when reached first through a child, have exactly one assignment in the batch.
/// The optional random source is consumed on first use in dependency order.
/// Unknown flags fail closed. No cache is retained on the snapshot.
pub fn Snapshot::resolve_many(
  self : Snapshot,
  names : Array[String],
  ctx : Context,
  random? : () -> Double,
) -> Array[Resolution] {
  if names.is_empty() {
    return []
  }
  let captured = Context::{
    data: ctx.data,
    batch_time: Some(@env.now().reinterpret_as_int64()),
  }
  let draw = random.unwrap_or(fn() { @random.Rand::chacha8().double() })
  let cache : Map[String, Resolution] = Map([])
  // An application-supplied draw callback may mutate the caller's array.
  let requests = names.copy()
  requests.map(fn(name) { self.resolve_once(name, captured, draw, cache) })
}

///|
/// Pin the installed snapshot and its status for one request. The freshness
/// clock is independent of the evaluation context's wall-clock currentTime.
/// Unavailable stores return a disabled result with the exact fallback reason.
pub fn SnapshotStore::resolve_many(
  self : SnapshotStore,
  names : Array[String],
  ctx : Context,
  now_ms : Int64,
  random? : () -> Double,
) -> ResolvedBatch {
  let status = self.status(now_ms)
  let snapshot = self.snapshot
  let results = match (self.fallback_reason(now_ms), snapshot) {
    (None, Some(state)) => state.resolve_many(names, ctx, random?)
    (reason, _) =>
      names.map(fn(name) {
        Resolution::{
          name,
          decision: { enabled: false, reason: reason.unwrap_or("not_ready"), },
          variant: {
            name: "disabled",
            enabled: false,
            feature_enabled: false,
            payload: None,
          },
        }
      })
  }
  { results, generation: status.generation, stale: status.stale, }
}
