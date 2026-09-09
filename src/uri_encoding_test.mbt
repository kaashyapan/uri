///|
/// Tests for URI encoding utilities
test "percent encoding basic" {
  let test_cases = [
    (" ", "%20"),
    ("!", "%21"),
    ("@", "%40"),
    ("#", "%23"),
    ("%", "%25"),
  ]
  for i = 0; i < test_cases.length(); i = i + 1 {
    let (input, expected) = test_cases[i]
    let encoded = @uri.percent_encode(input, fn(c) { !@uri.is_unreserved(c) })
    assert_eq(encoded, expected)
  }
}

///|
test "percent decoding basic" {
  let test_cases = [
    ("%20", " "),
    ("%21", "!"),
    ("%40", "@"),
    ("%23", "#"),
    ("%25", "%"),
  ]
  for i = 0; i < test_cases.length(); i = i + 1 {
    let (input, expected) = test_cases[i]
    match @uri.percent_decode(input) {
      Ok(decoded) => assert_eq(decoded, expected)
      Err(e) => fail("Decoding failed for \{input}: \{Repr(e)}")
    }
  }
}

///|
test "percent encoding roundtrip" {
  let test_strings = [
    "hello world", "user@domain.com", "path/with spaces/and!symbols", "query=value&another=param",
    "fragment#with#hashes",
  ]
  for i = 0; i < test_strings.length(); i = i + 1 {
    let original = test_strings[i]
    let encoded = @uri.percent_encode(original, fn(c) {
      !@uri.is_unreserved(c) && c != '%'
    })
    match @uri.percent_decode(encoded) {
      Ok(decoded) => assert_eq(decoded, original)
      Err(e) => fail("Roundtrip failed for \{original}: \{Repr(e)}")
    }
  }
}

///|
test "invalid percent encoding" {
  let invalid_cases = [
    "%", // Incomplete
     "%2", // Incomplete
     "%ZZ", // Invalid hex
     "%2G", // Invalid hex
     "hello%world",
  ]
  for i = 0 // No hex digits
      i < invalid_cases.length()
      i = i + 1 {
    match @uri.percent_decode(invalid_cases[i]) {
      Ok(_) => fail("Should have failed for: \{invalid_cases[i]}")
      Err(_) => () // Expected
    }
  }
}

///|
test "percent encoding non-latin and chinese characters" {
  // Characters must be encoded as their UTF-8 byte sequences, per RFC 3986
  let test_cases = [
    ("你好", "%E4%BD%A0%E5%A5%BD"), // Chinese
    ("Привет", "%D0%9F%D1%80%D0%B8%D0%B2%D0%B5%D1%82"), // Cyrillic
    ("é", "%C3%A9"), // Latin-1 supplement encoded as UTF-8, not Latin-1
    ("❤", "%E2%9D%A4"), // Emoji/symbol (3-byte UTF-8)
  ]
  for case in test_cases {
    let (input, expected) = case
    let encoded = @uri.percent_encode(input, fn(c) { !@uri.is_unreserved(c) })
    assert_eq(encoded, expected)
  }
}

///|
test "percent decoding multi-byte UTF-8 sequences" {
  let test_cases = [
    ("%E4%BD%A0%E5%A5%BD", "你好"),
    ("%D0%9F%D1%80%D0%B8%D0%B2%D0%B5%D1%82", "Привет"),
    ("%C3%A9", "é"),
    ("%E2%9D%A4", "❤"),
  ]
  for case in test_cases {
    let (input, expected) = case
    match @uri.percent_decode(input) {
      Ok(decoded) => assert_eq(decoded, expected)
      Err(e) => fail("Decoding failed for \{input}: \{Repr(e)}")
    }
  }
}

///|
test "percent encoding roundtrip with non-ascii" {
  let test_strings = [
    "你好世界", "こんにちは世界", "Привет, мир!", "café naïve résumé",
    "混合 mixed 亚洲 text", "emoji 👍 test",
  ]
  for original in test_strings {
    let encoded = @uri.percent_encode(original, fn(c) {
      !@uri.is_unreserved(c) && c != '%'
    })
    match @uri.percent_decode(encoded) {
      Ok(decoded) => assert_eq(decoded, original)
      Err(e) => fail("Roundtrip failed for \{original}: \{Repr(e)}")
    }
  }
}

///|
test "percent decoding rejects invalid UTF-8 byte sequences" {
  let invalid_cases = ["%FF", "%E4%BD", "%C3", "%80", "%E0%80%80"]
  for case in invalid_cases {
    match @uri.percent_decode(case) {
      Ok(_) => fail("Should have failed for: \{case}")
      Err(_) => () // Expected
    }
  }
}

///|
test "component specific encoding" {
  // Test different encoding functions for different URI components
  let test_string = "hello world!@#$"
  let path_encoded = @uri.encode_path_segment(test_string)
  let query_encoded = @uri.encode_query(test_string)
  let fragment_encoded = @uri.encode_fragment(test_string)
  let userinfo_encoded = @uri.encode_userinfo(test_string)
  let regname_encoded = @uri.encode_reg_name(test_string)

  // All should produce encoded versions
  assert_not_eq(path_encoded, test_string)
  assert_not_eq(query_encoded, test_string)
  assert_not_eq(fragment_encoded, test_string)
  assert_not_eq(userinfo_encoded, test_string)
  assert_not_eq(regname_encoded, test_string)
}

///|
test "bare percent is encoded as data, valid triplets pass through" {
  // RFC 3986 sec 2.4: '%' used as data must be encoded as "%25"
  let raw_cases = [
    ("100%", "100%25"),
    ("%2G", "%252G"),
    ("%2", "%252"),
    ("%", "%25"),
  ]
  for case in raw_cases {
    let (input, expected) = case
    assert_eq(encode_query(input), expected)
  }
  // Valid pct-encoded triplets are preserved (no double-encoding)
  assert_eq(encode_query("%E4%BD%A0"), "%E4%BD%A0")
  assert_eq(encode_reg_name("%E4%BE%8B%E3%81%88.jp"), "%E4%BE%8B%E3%81%88.jp")
  // Round-trip: bare percent survives encode -> parse -> decode
  match percent_decode(encode_query("a%b")) {
    Ok(decoded) => assert_eq(decoded, "a%b")
    Err(e) => fail("roundtrip failed: \{Repr(e)}")
  }
}
