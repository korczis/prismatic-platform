defmodule PrismaticApi.ExtraMile2.ErrorsTest do
  @moduledoc """
  Tests for Extra Mile 2 Advanced Error Handling features.

  Tests error catalog, translator, reporter, and retry handler.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Errors.{ErrorCatalog, ErrorTranslator, RetryHandler}

  describe "ErrorCatalog.get/1" do
    test "returns error entry for valid code" do
      entry = ErrorCatalog.get("AUTH-101")

      assert entry.code == "AUTH-101"
      assert entry.message == "Invalid authentication token"
      assert entry.http_status == 401
      assert entry.domain == :auth
      assert entry.severity == :error
    end

    test "returns nil for unknown code" do
      assert ErrorCatalog.get("UNKNOWN-999") == nil
    end
  end

  describe "ErrorCatalog.get!/1" do
    test "returns error entry for valid code" do
      entry = ErrorCatalog.get!("VAL-301")
      assert entry.code == "VAL-301"
    end

    test "raises for unknown code" do
      assert_raise ArgumentError, fn ->
        ErrorCatalog.get!("UNKNOWN-999")
      end
    end
  end

  describe "ErrorCatalog.format_error/3" do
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
    end
  end

  describe "ErrorCatalog.http_status/1" do
    test "returns correct HTTP status" do
      assert ErrorCatalog.http_status("AUTH-101") == 401
      assert ErrorCatalog.http_status("AUTHZ-201") == 403
      assert ErrorCatalog.http_status("DISP-401") == 404
      assert ErrorCatalog.http_status("VAL-301") == 422
      assert ErrorCatalog.http_status("INT-501") == 500
      assert ErrorCatalog.http_status("RATE-601") == 429
    end

    test "returns 500 for unknown code" do
      assert ErrorCatalog.http_status("UNKNOWN-999") == 500
    end
  end

  describe "ErrorCatalog.retryable?/1" do
    test "identifies retryable errors" do
      assert ErrorCatalog.retryable?("API-002") == true
      assert ErrorCatalog.retryable?("API-003") == true
      assert ErrorCatalog.retryable?("INT-501") == true
      assert ErrorCatalog.retryable?("RATE-601") == true
    end

    test "identifies non-retryable errors" do
      assert ErrorCatalog.retryable?("AUTH-101") == false
      assert ErrorCatalog.retryable?("VAL-301") == false
      assert ErrorCatalog.retryable?("AUTHZ-201") == false
    end
  end

  describe "ErrorCatalog.severity/1" do
    test "returns correct severity" do
      assert ErrorCatalog.severity("INT-501") == :critical
      assert ErrorCatalog.severity("RATE-601") == :warning
      assert ErrorCatalog.severity("AUTH-101") == :error
    end
  end

  describe "ErrorCatalog.codes_in_domain/1" do
    test "returns codes for auth domain" do
      codes = ErrorCatalog.codes_in_domain(:auth)
      assert "AUTH-101" in codes
      assert "AUTH-102" in codes
      assert "AUTH-103" in codes
    end

    test "returns codes for validation domain" do
      codes = ErrorCatalog.codes_in_domain(:validation)
      assert "VAL-301" in codes
      assert "VAL-302" in codes
    end
  end

  describe "ErrorCatalog.all_codes/0" do
    test "returns all error codes" do
      codes = ErrorCatalog.all_codes()

      assert is_list(codes)
      assert codes != []
      assert Enum.all?(codes, &is_binary/1)
    end
  end

  describe "ErrorCatalog.domains/0" do
    test "returns all domains" do
      domains = ErrorCatalog.domains()

      assert :auth in domains
      assert :authz in domains
      assert :validation in domains
      assert :dispatch in domains
      assert :internal in domains
      assert :rate_limit in domains
    end
  end

  describe "ErrorCatalog.from_reason/1" do
    test "maps common reasons to error codes" do
      assert {"DISP-401", %{}} = ErrorCatalog.from_reason(:not_found)
      assert {"AUTH-102", %{}} = ErrorCatalog.from_reason(:unauthorized)
      assert {"AUTHZ-201", %{}} = ErrorCatalog.from_reason(:forbidden)
      assert {"RATE-601", %{}} = ErrorCatalog.from_reason(:rate_limited)
    end

    test "maps validation tuple" do
      assert {"VAL-301", %{errors: %{email: "invalid"}}} =
               ErrorCatalog.from_reason({:validation, %{email: "invalid"}})
    end

    test "preserves code from context" do
      assert {"AUTH-101", %{token: "abc"}} =
               ErrorCatalog.from_reason(%{code: "AUTH-101", token: "abc"})
    end
  end

  describe "ErrorTranslator.translate/2" do
    test "translates to English by default" do
      assert ErrorTranslator.translate("AUTH-101") == "Invalid authentication token"
    end

    test "translates to Czech" do
      assert ErrorTranslator.translate("AUTH-101", "cs") == "Neplatny autentizacni token"
    end

    test "translates to German" do
      assert ErrorTranslator.translate("AUTH-101", "de") == "Ungueltiges Authentifizierungstoken"
    end

    test "falls back to English for unsupported language" do
      assert ErrorTranslator.translate("AUTH-101", "xx") == "Invalid authentication token"
    end
  end

  describe "ErrorTranslator.user_message/2" do
    test "returns user-friendly message" do
      message = ErrorTranslator.user_message("AUTH-101")
      assert String.contains?(message, "authentication token")
    end

    test "returns translated user message" do
      message = ErrorTranslator.user_message("AUTH-101", "cs")
      assert String.contains?(message, "autentizacni")
    end
  end

  describe "ErrorTranslator.supported_languages/0" do
    test "returns list of supported languages" do
      languages = ErrorTranslator.supported_languages()

      assert "en" in languages
      assert "cs" in languages
      assert "de" in languages
      assert "es" in languages
      assert "fr" in languages
    end
  end

  describe "ErrorTranslator.parse_accept_language/1" do
    test "parses simple language header" do
      assert ErrorTranslator.parse_accept_language("cs") == "cs"
      assert ErrorTranslator.parse_accept_language("en") == "en"
    end

    test "parses language with quality" do
      assert ErrorTranslator.parse_accept_language("cs, en;q=0.9") == "cs"
      assert ErrorTranslator.parse_accept_language("en;q=0.5, cs;q=0.9") == "cs"
    end

    test "returns default for nil" do
      assert ErrorTranslator.parse_accept_language(nil) == "en"
    end

    test "returns default for unsupported language" do
      assert ErrorTranslator.parse_accept_language("xx") == "en"
    end
  end

  describe "RetryHandler.with_retry/2" do
    test "succeeds on first attempt" do
      result = RetryHandler.with_retry(fn -> {:ok, "success"} end)
      assert {:ok, "success"} = result
    end

    test "returns error after exhausting retries for non-retryable error" do
      # :always_fails is not in retryable reasons, so only 1 attempt is made
      result =
        RetryHandler.with_retry(
          fn -> {:error, :always_fails} end,
          max_attempts: 3
        )

      # Non-retryable errors are not retried
      assert {:error, :always_fails, errors} = result
      assert length(errors) == 1
    end

    test "returns error after exhausting retries for retryable error" do
      result =
        RetryHandler.with_retry(
          fn -> {:error, :timeout} end,
          max_attempts: 2,
          base_delay: 1
        )

      # Retryable errors are retried until max_attempts
      assert {:error, :timeout, errors} = result
      assert length(errors) == 2
    end

    test "succeeds after retry" do
      counter = :counters.new(1, [])

      result =
        RetryHandler.with_retry(
          fn ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 2 do
              # Use a retryable error reason
              {:error, :timeout}
            else
              {:ok, "success after retry"}
            end
          end,
          max_attempts: 5,
          base_delay: 1
        )

      assert {:ok, "success after retry"} = result
    end
  end

  describe "RetryHandler.calculate_delay/4" do
    test "exponential backoff" do
      assert RetryHandler.calculate_delay(1, :exponential, 1000, 30_000) == 1000
      assert RetryHandler.calculate_delay(2, :exponential, 1000, 30_000) == 2000
      assert RetryHandler.calculate_delay(3, :exponential, 1000, 30_000) == 4000
    end

    test "linear backoff" do
      assert RetryHandler.calculate_delay(1, :linear, 1000, 30_000) == 1000
      assert RetryHandler.calculate_delay(2, :linear, 1000, 30_000) == 2000
      assert RetryHandler.calculate_delay(3, :linear, 1000, 30_000) == 3000
    end

    test "constant delay" do
      assert RetryHandler.calculate_delay(1, :constant, 1000, 30_000) == 1000
      assert RetryHandler.calculate_delay(5, :constant, 1000, 30_000) == 1000
    end

    test "respects max delay" do
      assert RetryHandler.calculate_delay(10, :exponential, 1000, 5000) == 5000
    end
  end

  describe "RetryHandler.retryable?/1" do
    test "identifies retryable errors" do
      assert RetryHandler.retryable?({:error, :timeout}) == true
      assert RetryHandler.retryable?({:error, :closed}) == true
      assert RetryHandler.retryable?({:error, :econnrefused}) == true
    end

    test "identifies non-retryable errors" do
      assert RetryHandler.retryable?({:error, :invalid_input}) == false
      assert RetryHandler.retryable?({:error, :not_found}) == false
    end

    test "checks error catalog for string codes" do
      assert RetryHandler.retryable?("API-003") == true
      assert RetryHandler.retryable?("AUTH-101") == false
    end
  end

  describe "RetryHandler.default_retryable_reasons/0" do
    test "returns list of retryable reasons" do
      reasons = RetryHandler.default_retryable_reasons()

      assert :timeout in reasons
      assert :closed in reasons
      assert :econnrefused in reasons
      assert :service_unavailable in reasons
    end
  end
end
