///|
let rollout_family : String =
  #|{"version":2,"features":[
  #| {"name":"gate","enabled":true,"strategies":[{"name":"gradualRolloutRandom","parameters":{"percentage":"50"},"variants":[{"name":"blue","weight":1000,"payload":{"type":"string","value":"v2"}}]}]},
  #| {"name":"parent-on","enabled":true,"dependencies":[{"feature":"gate"}],"strategies":[]},
  #| {"name":"requires-blue","enabled":true,"dependencies":[{"feature":"gate","variants":["blue"]}],"strategies":[]},
  #| {"name":"parent-off","enabled":true,"dependencies":[{"feature":"gate","enabled":false}],"strategies":[]}
  #|]}

///|
test "one assignment per shared parent and duplicate, regardless of first lookup" {
  let snapshot = @sdk.Snapshot::parse(rollout_family)
  let ctx = @sdk.Context::new(user_id="known")
  for
    names in [
      ["gate", "requires-blue", "parent-on", "gate", "parent-off"],
      ["parent-on", "requires-blue", "gate", "parent-on", "parent-off"],
      ["requires-blue", "parent-on", "gate", "requires-blue", "parent-off"],
    ] {
    let mut draws = 0
    let results = snapshot.resolve_many(names, ctx, random=fn() {
      draws += 1
      if draws == 1 {
        0.1
      } else {
        0.9
      }
    })
    assert_eq(draws, 1)
    assert_eq(results.map(fn(item) { item.name }), names)
    assert_eq(results.map(fn(item) { item.decision.enabled }), [
      true, true, true, true, false,
    ])
    for item in results {
      assert_eq(item.variant.feature_enabled, item.decision.enabled)
      if item.name == "gate" {
        assert_eq(item.decision.reason, "strategy_match")
        assert_eq(item.variant.name, "blue")
        assert_eq(item.variant.payload.map(fn(p) { p.value }), Some("v2"))
      } else {
        assert_false(item.variant.enabled)
      }
    }
    let again = snapshot.resolve_many(names, ctx, random=fn() { 0.9 })
    assert_eq(again.map(fn(item) { item.decision.enabled }), [
      false, false, false, false, true,
    ])
  }
}

///|
test "a no-id variant draw is shared with the parent's variant dependency" {
  let state = dependency_snapshot(
    (
      #|{"name":"parent","enabled":true,"strategies":[],"variants":[{"name":"red","weight":500},{"name":"blue","weight":500}]},
      #|{"name":"red-only","enabled":true,"strategies":[],"dependencies":[{"feature":"parent","variants":["red"]}]},
      #|{"name":"blue-only","enabled":true,"strategies":[],"dependencies":[{"feature":"parent","variants":["blue"]}]}
    ),
  )
  let mut draws = 0
  let results = state.resolve_many(
    ["red-only", "blue-only", "parent", "parent"],
    @sdk.Context::new(),
    random=fn() {
      draws += 1
      0.37
    },
  )
  assert_eq(draws, 1)
  let name = results[2].variant.name
  assert_eq(name, results[3].variant.name)
  assert_true(name == "red" || name == "blue")
  assert_eq(results[0].decision.enabled, name == "red")
  assert_eq(results[1].decision.enabled, name == "blue")
}

///|
test "captured request, generation and freshness survive a reentrant close" {
  let store = @sdk.SnapshotStore::new(stale_after_ms=50L)
  ignore(store.install(rollout_family, 100L))
  let ctx = @sdk.Context::new(user_id="known")
  let names = ["gate", "requires-blue"]
  let batch = store.resolve_many(names, ctx, 149L, random=fn() {
    names.clear()
    store.close()
    0.0
  })
  assert_true(names.is_empty())
  assert_eq(batch.generation, 1L)
  assert_false(batch.stale)
  assert_eq(batch.results.map(fn(r) { r.name }), ["gate", "requires-blue"])
  assert_true(batch.results.all(fn(r) { r.decision.enabled }))
  assert_eq(
    store.resolve_many(["gate"], ctx, 150L).results[0].decision.reason,
    "closed",
  )
}

///|
test "batch freshness, last good, expiry, revalidation, rollback and rejection" {
  let store = @sdk.SnapshotStore::new(stale_after_ms=10L, max_stale_ms=20L)
  let ctx = @sdk.Context::new()
  let names = ["on", "missing"]
  let cold = store.resolve_many(names, ctx, 0L)
  assert_eq(cold.generation, 0L)
  assert_true(
    cold.results.all(fn(r) {
      r.decision.reason == "not_ready" && !r.variant.enabled
    }),
  )
  ignore(store.install(minimal, 5L))
  let failed = try {
    ignore(store.install("bad", 10L))
    false
  } catch {
    _ => true
  }
  assert_true(failed)
  store.record_failure("decode")
  let previous = store.resolve_many(names, ctx, 15L)
  assert_eq(previous.generation, 1L)
  assert_true(previous.stale)
  assert_true(previous.results[0].variant.feature_enabled)
  assert_eq(previous.results[1].decision.reason, "not_found")
  let expired = store.resolve_many(names, ctx, 25L)
  assert_true(
    expired.results.all(fn(r) {
      r.decision.reason == "expired" &&
      !r.decision.enabled &&
      !r.variant.feature_enabled
    }),
  )
  store.revalidate(30L)
  assert_false(store.resolve_many(names, ctx, 30L).stale)
  store.invalidate_clock()
  assert_eq(
    store.resolve_many(names, ctx, 30L).results[0].decision.reason,
    "clock_untrusted",
  )
  assert_eq(store.install(minimal, 31L), 2L)
  assert_eq(store.resolve_many([], ctx, 31L).generation, 2L)
  assert_eq(
    store.resolve_many(names, ctx, 31L).results[0].decision.enabled,
    true,
  )
}

///|
test "rejected deltas do not change the next batch and accepted deltas replace the generation" {
  let store = @sdk.SnapshotStore::new()
  let ctx = @sdk.Context::new()
  ignore(
    store.hydrate_delta(
      (
        #|{"events":[{"eventId":1,"type":"hydration","features":[{"name":"trial","enabled":true,"strategies":[]}],"segments":[]}]}
      ),
      0L,
    ),
  )
  let initial = store.resolve_many(["trial"], ctx, 0L)
  assert_true(initial.results[0].decision.enabled)
  assert_true(
    delta_rejected(
      store,
      delta_frame([feature_event(2, "trial", false), "{}"]),
      1L,
    ),
  )
  assert_eq(
    store.resolve_many(["trial"], ctx, 1L).generation,
    initial.generation,
  )
  ignore(store.apply_delta(delta_frame([feature_event(2, "trial", false)]), 2L))
  let next = store.resolve_many(["trial"], ctx, 2L)
  assert_eq(next.generation, initial.generation + 1L)
  assert_eq(next.results[0].decision.reason, "disabled")
  assert_false(next.results[0].variant.feature_enabled)
  assert_true(initial.results[0].decision.enabled)
}

///|
test "batch keeps dependencies bounded and preserves unknown and disabled reasons" {
  let state = dependency_snapshot(
    (
      #|{"name":"off","enabled":false,"strategies":[]},
      #|{"name":"self","enabled":true,"dependencies":[{"feature":"self"}],"strategies":[]},
      #|{"name":"a","enabled":true,"dependencies":[{"feature":"b"}],"strategies":[]},
      #|{"name":"b","enabled":true,"dependencies":[{"feature":"a"}],"strategies":[]},
      #|{"name":"missing","enabled":true,"dependencies":[{"feature":"unknown","enabled":false}],"strategies":[]}
    ),
  )
  let ctx = @sdk.Context::new()
  assert_true(state.resolve_many([], ctx).is_empty())
  let results = state.resolve_many(
    ["off", "self", "a", "b", "unknown", "missing"],
    ctx,
  )
  let blocked = "dependency_not_satisfied"
  assert_eq(results.map(fn(item) { item.decision.reason }), [
    "disabled", blocked, blocked, blocked, "not_found", blocked,
  ])
  assert_true(
    results.all(fn(r) { !r.variant.feature_enabled && !r.decision.enabled }),
  )
}

///|
test "caller time and tenant properties apply to each batch, without cross-context cache" {
  let state = dependency_snapshot(
    (
      #|{"name":"trial","enabled":true,"strategies":[{"name":"default","constraints":[{"contextName":"plan","operator":"IN","values":["pro"]},{"contextName":"currentTime","operator":"DATE_BEFORE","value":"2021-01-01T00:00:00Z"}]}]}
    ),
  )
  let contexts = [
    (
      #|{"currentTime":"2020-12-31T23:59:59Z","properties":{"plan":"pro"}}
    ),
    (
      #|{"currentTime":"2021-01-01T00:00:00Z","properties":{"plan":"pro"}}
    ),
    (
      #|{"currentTime":"2020-12-31T23:59:59Z","properties":{"plan":"free"}}
    ),
  ]
  let observed : Array[Bool] = []
  for raw in contexts {
    let ctx = @sdk.Context::parse(raw)
    let item = state.resolve_many(["trial"], ctx)[0]
    assert_eq(item.decision, state.evaluate("trial", ctx))
    assert_eq(item.variant.to_json(), state.get_variant("trial", ctx).to_json())
    observed.push(item.decision.enabled)
  }
  assert_eq(observed, [true, false, false])
}
