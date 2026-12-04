///|
fn json_depth_nested(levels : Int32, shape : String, leaf : String) -> String {
  let out = StringBuilder()
  for i in 0..<levels {
    out.write_string(
      if shape == "objects" || (shape == "mixed" && i % 2 == 0) {
        "{\"x\":"
      } else {
        "["
      },
    )
  }
  out.write_string(leaf)
  for i = levels - 1; i >= 0; i = i - 1 {
    out.write_string(
      if shape == "objects" || (shape == "mixed" && i % 2 == 0) {
        "}"
      } else {
        "]"
      },
    )
  }
  out.to_string()
}

///|
fn json_depth_context_rejected(source : String) -> Bool {
  try {
    ignore(@sdk.Context::parse(source))
    false
  } catch {
    _ => true
  }
}

///|
fn json_depth_snapshot_rejected(source : String, delta : Bool) -> Bool {
  try {
    ignore(
      if delta {
        @sdk.Snapshot::from_delta(source)
      } else {
        @sdk.Snapshot::parse(source)
      },
    )
    false
  } catch {
    _ => true
  }
}

///|
fn json_depth_guard_rejected(
  source : String,
  context : Bool,
  delta : Bool,
) -> Bool {
  try {
    if context {
      ignore(@sdk.Context::parse(source))
    } else if delta {
      ignore(@sdk.Snapshot::from_delta(source))
    } else {
      ignore(@sdk.Snapshot::parse(source))
    }
    false
  } catch {
    @sdk.ConfigError::Invalid(message) =>
      message == "JSON nesting exceeds \{if context { 32 } else { 64 }} levels"
    _ => false
  }
}

///|
fn json_depth_parser_rejected(
  source : String,
  context : Bool,
  delta : Bool,
) -> Bool {
  try {
    if context {
      ignore(@sdk.Context::parse(source))
    } else if delta {
      ignore(@sdk.Snapshot::from_delta(source))
    } else {
      ignore(@sdk.Snapshot::parse(source))
    }
    false
  } catch {
    @sdk.ConfigError::Invalid(_) | @sdk.ConfigError::Unsupported(_) => false
    _ => true
  }
}

///|
fn json_depth_configuration(extra : String, delta : Bool) -> String {
  if delta {
    "{\"events\":[],\"extra\":\{extra}}"
  } else {
    "{\"version\":2,\"features\":[],\"extra\":\{extra}}"
  }
}

///|
test "JSON depth context counts root and empty containers within 32 levels" {
  for shape in ["objects", "arrays", "mixed"] {
    for leaf in ["null", "{}", "[]"] {
      for depth in [31, 32, 33] {
        let leaf_depth = if leaf == "null" { 0 } else { 1 }
        let extra = json_depth_nested(depth - 1 - leaf_depth, shape, leaf)
        assert_eq(
          json_depth_context_rejected("{\"extra\":\{extra}}"),
          depth > 32,
          msg="\{shape} leaf=\{leaf} depth=\{depth}",
        )
      }
    }
  }
}

///|
test "JSON depth full and delta count root and empty containers within 64 levels" {
  for delta in [false, true] {
    for shape in ["objects", "arrays", "mixed"] {
      for leaf in ["null", "{}", "[]"] {
        for depth in [63, 64, 65] {
          let leaf_depth = if leaf == "null" { 0 } else { 1 }
          let extra = json_depth_nested(depth - 1 - leaf_depth, shape, leaf)
          assert_eq(
            json_depth_snapshot_rejected(
              json_depth_configuration(extra, delta),
              delta,
            ),
            depth > 64,
            msg="delta=\{delta} \{shape} leaf=\{leaf} depth=\{depth}",
          )
        }
      }
    }
  }
}

///|
test "JSON depth ignores quoted brackets and handles escapes before real nesting" {
  let quoted = StringBuilder()
  quoted.write_string("\"")
  for _ in 0..<128 {
    quoted.write_string("[{")
  }
  let fragment =
    #|\"quoted\" \\ \\\" \u005b\u007d 中文😊
  quoted.write_string(fragment)
  quoted.write_string("\"")
  let trailing_backslash =
    #|"tail\\"
  let escaped_quotes =
    #|"\\\"[{}]\""
  let unicode_escapes =
    #|"\u005b\u007b\u005d\u007d"
  for
    leaf in [
      quoted.to_string(),
      trailing_backslash,
      escaped_quotes,
      unicode_escapes,
    ] {
    let context_extra = json_depth_nested(31, "mixed", leaf)
    assert_false(json_depth_context_rejected("{\"extra\":\{context_extra}}"))
    let too_deep = json_depth_nested(32, "mixed", "null")
    assert_true(
      json_depth_guard_rejected(
        "{\"text\":\{leaf},\"extra\":\{too_deep}}",
        true,
        false,
      ),
    )
    for delta in [false, true] {
      let extra = json_depth_nested(63, "mixed", leaf)
      assert_false(
        json_depth_snapshot_rejected(
          json_depth_configuration(extra, delta),
          delta,
        ),
      )
    }
  }
}

///|
test "JSON depth guard rejects very deep input before the parser" {
  let deep = json_depth_nested(100000, "mixed", "null")
  assert_true(json_depth_guard_rejected("{\"extra\":\{deep}}", true, false))
  for delta in [false, true] {
    assert_true(
      json_depth_guard_rejected(
        json_depth_configuration(deep, delta),
        false,
        delta,
      ),
    )
  }
}

///|
test "JSON depth scan leaves malformed JSON and duplicate rejection to parser" {
  let duplicate =
    #|{"x":1,"\u0078":2}
  for
    leaf in ["[1,]", "[}", "\"unterminated", "\"\\q\"", "null false", duplicate] {
    assert_true(
      json_depth_parser_rejected("{\"extra\":\{leaf}}", true, false),
      msg=leaf,
    )
    for delta in [false, true] {
      assert_true(
        json_depth_parser_rejected(
          json_depth_configuration(leaf, delta),
          false,
          delta,
        ),
        msg=leaf,
      )
    }
  }
}

///|
test "JSON depth full and delta rejection preserves client snapshot cursor and freshness" {
  let store = @sdk.SnapshotStore::new(stale_after_ms=100L)
  let initial =
    #|{"events":[{"eventId":1,"type":"feature-updated","feature":{"name":"on","enabled":true}}]}
  assert_eq(store.apply_delta(initial, 10L), 1L)
  store.record_failure("retained failure")
  let extra = json_depth_nested(63, "mixed", "{}")
  for delta in [false, true] {
    let source = if delta {
      "{\"events\":[{\"eventId\":2,\"type\":\"feature-updated\",\"feature\":{\"name\":\"on\",\"enabled\":false}}],\"extra\":\{extra}}"
    } else {
      json_depth_configuration(extra, false)
    }
    let guarded = try {
      ignore(
        if delta {
          store.apply_delta(source, 100L)
        } else {
          store.install(source, 100L)
        },
      )
      false
    } catch {
      @sdk.ConfigError::Invalid(message) =>
        message == "JSON nesting exceeds 64 levels"
      _ => false
    }
    assert_true(guarded)
    let status = store.status(109L)
    assert_true(status.ready)
    assert_false(status.stale)
    assert_eq(status.generation, 1L)
    assert_eq(status.feature_count, 1)
    assert_eq(status.source, "delta")
    assert_eq(status.last_error, Some("retained failure"))
    assert_eq(status.consecutive_failures, 1)
    assert_eq(store.delta_event_id(), Some(1L))
    assert_true(
      store.evaluate("on", @sdk.Context::new(), 109L).decision.enabled,
    )
    assert_true(store.status(110L).stale)
  }
}
