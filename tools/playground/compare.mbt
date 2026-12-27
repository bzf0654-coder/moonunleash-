///|
/// Evaluate two configurations with identical, bounded inputs. The comparison
/// runs entirely in memory and never sends events to an Unleash service.
priv suberror ScenarioError {
  InvalidScenario(String)
}

///|
fn required(
  fields : Map[String, Json],
  key : String,
) -> Json raise ScenarioError {
  guard fields.get(key) is Some(value) else {
    raise InvalidScenario("$.\{key}: required")
  }
  value
}

///|
fn parse_state(
  fields : Map[String, Json],
  key : String,
) -> @sdk.Snapshot raise ScenarioError {
  let state = required(fields, key)
  @sdk.Snapshot::parse(state.stringify()) catch {
    @sdk.Invalid(message) => raise InvalidScenario("$.\{key}: \{message}")
    @sdk.Unsupported(message) => raise InvalidScenario("$.\{key}: \{message}")
    error => raise InvalidScenario("$.\{key}: \{error}")
  }
}

///|
fn request_names(raw : Json) -> Array[String] raise ScenarioError {
  guard raw is Array(values) && values.length() >= 1 && values.length() <= 8 else {
    raise InvalidScenario("$.names: expected 1 to 8 unique flags")
  }
  let names : Array[String] = []
  for i, value in values {
    guard value is String(name) &&
      name.length() > 0 &&
      name.length() <= 128 &&
      !names.contains(name) else {
      raise InvalidScenario(
        "$.names[\{i}]: expected a unique, nonempty name of at most 128 characters",
      )
    }
    names.push(name)
  }
  names
}

///|
/// Always provide a nonempty time so that rules cannot read separate wall clocks.
let fixture_time = "2026-12-01T00:00:00Z"

///|
fn request_context(node : Json, i : Int32) -> @sdk.Context raise ScenarioError {
  guard node is Object(fields) else {
    raise InvalidScenario("$.contexts[\{i}]: expected an object")
  }
  match fields.get("currentTime") {
    None => fields["currentTime"] = @json.to_json(fixture_time)
    Some(String(value)) if !value.is_empty() => ()
    Some(Number(v, ..)) if v.is_finite() &&
      v != 0.0 &&
      v.abs() <= 8640000000000000.0 => ()
    _ =>
      raise InvalidScenario(
        "$.contexts[\{i}].currentTime: supply an explicit timestamp or omit it",
      )
  }
  @sdk.Context::parse(node.stringify()) catch {
    error => raise InvalidScenario("$.contexts[\{i}]: \{error}")
  }
}

///|
fn payload_changed(a : @sdk.Variant, b : @sdk.Variant) -> Bool {
  match (a.payload, b.payload) {
    (None, None) => false
    (Some(x), Some(y)) => x.kind != y.kind || x.value != y.value
    _ => true
  }
}

///|
/// One primary classification per (context, name). Reasons and payloads
/// are compared independently to avoid hiding a payload-only change.
fn classify(a : @sdk.Resolution, b : @sdk.Resolution) -> String {
  if a.decision.enabled != b.decision.enabled {
    return if b.decision.enabled { "opened" } else { "closed" }
  }
  if a.variant.enabled != b.variant.enabled || a.variant.name != b.variant.name {
    return "variant"
  }
  if payload_changed(a.variant, b.variant) {
    return "payload"
  }
  if a.decision.reason != b.decision.reason {
    return "reason"
  }
  "same"
}

///|
fn brief(r : @sdk.Resolution) -> Json {
  {
    "enabled": r.decision.enabled,
    "reason": r.decision.reason,
    "variant": if r.variant.enabled {
      @json.to_json(r.variant.name)
    } else {
      @json.null
    },
  }
}

///|
fn compare_request(input : Json) -> Json raise ScenarioError {
  guard input is Object(fields) else {
    raise InvalidScenario("Expected a change request object")
  }
  for key, _ in fields {
    if !["before", "after", "names", "contexts"].contains(key) {
      raise InvalidScenario("$.\{key}: unexpected field")
    }
  }
  let names = request_names(required(fields, "names"))
  guard required(fields, "contexts") is Array(contexts) &&
    contexts.length() > 0 &&
    contexts.length() <= 32 else {
    raise InvalidScenario("$.contexts: expected 1 to 32 objects")
  }
  let before = parse_state(fields, "before")
  let after = parse_state(fields, "after")
  let rows : Array[Json] = []
  let counts : Map[String, Int32] = {
    "opened": 0,
    "closed": 0,
    "variant": 0,
    "payload": 0,
    "reason": 0,
    "same": 0,
  }
  let mut affected = 0
  let mut draws = 0
  let draw = fn() {
    draws += 1
    0.5
  }
  for i, node in contexts {
    let ctx = request_context(node, i)
    let prior = before.resolve_many(names, ctx, random=draw)
    let next = after.resolve_many(names, ctx, random=draw)
    let mut changed = false
    for j, name in names {
      let a = prior[j]
      let b = next[j]
      let kind = classify(a, b)
      counts[kind] += 1
      if kind != "reason" && kind != "same" {
        changed = true
      }
      rows.push({
        "case": i + 1,
        "name": name,
        "change": kind,
        "before": brief(a),
        "after": brief(b),
        "payload_changed": payload_changed(a.variant, b.variant),
      })
    }
    if changed {
      affected += 1
    }
  }
  {
    "ok": true,
    "contexts": contexts.length(),
    "affected_contexts": affected,
    "decisions": rows.length(),
    "counts": counts,
    "default_time": fixture_time,
    "draw_value": 0.5,
    "draw_calls": draws,
    "results": rows,
  }
}

///|
#export_name("compareRollouts")
pub fn compare_rollouts(raw : String) -> String {
  try {
    if raw.length() > 65536 || !within_depth(raw, 66) {
      raise InvalidScenario(
        "Input exceeds 65536 UTF-16 units or 66 nested containers",
      )
    }
    let input = @json.parse(raw[:], reject_duplicate_keys=true)
    compare_request(input).stringify()
  } catch {
    InvalidScenario(message) =>
      ({ "ok": false, "error": message } : Json).stringify()
    other => ({ "ok": false, "error": other.to_string() } : Json).stringify()
  }
}
