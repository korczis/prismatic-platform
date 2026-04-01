defmodule Prismatic.LLM.ErrorTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Error

  describe "new/3" do
    test "creates error with code and message" do
      err = Error.new(:timeout, "Request timed out")

      assert %Error{} = err
      assert err.code == :timeout
      assert err.message == "Request timed out"
    end

    test "sets retryable flag automatically for retryable codes" do
      for code <- [:timeout, :connection_refused, :rate_limited, :provider_overloaded] do
        err = Error.new(code, "error")
        assert err.retryable == true, "Expected #{code} to be retryable"
      end
    end

    test "sets retryable to false for non-retryable codes" do
      for code <- [:authentication_failed, :invalid_request, :model_not_found, :content_filtered] do
        err = Error.new(code, "error")
        assert err.retryable == false, "Expected #{code} to not be retryable"
      end
    end

    test "sets fallback_eligible to false for non-fallback codes" do
      for code <- [:authentication_failed, :invalid_request, :content_filtered] do
        err = Error.new(code, "error")
        assert err.fallback_eligible == false, "Expected #{code} to not be fallback eligible"
      end
    end

    test "sets fallback_eligible to true for fallback-eligible codes" do
      for code <- [
            :timeout,
            :connection_refused,
            :rate_limited,
            :provider_overloaded,
            :model_not_found
          ] do
        err = Error.new(code, "error")
        assert err.fallback_eligible == true, "Expected #{code} to be fallback eligible"
      end
    end

    test "accepts provider option" do
      err = Error.new(:timeout, "timed out", provider: :ollama)

      assert err.provider == :ollama
    end

    test "accepts http_status option" do
      err = Error.new(:rate_limited, "429", http_status: 429)

      assert err.http_status == 429
    end

    test "accepts raw option" do
      raw = %{"error" => %{"message" => "rate limited"}}
      err = Error.new(:rate_limited, "rate limited", raw: raw)

      assert err.raw == raw
    end

    test "defaults message to nil" do
      err = Error.new(:timeout)

      assert err.message == nil
    end
  end

  describe "from_http/3" do
    test "classifies HTTP 401 as authentication_failed" do
      err = Error.from_http(401, %{}, :anthropic)

      assert err.code == :authentication_failed
      assert err.http_status == 401
      assert err.provider == :anthropic
      assert err.message =~ "Invalid or missing API key"
    end

    test "classifies HTTP 403 as authentication_failed" do
      err = Error.from_http(403, %{}, :openai)

      assert err.code == :authentication_failed
      assert err.http_status == 403
      assert err.provider == :openai
    end

    test "classifies HTTP 429 as rate_limited" do
      body = %{"error" => %{"message" => "You exceeded your rate limit"}}
      err = Error.from_http(429, body, :openai)

      assert err.code == :rate_limited
      assert err.http_status == 429
      assert err.message == "You exceeded your rate limit"
      assert err.retryable == true
    end

    test "classifies HTTP 503 as provider_overloaded" do
      err = Error.from_http(503, "Service temporarily unavailable", :anthropic)

      assert err.code == :provider_overloaded
      assert err.http_status == 503
      assert err.retryable == true
    end

    test "classifies HTTP 404 as model_not_found" do
      err = Error.from_http(404, %{"error" => "Model llama99 not found"}, :ollama)

      assert err.code == :model_not_found
      assert err.provider == :ollama
    end

    test "classifies HTTP 400 with context_length as context_length_exceeded" do
      body = %{"error" => %{"message" => "This request exceeds context_length limit"}}
      err = Error.from_http(400, body)

      assert err.code == :context_length_exceeded
    end

    test "classifies HTTP 400 with max_tokens as context_length_exceeded" do
      body = %{"error" => %{"message" => "max_tokens exceeded"}}
      err = Error.from_http(400, body)

      assert err.code == :context_length_exceeded
    end

    test "classifies HTTP 400 without special keywords as invalid_request" do
      body = %{"error" => %{"message" => "Missing required field"}}
      err = Error.from_http(400, body)

      assert err.code == :invalid_request
    end

    test "classifies HTTP 500 as provider_error" do
      err = Error.from_http(500, "Internal server error")

      assert err.code == :provider_error
      assert err.http_status == 500
    end

    test "preserves raw body" do
      body = %{"error" => %{"message" => "limit exceeded"}}
      err = Error.from_http(429, body, :openai)

      assert err.raw == body
    end

    test "extracts message from nested error map" do
      body = %{"error" => %{"message" => "Nested message"}}
      err = Error.from_http(500, body)

      assert err.message == "Nested message"
    end

    test "extracts message from flat error string" do
      body = %{"error" => "Flat error message"}
      err = Error.from_http(500, body)

      assert err.message == "Flat error message"
    end

    test "extracts message from plain string body" do
      err = Error.from_http(500, "Plain text error")

      assert err.message == "Plain text error"
    end

    test "handles nil body gracefully" do
      err = Error.from_http(500, nil)

      assert err.code == :provider_error
      assert is_binary(err.message)
    end
  end

  describe "from_transport/2" do
    test "classifies :econnrefused as connection_refused" do
      err = Error.from_transport(:econnrefused, :ollama)

      assert err.code == :connection_refused
      assert err.provider == :ollama
      assert err.message =~ "Connection refused"
      assert err.retryable == true
    end

    test "classifies :timeout as timeout" do
      err = Error.from_transport(:timeout, :anthropic)

      assert err.code == :timeout
      assert err.provider == :anthropic
      assert err.message =~ "timed out"
      assert err.retryable == true
    end

    test "classifies :nxdomain as dns_error" do
      err = Error.from_transport(:nxdomain, :openai)

      assert err.code == :dns_error
      assert err.provider == :openai
    end

    test "classifies :closed as connection_refused" do
      err = Error.from_transport(:closed)

      assert err.code == :connection_refused
      assert err.message =~ "Connection closed"
    end

    test "classifies unknown reason as connection_refused" do
      err = Error.from_transport(:ehostunreach, :ollama)

      assert err.code == :connection_refused
      assert err.message =~ "Transport error"
    end

    test "preserves raw reason" do
      err = Error.from_transport(:econnrefused, :ollama)

      assert err.raw == :econnrefused
    end
  end

  describe "retryable?/1" do
    test "returns true for retryable errors" do
      err = Error.new(:timeout, "timed out")

      assert Error.retryable?(err) == true
    end

    test "returns false for non-retryable errors" do
      err = Error.new(:authentication_failed, "bad key")

      assert Error.retryable?(err) == false
    end

    test "returns true for rate_limited errors" do
      err = Error.from_http(429, %{}, :openai)

      assert Error.retryable?(err) == true
    end

    test "returns true for provider_overloaded errors" do
      err = Error.from_http(503, %{})

      assert Error.retryable?(err) == true
    end
  end

  describe "fallback_eligible?/1" do
    test "returns false for authentication errors" do
      err = Error.new(:authentication_failed, "bad key")

      assert Error.fallback_eligible?(err) == false
    end

    test "returns false for invalid_request errors" do
      err = Error.new(:invalid_request, "bad params")

      assert Error.fallback_eligible?(err) == false
    end

    test "returns false for content_filtered errors" do
      err = Error.new(:content_filtered, "blocked")

      assert Error.fallback_eligible?(err) == false
    end

    test "returns true for timeout errors" do
      err = Error.new(:timeout, "slow")

      assert Error.fallback_eligible?(err) == true
    end

    test "returns true for connection_refused errors" do
      err = Error.new(:connection_refused, "down")

      assert Error.fallback_eligible?(err) == true
    end

    test "returns true for provider_overloaded errors" do
      err = Error.new(:provider_overloaded, "busy")

      assert Error.fallback_eligible?(err) == true
    end
  end
end
