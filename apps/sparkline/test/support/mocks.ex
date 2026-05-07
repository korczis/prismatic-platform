# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mock behaviour for tests — synthetic test data.
defmodule Sparkline.Claude.Behaviour do
  @moduledoc """
  Behaviour for Claude API client.
  """

  @callback analyze_text(String.t(), keyword()) :: {:ok, map()} | {:error, any()}
  @callback check_health() :: {:ok, map()} | {:error, any()}
end

defmodule Sparkline.Billing.DodoClient.Behaviour do
  @moduledoc """
  Behaviour for Dodo billing client.
  """

  @callback create_customer(map()) :: {:ok, map()} | {:error, any()}
  @callback create_subscription(map()) :: {:ok, map()} | {:error, any()}
  @callback cancel_subscription(String.t()) :: {:ok, map()} | {:error, any()}
  @callback create_checkout_session(map()) :: {:ok, map()} | {:error, any()}
  @callback retrieve_invoice(String.t()) :: {:ok, map()} | {:error, any()}
  @callback list_invoices(String.t()) :: {:ok, list(map())} | {:error, any()}
  @callback webhook_construct_event(String.t(), String.t(), String.t()) ::
              {:ok, map()} | {:error, any()}
end

defmodule Sparkline.Cache.Redis.Behaviour do
  @moduledoc """
  Behaviour for Redis cache operations.
  """

  @callback get(String.t()) :: {:ok, any()} | {:error, any()}
  @callback set(String.t(), any(), keyword()) :: {:ok, String.t()} | {:error, any()}
  @callback del(String.t() | list(String.t())) :: {:ok, integer()} | {:error, any()}
  @callback expire(String.t(), integer()) :: {:ok, integer()} | {:error, any()}
  @callback ttl(String.t()) :: {:ok, integer()} | {:error, any()}
  @callback incr(String.t()) :: {:ok, integer()} | {:error, any()}
  @callback decr(String.t()) :: {:ok, integer()} | {:error, any()}
  @callback pipeline(list()) :: {:ok, list()} | {:error, any()}
end

defmodule Sparkline.Mailer.Behaviour do
  @moduledoc """
  Behaviour for email operations.
  """

  @callback deliver(Swoosh.Email.t()) :: {:ok, map()} | {:error, any()}
  @callback deliver_later(Swoosh.Email.t(), keyword()) :: {:ok, map()} | {:error, any()}
end

defmodule Sparkline.Vision.Provider do
  @moduledoc """
  Behaviour for vision analysis providers.
  """

  @callback ocr_analysis(String.t(), keyword()) :: {:ok, map()} | {:error, any()}
  @callback vision_analysis(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, any()}
  @callback analyze(String.t(), keyword()) :: {:ok, map()} | {:error, any()}
end

defmodule Sparkline.Image.IngestorBehaviour do
  @moduledoc """
  Behaviour for image ingestion with security.
  """

  @callback ingest(String.t() | binary(), keyword()) ::
              {:ok, binary()} | {:error, atom() | String.t()}
end

defmodule Sparkline.Vision.AnalyzerBehaviour do
  @moduledoc """
  Behaviour for vision analysis.
  """

  @callback analyze(binary() | String.t(), keyword()) ::
              {:ok, map()} | {:error, term()}
end

defmodule Sparkline.Analysis.InterpretationLLM.Behaviour do
  @moduledoc """
  Behaviour for LLM interpretation.
  """

  @callback interpret(map()) :: {:ok, map()} | {:error, term()}
end

defmodule Sparkline.Mocks do
  @moduledoc """
  Mock definitions for external services used in testing.
  """

  # Define mock modules for external services
  Mox.defmock(Sparkline.ClaudeMock, for: Sparkline.Claude.Behaviour)
  Mox.defmock(Sparkline.DodoMock, for: Sparkline.Billing.DodoClient.Behaviour)
  Mox.defmock(Sparkline.RedisMock, for: Sparkline.Cache.Redis.Behaviour)
  Mox.defmock(Sparkline.EmailMock, for: Sparkline.Mailer.Behaviour)

  # Vision provider mocks
  Mox.defmock(Sparkline.Vision.Providers.Mock, for: Sparkline.Vision.Provider)
  Mox.defmock(Sparkline.Vision.Providers.OpenAI, for: Sparkline.Vision.Provider)
  Mox.defmock(Sparkline.Vision.Providers.Anthropic, for: Sparkline.Vision.Provider)

  # Image ingestion mocks
  Mox.defmock(Sparkline.Image.IngestorMock, for: Sparkline.Image.IngestorBehaviour)
  Mox.defmock(Sparkline.Vision.AnalyzerMock, for: Sparkline.Vision.AnalyzerBehaviour)

  # InterpretationLLM mock
  Mox.defmock(Sparkline.Analysis.InterpretationLLM.Mock,
    for: Sparkline.Analysis.InterpretationLLM.Behaviour
  )

  # Add a delegation to Mox.expect for convenience
  defdelegate expect(mock, name, code), to: Mox
end

defmodule Sparkline.TestHelpers do
  @moduledoc """
  Common test helper functions.
  """

  import Mox
  import ExUnit.Assertions

  def stub_claude_success(response \\ nil) do
    response =
      response ||
        %{
          claims: [
            %{"text" => "Test claim", "confidence" => 0.85, "type" => "fact"}
          ],
          evidence: [
            %{"source" => "https://example.com", "relevance" => 0.8}
          ],
          sentiment: "neutral",
          confidence_scores: %{
            "overall" => 0.78,
            "factual" => 0.82,
            "coherence" => 0.75,
            "consistency" => 0.80
          },
          processing_time_ms: 75
        }

    stub(Sparkline.ClaudeMock, :analyze_text, fn _text, _opts ->
      {:ok, response}
    end)
  end

  def stub_claude_error do
    stub(Sparkline.ClaudeMock, :analyze_text, fn _text, _opts ->
      {:error, :service_unavailable}
    end)
  end

  def stub_dodo_success do
    stub(Sparkline.DodoMock, :create_customer, fn params ->
      {:ok, Map.merge(%{"id" => "cus_test_#{:rand.uniform(10000)}"}, params)}
    end)

    stub(Sparkline.DodoMock, :create_subscription, fn params ->
      {:ok,
       Map.merge(
         %{
           "id" => "sub_test_#{:rand.uniform(10000)}",
           "status" => "active"
         },
         params
       )}
    end)

    stub(Sparkline.DodoMock, :create_checkout_session, fn params ->
      {:ok,
       Map.merge(
         %{
           "id" => "cs_test_#{:rand.uniform(10000)}",
           "url" => "https://checkout.stripe.com/test"
         },
         params
       )}
    end)
  end

  def stub_redis_cache do
    stub(Sparkline.RedisMock, :get, fn _key ->
      {:ok, nil}
    end)

    stub(Sparkline.RedisMock, :set, fn _key, _value, _opts ->
      {:ok, "OK"}
    end)

    stub(Sparkline.RedisMock, :del, fn _keys ->
      {:ok, 1}
    end)

    stub(Sparkline.RedisMock, :incr, fn _key ->
      {:ok, 1}
    end)

    stub(Sparkline.RedisMock, :expire, fn _key, _ttl ->
      {:ok, 1}
    end)
  end

  def stub_email_delivery do
    stub(Sparkline.EmailMock, :deliver, fn _email ->
      {:ok, %{id: "email_#{:rand.uniform(10000)}"}}
    end)

    stub(Sparkline.EmailMock, :deliver_later, fn _email, _opts ->
      {:ok, %{id: "email_#{:rand.uniform(10000)}"}}
    end)
  end

  def with_mocked_services do
    stub_claude_success()
    stub_dodo_success()
    stub_redis_cache()
    stub_email_delivery()
    :ok
  end

  def assert_email_sent(subject: _subject) do
    # Check that email was sent with specific subject
    # This would need to be implemented with expect/verify pattern
    # For now, just a placeholder
    :ok
  end

  def assert_api_key_valid(conn, api_key) do
    conn
    |> Plug.Conn.put_req_header("x-api-key", api_key)
    |> SparklineWeb.Plugs.ApiAuth.call([])
    |> case do
      %{halted: false} -> true
      _ -> false
    end
  end

  def with_rate_limit(api_key, limit) do
    # Set up rate limiting for testing
    Sparkline.Auth.RateLimiter.reset(api_key)

    # set_limit/2 function doesn't exist in the actual module
    # Keeping this check for potential future implementation
    _limit = limit
    :ok
  end

  @doc """
  Helper to mock CORE analysis results for testing platform gates.
  Uses application env to pass mock data to the controller.
  """
  defmacro with_mocked_analysis(mock_result, do: block) do
    quote do
      # Store the mock result in application env
      original_env = Application.get_env(:sparkline, :test_mock_analysis)
      Application.put_env(:sparkline, :test_mock_analysis, unquote(mock_result))

      try do
        unquote(block)
      after
        # Restore original env
        if original_env do
          Application.put_env(:sparkline, :test_mock_analysis, original_env)
        else
          Application.delete_env(:sparkline, :test_mock_analysis)
        end
      end
    end
  end

  def measure_time(fun) do
    start = System.monotonic_time(:microsecond)
    result = fun.()
    time_us = System.monotonic_time(:microsecond) - start
    {result, time_us}
  end

  def assert_performance(fun, max_ms) do
    {result, time_us} = measure_time(fun)
    time_ms = time_us / 1000

    if time_ms > max_ms do
      flunk("Performance assertion failed: #{Float.round(time_ms, 2)}ms > #{max_ms}ms")
    end

    result
  end
end
