///|
/// Tests for URI component parsing
test "scheme parsing valid" {
  let valid_schemes = [
    "http", "https", "ftp", "file", "mailto", "tel", "HTTP", "HTTPS",
  ]
  for i = 0; i < valid_schemes.length(); i = i + 1 {
    match @uri.parse_scheme(valid_schemes[i]) {
      Ok(scheme) =>
        // Schemes should be normalized to lowercase
        assert_eq(scheme, valid_schemes[i].to_lower())
      Err(e) => fail("Should be valid scheme \{valid_schemes[i]}: \{Repr(e)}")
    }
  }
}

///|
test "scheme parsing invalid" {
  let invalid_schemes = ["", "123", "_http", "http:", "ht@tp", "http//"]
  for i = 0; i < invalid_schemes.length(); i = i + 1 {
    match @uri.parse_scheme(invalid_schemes[i]) {
      Ok(_) => fail("Should be invalid scheme: \{invalid_schemes[i]}")
      Err(_) => () // Expected
    }
  }
}

///|
test "query parsing" {
  let valid_queries = ["", "key=value", "a=1&b=2", "key", "complex%20query"]
  for i = 0; i < valid_queries.length(); i = i + 1 {
    match @uri.parse_query(valid_queries[i]) {
      Ok(query) => assert_eq(query, valid_queries[i])
      Err(e) => fail("Should be valid query \{valid_queries[i]}: \{Repr(e)}")
    }
  }
}

///|
test "fragment parsing" {
  let valid_fragments = [
    "", "section1", "complex%20fragment", "frag?with=query",
  ]
  for i = 0; i < valid_fragments.length(); i = i + 1 {
    match @uri.parse_fragment(valid_fragments[i]) {
      Ok(fragment) => assert_eq(fragment, valid_fragments[i])
      Err(e) =>
        fail("Should be valid fragment \{valid_fragments[i]}: \{Repr(e)}")
    }
  }
}

///|
test "query parameter parsing" {
  let test_cases = [
    ("", []),
    ("key=value", [("key", Some("value"))]),
    ("a=1&b=2", [("a", Some("1")), ("b", Some("2"))]),
    ("key", [("key", None)]),
    ("a=1&b&c=3", [("a", Some("1")), ("b", None), ("c", Some("3"))]),
    ("hello%20world=test", [("hello world", Some("test"))]),
  ]
  for i = 0; i < test_cases.length(); i = i + 1 {
    let (query, expected) = test_cases[i]
    let result = @uri.parse_query_params(query)
    assert_eq(result.length(), expected.length())
    for j = 0; j < expected.length(); j = j + 1 {
      assert_eq(result[j], expected[j])
    }
  }
}

///|
test "query string building" {
  let test_cases = [
    ([], ""),
    ([("key", Some("value"))], "key=value"),
    ([("a", Some("1")), ("b", Some("2"))], "a=1&b=2"),
    ([("key", None)], "key"),
    ([("key", Some(""))], "key="),
    ([("hello world", Some("test"))], "hello%20world=test"),
  ]
  for i = 0; i < test_cases.length(); i = i + 1 {
    let (params, expected) = test_cases[i]
    let result = @uri.build_query_string(params)
    assert_eq(result, expected)
  }
}

///|
test "scheme comparison" {
  assert_eq(@uri.schemes_equal("http", "HTTP"), true)
  assert_eq(@uri.schemes_equal("https", "https"), true)
  assert_eq(@uri.schemes_equal("http", "https"), false)
}

///|
test "uri case normalization" {
  // Create a URI using parse_uri instead of manual construction
  let uri_str = "HTTP://EXAMPLE.COM:80/Path?Query=Value#Fragment"
  match @uri.parse_uri(uri_str) {
    Ok(uri) => {
      let normalized = @uri.normalize_uri_case(uri)
      assert_eq(normalized.scheme, "http")
      match normalized.authority {
        Some(auth) =>
          match auth.host {
            @uri.HostType::RegName(name) => assert_eq(name, "example.com")
            _ => fail("Expected RegName host")
          }
        None => fail("Expected authority")
      }
    }
    Err(e) => fail("Failed to parse test URI: \{Repr(e)}")
  }
}

///|
test "get query parameter from URI" {
  // Key with a value
  match @uri.parse_uri("http://example.com/path?a=1&b=2") {
    Ok(uri) => {
      assert_eq(uri.get_query("a"), Some("1"))
      assert_eq(uri.get_query("b"), Some("2"))
      assert_eq(uri.get_query("c"), None)
    }
    Err(e) => fail("Failed to parse URI: \{Repr(e)}")
  }

  // Key with an empty value ("key=" stores Some(""))
  match @uri.parse_uri("http://example.com/path?key=") {
    Ok(uri) => assert_eq(URI::get_query(uri, "key"), Some(""))
    Err(e) => fail("Failed to parse URI: \{Repr(e)}")
  }

  // Bare key without a value maps to None
  match @uri.parse_uri("http://example.com/path?key") {
    Ok(uri) => assert_eq(URI::get_query(uri, "key"), None)
    Err(e) => fail("Failed to parse URI: \{Repr(e)}")
  }

  // Keys and values are stored percent-decoded
  match @uri.parse_uri("http://example.com/path?q=hello%20world") {
    Ok(uri) => assert_eq(URI::get_query(uri, "q"), Some("hello world"))
    Err(e) => fail("Failed to parse URI: \{Repr(e)}")
  }

  // URI without a query
  match @uri.parse_uri("http://example.com/path") {
    Ok(uri) => assert_eq(URI::get_query(uri, "a"), None)
    Err(e) => fail("Failed to parse URI: \{Repr(e)}")
  }
}
