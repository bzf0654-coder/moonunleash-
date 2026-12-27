///|
/// Each interaction replays the deterministic rollout on a new store.
#export_name("resolveBatch")
pub fn resolve_batch(
  user : String,
  plan : String,
  now : Int32,
  rollout : Int32,
) -> String {
  let flags : Json = {
    "version": 2,
    "features": [
      {
        "name": "checkout",
        "enabled": true,
        "strategies": [
          { "name": "userWithId", "parameters": { "userIds": "user-1" } },
        ],
      },
      {
        "name": "recommendation-ab",
        "enabled": true,
        "strategies": [
          {
            "name": "flexibleRollout",
            "parameters": {
              "rollout": rollout.to_string(),
              "groupId": "recommendation-ab-v1",
              "stickiness": "userId",
            },
            "constraints": [
              {
                "contextName": "plan",
                "operator": "IN",
                "values": ["enterprise"],
              },
            ],
            "variants": [
              {
                "name": "control",
                "weight": 500,
                "payload": { "type": "string", "value": "baseline" },
              },
              {
                "name": "treatment",
                "weight": 500,
                "payload": { "type": "string", "value": "model-v2" },
              },
            ],
          },
        ],
      },
      {
        "name": "preview",
        "enabled": true,
        "strategies": [],
        "dependencies": [
          { "feature": "recommendation-ab", "variants": ["treatment"] },
        ],
      },
    ],
  }
  let ctx : Json = { "userId": user, "properties": { "plan": plan } }
  let store = try! @sdk.SnapshotStore::new(
    stale_after_ms=100L,
    max_stale_ms=500L,
  )
  ignore(try! store.install(flags.stringify(), 0L))
  let mut rejected = false
  if now >= 50 {
    rejected = try {
      ignore(store.install("{", 50L))
      false
    } catch {
      _ => true
    }
    store.record_failure("decode")
  }
  if now >= 510 {
    let rollback =
      #|{"version":2,"features":[{"name":"checkout","enabled":false,"strategies":[]}]}
    ignore(try! store.install(rollback, 510L))
  }
  let time = now.to_int64()
  let names = ["checkout", "preview", "recommendation-ab"]
  let batch = store.resolve_many(
    names,
    try! @sdk.Context::parse(ctx.stringify()),
    time,
  )
  let state = store.status(time)
  let rows : Array[Json] = []
  for r in batch.results {
    rows.push({
      "name": r.name,
      "reason": r.decision.reason,
      "enabled": r.decision.enabled,
      "variant": r.variant.name,
      "payload": r.variant.payload.map(fn(p) { p.value }).unwrap_or("disabled"),
    })
  }
  let result : Json = {
    "generation": batch.generation.to_int(),
    "stale": batch.stale,
    "rejected": rejected,
    "failures": state.consecutive_failures,
    "count": state.feature_count,
    "results": rows,
  }
  result.stringify()
}
