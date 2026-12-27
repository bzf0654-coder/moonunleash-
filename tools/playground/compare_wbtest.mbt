///|
fn run_diff(request : Json) -> Json raise {
  @json.parse(compare_rollouts(request.stringify())[:])
}

///|
test "a change in a shared parent is visible to the earlier child request" {
  let result = @json.parse(compare_rollouts(sample_change())[:])
  assert_true(
    result
    is {
      "ok": true,
      "contexts": 3,
      "affected_contexts": 3,
      "decisions": 6,
      "draw_calls": 0,
      "counts": {
        "opened": 2,
        "closed": 2,
        "same": 1,
        "payload": 1,
        "variant": 0,
        "reason": 0,
        ..
      },
      "results": [
        { "case": 1, "name": "preview", "change": "closed", .. },
        { "case": 1, "name": "checkout", "change": "closed", .. },
        { "case": 2, "name": "preview", "change": "same", .. },
        {
          "case": 2,
          "name": "checkout",
          "change": "payload",
          "payload_changed": true,
          ..
        },
        { "case": 3, "name": "preview", "change": "opened", .. },
        { "case": 3, "name": "checkout", "change": "opened", .. },
      ],
      ..
    },
  )
  for value in ["compact", "expanded", "user-1", "user-2", "user-3"] {
    assert_false(result.stringify().contains(value))
  }
}

///|
test "a missing flag and an explicitly disabled flag differ only by reason" {
  let result = run_diff({
    "before": { "version": 2, "features": [] },
    "after": {
      "version": 2,
      "features": [{ "name": "news", "enabled": false, "strategies": [] }],
    },
    "names": ["news"],
    "contexts": [{}],
  })
  assert_true(
    result
    is {
      "ok": true,
      "affected_contexts": 0,
      "counts": { "reason": 1, .. },
      "results": [
        {
          "before": { "reason": "not_found", .. },
          "after": { "reason": "disabled", .. },
          ..
        },
      ],
      ..
    },
  )
}

///|
test "a variant switch is reported even when both Boolean decisions are enabled" {
  let base = release_flags("u", "value")
  let alternate = @json.parse(
    base.stringify().replace_all(old="standard", new="other")[:],
  )
  let result = run_diff({
    "before": base,
    "after": alternate,
    "names": ["checkout"],
    "contexts": [{ "userId": "u" }, { "userId": "other" }],
  })
  assert_true(
    result
    is {
      "ok": true,
      "affected_contexts": 1,
      "counts": { "variant": 1, "same": 1, .. },
      ..
    },
  )
}

///|
test "randomized policies use a visible repeatable draw for both configurations" {
  let state : Json = {
    "version": 2,
    "features": [
      {
        "name": "exp",
        "enabled": true,
        "strategies": [],
        "variants": [
          { "name": "red", "weight": 500 },
          { "name": "blue", "weight": 500 },
        ],
      },
    ],
  }
  let req : Json = {
    "before": state,
    "after": state,
    "names": ["exp"],
    "contexts": [{}],
  }
  let result = run_diff(req)
  assert_true(
    result is { "ok": true, "counts": { "same": 1, .. }, "draw_calls": 2, .. },
  )
  assert_eq(result.stringify(), run_diff(req).stringify())
}

///|
test "date constraints compare one pinned instant per context" {
  let timed : Json = {
    "version": 2,
    "features": [
      {
        "name": "x",
        "enabled": true,
        "strategies": [
          {
            "name": "default",
            "constraints": [
              {
                "contextName": "currentTime",
                "operator": "DATE_AFTER",
                "value": "2026-12-02T00:00:00Z",
              },
            ],
          },
        ],
      },
    ],
  }
  let result = run_diff({
    "before": { "version": 2, "features": [] },
    "after": timed,
    "names": ["x"],
    "contexts": [{}, { "currentTime": "2026-12-03T00:00:00Z" }],
  })
  assert_true(
    result
    is {
      "ok": true,
      "affected_contexts": 1,
      "counts": { "reason": 1, "opened": 1, .. },
      ..
    },
  )
}

///|
test "reject ambiguous or malformed requests with no partial result" {
  let baseline = sample_change()
  for
    (old, replacement, expected) in [
      ("\"version\":2", "\"version\":9", "$.before"),
      ("\"preview\",\"checkout\"", "\"preview\",\"preview\"", "$.names[1]"),
      ("\"contexts\":", "\"wrong\":", "$.wrong"),
      ("\"userId\":\"user-3\"", "\"properties\":4", "$.contexts[2]"),
      ("\"userId\":\"user-2\"", "\"currentTime\":null", "$.contexts[1]"),
      ("\"expanded\"", "true", "$.after"),
    ] {
    let raw = baseline.replace_all(old~, new=replacement)
    assert_false(raw == baseline)
    let response = compare_rollouts(raw)
    assert_true(response.contains(expected), msg=response)
    assert_false(response.contains("\"results\""))
  }
  for
    raw in [
      "{",
      "{}",
      "{\"before\":{},\"before\":{}}",
      "[".repeat(67),
      " ".repeat(65537),
    ] {
    assert_true(@json.parse(compare_rollouts(raw)[:]) is { "ok": false, .. })
  }
}

///|
test "context and request limits are enforced before evaluating any decision" {
  let state = release_flags("user-1", "same")
  for count in [0, 33] {
    let response = run_diff({
      "before": state,
      "after": state,
      "names": ["checkout"],
      "contexts": Array::make(count, Json::empty_object()),
    })
    assert_true(response is { "ok": false, .. })
  }
  assert_true(within_depth("{\"quoted\":\"\\\"[[[[\"}", 1))
}
