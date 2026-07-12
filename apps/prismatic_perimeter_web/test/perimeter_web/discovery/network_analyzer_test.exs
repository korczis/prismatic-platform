defmodule PrismaticPerimeterWeb.Discovery.NetworkAnalyzerTest do
  @moduledoc """
  TACH-compliance test suite for `PrismaticPerimeterWeb.Discovery.NetworkAnalyzer`
  at the mix-doctrine-expected path (`test/perimeter_web/discovery/network_analyzer_test.exs`).

  A parallel hand-written suite already exists at
  `test/unit/discovery/network_analyzer_unit_test.exs` — that file focuses on the
  pure `build_unverified_tls_result/2` helper and DNS/TLS/HTTP contract shapes.
  This file complements it with:

    * real network exercises against `example.com` (tagged `:integration`,
      following the convention in `discovery_controller_test.exs`)
    * malformed/non-UTF8 domain inputs that specifically exercise the
      `ArgumentError` / `FunctionClauseError` / `UnicodeConversionError` /
      `MatchError` rescue clauses added across DNS, HTTP, and TLS code paths
    * `build_unverified_tls_result/2` pure-function coverage from a different
      angle (certificate propagation, default arguments)

  Known pre-existing bug documented (not fixed here, per TACH regression
  discipline of not silently masking known issues in test comments):
  `parse_datetime_string/1`'s regex validates *digit count* for
  year/month/day/hour/minute/second components but not their *value ranges*.
  A syntactically well-formed but semantically invalid UTCTime string (e.g.
  month `13`, day `99`) will pass the regex, then raise `ArgumentError` inside
  `Date.new!/3` or `Time.new!/3`. That `ArgumentError` is caught by the
  `rescue _ in [ArgumentError] -> nil` clause in `parse_datetime_string/1`, so
  the *observable* behavior is a graceful `nil` (not a crash) — but the
  function cannot be reached directly from this module's public API (it's
  three `defp` calls deep from `extract_certificate_info/1`, which itself
  requires a live `:ssl` socket), so it is not directly unit-testable here.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Discovery.NetworkAnalyzer

  # Non-UTF8 binary: valid ASCII prefix/suffix around an invalid continuation
  # byte (0xFF), so `String.valid?/1` is false and `String.to_charlist/1`
  # raises `UnicodeConversionError`. Used to exercise the rescue clauses added
  # around `String.to_charlist/1` calls in DNS/HTTP/TLS code paths.
  @non_utf8_domain <<"exa"::binary, 0xFF, "mple.com"::binary>>

  @malformed_domain "...invalid...domain..."

  describe "analyze_dns/2" do
    @tag :integration
    test "resolves real DNS records for example.com" do
      assert {:ok, dns_data} = NetworkAnalyzer.analyze_dns("example.com", [])

      assert is_list(dns_data.a_records)
      assert dns_data.a_records != []
      assert Enum.all?(dns_data.a_records, &is_binary/1)
      assert %DateTime{} = dns_data.queried_at
    end

    @tag :integration
    test "adds subdomain discovery at :standard depth" do
      assert {:ok, dns_data} = NetworkAnalyzer.analyze_dns("example.com", depth: :standard)

      assert Map.has_key?(dns_data, :subdomains)
      assert is_list(dns_data.subdomains)
    end

    test "omits subdomain discovery at :shallow depth" do
      assert {:ok, dns_data} = NetworkAnalyzer.analyze_dns("example.com", depth: :shallow)

      refute Map.has_key?(dns_data, :subdomains)
    end

    test "returns {:error, :dns_failed} for a malformed domain string" do
      assert {:error, :dns_failed} = NetworkAnalyzer.analyze_dns(@malformed_domain, [])
    end

    test "returns {:error, :dns_failed} instead of crashing on a non-UTF8 binary domain" do
      # Exercises the ArgumentError/FunctionClauseError/UnicodeConversionError/
      # MatchError rescue clause on analyze_dns/2 itself, since
      # perform_dns_query/2's own String.to_charlist/1 call would otherwise
      # raise UnicodeConversionError for every record type queried.
      assert {:error, :dns_failed} = NetworkAnalyzer.analyze_dns(@non_utf8_domain, [])
    end

    test "accepts an explicit request_id option without altering the result shape" do
      result = NetworkAnalyzer.analyze_dns("nonexistent.test.invalid", request_id: "req-123")

      assert match?({:ok, _}, result) or match?({:error, :dns_failed}, result)
    end
  end

  describe "analyze_tls/3" do
    @tag :integration
    test "performs a real TLS handshake against example.com" do
      assert {:ok, tls_data} = NetworkAnalyzer.analyze_tls("example.com", %{}, [])

      assert is_binary(tls_data.protocol_version)
      assert is_binary(tls_data.cipher_suite)
      assert %DateTime{} = tls_data.analyzed_at
      # P0-2 unverified-connection semantics must always hold, real handshake or not.
      assert tls_data.verified == false
      assert tls_data.verify_mode == "none"
      assert tls_data.hostname_verified == false
      assert tls_data.trust_status == "unverified"
    end

    test "returns {:error, :tls_failed} for a domain with no TLS listener" do
      assert {:error, :tls_failed} =
               NetworkAnalyzer.analyze_tls("nonexistent.test.invalid", %{}, [])
    end

    test "returns {:error, :tls_failed} instead of crashing on a non-UTF8 binary domain" do
      # Exercises perform_tls_handshake/1's rescue of ArgumentError/
      # FunctionClauseError/UnicodeConversionError raised by String.to_charlist/1.
      assert {:error, :tls_failed} = NetworkAnalyzer.analyze_tls(@non_utf8_domain, %{}, [])
    end

    test "accepts a request_id option" do
      result = NetworkAnalyzer.analyze_tls("nonexistent.test.invalid", %{}, request_id: "req-456")

      assert match?({:ok, _}, result) or match?({:error, :tls_failed}, result)
    end
  end

  describe "analyze_http/3" do
    @tag :integration
    test "performs a real HTTPS request against example.com" do
      assert {:ok, http_data} = NetworkAnalyzer.analyze_http("example.com", %{}, [])

      assert is_integer(http_data.status_code)
      assert http_data.status_code in 200..399
      assert is_map(http_data.headers)
      assert is_list(http_data.redirects)
      assert %DateTime{} = http_data.analyzed_at
    end

    test "returns {:error, :http_failed} for a domain that cannot be reached over HTTP(S)" do
      assert {:error, :http_failed} =
               NetworkAnalyzer.analyze_http("nonexistent.test.invalid", %{}, [])
    end

    test "returns {:error, :http_failed} instead of crashing on a non-UTF8 binary domain" do
      # Exercises perform_http_request/1's rescue of ArgumentError/
      # FunctionClauseError/UnicodeConversionError, on both the HTTPS attempt
      # and its HTTP fallback.
      assert {:error, :http_failed} = NetworkAnalyzer.analyze_http(@non_utf8_domain, %{}, [])
    end

    test "accepts a request_id option" do
      result = NetworkAnalyzer.analyze_http("nonexistent.test.invalid", %{}, request_id: "req-789")

      assert match?({:ok, _}, result) or match?({:error, :http_failed}, result)
    end
  end

  describe "build_unverified_tls_result/2" do
    test "defaults certificate to nil when not supplied" do
      result = NetworkAnalyzer.build_unverified_tls_result(protocol: :"tlsv1.3")

      assert result.certificate == nil
      assert result.protocol_version == "TLSv1.3"
      assert result.verified == false
      assert result.trust_status == "unverified"
    end

    test "propagates a supplied certificate map unchanged" do
      cert = %{issuer: "Example CA", subject: "example.com", valid_from: nil, valid_until: nil}

      result = NetworkAnalyzer.build_unverified_tls_result([protocol: :"tlsv1.2"], cert)

      assert result.certificate == cert
      assert result.protocol_version == "TLSv1.2"
    end

    test "formats an unrecognized cipher suite tuple with underscore joining" do
      result =
        NetworkAnalyzer.build_unverified_tls_result(
          protocol: :"tlsv1.3",
          selected_cipher_suite: {:ecdhe_rsa, :aes_128_gcm, :sha256}
        )

      assert result.cipher_suite == "ecdhe_rsa_aes_128_gcm_sha256"
    end

    test "always sets the security_warning field regardless of protocol/cipher input" do
      result = NetworkAnalyzer.build_unverified_tls_result([])

      assert result.security_warning ==
               "Certificate verification disabled - connection not authenticated"
    end
  end
end
