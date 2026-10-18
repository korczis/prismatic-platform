defmodule PrismaticOsintSources.AdapterTestCase do
  @moduledoc """
  Base test case for all OSINT adapter tests.

  Provides common testing utilities, assertions, and setup for consistent
  adapter testing across all 120 OSINT adapters.

  ## Usage

      defmodule MyAdapterTest do
        use PrismaticOsintSources.AdapterTestCase,
          adapter: PrismaticOsintSources.Adapters.Czech.Ares,
          category: :czech,
          source_id: :czech_ares

        # Your tests here...
      end

  ## Features

  - Automatic behaviour compliance testing
  - Common assertion helpers
  - Mock HTTP client setup
  - Rate limiter management
  - Telemetry testing utilities
  - VCR cassette support (when available)

  ## Tags

  - `:adapter` - Adapter name for filtering
  - `:category` - Category for filtering
  - `:integration` - Requires live API
  - `:contract` - Behaviour compliance test
  - `:performance` - Performance benchmark
  - `:e2e` - End-to-end test

  """

  defmacro __using__(opts) do
    adapter = Keyword.fetch!(opts, :adapter)
    category = Keyword.get(opts, :category, :unknown)
    source_id = Keyword.get(opts, :source_id, :unknown)

    quote do
      use ExUnit.Case, async: true

      alias PrismaticOsintCore.Behaviours.Source
      alias PrismaticOsintCore.Infrastructure.RateLimiter
      alias PrismaticOsintCore.Schemas.Finding

      import PrismaticOsintSources.AdapterTestCase.Assertions
      import PrismaticOsintSources.AdapterTestCase.Helpers

      @adapter unquote(adapter)
      @category unquote(category)
      @source_id unquote(source_id)

      @moduletag adapter: unquote(source_id)
      @moduletag category: unquote(category)

      setup_all do
        # Ensure rate limiter is started
        ensure_rate_limiter_started()

        # Initialize adapter cache if available
        if function_exported?(@adapter, :ensure_cache_table, 0) do
          @adapter.ensure_cache_table()
        end

        :ok
      end

      setup do
        # Reset rate limiter before each test
        reset_rate_limiter(@source_id)

        :ok
      end

      # Contract tests - automatically verify behaviour implementation
      describe "#{inspect(@adapter)} - Contract Tests" do
        @describetag :contract

        test "module is loaded" do
          assert Code.ensure_loaded?(@adapter)
        end

        test "implements Source behaviour callbacks" do
          exports = @adapter.module_info(:exports)

          assert {:search, 2} in exports,
                 "#{inspect(@adapter)} must implement search/2"

          assert {:health_check, 0} in exports,
                 "#{inspect(@adapter)} must implement health_check/0"

          assert {:rate_limit_info, 0} in exports,
                 "#{inspect(@adapter)} must implement rate_limit_info/0"

          assert {:get_details, 1} in exports or {:get_details, 2} in exports,
                 "#{inspect(@adapter)} must implement get_details/1 or get_details/2"
        end

        test "health_check returns valid response" do
          result = @adapter.health_check()

          assert match?(:ok, result) or match?({:error, _}, result),
                 "health_check must return :ok or {:error, reason}"
        end

        test "rate_limit_info returns RateLimitStatus struct" do
          status = @adapter.rate_limit_info()

          assert %Source.RateLimitStatus{} = status
          assert is_integer(status.limit) and status.limit >= 0
          assert is_integer(status.remaining) and status.remaining >= 0

          assert is_float(status.current_usage) and
                   status.current_usage >= 0.0 and
                   status.current_usage <= 1.0
        end
      end
    end
  end

  defmodule Assertions do
    @moduledoc """
    Custom assertions for OSINT adapter testing.
    """

    import ExUnit.Assertions
    alias PrismaticOsintCore.Schemas.Finding

    @doc """
    Assert that a search result has all required fields.
    """
    def assert_valid_search_result(result, expected_source \\ nil) do
      assert is_map(result), "Result must be a map"

      required_fields = [:source, :source_id, :title, :data, :confidence, :timestamp]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(result, field),
               "Result missing required field: #{inspect(field)}"
      end)

      assert is_atom(result.source), "source must be an atom"
      assert is_binary(result.source_id), "source_id must be a string"
      assert is_binary(result.title), "title must be a string"
      assert is_map(result.data), "data must be a map"
      assert is_float(result.confidence), "confidence must be a float"
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert %DateTime{} = result.timestamp, "timestamp must be DateTime"

      if expected_source do
        assert result.source == expected_source,
               "Expected source #{expected_source}, got #{result.source}"
      end

      result
    end

    @doc """
    Assert that a Finding struct is valid.
    """
    def assert_valid_finding(%Finding{} = finding) do
      assert Finding.valid?(finding), "Finding is not valid: #{inspect(finding)}"
      finding
    end

    def assert_valid_finding(other) do
      flunk("Expected Finding struct, got: #{inspect(other)}")
    end

    @doc """
    Assert that a result is either success or a known error.
    """
    def assert_valid_result(result) do
      case result do
        {:ok, data} when is_list(data) ->
          assert true
          data

        {:ok, data} when is_map(data) ->
          assert true
          data

        {:error, reason} when is_atom(reason) ->
          assert reason in known_error_reasons(),
                 "Unknown error reason: #{inspect(reason)}"

          result

        {:error, {reason, _}} when is_atom(reason) ->
          assert true
          result

        other ->
          flunk("Unexpected result format: #{inspect(other)}")
      end
    end

    @doc """
    Assert adapter respects rate limiting.
    """
    def assert_rate_limited(adapter, count \\ 100) do
      results =
        for _i <- 1..count do
          adapter.search("test", limit: 1)
        end

      # At least some should be rate limited
      rate_limited_count =
        Enum.count(results, fn
          {:error, :rate_limited} -> true
          _ -> false
        end)

      assert rate_limited_count > 0,
             "Expected some rate limited responses after #{count} calls"
    end

    defp known_error_reasons do
      [
        :not_found,
        :rate_limited,
        :timeout,
        :invalid_credentials,
        :api_unavailable,
        :invalid_query,
        :empty_query,
        :missing_api_key,
        :forbidden,
        :invalid_json,
        :request_failed,
        :unexpected_error
      ]
    end
  end

  defmodule Helpers do
    @moduledoc """
    Helper functions for OSINT adapter testing.
    """

    @doc """
    Ensure rate limiter is started.

    Fails the test with `ExUnit.AssertionError` when it cannot start. The limiter
    refuses to start while another process owns `:osint_rate_limits`
    (`{:table_owned_by, pid}`, GitLab #2102), and the `{:ok, _} =` match that
    stood here turned that into a bare MatchError.
    """
    @spec ensure_rate_limiter_started() :: :ok
    def ensure_rate_limiter_started do
      case PrismaticOsintCore.Infrastructure.RateLimiter.start_link([]) do
        {:ok, _pid} ->
          :ok

        {:error, {:already_started, _pid}} ->
          :ok

        {:error, reason} ->
          ExUnit.Assertions.flunk("rate limiter did not start: #{inspect(reason)}")
      end
    end

    @doc """
    Reset rate limiter for a source.

    A missing `:osint_rate_limits` table (no limiter running) raises
    `ArgumentError`, which is ignored here; nothing else is.
    """
    @spec reset_rate_limiter(atom() | String.t()) :: :ok
    def reset_rate_limiter(source_id) do
      PrismaticOsintCore.Infrastructure.RateLimiter.reset(to_string(source_id))
    rescue
      ArgumentError -> :ok
    end

    @doc """
    Create a mock HTTP response.
    """
    def mock_http_response(status, body, headers \\ []) do
      %{
        status: status,
        body: body,
        headers: headers
      }
    end

    @doc """
    Generate test data for Czech company.
    """
    def czech_company_data do
      %{
        name: "Test Company s.r.o.",
        ico: "12345678",
        dic: "CZ12345678",
        address: "Test Street 1, Prague"
      }
    end

    @doc """
    Generate test data for UK company.
    """
    def uk_company_data do
      %{
        name: "Test Ltd",
        company_number: "05765506",
        address: "123 Test Street, London"
      }
    end

    @doc """
    Generate test data for US company.
    """
    def us_company_data do
      %{
        name: "Test Inc",
        cik: "0000320193",
        ticker: "TEST"
      }
    end

    @doc """
    Generate test email data.
    """
    def email_data do
      %{
        email: "test@example.com",
        domain: "example.com"
      }
    end

    @doc """
    Wait for async operations with timeout.
    """
    def wait_for_async(timeout_ms \\ 100) do
      receive do
        _ -> :ok
      after
        timeout_ms -> :ok
      end
    end

    @doc """
    Capture telemetry events during test.
    """
    def capture_telemetry(event_name, fun) do
      ref = make_ref()
      parent = self()
      handler_id = "test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        event_name,
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, ref, event, measurements, metadata})
        end,
        nil
      )

      try do
        result = fun.()

        events =
          receive do
            {:telemetry, ^ref, event, measurements, metadata} ->
              [{event, measurements, metadata}]
          after
            1000 -> []
          end

        {result, events}
      after
        :telemetry.detach(handler_id)
      end
    end

    @doc """
    Check if API key is available for adapter.
    """
    def api_key_available?(env_var) do
      case System.get_env(env_var) do
        nil -> false
        "" -> false
        _ -> true
      end
    end

    @doc """
    Skip test if API key is not available.
    """
    defmacro skip_without_api_key(env_var) do
      quote do
        unless PrismaticOsintSources.AdapterTestCase.Helpers.api_key_available?(unquote(env_var)) do
          @tag :skip
        end
      end
    end
  end
end
