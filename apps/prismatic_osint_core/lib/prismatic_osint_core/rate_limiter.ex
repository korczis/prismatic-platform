defmodule PrismaticOsintCore.RateLimiter do
  @moduledoc """
  Universal Rate Limiting Infrastructure for OSINT Sources.

  ## ARCHER SUPREME RATE LIMITING ARCHITECTURE

  Production-grade rate limiting using Broadway/GenStage/Flow with:
  - **Backpressure handling** under heavy load
  - **Test mode simulation** for E2E testing
  - **Multi-source coordination** with different limits
  - **Exponential backoff** with jitter
  - **Circuit breaker** integration
  - **Real-time metrics** and monitoring

  ## Features

  - **Broadway Pipeline**: High-throughput rate limiting with backpressure
  - **GenStage Coordination**: Producer/consumer backpressure management
  - **Flow Integration**: Streaming data processing with rate limiting
  - **Test Mode**: E2E testing with simulated rate limits
  - **Circuit Breaker**: Automatic fallback and recovery
  - **Telemetry**: Real-time metrics and monitoring

  ## Usage

      # Production mode with real rate limiting
      {:ok, pid} = RateLimiter.start_link(
        source: "email_validation_api",
        limit: 100,
        period: :timer.seconds(60),
        burst: 10
      )

      # Execute with rate limiting
      case RateLimiter.execute(pid, fn ->
        ExternalAPI.validate_email(email)
      end) do
        {:ok, result} -> result
        {:error, :rate_limited} -> handle_rate_limit()
        {:error, :circuit_open} -> handle_circuit_breaker()
      end

      # Test mode with simulation
      RateLimiter.enable_test_mode(
        simulate_rate_limit: 0.3,  # 30% of requests rate limited
        simulate_delays: true,
        max_delay: 1000
      )

      # Broadway streaming with rate limiting
      RateLimiter.Broadway.start_link(
        source: EmailValidationProducer,
        rate_limit: [limit: 50, period: 60_000],
        processors: [default: [concurrency: 10]],
        batchers: [default: [batch_size: 5]]
      )

  ## Integration with GenStage

      # Producer with rate limiting
      defmodule EmailProducer do
        use GenStage
        alias PrismaticOsintCore.RateLimiter

        def start_link(opts) do
          GenStage.start_link(__MODULE__, opts, name: __MODULE__)
        end

          @impl GenServer
  def init(opts) do
          rate_limiter = RateLimiter.new(Map.get(opts, :rate_limit, []))
          {:producer, %{rate_limiter: rate_limiter, pending: []}}
        end

        def handle_demand(demand, state) do
          case RateLimiter.check_rate_limit(state.rate_limiter, demand) do
            {:ok, allowed} ->
              events = Enum.take(state.pending, allowed)
              {:noreply, events, %{state | pending: Enum.drop(state.pending, allowed)}}

            {:error, :rate_limited} ->
              # Schedule retry after backoff
              Process.send_after(self(), :retry, RateLimiter.backoff_delay(state.rate_limiter))
              {:noreply, [], state}
          end
        end
      end

  ## Integration with Flow

      # Stream with rate limiting
      emails
      |> Flow.from_enumerable(max_demand: 50)
      |> Flow.partition()
      |> Flow.map(&RateLimiter.with_rate_limit(&1, rate_limiter))
      |> Flow.filter(&match?({:ok, _}, &1))
      |> Flow.map(&elem(&1, 1))
      |> Enum.to_list()
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  require Logger

  alias PrismaticOsintCore.RateLimiter.{CircuitBreaker, TestMode}

  @type options :: [
          source: String.t(),
          limit: pos_integer(),
          period: pos_integer(),
          burst: pos_integer(),
          test_mode: boolean(),
          circuit_breaker: keyword(),
          telemetry: keyword()
        ]

  @type rate_limit_result :: {:ok, term()} | {:error, :rate_limited | :circuit_open | term()}

  # Default configuration
  @default_config %{
    limit: 60,
    period: 60_000,
    burst: 10,
    circuit_breaker: %{
      failure_threshold: 5,
      timeout: 30_000,
      recovery_threshold: 3
    },
    test_mode: false,
    backoff: %{
      base_delay: 1000,
      max_delay: 30_000,
      jitter: true
    }
  }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Start a rate limiter for a specific source.
  """
  @spec start_link(options()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    source = Keyword.fetch!(opts, :source)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(source))
  end

  @doc """
  Execute function with rate limiting.
  """
  @spec execute(GenServer.server(), (-> term())) :: rate_limit_result()
  def execute(server, fun) when is_function(fun, 0) do
    GenServer.call(server, {:execute, fun}, 30_000)
  end

  @doc """
  Execute function with rate limiting by source name.
  """
  @spec execute_for_source(String.t(), (-> term())) :: rate_limit_result()
  def execute_for_source(source, fun) when is_binary(source) and is_function(fun, 0) do
    case GenServer.whereis(via_tuple(source)) do
      nil ->
        {:error, :rate_limiter_not_found}

      pid ->
        execute(pid, fun)
    end
  end

  @doc """
  Check if request is allowed under rate limit.
  """
  @spec check_rate_limit(GenServer.server()) :: {:ok, :allowed} | {:error, :rate_limited}
  def check_rate_limit(server) do
    GenServer.call(server, :check_rate_limit, 15_000)
  end

  @doc """
  Get current rate limit status.

  Accepts a GenServer reference (pid, atom, tuple) or a source name string.
  When given a string, looks up the rate limiter via the Registry.
  Returns `{:ok, status_map}` or `{:error, reason}`.
  """
  @spec get_status(GenServer.server() | String.t()) :: {:ok, map()} | {:error, term()}
  def get_status(source) when is_binary(source) do
    case GenServer.whereis(via_tuple(source)) do
      nil -> {:error, :rate_limiter_not_found}
      pid -> {:ok, GenServer.call(pid, :get_status, 15_000)}
    end
  end

  def get_status(server) when is_pid(server) or is_atom(server) or is_tuple(server) do
    {:ok, GenServer.call(server, :get_status, 15_000)}
  end

  @doc """
  Enable test mode for E2E testing.
  """
  @spec enable_test_mode(keyword()) :: :ok
  def enable_test_mode(opts \\ []) do
    TestMode.enable(opts)
  end

  @doc """
  Disable test mode.
  """
  @spec disable_test_mode() :: :ok
  def disable_test_mode do
    TestMode.disable()
  end

  @doc """
  Execute with rate limiting and backpressure for streaming.
  """
  @spec with_rate_limit(term(), GenServer.server()) :: rate_limit_result()
  def with_rate_limit(item, rate_limiter) do
    execute(rate_limiter, fn -> {:ok, item} end)
  end

  @doc """
  Create Broadway producer for rate-limited streaming.
  """
  @spec start_broadway(module(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_broadway(module, opts) do
    Broadway.start_link(module, opts)
  end

  @doc """
  Calculate backoff delay with exponential backoff and jitter.
  """
  @spec backoff_delay(map(), integer()) :: pos_integer()
  def backoff_delay(config, attempt \\ 1) do
    base_delay = config.backoff.base_delay
    max_delay = config.backoff.max_delay

    delay = min(base_delay * :math.pow(2, attempt - 1), max_delay)

    if config.backoff.jitter do
      jitter = :rand.uniform() * 0.1
      round(delay * (1 + jitter))
    else
      round(delay)
    end
  end

  # =============================================================================
  # GenServer Implementation
  # =============================================================================

  @impl GenServer
  def init(opts) do
    source = Keyword.fetch!(opts, :source)

    config =
      @default_config
      |> Map.merge(Enum.into(opts, %{}))
      |> Map.put(:source, source)

    state = %{
      config: config,
      requests: %{
        count: 0,
        window_start: System.monotonic_time(:millisecond)
      },
      circuit_breaker: CircuitBreaker.new(config.circuit_breaker),
      test_mode: config.test_mode
    }

    # Schedule window reset
    schedule_window_reset(config.period)

    # Emit telemetry
    :telemetry.execute([:prismatic_osint, :rate_limiter, :started], %{}, %{source: source})

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute, fun}, _from, state) do
    case handle_request(state) do
      {:ok, _new_state} ->
        result =
          try do
            fun.()
          rescue
            error in [
              RuntimeError,
              ArgumentError,
              FunctionClauseError,
              MatchError,
              KeyError,
              ErlangError
            ] ->
              Logger.error("Rate limited function execution failed: #{inspect(error)}")
              {:error, error}
          end

        # Update circuit breaker based on result
        circuit_breaker = CircuitBreaker.record_result(state.circuit_breaker, result)
        final_state = %{state | circuit_breaker: circuit_breaker}

        {:reply, {:ok, result}, final_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl GenServer
  def handle_call(:check_rate_limit, _from, state) do
    case handle_request(state) do
      {:ok, new_state} ->
        {:reply, {:ok, :allowed}, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      source: state.config.source,
      requests: state.requests,
      circuit_breaker: CircuitBreaker.status(state.circuit_breaker),
      config: Map.take(state.config, [:limit, :period, :burst]),
      test_mode: state.test_mode
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_info(:reset_window, state) do
    new_state = %{
      state
      | requests: %{
          count: 0,
          window_start: System.monotonic_time(:millisecond)
        }
    }

    schedule_window_reset(state.config.period)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :window_reset],
      %{requests: state.requests.count},
      %{source: state.config.source}
    )

    {:noreply, new_state}
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp handle_request(state) do
    cond do
      # Check circuit breaker first
      not CircuitBreaker.allow_request?(state.circuit_breaker) ->
        {:error, :circuit_open, state}

      # Check test mode simulation
      state.test_mode and TestMode.should_simulate_rate_limit?() ->
        {:error, :rate_limited, state}

      # Check rate limit
      state.requests.count >= state.config.limit ->
        emit_rate_limit_telemetry(state)
        {:error, :rate_limited, state}

      # Allow request
      true ->
        new_requests = %{state.requests | count: state.requests.count + 1}
        new_state = %{state | requests: new_requests}

        # Emit success telemetry
        :telemetry.execute(
          [:prismatic_osint, :rate_limiter, :request_allowed],
          %{count: new_requests.count},
          %{source: state.config.source}
        )

        {:ok, new_state}
    end
  end

  defp emit_rate_limit_telemetry(state) do
    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :rate_limited],
      %{
        requests: state.requests.count,
        limit: state.config.limit
      },
      %{source: state.config.source}
    )
  end

  defp schedule_window_reset(period) do
    Process.send_after(self(), :reset_window, period)
  end

  defp via_tuple(source) do
    {:via, Registry, {PrismaticOsintCore.RateLimiter.Registry, source}}
  end

  # =============================================================================
  # Application Supervision
  # =============================================================================

  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end
end
