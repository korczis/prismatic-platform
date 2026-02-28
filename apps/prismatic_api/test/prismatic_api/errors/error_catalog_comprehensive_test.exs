defmodule PrismaticApi.Errors.ErrorCatalogComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for ErrorCatalog - structured error code management.

  Tests error retrieval, formatting, HTTP status mapping, retryability, severity,
  domain filtering, reason mapping, and edge cases. NO MERCY, NO DOUBTS - 100% COVERAGE MANDATORY.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticApi.Errors.ErrorCatalog

  @moduletag capture_log: true

  describe "get/1" do
    test "returns error entry for valid API error code" do
      entry = ErrorCatalog.get("API-001")

      assert entry.code == "API-001"
      assert entry.message == "Unknown error occurred"
      assert entry.http_status == 500
      assert entry.domain == :api
      assert entry.severity == :error
      assert entry.retryable == true
      assert is_binary(entry.user_message)
    end

    test "returns error entry for valid AUTH error code" do
      entry = ErrorCatalog.get("AUTH-101")

      assert entry.code == "AUTH-101"
      assert entry.message == "Invalid authentication token"
      assert entry.http_status == 401
      assert entry.domain == :auth
      assert entry.severity == :error
      assert entry.retryable == false
    end

    test "returns error entry for valid AUTHZ error code" do
      entry = ErrorCatalog.get("AUTHZ-201")

      assert entry.code == "AUTHZ-201"
      assert entry.message == "Permission denied"
      assert entry.http_status == 403
      assert entry.domain == :authz
    end

    test "returns error entry for valid VAL error code" do
      entry = ErrorCatalog.get("VAL-301")

      assert entry.code == "VAL-301"
      assert entry.message == "Validation failed"
      assert entry.http_status == 422
      assert entry.domain == :validation
    end

    test "returns error entry for valid DISP error code" do
      entry = ErrorCatalog.get("DISP-401")

      assert entry.code == "DISP-401"
      assert entry.message == "Endpoint not found"
      assert entry.http_status == 404
      assert entry.domain == :dispatch
    end

    test "returns error entry for valid INT error code" do
      entry = ErrorCatalog.get("INT-501")

      assert entry.code == "INT-501"
      assert entry.message == "Internal server error"
      assert entry.http_status == 500
      assert entry.domain == :internal
      assert entry.severity == :critical
    end

    test "returns error entry for valid RATE error code" do
      entry = ErrorCatalog.get("RATE-601")

      assert entry.code == "RATE-601"
      assert entry.message == "Rate limit exceeded"
      assert entry.http_status == 429
      assert entry.domain == :rate_limit
    end

    test "returns error entry for valid GQL error code" do
      entry = ErrorCatalog.get("GQL-701")

      assert entry.code == "GQL-701"
      assert entry.message == "GraphQL syntax error"
      assert entry.http_status == 400
      assert entry.domain == :graphql
    end

    test "returns nil for unknown code" do
      assert ErrorCatalog.get("UNKNOWN-999") == nil
      assert ErrorCatalog.get("XXX-123") == nil
      assert ErrorCatalog.get("") == nil
    end

    test "returns nil for malformed codes" do
      assert ErrorCatalog.get("not-a-code") == nil
      assert ErrorCatalog.get("123") == nil
      assert ErrorCatalog.get("AUTH") == nil
    end

    test "all API error codes are retrievable" do
      api_codes = ["API-001", "API-002", "API-003", "API-004", "API-005"]

      Enum.each(api_codes, fn code ->
        entry = ErrorCatalog.get(code)
        assert entry != nil, "Expected #{code} to be retrievable"
        assert entry.code == code
        assert entry.domain == :api
      end)
    end

    test "all AUTH error codes are retrievable" do
      auth_codes = ["AUTH-101", "AUTH-102", "AUTH-103", "AUTH-104", "AUTH-105"]

      Enum.each(auth_codes, fn code ->
        entry = ErrorCatalog.get(code)
        assert entry != nil, "Expected #{code} to be retrievable"
        assert entry.code == code
        assert entry.domain == :auth
      end)
    end

    test "all VAL error codes are retrievable" do
      val_codes = ["VAL-301", "VAL-302", "VAL-303", "VAL-304", "VAL-305", "VAL-306"]

      Enum.each(val_codes, fn code ->
        entry = ErrorCatalog.get(code)
        assert entry != nil, "Expected #{code} to be retrievable"
        assert entry.code == code
        assert entry.domain == :validation
      end)
    end
  end

  describe "get!/1" do
    test "returns error entry for valid code" do
      entry = ErrorCatalog.get!("VAL-301")
      assert entry.code == "VAL-301"
    end

    test "raises for unknown code" do
      assert_raise ArgumentError, ~r/Unknown error code/, fn ->
        ErrorCatalog.get!("UNKNOWN-999")
      end
    end

    test "raises with descriptive message" do
      assert_raise ArgumentError, "Unknown error code: FAKE-123", fn ->
        ErrorCatalog.get!("FAKE-123")
      end
    end
  end

  describe "format_error/3" do
    test "formats error with code and message" do
      result = ErrorCatalog.format_error("AUTH-101")

      assert result.ok == false
      assert result.error == "Invalid authentication token"
      assert result.code == "AUTH-101"
    end

    test "includes context when provided" do
      result = ErrorCatalog.format_error("VAL-302", %{field: "email"}, include_details: true)

      assert result.ok == false
      assert result.details.field == "email"
    end

    test "includes user message when option set" do
      result = ErrorCatalog.format_error("AUTH-101", %{}, include_user_message: true)

      assert Map.has_key?(result, :user_message)
      assert is_binary(result.user_message)
    end

    test "excludes user message when option is false" do
      result = ErrorCatalog.format_error("AUTH-101", %{}, include_user_message: false)

      refute Map.has_key?(result, :user_message)
    end

    test "includes details only when option is true and context is non-empty" do
      # With empty context, no details
      result1 = ErrorCatalog.format_error("AUTH-101", %{}, include_details: true)
      refute Map.has_key?(result1, :details)

      # With context, has details
      result2 = ErrorCatalog.format_error("AUTH-101", %{token: "abc"}, include_details: true)
      assert Map.has_key?(result2, :details)
      assert result2.details.token == "abc"
    end

    test "formats unknown error code gracefully" do
      result = ErrorCatalog.format_error("UNKNOWN-999")

      assert result.ok == false
      assert result.code == "UNKNOWN-999"
      assert is_binary(result.error)
    end

    test "context can contain complex data" do
      context = %{
        user_id: 123,
        request_id: "abc-123",
        metadata: %{ip: "127.0.0.1"},
        errors: ["field1 invalid", "field2 missing"]
      }

      result = ErrorCatalog.format_error("VAL-301", context, include_details: true)

      assert result.details.user_id == 123
      assert result.details.request_id == "abc-123"
      assert result.details.metadata.ip == "127.0.0.1"
      assert result.details.errors == ["field1 invalid", "field2 missing"]
    end
  end

  describe "http_status/1" do
    test "returns correct HTTP status for each domain" do
      # API errors
      assert ErrorCatalog.http_status("API-001") == 500
      assert ErrorCatalog.http_status("API-002") == 503
      assert ErrorCatalog.http_status("API-003") == 504
      assert ErrorCatalog.http_status("API-004") == 400
      assert ErrorCatalog.http_status("API-005") == 415

      # Auth errors
      assert ErrorCatalog.http_status("AUTH-101") == 401
      assert ErrorCatalog.http_status("AUTH-102") == 401
      assert ErrorCatalog.http_status("AUTH-103") == 401

      # Authz errors
      assert ErrorCatalog.http_status("AUTHZ-201") == 403
      assert ErrorCatalog.http_status("AUTHZ-202") == 403

      # Validation errors
      assert ErrorCatalog.http_status("VAL-301") == 422
      assert ErrorCatalog.http_status("VAL-302") == 422

      # Dispatch errors
      assert ErrorCatalog.http_status("DISP-401") == 404
      assert ErrorCatalog.http_status("DISP-402") == 405

      # Internal errors
      assert ErrorCatalog.http_status("INT-501") == 500
      assert ErrorCatalog.http_status("INT-502") == 500
      assert ErrorCatalog.http_status("INT-503") == 502

      # Rate limit errors
      assert ErrorCatalog.http_status("RATE-601") == 429
      assert ErrorCatalog.http_status("RATE-602") == 429

      # GraphQL errors
      assert ErrorCatalog.http_status("GQL-701") == 400
      assert ErrorCatalog.http_status("GQL-702") == 400
    end

    test "returns 500 for unknown code" do
      assert ErrorCatalog.http_status("UNKNOWN-999") == 500
      assert ErrorCatalog.http_status("") == 500
    end
  end

  describe "retryable?/1" do
    test "identifies retryable errors" do
      # API retryable
      assert ErrorCatalog.retryable?("API-001") == true
      assert ErrorCatalog.retryable?("API-002") == true
      assert ErrorCatalog.retryable?("API-003") == true

      # Internal retryable
      assert ErrorCatalog.retryable?("INT-501") == true
      assert ErrorCatalog.retryable?("INT-502") == true
      assert ErrorCatalog.retryable?("INT-503") == true

      # Rate limit retryable
      assert ErrorCatalog.retryable?("RATE-601") == true
      assert ErrorCatalog.retryable?("RATE-602") == true
      assert ErrorCatalog.retryable?("RATE-603") == true

      # Dispatch retryable
      assert ErrorCatalog.retryable?("DISP-403") == true
    end

    test "identifies non-retryable errors" do
      # API non-retryable
      assert ErrorCatalog.retryable?("API-004") == false
      assert ErrorCatalog.retryable?("API-005") == false

      # Auth non-retryable
      assert ErrorCatalog.retryable?("AUTH-101") == false
      assert ErrorCatalog.retryable?("AUTH-102") == false
      assert ErrorCatalog.retryable?("AUTH-103") == false

      # Authz non-retryable
      assert ErrorCatalog.retryable?("AUTHZ-201") == false
      assert ErrorCatalog.retryable?("AUTHZ-202") == false

      # Validation non-retryable
      assert ErrorCatalog.retryable?("VAL-301") == false
      assert ErrorCatalog.retryable?("VAL-302") == false

      # Dispatch non-retryable
      assert ErrorCatalog.retryable?("DISP-401") == false
      assert ErrorCatalog.retryable?("DISP-402") == false

      # Config error non-retryable
      assert ErrorCatalog.retryable?("INT-504") == false

      # GraphQL non-retryable
      assert ErrorCatalog.retryable?("GQL-701") == false
      assert ErrorCatalog.retryable?("GQL-702") == false
    end

    test "returns false for unknown codes" do
      assert ErrorCatalog.retryable?("UNKNOWN-999") == false
    end
  end

  describe "severity/1" do
    test "returns correct severity for each error" do
      # Critical errors
      assert ErrorCatalog.severity("INT-501") == :critical
      assert ErrorCatalog.severity("INT-502") == :critical
      assert ErrorCatalog.severity("INT-504") == :critical

      # Warning errors
      assert ErrorCatalog.severity("API-002") == :warning
      assert ErrorCatalog.severity("API-003") == :warning
      assert ErrorCatalog.severity("AUTH-103") == :warning
      assert ErrorCatalog.severity("AUTH-105") == :warning
      assert ErrorCatalog.severity("RATE-601") == :warning
      assert ErrorCatalog.severity("GQL-703") == :warning
      assert ErrorCatalog.severity("GQL-704") == :warning

      # Error severity
      assert ErrorCatalog.severity("API-001") == :error
      assert ErrorCatalog.severity("AUTH-101") == :error
      assert ErrorCatalog.severity("AUTHZ-201") == :error
      assert ErrorCatalog.severity("VAL-301") == :error
      assert ErrorCatalog.severity("DISP-401") == :error
      assert ErrorCatalog.severity("INT-503") == :error
      assert ErrorCatalog.severity("GQL-701") == :error

      # Info severity
      assert ErrorCatalog.severity("DISP-405") == :info
    end

    test "returns :error for unknown codes" do
      assert ErrorCatalog.severity("UNKNOWN-999") == :error
    end
  end

  describe "codes_in_domain/1" do
    test "returns codes for auth domain" do
      codes = ErrorCatalog.codes_in_domain(:auth)

      assert "AUTH-101" in codes
      assert "AUTH-102" in codes
      assert "AUTH-103" in codes
      assert "AUTH-104" in codes
      assert "AUTH-105" in codes

      # Should not contain codes from other domains
      refute "VAL-301" in codes
      refute "DISP-401" in codes
    end

    test "returns codes for authz domain" do
      codes = ErrorCatalog.codes_in_domain(:authz)

      assert "AUTHZ-201" in codes
      assert "AUTHZ-202" in codes
      assert "AUTHZ-203" in codes
      assert "AUTHZ-204" in codes
    end

    test "returns codes for validation domain" do
      codes = ErrorCatalog.codes_in_domain(:validation)

      assert "VAL-301" in codes
      assert "VAL-302" in codes
      assert "VAL-303" in codes
      assert "VAL-304" in codes
      assert "VAL-305" in codes
      assert "VAL-306" in codes
    end

    test "returns codes for dispatch domain" do
      codes = ErrorCatalog.codes_in_domain(:dispatch)

      assert "DISP-401" in codes
      assert "DISP-402" in codes
      assert "DISP-403" in codes
      assert "DISP-404" in codes
      assert "DISP-405" in codes
    end

    test "returns codes for internal domain" do
      codes = ErrorCatalog.codes_in_domain(:internal)

      assert "INT-501" in codes
      assert "INT-502" in codes
      assert "INT-503" in codes
      assert "INT-504" in codes
    end

    test "returns codes for rate_limit domain" do
      codes = ErrorCatalog.codes_in_domain(:rate_limit)

      assert "RATE-601" in codes
      assert "RATE-602" in codes
      assert "RATE-603" in codes
    end

    test "returns codes for graphql domain" do
      codes = ErrorCatalog.codes_in_domain(:graphql)

      assert "GQL-701" in codes
      assert "GQL-702" in codes
      assert "GQL-703" in codes
      assert "GQL-704" in codes
    end

    test "returns codes for api domain" do
      codes = ErrorCatalog.codes_in_domain(:api)

      assert "API-001" in codes
      assert "API-002" in codes
      assert "API-003" in codes
      assert "API-004" in codes
      assert "API-005" in codes
    end

    test "returns empty list for unknown domain" do
      codes = ErrorCatalog.codes_in_domain(:nonexistent_domain)
      assert codes == []
    end

    test "codes are sorted" do
      codes = ErrorCatalog.codes_in_domain(:auth)
      assert codes == Enum.sort(codes)
    end
  end

  describe "all_codes/0" do
    test "returns all error codes" do
      codes = ErrorCatalog.all_codes()

      assert is_list(codes)
      assert codes != []
      assert Enum.all?(codes, &is_binary/1)
    end

    test "contains codes from all domains" do
      codes = ErrorCatalog.all_codes()

      # Should have codes from each domain
      assert Enum.any?(codes, &String.starts_with?(&1, "API-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "AUTH-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "AUTHZ-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "VAL-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "DISP-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "INT-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "RATE-"))
      assert Enum.any?(codes, &String.starts_with?(&1, "GQL-"))
    end

    test "codes are sorted" do
      codes = ErrorCatalog.all_codes()
      assert codes == Enum.sort(codes)
    end

    test "all codes are retrievable" do
      codes = ErrorCatalog.all_codes()

      Enum.each(codes, fn code ->
        entry = ErrorCatalog.get(code)
        assert entry != nil, "Expected #{code} to be retrievable"
        assert entry.code == code
      end)
    end
  end

  describe "domains/0" do
    test "returns all domains" do
      domains = ErrorCatalog.domains()

      assert :api in domains
      assert :auth in domains
      assert :authz in domains
      assert :validation in domains
      assert :dispatch in domains
      assert :internal in domains
      assert :rate_limit in domains
      assert :graphql in domains
    end

    test "domains are sorted" do
      domains = ErrorCatalog.domains()
      assert domains == Enum.sort(domains)
    end

    test "all domains have at least one code" do
      domains = ErrorCatalog.domains()

      Enum.each(domains, fn domain ->
        codes = ErrorCatalog.codes_in_domain(domain)
        assert codes != [], "Expected domain #{domain} to have codes"
      end)
    end
  end

  describe "from_reason/1 - atom reasons" do
    test "maps :not_found to DISP-401" do
      assert {"DISP-401", %{}} = ErrorCatalog.from_reason(:not_found)
    end

    test "maps :unauthorized to AUTH-102" do
      assert {"AUTH-102", %{}} = ErrorCatalog.from_reason(:unauthorized)
    end

    test "maps :forbidden to AUTHZ-201" do
      assert {"AUTHZ-201", %{}} = ErrorCatalog.from_reason(:forbidden)
    end

    test "maps :rate_limited to RATE-601" do
      assert {"RATE-601", %{}} = ErrorCatalog.from_reason(:rate_limited)
    end

    test "maps :timeout to API-003" do
      assert {"API-003", %{}} = ErrorCatalog.from_reason(:timeout)
    end

    test "maps :validation_failed to VAL-301" do
      assert {"VAL-301", %{}} = ErrorCatalog.from_reason(:validation_failed)
    end

    test "maps unknown atoms to API-001 with reason" do
      {code, context} = ErrorCatalog.from_reason(:some_random_atom)
      assert code == "API-001"
      assert context.reason == :some_random_atom
    end
  end

  describe "from_reason/1 - tuple reasons" do
    test "maps validation tuple" do
      {code, context} = ErrorCatalog.from_reason({:validation, %{email: "invalid"}})
      assert code == "VAL-301"
      assert context.errors.email == "invalid"
    end

    test "handles validation with multiple errors" do
      errors = %{email: "invalid", name: "too short", age: "must be positive"}
      {code, context} = ErrorCatalog.from_reason({:validation, errors})

      assert code == "VAL-301"
      assert context.errors == errors
    end
  end

  describe "from_reason/1 - map reasons" do
    test "preserves code from context" do
      {code, context} = ErrorCatalog.from_reason(%{code: "AUTH-101", token: "abc"})
      assert code == "AUTH-101"
      assert context.token == "abc"
      refute Map.has_key?(context, :code)
    end

    test "handles map without code" do
      {code, context} = ErrorCatalog.from_reason(%{some_key: "some_value"})
      assert code == "API-001"
      assert is_binary(context.reason)
    end
  end

  describe "from_reason/1 - string reasons" do
    test "maps string to API-001 with message" do
      {code, context} = ErrorCatalog.from_reason("Something went wrong")
      assert code == "API-001"
      assert context.message == "Something went wrong"
    end

    test "handles empty string" do
      {code, context} = ErrorCatalog.from_reason("")
      assert code == "API-001"
      assert context.message == ""
    end
  end

  describe "from_reason/1 - other types" do
    test "handles integer" do
      {code, context} = ErrorCatalog.from_reason(42)
      assert code == "API-001"
      assert context.reason == "42"
    end

    test "handles list" do
      {code, context} = ErrorCatalog.from_reason([:a, :b, :c])
      assert code == "API-001"
      assert is_binary(context.reason)
    end

    test "handles tuple" do
      {code, context} = ErrorCatalog.from_reason({:some, :tuple})
      assert code == "API-001"
      assert is_binary(context.reason)
    end

    test "handles nil" do
      {code, context} = ErrorCatalog.from_reason(nil)
      assert code == "API-001"
      assert is_binary(context.reason)
    end
  end

  describe "error entry completeness" do
    test "all entries have required fields" do
      codes = ErrorCatalog.all_codes()

      Enum.each(codes, fn code ->
        entry = ErrorCatalog.get(code)

        assert Map.has_key?(entry, :code), "#{code} missing :code"
        assert Map.has_key?(entry, :message), "#{code} missing :message"
        assert Map.has_key?(entry, :http_status), "#{code} missing :http_status"
        assert Map.has_key?(entry, :domain), "#{code} missing :domain"
        assert Map.has_key?(entry, :severity), "#{code} missing :severity"
        assert Map.has_key?(entry, :retryable), "#{code} missing :retryable"
        assert Map.has_key?(entry, :user_message), "#{code} missing :user_message"
      end)
    end

    test "all http_status values are valid" do
      codes = ErrorCatalog.all_codes()

      Enum.each(codes, fn code ->
        entry = ErrorCatalog.get(code)

        assert entry.http_status >= 400 and entry.http_status < 600,
               "#{code} has invalid http_status #{entry.http_status}"
      end)
    end

    test "all severity values are valid" do
      codes = ErrorCatalog.all_codes()

      Enum.each(codes, fn code ->
        entry = ErrorCatalog.get(code)

        assert entry.severity in [:info, :warning, :error, :critical],
               "#{code} has invalid severity #{entry.severity}"
      end)
    end

    test "all retryable values are boolean" do
      codes = ErrorCatalog.all_codes()

      Enum.each(codes, fn code ->
        entry = ErrorCatalog.get(code)

        assert is_boolean(entry.retryable),
               "#{code} has non-boolean retryable #{entry.retryable}"
      end)
    end
  end

  describe "property-based tests" do
    property "all_codes returns same codes consistently" do
      check all(_iteration <- integer()) do
        codes1 = ErrorCatalog.all_codes()
        codes2 = ErrorCatalog.all_codes()
        assert codes1 == codes2
      end
    end

    property "get and get! are consistent for valid codes" do
      codes = ErrorCatalog.all_codes()

      check all(code <- member_of(codes)) do
        entry_get = ErrorCatalog.get(code)
        entry_get! = ErrorCatalog.get!(code)
        assert entry_get == entry_get!
      end
    end

    property "format_error always returns valid structure" do
      codes = ErrorCatalog.all_codes()

      check all(code <- member_of(codes)) do
        result = ErrorCatalog.format_error(code)
        assert result.ok == false
        assert is_binary(result.error)
        assert result.code == code
      end
    end

    property "http_status returns valid HTTP status for known codes" do
      codes = ErrorCatalog.all_codes()

      check all(code <- member_of(codes)) do
        status = ErrorCatalog.http_status(code)
        assert is_integer(status)
        assert status >= 400 and status < 600
      end
    end

    property "codes_in_domain returns subset of all_codes" do
      domains = ErrorCatalog.domains()
      all = ErrorCatalog.all_codes()

      check all(domain <- member_of(domains)) do
        domain_codes = ErrorCatalog.codes_in_domain(domain)
        assert Enum.all?(domain_codes, &(&1 in all))
      end
    end
  end

  describe "performance" do
    @tag :benchmark
    test "get is fast" do
      codes = ErrorCatalog.all_codes()

      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..1000, fn _ ->
            code = Enum.random(codes)
            ErrorCatalog.get(code)
          end)
        end)

      avg_time_us = time / 1000
      assert avg_time_us < 100, "get should be very fast, got #{avg_time_us}us average"
    end

    @tag :benchmark
    test "format_error is fast" do
      codes = ErrorCatalog.all_codes()

      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..1000, fn _ ->
            code = Enum.random(codes)
            ErrorCatalog.format_error(code)
          end)
        end)

      avg_time_us = time / 1000
      assert avg_time_us < 200, "format_error should be fast, got #{avg_time_us}us average"
    end

    @tag :benchmark
    test "all_codes is fast" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..1000, fn _ ->
            ErrorCatalog.all_codes()
          end)
        end)

      avg_time_us = time / 1000
      assert avg_time_us < 100, "all_codes should be very fast, got #{avg_time_us}us average"
    end
  end
end
