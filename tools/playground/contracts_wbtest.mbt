///|
test "the public demo handles a rejected refresh, expiration and recovery in order" {
  let at = fn(now : Int32) -> Json raise {
    @json.parse(resolve_batch("user-2", "enterprise", now, 100)[:])
  }
  assert_true(
    at(49) is { "generation": 1, "rejected": false, "failures": 0, .. },
  )
  assert_true(
    at(50)
    is { "generation": 1, "rejected": true, "failures": 1, "stale": false, .. },
  )
  assert_true(
    at(100)
    is {
      "stale": true,
      "results": [_, { "enabled": true, .. }, { "variant": "treatment", .. }],
      ..
    },
  )
  assert_true(
    at(500)
    is {
      "results": [
        { "reason": "expired", .. },
        { "reason": "expired", .. },
        { "reason": "expired", .. },
      ],
      ..
    },
  )
  assert_true(
    at(510)
    is {
      "generation": 2,
      "stale": false,
      "failures": 0,
      "count": 1,
      "results": [
        { "reason": "disabled", .. },
        { "reason": "not_found", .. },
        { "reason": "not_found", .. },
      ],
      ..
    },
  )
}

///|
test "compare a child and a random parent once per side, with no cross-context cache" {
  let state : Json = {
    "version": 2,
    "features": [
      {
        "name": "child",
        "enabled": true,
        "strategies": [],
        "dependencies": [{ "feature": "parent", "variants": ["blue"] }],
      },
      {
        "name": "parent",
        "enabled": true,
        "strategies": [],
        "variants": [{ "name": "blue", "weight": 1000 }],
      },
    ],
  }
  let result = run_diff({
    "before": state,
    "after": state,
    "names": ["child", "parent"],
    "contexts": [{}, {}],
  })
  assert_true(
    result
    is {
      "ok": true,
      "counts": { "same": 4, .. },
      "draw_calls": 4,
      "results": [
        { "case": 1, "name": "child", "before": { "enabled": true, .. }, .. },
        { "case": 1, "name": "parent", "before": { "variant": "blue", .. }, .. },
        { "case": 2, "name": "child", "after": { "enabled": true, .. }, .. },
        { "case": 2, "name": "parent", "after": { "variant": "blue", .. }, .. },
      ],
      ..
    },
    msg=result.stringify(),
  )
}

///|
test "a payload removed from a stable variant is detected without disclosing its value" {
  let with_value = release_flags("guest", "not-for-the-report")
  let without : Json = {
    "version": 2,
    "features": [
      {
        "name": "checkout",
        "enabled": true,
        "strategies": [],
        "variants": [{ "name": "standard", "weight": 1000 }],
      },
    ],
  }
  for (a, b) in [(with_value, without), (without, with_value)] {
    let report = run_diff({
      "before": a,
      "after": b,
      "names": ["checkout"],
      "contexts": [{ "userId": "guest" }],
    })
    assert_true(
      report
      is {
        "ok": true,
        "counts": { "payload": 1, .. },
        "affected_contexts": 1,
        "results": [{ "change": "payload", "payload_changed": true, .. }],
        ..
      },
    )
    assert_false(report.stringify().contains("not-for-the-report"))
    assert_false(report.stringify().contains("guest"))
  }
}

///|
test "maximum size stays in input order and additional names fail atomically" {
  let state : Json = { "version": 2, "features": [] }
  let names = Array::makei(8, fn(i) { "flag-\{i}" })
  let request : Json = {
    "before": state,
    "after": state,
    "names": names,
    "contexts": Array::make(32, Json::empty_object()),
  }
  let result = run_diff(request)
  guard result
    is {
      "decisions": 256,
      "counts": { "same": 256, .. },
      "results": Array(rows),
      ..
    } else {
    fail("missing decisions at the documented capacity")
  }
  for i, r in rows {
    guard r is { "case": Number(index, ..), "name": String(flag), .. } else {
      fail("each decision needs its name and context number")
    }
    assert_eq(index.to_int(), i / 8 + 1)
    assert_eq(flag, names[i % 8])
  }
  names.push("ninth")
  let invalid : Array[(Json, Json)] = [
    (@json.to_json(names), [{}]),
    ([], [{}]),
    ([""], [{}]),
    (["ok"], [true]),
    (["ok"], [{ "currentTime": 0 }]),
  ]
  for (keys, contexts) in invalid {
    let rejected = run_diff({
      "before": state,
      "after": state,
      "names": keys,
      "contexts": contexts,
    })
    assert_true(rejected is { "ok": false, .. })
    assert_false(rejected.stringify().contains("\"results\""))
  }
  assert_true(run_diff([]) is { "ok": false, .. })
}
