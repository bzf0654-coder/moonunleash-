///|
test "ISO dates normalize UTC offsets milliseconds and Gregorian leap years" {
  for
    value in [
      "1970-01-01", "1970-01-01T00:00:00Z", "1970-01-01T08:00:00+08:00", "1969-12-31T18:30:00-05:30",
    ] {
    assert_eq(parse_iso_timestamp(value), Some(0L), msg=value)
  }
  assert_eq(parse_iso_timestamp("1969-12-31T23:59:59.999Z"), Some(-1L))
  assert_eq(parse_iso_timestamp("1970-01-01T00:00:00.123456Z"), Some(123L))
  assert_eq(parse_iso_timestamp("2000-01-01"), Some(946684800000L))
  assert_eq(parse_iso_timestamp("2000-02-29"), Some(951782400000L))
  assert_eq(parse_iso_timestamp("0000-01-01"), Some(-62167219200000L))
  for
    value in [
      "", "🔥🔥🔥🔥🔥", "2023-02-29", "1900-02-29", "2024-02-30", "2024-00-01",
      "2024-13-01", "2024-01-00", "1970-01-01T24:00:00Z", "1970-01-01T00:60:00Z",
      "1970-01-01T00:00:60Z", "1970-01-01T00:00:00.Z", "1970-01-01T00:00:00+24:00",
      "1970-01-01T00:00:00Zjunk",
    ] {
    assert_eq(parse_iso_timestamp(value), None, msg=value)
  }
}

///|
test "date comparisons use explicit currentTime and strict before after boundaries" {
  let ctx = Context::parse("{\"currentTime\":\"1970-01-01T08:00:00+08:00\"}")
  assert_false(matches_date("DATE_AFTER", ctx, "1970-01-01T00:00:00Z"))
  assert_false(matches_date("DATE_BEFORE", ctx, "1970-01-01T00:00:00Z"))
  assert_true(matches_date("DATE_AFTER", ctx, "1969-12-31T23:59:59.999Z"))
  assert_true(matches_date("DATE_BEFORE", ctx, "1970-01-01T00:00:00.001Z"))
  assert_false(
    matches_date(
      "DATE_AFTER",
      Context::parse("{\"currentTime\":\"bad\"}"),
      "1970-01-01",
    ),
  )
  assert_true(matches_date("DATE_AFTER", Context::new(), "0000-01-01"))
  assert_true(matches_date("DATE_BEFORE", Context::new(), "9999-12-31"))
}

///|
test "one instant across date boundaries and a fractional cutoff" {
  let offset = parse_iso_timestamp("2026-12-31T23:59:59.999+08:00")
  assert_eq(offset, Some(1798732799999L))
  for
    value in [
      "2026-12-31t15:59:59.999z", "2026-12-31 10:59:59.999-05:00", "2027-01-01T01:29:59.999999+09:30",
    ] {
    assert_eq(parse_iso_timestamp(value), offset, msg=value)
  }
  let ctx = Context::parse("{\"currentTime\":1798732799999}")
  assert_true(matches_date("DATE_BEFORE", ctx, "2027-01-01T00:00:00+08:00"))
  assert_false(matches_date("DATE_AFTER", ctx, "2026-12-31T15:59:59.999Z"))
  assert_false(matches_date("DATE_BEFORE", ctx, "not-a-date"))
}

///|
test "reject incomplete and malformed time zones without using local time" {
  for
    value in [
      "2026/01/02", "202x-01-02", "2026-x1-02", "2026-01-x2", "2026-01-01T03:04:05",
      "2026-01-01T03:04:05.123", "2026-01-01T0X:04:05Z", "2026-01-01T03:X4:05Z",
      "2026-01-01T03:04:X5Z", "2026-01-01T03:04:05+08", "2026-01-01T03:04:05+08:60",
      "2026-01-01T03:04:05+0x:00", "2026-01-01T03:04:05+00:x0", "2026-01-01T03:04:05?",
    ] {
    assert_eq(parse_iso_timestamp(value), None, msg=value)
  }
}
