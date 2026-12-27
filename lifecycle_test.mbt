///|
test "invalid times cannot replace a live snapshot or clear recorded failures" {
  let store = @sdk.SnapshotStore::new(stale_after_ms=5L, max_stale_ms=10L)
  ignore(store.install(minimal, 10L, origin="stable"))
  store.record_failure("offline")
  for action in ["install", "revalidate"] {
    let rejected = try {
      if action == "install" {
        ignore(store.install(minimal, -1L, origin="broken"))
      } else {
        store.revalidate(-1L)
      }
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
    let state = store.status(19L)
    assert_eq(state.generation, 1L)
    assert_eq(state.source, "stable")
    assert_eq(state.last_error, Some("offline"))
    assert_true(state.ready && state.stale)
  }
  assert_true(
    store.evaluate("on", @sdk.Context::new(), 20L).decision.reason == "expired",
  )
  store.revalidate(21L)
  assert_eq(store.status(21L).last_error, None)
  assert_true(store.evaluate("on", @sdk.Context::new(), 21L).decision.enabled)
}

///|
test "fallback true applies only to the Boolean query, never a disabled variant" {
  let store = @sdk.SnapshotStore::new(max_stale_ms=20L)
  let ctx = @sdk.Context::new()
  for expected in ["not_ready", "expired", "clock_untrusted", "closed"] {
    match expected {
      "expired" => ignore(store.install(minimal, 0L))
      "clock_untrusted" => store.invalidate_clock()
      "closed" => store.close()
      _ => ()
    }
    let batch = store.evaluate_many(
      ["on", "missing", "on"],
      ctx,
      20L,
      fallback=true,
    )
    assert_eq(batch.decisions.length(), 3)
    for d in batch.decisions {
      assert_true(d.enabled)
      assert_eq(d.reason, expected)
    }
    let v = store.get_variant("on", ctx, 20L)
    assert_false(v.feature_enabled || v.enabled)
    assert_true(v.payload is None)
    assert_eq(v.name, "disabled")
  }
  let state = store.status(20L)
  store.record_failure("late notification")
  store.invalidate_clock()
  assert_eq(store.status(20L).consecutive_failures, state.consecutive_failures)
  assert_eq(store.status(20L).feature_count, 0)
}

///|
test "negative expiration settings are rejected, zero is immediate" {
  for pair in [(-1L, 1L), (1L, -1L)] {
    let (stale, expiry) = pair
    let rejected = try {
      ignore(@sdk.SnapshotStore::new(stale_after_ms=stale, max_stale_ms=expiry))
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
  }
  let store = @sdk.SnapshotStore::new(stale_after_ms=0L, max_stale_ms=0L)
  ignore(store.install(minimal, 1L))
  assert_true(store.status(1L).stale)
  let r = store.resolve_many(["on"], @sdk.Context::new(), 1L)
  assert_eq(r.results[0].decision.reason, "expired")
}
